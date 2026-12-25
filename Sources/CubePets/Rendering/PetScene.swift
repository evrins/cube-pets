import AppKit
import SceneKit
import PetCore

/// Builds and animates the 3D stage for one pet. All pose animation is
/// procedural so it works with the unrigged OBJ groups shipped by Kenney.
final class PetScene {
    let scene = SCNScene()
    let cameraNode = SCNNode()

    private let petPivot = SCNNode()
    private let modelRoot = SCNNode()
    private let shadowNode = SCNNode()
    private let bowlNode = SCNNode()
    private let ballNode = SCNNode()
    private let grassNode = SCNNode()

    private var groupNodes: [String: SCNNode] = [:]
    private var basePositions: [String: SCNVector3] = [:]
    private var topProbes: [SCNVector3] = []
    private var loadedPetID: String?
    private var eyesOpen = true
    private var modelCache: [String: CachedModel] = [:]

    private struct CachedModel {
        struct Part {
            let name: String
            let geometry: SCNGeometry
            let center: SIMD3<Float>
        }
        let parts: [Part]
        let scale: CGFloat
        let rootPosition: SCNVector3
        let topProbes: [SCNVector3]
    }

    // Look state
    private var smoothedLook = CGVector.zero
    private var currentYaw: CGFloat = 0.24
    private var currentPitch: CGFloat = 0
    private var currentRoll: CGFloat = 0

    // Blink state (driven by dt so snapshots start with open eyes)
    private var blinkClock: Double = 0
    private var nextBlinkAt: Double = 2.4
    private var blinkUntil: Double = -1

    private let baseYaw: CGFloat = 0.24
    private let restingLookY: CGFloat = 1.34
    private let focusLookY: CGFloat = 1.16
    private var currentLookY: CGFloat = 1.34

    init() {
        scene.background.contents = NSColor.clear
        scene.rootNode.addChildNode(petPivot)
        petPivot.addChildNode(modelRoot)

        configureCamera()
        configureLights()
        configureShadow()
        configureProps()
    }

    // MARK: - Setup

    private func configureCamera() {
        let camera = SCNCamera()
        camera.fieldOfView = 26
        camera.zNear = 0.1
        camera.zFar = 50
        camera.wantsHDR = false
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(x: 1.94, y: 2.90, z: 7.02)
        cameraNode.look(at: SCNVector3(x: 0, y: 1.34, z: 0))
        scene.rootNode.addChildNode(cameraNode)
    }

    private func configureLights() {
        let ambient = SCNLight()
        ambient.type = .ambient
        ambient.color = NSColor(srgbRed: 1.0, green: 0.97, blue: 0.93, alpha: 1)
        ambient.intensity = 420
        let ambientNode = SCNNode()
        ambientNode.light = ambient
        scene.rootNode.addChildNode(ambientNode)

        let key = SCNLight()
        key.type = .directional
        key.color = NSColor(srgbRed: 1.0, green: 0.96, blue: 0.90, alpha: 1)
        key.intensity = 1150
        let keyNode = SCNNode()
        keyNode.light = key
        keyNode.eulerAngles = SCNVector3(x: -0.85, y: -0.55, z: 0)
        scene.rootNode.addChildNode(keyNode)

        let fill = SCNLight()
        fill.type = .directional
        fill.color = NSColor(srgbRed: 0.78, green: 0.88, blue: 1.0, alpha: 1)
        fill.intensity = 430
        let fillNode = SCNNode()
        fillNode.light = fill
        fillNode.eulerAngles = SCNVector3(x: -0.20, y: 0.85, z: 0)
        scene.rootNode.addChildNode(fillNode)

        let rim = SCNLight()
        rim.type = .directional
        rim.color = NSColor(srgbRed: 1.0, green: 0.84, blue: 0.66, alpha: 1)
        rim.intensity = 600
        let rimNode = SCNNode()
        rimNode.light = rim
        rimNode.eulerAngles = SCNVector3(x: 0.55, y: 2.55, z: 0)
        scene.rootNode.addChildNode(rimNode)
    }

