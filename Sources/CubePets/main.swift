import AppKit
import PetCore

enum OffscreenRenderer {
    static func writePNG(_ image: NSImage, to url: URL) -> Bool {
        guard let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let data = rep.representation(using: .png, properties: [:]) else {
            return false
        }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url)
            return true
        } catch {
            fputs("Could not write \(url.path): \(error)\n", stderr)
            return false
        }
    }

    static func renderAppIcon(to url: URL) -> Bool {
        let stage = PetScene()
        let pet = PetCatalog.info(for: "cat")
        guard let cat = stage.iconSnapshot(pet: pet, size: CGSize(width: 1024, height: 1024)) else {
            fputs("Could not render icon pet\n", stderr)
            return false
        }
        let dimension = 1024
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil,
                                         pixelsWide: dimension,
                                         pixelsHigh: dimension,
                                         bitsPerSample: 8,
                                         samplesPerPixel: 4,
                                         hasAlpha: true,
                                         isPlanar: false,
                                         colorSpaceName: .deviceRGB,
                                         bytesPerRow: 0,
                                         bitsPerPixel: 0),
              let context = NSGraphicsContext(bitmapImageRep: rep) else {
            return false
        }
        rep.size = NSSize(width: dimension, height: dimension)

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        let bounds = NSRect(x: 0, y: 0, width: dimension, height: dimension)
        NSColor.clear.setFill()
        bounds.fill()

        let tile = NSBezierPath(roundedRect: bounds.insetBy(dx: 36, dy: 36), xRadius: 220, yRadius: 220)
        tile.addClip()
        if let gradient = NSGradient(colors: [
            NSColor(srgbRed: 1.0, green: 0.91, blue: 0.64, alpha: 1),
            NSColor(srgbRed: 1.0, green: 0.72, blue: 0.30, alpha: 1)
        ]) {
            gradient.draw(in: bounds, angle: -90)
        }
        let shadow = NSBezierPath(ovalIn: NSRect(x: 250, y: 132, width: 560, height: 120))
        NSColor(srgbRed: 0.55, green: 0.30, blue: 0.08, alpha: 0.22).setFill()
        shadow.fill()

        cat.draw(in: NSRect(x: 74, y: 48, width: 876, height: 876),
                 from: .zero, operation: .sourceOver, fraction: 1,
                 respectFlipped: false, hints: [.interpolation: NSImageInterpolation.high])

        let border = NSBezierPath(roundedRect: bounds.insetBy(dx: 52, dy: 52), xRadius: 204, yRadius: 204)
        NSColor.white.withAlphaComponent(0.30).setStroke()
        border.lineWidth = 10
        border.stroke()
        NSGraphicsContext.restoreGraphicsState()

        guard let png = rep.representation(using: .png, properties: [:]) else { return false }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try png.write(to: url)
            return true
        } catch {
            fputs("Could not write icon: \(error)\n", stderr)
            return false
        }
    }

    static func renderSnapshots(to directory: URL) -> Bool {
        let stage = PetScene()
        let size = CGSize(width: 600, height: 660)
        let cat = PetCatalog.info(for: "cat")
        stage.loadPet(cat)

        let shots: [(String, PetActivity, Double)] = [
            ("idle", .idle, 0.8),
            ("walk", .walking(direction: 1), 0.8),
            ("happy", .happy, 0.15),
            ("eat", .eating, 0.9),
            ("graze", .grazing, 0.9),
            ("play", .playing, 0.62),
            ("sleep", .sleeping, 1.5),
            ("drag", .dragged, 0.7),
            ("fall", .falling, 0.4)
        ]
        var ok = true
        for (name, activity, activityTime) in shots {
            guard let image = stage.snapshot(activity: activity, activityTime: activityTime, size: size) else {
                fputs("Snapshot failed: \(name)\n", stderr)
                ok = false
                continue
            }
            if !writePNG(image, to: directory.appendingPathComponent("\(name).png")) { ok = false }
        }

        for petID in ["dog", "dragon", "panda", "penguin", "unicorn"] {
            stage.loadPet(PetCatalog.info(for: petID))
            if let image = stage.snapshot(activity: .idle, activityTime: 0.8, size: size) {
                if !writePNG(image, to: directory.appendingPathComponent("\(petID)-idle.png")) { ok = false }
            }
        }
        return ok
    }
}

func printUsage() {
    let lines: [L10nKey?] = [
        .usageHeader,
        nil,
        .usageTitle,
        .usageRun,
        .usageRenderIcon,
        .usageRenderSnapshots,
        .usageHelp,
        nil,
        .usageInteractions,
        .usageClick,
        .usageDoubleClick,
        .usageDrag,
        .usageRightClick,
        .usageMenuBar
    ]
    for key in lines {
        print(key.map { L10n.string($0) } ?? "")
    }
}

let application = NSApplication.shared
let arguments = Array(CommandLine.arguments.dropFirst())

if arguments.contains("--help") || arguments.contains("-h") {
    printUsage()
    exit(0)
}

if let index = arguments.firstIndex(of: "--render-icon") {
    guard index + 1 < arguments.count else {
        fputs("--render-icon needs an output path\n", stderr)
        exit(2)
    }
    application.setActivationPolicy(.prohibited)
    let ok = OffscreenRenderer.renderAppIcon(to: URL(fileURLWithPath: arguments[index + 1]))
    exit(ok ? 0 : 1)
}

if let index = arguments.firstIndex(of: "--render-snapshots") {
    guard index + 1 < arguments.count else {
        fputs("--render-snapshots needs an output directory\n", stderr)
        exit(2)
    }
    application.setActivationPolicy(.prohibited)
    let ok = OffscreenRenderer.renderSnapshots(to: URL(fileURLWithPath: arguments[index + 1], isDirectory: true))
    exit(ok ? 0 : 1)
}

application.setActivationPolicy(.accessory)
let appDelegate = AppDelegate()
application.delegate = appDelegate
application.run()
