import Foundation
import SceneKit
import AppKit
import PetCore

/// One named group (`g ...`) from a Kenney OBJ file, recentered on its own
/// bounding box so rotations/scales pivot around the part instead of the model
/// origin.
struct OBJGroup {
    let name: String
    let positions: [SIMD3<Float>]   // recentered local vertices
    let normals: [SIMD3<Float>]
    let uvs: [SIMD2<Float>]
    let indices: [UInt32]
    let center: SIMD3<Float>        // original model-space center
}

struct OBJPet {
    let groups: [OBJGroup]
    let minBounds: SIMD3<Float>
    let maxBounds: SIMD3<Float>

    var width: Float { maxBounds.x - minBounds.x }
    var height: Float { maxBounds.y - minBounds.y }
    var depth: Float { maxBounds.z - minBounds.z }
    var centerX: Float { (minBounds.x + maxBounds.x) / 2 }
    var centerZ: Float { (minBounds.z + maxBounds.z) / 2 }
}

enum OBJLoader {
    private struct GroupBuilder {
        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var uvs: [SIMD2<Float>] = []
        var indices: [UInt32] = []
    }

    static func load(url: URL) throws -> OBJPet {
        let text = try String(contentsOf: url, encoding: .utf8)
        var sourcePositions: [SIMD3<Float>] = []
        var sourceUVs: [SIMD2<Float>] = []
        var sourceNormals: [SIMD3<Float>] = []
        var builders: [String: GroupBuilder] = [:]
        var order: [String] = []
        var currentGroup = "default"

        func parseVector(_ parts: ArraySlice<Substring>) -> [Float] {
            parts.compactMap { Float($0) }
        }

        for rawLine in text.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty, !line.hasPrefix("#") else { continue }
            let parts = line.split(whereSeparator: \.isWhitespace)
            guard let keyword = parts.first else { continue }
            switch keyword {
            case "v":
                let v = parseVector(parts.dropFirst())
                if v.count >= 3 { sourcePositions.append(SIMD3(v[0], v[1], v[2])) }
            case "vt":
                let v = parseVector(parts.dropFirst())
                if v.count >= 2 { sourceUVs.append(SIMD2(v[0], v[1])) }
            case "vn":
                let v = parseVector(parts.dropFirst())
                if v.count >= 3 { sourceNormals.append(SIMD3(v[0], v[1], v[2])) }
            case "g":
                if let name = parts.dropFirst().first {
                    currentGroup = String(name)
                }
            case "f":
                if builders[currentGroup] == nil {
                    builders[currentGroup] = GroupBuilder()
                    order.append(currentGroup)
                }
                guard var builder = builders[currentGroup] else { continue }
                // Triangulate fans defensively, though the pack ships triangles.
                var corners: [(Int, Int, Int)] = []
                for token in parts.dropFirst() {
                    let comps = token.split(separator: "/", omittingEmptySubsequences: false)
                    let vi = Int(comps[0]).map { $0 - 1 } ?? 0
                    let ti = comps.count > 1 ? Int(comps[1]).map { $0 - 1 } : nil
                    let ni = comps.count > 2 ? Int(comps[2]).map { $0 - 1 } : nil
                    corners.append((vi, ti ?? -1, ni ?? -1))
                }
                guard corners.count >= 3 else { continue }
                for i in 1..<(corners.count - 1) {
                    for corner in [corners[0], corners[i], corners[i + 1]] {
                        let vi = corner.0
                        guard vi >= 0, vi < sourcePositions.count else { continue }
                        builder.positions.append(sourcePositions[vi])
                        if corner.2 >= 0, corner.2 < sourceNormals.count {
                            builder.normals.append(sourceNormals[corner.2])
                        } else {
                            builder.normals.append(SIMD3<Float>(0, 1, 0))
                        }
                        if corner.1 >= 0, corner.1 < sourceUVs.count {
                            builder.uvs.append(sourceUVs[corner.1])
                        } else {
                            builder.uvs.append(SIMD2<Float>(0, 0))
                        }
                        builder.indices.append(UInt32(builder.positions.count - 1))
                    }
                }
                builders[currentGroup] = builder
            default:
                break
            }
        }

        guard !sourcePositions.isEmpty else {
            throw NSError(domain: "OBJLoader", code: 1, userInfo: [NSLocalizedDescriptionKey: "OBJ has no vertices"])
        }