    private func configureShadow() {
        let plane = SCNPlane(width: 2.25, height: 1.15)
        let material = SCNMaterial()
        material.diffuse.contents = Self.makeShadowImage()
        material.lightingModel = .constant
        material.writesToDepthBuffer = false
        material.readsFromDepthBuffer = false
        material.blendMode = .alpha
        material.isDoubleSided = true
        plane.materials = [material]

        shadowNode.geometry = plane
        shadowNode.eulerAngles = SCNVector3(x: -.pi / 2, y: 0, z: 0)
        shadowNode.position = SCNVector3(x: 0, y: 0.004, z: 0.08)
        shadowNode.renderingOrder = -10
        scene.rootNode.addChildNode(shadowNode)
    }

    private func configureProps() {
        bowlNode.isHidden = true
        ballNode.isHidden = true
        grassNode.isHidden = true

        // Bowl: cylinder + dark inner surface + cream rim + little kibble cubes.
        let bowlBody = SCNCylinder(radius: 0.34, height: 0.20)
        bowlBody.radialSegmentCount = 40
        bowlBody.materials = [Self.makeMaterial(NSColor(srgbRed: 0.93, green: 0.36, blue: 0.28, alpha: 1), roughness: 0.45)]
        let bodyNode = SCNNode(geometry: bowlBody)
        bodyNode.position = SCNVector3(x: 0, y: 0.10, z: 0)
        bowlNode.addChildNode(bodyNode)

        let inner = SCNCylinder(radius: 0.275, height: 0.03)
        inner.radialSegmentCount = 40
        inner.materials = [Self.makeMaterial(NSColor(srgbRed: 0.27, green: 0.17, blue: 0.11, alpha: 1), roughness: 0.8)]
        let innerNode = SCNNode(geometry: inner)
        innerNode.position = SCNVector3(x: 0, y: 0.205, z: 0)
        bowlNode.addChildNode(innerNode)

        let rim = SCNTorus(ringRadius: 0.34, pipeRadius: 0.036)
        rim.ringSegmentCount = 40
        rim.pipeSegmentCount = 12
        rim.materials = [Self.makeMaterial(NSColor(srgbRed: 1.0, green: 0.94, blue: 0.82, alpha: 1), roughness: 0.5)]
        let rimNode = SCNNode(geometry: rim)
        rimNode.position = SCNVector3(x: 0, y: 0.20, z: 0)
        bowlNode.addChildNode(rimNode)

        let kibbleColors = [
            NSColor(srgbRed: 0.72, green: 0.44, blue: 0.22, alpha: 1),
            NSColor(srgbRed: 0.88, green: 0.62, blue: 0.30, alpha: 1),
            NSColor(srgbRed: 0.58, green: 0.33, blue: 0.17, alpha: 1)
        ]
        let kibbleSpots: [(CGFloat, CGFloat, Int)] = [
            (0.00, 0.00, 0), (0.13, 0.05, 1), (-0.12, 0.06, 2), (0.05, -0.13, 2),
            (-0.09, -0.11, 1), (0.17, -0.08, 0), (-0.17, -0.03, 0), (0.02, 0.15, 1)
        ]
        for (index, spot) in kibbleSpots.enumerated() {
            let cube = SCNBox(width: 0.085, height: 0.075, length: 0.085, chamferRadius: 0.018)
            cube.materials = [Self.makeMaterial(kibbleColors[spot.2], roughness: 0.7)]
            let cubeNode = SCNNode(geometry: cube)
            cubeNode.position = SCNVector3(x: spot.0, y: 0.245 + CGFloat(index % 2) * 0.02, z: spot.1)
            cubeNode.eulerAngles = SCNVector3(x: CGFloat(index) * 0.4, y: CGFloat(index) * 0.7, z: 0.2)
            bowlNode.addChildNode(cubeNode)
        }
        bowlNode.position = SCNVector3(x: 0.04, y: 0, z: 0.95)
        scene.rootNode.addChildNode(bowlNode)

        // Ball: glossy sphere with a cream band.
        let sphere = SCNSphere(radius: 0.185)
        sphere.segmentCount = 36
        sphere.materials = [Self.makeMaterial(NSColor(srgbRed: 0.98, green: 0.42, blue: 0.32, alpha: 1), roughness: 0.25)]
        ballNode.addChildNode(SCNNode(geometry: sphere))

        let band = SCNTorus(ringRadius: 0.185, pipeRadius: 0.027)
        band.ringSegmentCount = 40
        band.pipeSegmentCount = 10
        band.materials = [Self.makeMaterial(NSColor(srgbRed: 1.0, green: 0.95, blue: 0.84, alpha: 1), roughness: 0.4)]
        let bandNode = SCNNode(geometry: band)
        bandNode.eulerAngles = SCNVector3(x: 0.35, y: 0, z: 0.55)
        ballNode.addChildNode(bandNode)

        let band2 = SCNTorus(ringRadius: 0.185, pipeRadius: 0.027)
        band2.ringSegmentCount = 40
        band2.pipeSegmentCount = 10
        band2.materials = [Self.makeMaterial(NSColor(srgbRed: 1.0, green: 0.95, blue: 0.84, alpha: 1), roughness: 0.4)]
        let band2Node = SCNNode(geometry: band2)
        band2Node.eulerAngles = SCNVector3(x: -0.45, y: 0, z: 1.1)
        ballNode.addChildNode(band2Node)

        ballNode.position = SCNVector3(x: 0, y: 0.185, z: 0.95)
        scene.rootNode.addChildNode(ballNode)

        // Grass tuft: a little patch of blades the pet nibbles when hungry.
        let grassColors = [
            NSColor(srgbRed: 0.32, green: 0.68, blue: 0.30, alpha: 1),
            NSColor(srgbRed: 0.42, green: 0.78, blue: 0.34, alpha: 1),
            NSColor(srgbRed: 0.24, green: 0.56, blue: 0.26, alpha: 1)
        ]
        let blades: [(CGFloat, CGFloat, CGFloat, Int)] = [
            (0.00, 0.00, 0.52, 0), (0.14, 0.08, 0.42, 1), (-0.13, 0.07, 0.46, 2),
            (0.08, -0.12, 0.36, 2), (-0.10, -0.11, 0.40, 0), (0.24, -0.03, 0.31, 1),
            (-0.24, 0.00, 0.33, 1)
        ]
        for (index, blade) in blades.enumerated() {
            let box = SCNBox(width: 0.05, height: blade.2, length: 0.05, chamferRadius: 0.016)
            box.materials = [Self.makeMaterial(grassColors[blade.3], roughness: 0.85)]
            let bladeNode = SCNNode(geometry: box)
            bladeNode.position = SCNVector3(x: blade.0, y: blade.2 / 2, z: blade.1)
            bladeNode.eulerAngles = SCNVector3(
                x: CGFloat((index % 3) - 1) * 0.16,
                y: CGFloat(index) * 0.7,
                z: CGFloat((index % 2 == 0 ? 1 : -1)) * 0.14
            )
            grassNode.addChildNode(bladeNode)
        }
        grassNode.position = SCNVector3(x: 0.04, y: 0, z: 1.0)
        scene.rootNode.addChildNode(grassNode)
    }