        var minB = sourcePositions[0]
        var maxB = sourcePositions[0]
        for p in sourcePositions {
            minB = SIMD3(min(minB.x, p.x), min(minB.y, p.y), min(minB.z, p.z))
            maxB = SIMD3(max(maxB.x, p.x), max(maxB.y, p.y), max(maxB.z, p.z))
        }

        var groups: [OBJGroup] = []
        for name in order {
            guard let builder = builders[name], !builder.positions.isEmpty else { continue }
            var gMin = builder.positions[0]
            var gMax = builder.positions[0]
            for p in builder.positions {
                gMin = SIMD3(min(gMin.x, p.x), min(gMin.y, p.y), min(gMin.z, p.z))
                gMax = SIMD3(max(gMax.x, p.x), max(gMax.y, p.y), max(gMax.z, p.z))
            }
            let center = (gMin + gMax) / 2
            let recentered = builder.positions.map { $0 - center }
            groups.append(OBJGroup(name: name,
                                   positions: recentered,
                                   normals: builder.normals,
                                   uvs: builder.uvs,
                                   indices: builder.indices,
                                   center: center))
        }
        return OBJPet(groups: groups, minBounds: minB, maxBounds: maxB)
    }
}

enum PetGeometryBuilder {
    static func makeGeometry(for group: OBJGroup, material: SCNMaterial) -> SCNGeometry? {
        let count = group.positions.count
        guard count > 0, group.indices.count >= 3 else { return nil }

        var positionFloats: [Float] = []
        positionFloats.reserveCapacity(count * 3)
        var normalFloats: [Float] = []
        normalFloats.reserveCapacity(count * 3)
        var uvFloats: [Float] = []
        uvFloats.reserveCapacity(count * 2)
        for i in 0..<count {
            let p = group.positions[i]
            positionFloats.append(contentsOf: [p.x, p.y, p.z])
            let n = group.normals[i]
            normalFloats.append(contentsOf: [n.x, n.y, n.z])
            let uv = group.uvs[i]
            // OBJ uses a bottom-left UV origin; SceneKit samples from the top-left.
            uvFloats.append(contentsOf: [uv.x, 1 - uv.y])
        }

        let positionData = positionFloats.withUnsafeBufferPointer { Data(buffer: $0) }
        let normalData = normalFloats.withUnsafeBufferPointer { Data(buffer: $0) }
        let uvData = uvFloats.withUnsafeBufferPointer { Data(buffer: $0) }
        let indexData = group.indices.withUnsafeBufferPointer { Data(buffer: $0) }

        let vertexSource = SCNGeometrySource(
            data: positionData,
            semantic: .vertex,
            vectorCount: count,
            usesFloatComponents: true,
            componentsPerVector: 3,
            bytesPerComponent: MemoryLayout<Float>.size,
            dataOffset: 0,
            dataStride: MemoryLayout<Float>.size * 3
        )
        let normalSource = SCNGeometrySource(
            data: normalData,
            semantic: .normal,
            vectorCount: count,
            usesFloatComponents: true,
            componentsPerVector: 3,
            bytesPerComponent: MemoryLayout<Float>.size,
            dataOffset: 0,
            dataStride: MemoryLayout<Float>.size * 3
        )
        let uvSource = SCNGeometrySource(
            data: uvData,
            semantic: .texcoord,
            vectorCount: count,
            usesFloatComponents: true,
            componentsPerVector: 2,
            bytesPerComponent: MemoryLayout<Float>.size,
            dataOffset: 0,
            dataStride: MemoryLayout<Float>.size * 2
        )
        let element = SCNGeometryElement(
            data: indexData,
            primitiveType: .triangles,
            primitiveCount: group.indices.count / 3,
            bytesPerIndex: MemoryLayout<UInt32>.size
        )

        let geometry = SCNGeometry(sources: [vertexSource, normalSource, uvSource], elements: [element])
        geometry.materials = [material]
        return geometry
    }

    static func makeTextureMaterial() -> SCNMaterial {
        let material = SCNMaterial()
        if let url = PetCatalog.textureURL() {
            material.diffuse.contents = NSImage(contentsOf: url)
        }
        material.lightingModel = .physicallyBased
        material.roughness.contents = 0.62
        material.metalness.contents = 0.0
        material.diffuse.wrapS = .clamp
        material.diffuse.wrapT = .clamp
        material.diffuse.magnificationFilter = .linear
        material.diffuse.minificationFilter = .linear
        material.diffuse.mipFilter = .linear
        material.isDoubleSided = true
        return material
    }
}