    private static func makeMaterial(_ color: NSColor, roughness: Double, metalness: Double = 0) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .physicallyBased
        material.diffuse.contents = color
        material.roughness.contents = NSNumber(value: roughness)
        material.metalness.contents = NSNumber(value: metalness)
        return material
    }

    private static func makeShadowImage() -> NSImage {
        let width = 256
        let height = 128
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(data: nil,
                                      width: width,
                                      height: height,
                                      bitsPerComponent: 8,
                                      bytesPerRow: width * 4,
                                      space: colorSpace,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            return NSImage(size: NSSize(width: width, height: height))
        }
        context.clear(CGRect(x: 0, y: 0, width: width, height: height))
        context.translateBy(x: CGFloat(width) / 2, y: CGFloat(height) / 2)
        context.scaleBy(x: 116, y: 52)
        let colors = [
            CGColor(colorSpace: colorSpace, components: [0.06, 0.05, 0.08, 0.46])!,
            CGColor(colorSpace: colorSpace, components: [0.06, 0.05, 0.08, 0.24])!,
            CGColor(colorSpace: colorSpace, components: [0.06, 0.05, 0.08, 0.0])!
        ] as CFArray
        let locations: [CGFloat] = [0.0, 0.55, 1.0]
        if let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: locations) {
            context.drawRadialGradient(gradient,
                                       startCenter: .zero,
                                       startRadius: 0,
                                       endCenter: .zero,
                                       endRadius: 1,
                                       options: [])
        }
        guard let cgImage = context.makeImage() else {
            return NSImage(size: NSSize(width: width, height: height))
        }
        return NSImage(cgImage: cgImage, size: NSSize(width: width, height: height))
    }

    // MARK: - Model loading

    func loadPet(_ pet: PetInfo) {
        loadedPetID = pet.id
        modelRoot.childNodes.forEach { $0.removeFromParentNode() }
        groupNodes.removeAll(keepingCapacity: true)
        basePositions.removeAll(keepingCapacity: true)
        eyesOpen = false

        let template: CachedModel
        if let cached = modelCache[pet.id] {
            template = cached
        } else {
            guard let url = PetCatalog.modelURL(for: pet),
                  let parsed = try? OBJLoader.load(url: url) else {
                return
            }

            let material = PetGeometryBuilder.textureMaterial
            var parts: [CachedModel.Part] = []
            parts.reserveCapacity(parsed.groups.count)
            for group in parsed.groups {
                guard let geometry = PetGeometryBuilder.makeGeometry(for: group, material: material) else { continue }
                parts.append(CachedModel.Part(name: group.name, geometry: geometry, center: group.center))
            }

            let height = max(CGFloat(parsed.height), 0.1)
            let width = max(CGFloat(parsed.width), 0.1)
            let scale = min(1.82 / height, 2.20 / width)
            let rootPosition = SCNVector3(
                x: -CGFloat(parsed.centerX) * scale,
                y: -CGFloat(parsed.minBounds.y) * scale,
                z: -CGFloat(parsed.centerZ) * scale
            )
            modelRoot.scale = SCNVector3(x: scale, y: scale, z: scale)
            modelRoot.position = rootPosition

            // Cache the highest vertices of every part in petPivot space. Their
            // projections give the pet's real screen-space top (tail tip, horn,
            // head, or wings), so the speech bubble can hug the pet instead of
            // floating at the top of the window.
            var probes: [SCNVector3] = []
            for group in parsed.groups {
                let topVertices = group.positions
                    .sorted { ($0.y + group.center.y) > ($1.y + group.center.y) }
                    .prefix(10)
                for local in topVertices {
                    let vertex = group.center + local
                    let inModel = SCNVector3(x: CGFloat(vertex.x), y: CGFloat(vertex.y), z: CGFloat(vertex.z))
                    probes.append(modelRoot.convertPosition(inModel, to: petPivot))
                }
            }
            template = CachedModel(parts: parts, scale: scale, rootPosition: rootPosition, topProbes: probes)
            modelCache[pet.id] = template
        }

        for part in template.parts {
            let node = SCNNode(geometry: part.geometry)
            node.name = part.name
            node.position = SCNVector3(x: CGFloat(part.center.x), y: CGFloat(part.center.y), z: CGFloat(part.center.z))
            node.castsShadow = false
            modelRoot.addChildNode(node)
            groupNodes[part.name] = node
            basePositions[part.name] = node.position
        }
        modelRoot.scale = SCNVector3(x: template.scale, y: template.scale, z: template.scale)
        modelRoot.position = template.rootPosition
        topProbes = template.topProbes

        setEyesOpen(true)
        nextBlinkAt = 2.4
        blinkUntil = -1
        blinkClock = 0
        currentYaw = baseYaw
        currentPitch = 0
        currentRoll = 0
        smoothedLook = .zero
        currentLookY = restingLookY
        cameraNode.look(at: SCNVector3(x: 0, y: restingLookY, z: 0))
    }

    private func setEyesOpen(_ open: Bool) {
        guard open != eyesOpen else { return }
        eyesOpen = open
        groupNodes["eyes"]?.isHidden = !open
        groupNodes["pupil-left"]?.isHidden = !open
        groupNodes["pupil-right"]?.isHidden = !open
        groupNodes["eyes-closed"]?.isHidden = open
    }

    // MARK: - Per-frame animation

    func update(activity: PetActivity, activityTime: Double, time: Double, dt: Double, look: CGVector) {
        // Blink clock
        blinkClock += max(0, dt)
        if blinkClock >= nextBlinkAt {
            blinkUntil = blinkClock + 0.13
            nextBlinkAt = blinkClock + 2.3 + Double.random(in: 0...3.2)
        }
        let sleeping = activity.kind == .sleeping
        if sleeping {
            setEyesOpen(false)
        } else {
            setEyesOpen(!(blinkClock < blinkUntil))
        }

        // Smooth the mouse look vector.
        if dt > 0 {
            let blend = CGFloat(1 - exp(-dt * 7))
            smoothedLook.dx += (look.dx - smoothedLook.dx) * blend
            smoothedLook.dy += (look.dy - smoothedLook.dy) * blend
        } else {
            smoothedLook = look
        }

        // Every animated part sets its own transform below, so no full reset
        // pass is needed each frame.

        let t = activityTime
        let clock = time
        let d = CGFloat(t)

        var yaw = baseYaw + smoothedLook.dx * 0.24
        var pitch: CGFloat = -smoothedLook.dy * 0.06
        var roll: CGFloat = 0
        var rootX: CGFloat = 0
        var rootY: CGFloat = 0
        var scaleY: CGFloat = 1
        var scaleXZ: CGFloat = 1
        var legLift: CGFloat = 0
        var legStride: CGFloat = 0
        var dangle: CGFloat = 0
        var splay: CGFloat = 0
        var tailAmp: CGFloat = 0.12
        var tailSpeed: Double = 2.2
        var wingFlap: CGFloat = 0.06
        var wingSpeed: Double = 2.0
        let breatheAmp: CGFloat = 0.012
        let breatheSpeed: Double = 1.9

        switch activity {
        case .idle:
            rootY = CGFloat(sin(clock * breatheSpeed)) * 0.016
            scaleY = 1 + CGFloat(sin(clock * breatheSpeed)) * breatheAmp
            scaleXZ = 1 - CGFloat(sin(clock * breatheSpeed)) * breatheAmp * 0.5
            tailAmp = 0.11
            tailSpeed = 2.1
            wingFlap = 0.05
            wingSpeed = 1.7

        case .walking(let direction):
            let dir = CGFloat(direction >= 0 ? 1 : -1)
            yaw = baseYaw + dir * 0.92
            let phase = clock * 9.2
            let wave = sin(phase)
            rootY = abs(sin(phase)) * 0.055
            roll = wave * 0.055
            legLift = 0.075
            legStride = 0.045
            tailAmp = 0.26
            tailSpeed = 9.0
            wingFlap = 0.16
            wingSpeed = 9.0

        case .sleeping:
            yaw = baseYaw * 0.55
            pitch = 0.14
            roll = 0.07
            rootY = -0.02
            let breath = CGFloat(sin(clock * 1.35))
            scaleY = 1 + breath * 0.028
            scaleXZ = 1 - breath * 0.012
            tailAmp = 0.04
            tailSpeed = 1.0
            wingFlap = -0.10
            wingSpeed = 0.8

        case .happy:
            let progress = CGFloat(min(1, t / 1.7))
            let fade = 1 - progress * progress
            let hopPhase = d * 10.6
            let hop = abs(sin(hopPhase)) * 0.30 * fade
            rootY = hop
            scaleY = 1 + hop * 0.22 - max(0, 1 - hop * 8) * 0.03 * fade
            scaleXZ = 1 + (1 - scaleY) * 0.45
            yaw = baseYaw + sin(d * 7.5) * 0.10
            roll = sin(d * 13.0) * 0.065 * fade
            legLift = 0.03 * fade
            tailAmp = 0.42 * fade
            tailSpeed = 15.0
            wingFlap = 0.30 * fade
            wingSpeed = 14.0

        case .eating:
            yaw = baseYaw - 0.03
            pitch = 0.09 + sin(d * 10.5) * 0.025
            let munch = abs(sin(d * 10.5))
            scaleY = 1 - munch * 0.055
            scaleXZ = 1 + munch * 0.02
            rootY = -0.008 - munch * 0.01
            tailAmp = 0.18
            tailSpeed = 5.0
            wingFlap = 0.06
            wingSpeed = 4.0

        case .grazing:
            yaw = baseYaw - 0.03
            let munch = abs(sin(d * 6.8))
            pitch = 0.24 + sin(d * 6.8) * 0.03
            scaleY = 1 - munch * 0.045
            scaleXZ = 1 + munch * 0.018
            rootY = -0.014 - munch * 0.008
            tailAmp = 0.20
            tailSpeed = 4.2
            wingFlap = 0.05
            wingSpeed = 3.0

        case .playing:
            let bx = sin(d * 2.9) * 0.82
            let hopPhase = d * 5.8 + 0.35
            let hop = abs(sin(hopPhase)) * 0.10
            rootX = bx * 0.16
            rootY = hop
            yaw = baseYaw + bx * 0.36
            roll = sin(d * 5.8) * 0.05
            scaleY = 1 + hop * 0.18
            scaleXZ = 1 + (1 - scaleY) * 0.45
            legLift = 0.05
            legStride = 0.03
            tailAmp = 0.34
            tailSpeed = 11.0
            wingFlap = 0.24
            wingSpeed = 11.0

        case .dragged:
            yaw = baseYaw + sin(clock * 3.0) * 0.14
            pitch = -0.06
            roll = sin(clock * 4.4) * 0.11
            rootY = 0.02
            scaleY = 1.04
            scaleXZ = 0.98
            dangle = 1
            tailAmp = 0.20
            tailSpeed = 5.0
            wingFlap = 0.18
            wingSpeed = 8.0
            legLift = 0.02

        case .falling:
            yaw = baseYaw
            pitch = -0.05
            roll = sin(clock * 15.0) * 0.10
            scaleY = 1.06
            scaleXZ = 0.97
            splay = 1
            tailAmp = 0.22
            tailSpeed = 12.0
            wingFlap = 0.32
            wingSpeed = 16.0
        }

        // Smooth yaw/pitch/roll so turning feels soft.
        let blend: CGFloat = dt > 0 ? CGFloat(1 - exp(-dt * 13)) : 1
        currentYaw += (yaw - currentYaw) * blend
        currentPitch += (pitch - currentPitch) * blend
        currentRoll += (roll - currentRoll) * blend

        // Tilt the camera up slightly while eating or playing so the bowl and
        // ball stay fully inside the transparent window.
        let wantsFocus = activity.kind == .eating || activity.kind == .playing || activity.kind == .grazing
        let targetLookY = wantsFocus ? focusLookY : restingLookY
        let lookBlend: CGFloat = dt > 0 ? CGFloat(1 - exp(-dt * 6)) : 1
        currentLookY += (targetLookY - currentLookY) * lookBlend
        cameraNode.look(at: SCNVector3(x: 0, y: currentLookY, z: 0))

        petPivot.position = SCNVector3(x: rootX, y: rootY, z: 0)
        petPivot.eulerAngles = SCNVector3(x: currentPitch, y: currentYaw, z: currentRoll)
        petPivot.scale = SCNVector3(x: scaleXZ, y: scaleY, z: scaleXZ)

        // Legs: alternate lift/stride, dangle when held, splay when falling.
        applyLeg("leg-front-left", lift: legLift, stride: legStride, phase: 0, dangle: dangle, splay: splay, clock: clock)
        applyLeg("leg-back-right", lift: legLift, stride: legStride, phase: 0, dangle: dangle, splay: splay, clock: clock)
        applyLeg("leg-front-right", lift: legLift, stride: legStride, phase: .pi, dangle: dangle, splay: splay, clock: clock)
        applyLeg("leg-back-left", lift: legLift, stride: legStride, phase: .pi, dangle: dangle, splay: splay, clock: clock)

        // Tail wag around its own center.
        if let tail = groupNodes["tail"] {
            tail.eulerAngles.y = CGFloat(sin(clock * tailSpeed)) * tailAmp
            tail.eulerAngles.x = CGFloat(sin(clock * tailSpeed * 0.5)) * tailAmp * 0.25
        }

        // Wings.
        let flap = CGFloat(sin(clock * wingSpeed)) * wingFlap
        applyWing("wing-left", angle: -flap)
        applyWing("wing-right", angle: flap)
        applyWing("top-wing-left", angle: -flap)
        applyWing("top-wing-right", angle: flap)

        // Body breathing + head bob.
        if let body = groupNodes["body"] {
            let breath = CGFloat(sin(clock * breatheSpeed))
            body.scale = SCNVector3(x: 1 - breath * breatheAmp * 0.5,
                                    y: 1 + breath * breatheAmp,
                                    z: 1 - breath * breatheAmp * 0.5)
        }

        // Pupils follow the cursor a little.
        var pupilDX = smoothedLook.dx * 0.045
        var pupilDY = smoothedLook.dy * 0.035
        if activity.kind == .eating {
            pupilDX = 0.0
            pupilDY = -0.038
        }
        if activity.kind == .grazing {
            pupilDX = 0.0
            pupilDY = -0.042
        }
        if let left = groupNodes["pupil-left"], let base = basePositions["pupil-left"] {
            left.position = SCNVector3(x: base.x + pupilDX, y: base.y + pupilDY, z: base.z)
        }
        if let right = groupNodes["pupil-right"], let base = basePositions["pupil-right"] {
            right.position = SCNVector3(x: base.x + pupilDX, y: base.y + pupilDY, z: base.z)
        }

        // Blob shadow reacts to jumps and being airborne.
        let airFactor: CGFloat
        switch activity.kind {
        case .dragged, .falling:
            airFactor = 1
        default:
            airFactor = min(1, rootY / 0.30)
        }
        let shadowScale = 1 - airFactor * 0.28
        shadowNode.scale = SCNVector3(x: shadowScale, y: 1, z: shadowScale)
        shadowNode.opacity = 1 - airFactor * 0.55
        shadowNode.position.x = rootX * 0.7

        updateProps(activity: activity, activityTime: t, clock: clock)
    }

    private func applyLeg(_ name: String, lift: CGFloat, stride: CGFloat, phase: Double,
                          dangle: CGFloat, splay: CGFloat, clock: Double) {
        guard let node = groupNodes[name], let base = basePositions[name] else { return }
        var p = base
        let wave = sin(clock * 9.2 + phase)
        if lift > 0 {
            let up = max(0, CGFloat(wave))
            p.y += up * lift
            let isFront = name.contains("front")
            p.z += (isFront ? 1 : -1) * CGFloat(wave) * stride
        }
        if dangle > 0 {
            let isFront = name.contains("front")
            let legPhase = clock * 5.2 + (isFront ? 0.0 : .pi) + (name.contains("left") ? 0.0 : .pi)
            p.y -= 0.03
            p.x += CGFloat(sin(legPhase)) * 0.055
            p.z += CGFloat(cos(legPhase)) * 0.035
        }
        if splay > 0 {
            let isFront = name.contains("front")
            let isLeft = name.contains("left")
            p.y += 0.015
            p.z += (isFront ? 0.06 : -0.06)
            p.x += (isLeft ? -0.04 : 0.04)
        }
        node.position = p
    }

    private func applyWing(_ name: String, angle: CGFloat) {
        guard let wing = groupNodes[name] else { return }
        wing.eulerAngles.z = angle
        wing.eulerAngles.y = -angle * 0.4
    }

    private func updateProps(activity: PetActivity, activityTime t: Double, clock: Double) {
        let kind = activity.kind

        if kind == .eating {
            bowlNode.isHidden = false
            let appear = min(1, t / 0.22)
            let pop = easeOutBack(appear)
            bowlNode.scale = SCNVector3(x: pop, y: pop, z: pop)
            bowlNode.position = SCNVector3(x: 0.04, y: 0, z: 0.95)
            bowlNode.eulerAngles.y = CGFloat(sin(t * 5.0)) * 0.10
        } else {
            bowlNode.isHidden = true
        }

        if kind == .grazing {
            grassNode.isHidden = false
            let appear = min(1, t / 0.22)
            let pop = easeOutBack(appear)
            grassNode.scale = SCNVector3(x: pop, y: pop, z: pop)
            grassNode.position = SCNVector3(x: 0.04, y: 0, z: 1.0)
            grassNode.eulerAngles.y = CGFloat(sin(t * 6.8)) * 0.06
        } else {
            grassNode.isHidden = true
        }

        if kind == .playing {
            ballNode.isHidden = false
            let appear = min(1, t / 0.20)
            let pop = easeOutBack(appear)
            let bx = CGFloat(sin(t * 2.9) * 0.82)
            let bounce = abs(CGFloat(sin(t * 5.8)))
            let by = 0.185 + bounce * 0.55
            ballNode.position = SCNVector3(x: bx, y: by, z: 0.95)
            ballNode.scale = SCNVector3(x: pop, y: pop, z: pop)
            ballNode.eulerAngles = SCNVector3(x: CGFloat(t * 3.2), y: CGFloat(t * 2.1), z: 0)
        } else {
            ballNode.isHidden = true
        }
    }

    private func easeOutBack(_ t: Double) -> CGFloat {
        let x = CGFloat(min(1, max(0, t)))
        let c1: CGFloat = 1.70158
        let c3 = c1 + 1
        let v = 1 + c3 * pow(x - 1, 3) + c1 * pow(x - 1, 2)
        return max(0, v)
    }

    // MARK: - Offscreen rendering (icon + snapshots + verification)

    func snapshot(activity: PetActivity = .idle, activityTime: Double = 0.8, size: CGSize) -> NSImage? {
        update(activity: activity, activityTime: activityTime, time: 1.1, dt: 0, look: .zero)
        return render(size: size)
    }

    /// Highest visible point of the pet in the SCNView's coordinate space
    /// (origin bottom-left, points). Used to keep the speech bubble close.
    func visualTopInView(_ view: SCNView) -> CGFloat? {
        guard !topProbes.isEmpty else { return nil }
        var highest: CGFloat = -.greatestFiniteMagnitude
        for probe in topProbes {
            let world = petPivot.convertPosition(probe, to: nil)
            let projected = view.projectPoint(world)
            if projected.y.isFinite {
                highest = max(highest, CGFloat(projected.y))
            }
        }
        return highest.isFinite ? highest : nil
    }

    /// Square framing for the app icon.
    func iconSnapshot(pet: PetInfo, size: CGSize) -> NSImage? {
        loadPet(pet)
        update(activity: .idle, activityTime: 0.8, time: 1.1, dt: 0, look: CGVector(dx: 0.15, dy: 0.05))
        guard let camera = cameraNode.camera else { return nil }
        camera.fieldOfView = 24
        cameraNode.position = SCNVector3(x: 1.35, y: 2.15, z: 4.75)
        cameraNode.look(at: SCNVector3(x: 0, y: 0.95, z: 0))
        return render(size: size)
    }

    private func render(size: CGSize) -> NSImage? {
        let device = MTLCreateSystemDefaultDevice()
        let renderer = SCNRenderer(device: device, options: nil)
        renderer.scene = scene
        renderer.pointOfView = cameraNode
        renderer.autoenablesDefaultLighting = false
        return renderer.snapshot(atTime: 0, with: size, antialiasingMode: .multisampling4X)
    }
}
