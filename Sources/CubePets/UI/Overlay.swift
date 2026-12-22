import AppKit
import QuartzCore

/// Hand-drawn speech bubble overlay. Non-flipped: origin at bottom-left.
final class BubbleView: NSView {
    private(set) var text: String = ""
    private let horizontalPadding: CGFloat = 13
    private let verticalPadding: CGFloat = 7
    private let tailHeight: CGFloat = 8
    private let maxTextWidth: CGFloat = 218
    private var hideTimer: Timer?
    private let font: NSFont = {
        let base = NSFont.systemFont(ofSize: 13, weight: .semibold)
        if let descriptor = base.fontDescriptor.withDesign(.rounded) {
            return NSFont(descriptor: descriptor, size: 13) ?? base
        }
        return base
    }()

    override var isOpaque: Bool { false }
    override var acceptsFirstResponder: Bool { false }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        layer?.zPosition = 50
        isHidden = true
        alphaValue = 0
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private var attributes: [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineBreakMode = .byWordWrapping
        paragraph.lineSpacing = 1
        return [
            .font: font,
            .foregroundColor: NSColor(srgbRed: 0.23, green: 0.17, blue: 0.12, alpha: 1),
            .paragraphStyle: paragraph
        ]
    }

    func sizeFitting(_ text: String) -> NSSize {
        let rect = (text as NSString).boundingRect(
            with: NSSize(width: maxTextWidth, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: attributes
        )
        let width = min(maxTextWidth, ceil(rect.width)) + horizontalPadding * 2 + 4
        let height = ceil(rect.height) + verticalPadding * 2 + tailHeight
        return NSSize(width: max(66, width), height: max(38, height))
    }

    func show(text: String, duration: TimeInterval) {
        hideTimer?.invalidate()
        self.text = text
        let size = sizeFitting(text)
        frame.size = size
        let wasHidden = isHidden || alphaValue < 0.05
        if wasHidden {
            alphaValue = 0
            isHidden = false
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.16
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                animator().alphaValue = 1
            }
        } else {
            alphaValue = 1
        }
        needsDisplay = true

        let timer = Timer(timeInterval: max(1.2, duration), repeats: false) { [weak self] _ in
            self?.hideBubble()
        }
        hideTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    func hideBubble(animated: Bool = true) {
        hideTimer?.invalidate()
        hideTimer = nil
        guard !isHidden else { return }
        if animated {
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.18
                animator().alphaValue = 0
            }, completionHandler: { [weak self] in
                guard let self, self.alphaValue < 0.05 else { return }
                self.isHidden = true
            })
        } else {
            alphaValue = 0
            isHidden = true
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard !text.isEmpty else { return }
        let bubbleRect = NSRect(
            x: 1,
            y: tailHeight + 1,
            width: bounds.width - 2,
            height: bounds.height - tailHeight - 2
        )
        let path = NSBezierPath(roundedRect: bubbleRect, xRadius: 14, yRadius: 14)
        let tail = NSBezierPath()
        let midX = bounds.midX
        tail.move(to: NSPoint(x: midX - 8, y: bubbleRect.minY + 1))
        tail.line(to: NSPoint(x: midX, y: 1))
        tail.line(to: NSPoint(x: midX + 8, y: bubbleRect.minY + 1))
        tail.close()
        path.append(tail)

        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.22)
        shadow.shadowBlurRadius = 9
        shadow.shadowOffset = NSSize(width: 0, height: -3)
        shadow.set()
        NSColor(srgbRed: 1.0, green: 0.985, blue: 0.95, alpha: 0.97).setFill()
        path.fill()
        NSGraphicsContext.restoreGraphicsState()

        NSColor(srgbRed: 0.38, green: 0.28, blue: 0.18, alpha: 0.20).setStroke()
        path.lineWidth = 1
        path.stroke()

        let textRect = NSRect(
            x: horizontalPadding + 2,
            y: tailHeight + verticalPadding,
            width: bounds.width - (horizontalPadding + 2) * 2,
            height: bounds.height - tailHeight - verticalPadding * 2
        )
        (text as NSString).draw(with: textRect, options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: attributes)
    }
}

/// Bursting hearts/sparkles and drifting Zzz particles.
final class PetEffects {
    enum Burst {
        case hearts
        case sparkles
    }

    private static let heartImage = makeImage(size: 64) { rect in
        let path = NSBezierPath()
        let w = rect.width
        let h = rect.height
        path.move(to: NSPoint(x: w * 0.5, y: h * 0.16))
        path.curve(to: NSPoint(x: w * 0.10, y: h * 0.60),
                   controlPoint1: NSPoint(x: w * 0.30, y: h * 0.30),
                   controlPoint2: NSPoint(x: w * 0.10, y: h * 0.42))
        path.curve(to: NSPoint(x: w * 0.50, y: h * 0.72),
                   controlPoint1: NSPoint(x: w * 0.10, y: h * 0.88),
                   controlPoint2: NSPoint(x: w * 0.34, y: h * 0.90))
        path.curve(to: NSPoint(x: w * 0.90, y: h * 0.60),
                   controlPoint1: NSPoint(x: w * 0.66, y: h * 0.90),
                   controlPoint2: NSPoint(x: w * 0.90, y: h * 0.88))
        path.curve(to: NSPoint(x: w * 0.5, y: h * 0.16),
                   controlPoint1: NSPoint(x: w * 0.90, y: h * 0.42),
                   controlPoint2: NSPoint(x: w * 0.70, y: h * 0.30))
        path.close()
        NSColor(srgbRed: 1.0, green: 0.34, blue: 0.48, alpha: 1).setFill()
        path.fill()
        NSColor(srgbRed: 1.0, green: 0.72, blue: 0.78, alpha: 0.9).setFill()
        NSBezierPath(ovalIn: NSRect(x: w * 0.26, y: h * 0.60, width: w * 0.14, height: h * 0.16)).fill()
    }

    private static let sparkleImage = makeImage(size: 64) { rect in
        let w = rect.width
        let h = rect.height
        let path = NSBezierPath()
        let cx = w / 2
        let cy = h / 2
        let outer = w * 0.46
        let inner = w * 0.13
        for i in 0..<8 {
            let angle = CGFloat(i) * .pi / 4 - .pi / 2
            let radius = i % 2 == 0 ? outer : inner
            let point = NSPoint(x: cx + cos(angle) * radius, y: cy + sin(angle) * radius)
            if i == 0 { path.move(to: point) } else { path.line(to: point) }
        }
        path.close()
        NSColor(srgbRed: 1.0, green: 0.82, blue: 0.24, alpha: 1).setFill()
        path.fill()
        NSColor(srgbRed: 1.0, green: 0.97, blue: 0.72, alpha: 0.95).setFill()
        NSBezierPath(ovalIn: NSRect(x: cx - w * 0.08, y: cy - h * 0.08, width: w * 0.16, height: h * 0.16)).fill()
    }

    private static let zzzImage = makeImage(size: 64) { _ in
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        let font = NSFont.systemFont(ofSize: 48, weight: .heavy)
        let shadow = NSShadow()
        shadow.shadowColor = NSColor(srgbRed: 0.20, green: 0.35, blue: 0.58, alpha: 0.55)
        shadow.shadowBlurRadius = 5
        shadow.shadowOffset = NSSize(width: 0, height: -2)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor(srgbRed: 0.90, green: 0.95, blue: 1.0, alpha: 1),
            .paragraphStyle: paragraph,
            .shadow: shadow
        ]
        ("Z" as NSString).draw(in: NSRect(x: 0, y: 8, width: 64, height: 52), withAttributes: attrs)
    }

    let containerLayer: CALayer
    private var zzzEmitter: CAEmitterLayer?

    init(containerLayer: CALayer) {
        self.containerLayer = containerLayer
    }

    private static func makeImage(size: CGFloat, drawing: @escaping (NSRect) -> Void) -> CGImage? {
        let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            drawing(rect)
            return true
        }
        var proposed = NSRect(x: 0, y: 0, width: size, height: size)
        return image.cgImage(forProposedRect: &proposed, context: nil, hints: nil)
    }

    func burst(_ kind: Burst, count requestedCount: Int? = nil, at point: CGPoint, size: CGSize = .zero) {
        let isHearts = kind == .hearts
        let count = isHearts ? max(1, requestedCount ?? 3) : 12
        let image = isHearts ? Self.heartImage : Self.sparkleImage
        let baseScale: CGFloat = isHearts ? 0.24 : 0.18

        for index in 0..<count {
            let layer = CALayer()
            layer.contents = image
            layer.contentsScale = 2
            layer.bounds = CGRect(x: 0, y: 0, width: 64, height: 64)
            layer.opacity = 0
            layer.zPosition = 10

            // Spread the burst across the requested area (a small line for
            // hearts, a wide rectangle for play sparkles).
            let spreadX = isHearts ? CGFloat(36) : max(1, size.width)
            let spreadY = isHearts ? CGFloat(10) : max(1, size.height)
            let startX = point.x + (CGFloat.random(in: -0.5...0.5) * spreadX)
            let startY = point.y + (CGFloat.random(in: -0.5...0.5) * spreadY)
            layer.position = CGPoint(x: startX, y: startY)

            let duration: CFTimeInterval
            let endPoint: CGPoint
            if isHearts {
                duration = Double.random(in: 0.95...1.25)
                let drift = CGFloat.random(in: -34...34)
                let rise = CGFloat.random(in: 42...78) + (index % 2 == 0 ? 6 : 0)
                endPoint = CGPoint(x: startX + drift, y: startY + rise)
            } else {
                duration = Double.random(in: 0.65...0.95)
                let angle = CGFloat.random(in: 0...(2 * .pi))
                let distance = CGFloat.random(in: 48...118)
                endPoint = CGPoint(x: startX + cos(angle) * distance,
                                   y: startY + sin(angle) * distance * 0.75 + 14)
            }

            let move = CAKeyframeAnimation(keyPath: "position")
            move.values = [
                NSValue(point: NSPoint(x: startX, y: startY)),
                NSValue(point: NSPoint(x: startX + (endPoint.x - startX) * 0.62, y: startY + (endPoint.y - startY) * 0.68)),
                NSValue(point: NSPoint(x: endPoint.x, y: endPoint.y))
            ]
            move.keyTimes = [0, 0.55, 1]
            move.timingFunctions = [CAMediaTimingFunction(name: .easeOut), CAMediaTimingFunction(name: .easeOut)]
            move.duration = duration

            let fade = CAKeyframeAnimation(keyPath: "opacity")
            fade.values = [0, 1, 1, 0]
            fade.keyTimes = [0, 0.10, 0.62, 1]
            fade.duration = duration

            let scale = CAKeyframeAnimation(keyPath: "transform.scale")
            scale.values = [baseScale * 0.45, baseScale * 1.06, baseScale * 0.82]
            scale.keyTimes = [0, 0.22, 1]
            scale.duration = duration

            layer.add(move, forKey: "move")
            layer.add(fade, forKey: "fade")
            layer.add(scale, forKey: "scale")
            if !isHearts {
                let spin = CABasicAnimation(keyPath: "transform.rotation.z")
                spin.fromValue = 0
                spin.toValue = Double.random(in: -2.4...2.4)
                spin.duration = duration
                layer.add(spin, forKey: "spin")
            }

            containerLayer.addSublayer(layer)
            DispatchQueue.main.asyncAfter(deadline: .now() + duration + 0.08) { [weak layer] in
                layer?.removeFromSuperlayer()
            }
        }
    }

    func setSleeping(_ sleeping: Bool, headPoint: CGPoint) {
        if sleeping {
            guard zzzEmitter == nil else { return }
            let emitter = CAEmitterLayer()
            emitter.emitterPosition = headPoint
            emitter.emitterShape = .point
            emitter.emitterMode = .outline
            emitter.renderMode = .unordered
            emitter.birthRate = 1

            let cell = CAEmitterCell()
            cell.contents = Self.zzzImage
            cell.birthRate = 0.85
            cell.lifetime = 2.5
            cell.velocity = 24
            cell.velocityRange = 8
            cell.emissionLongitude = .pi / 2 + 0.32
            cell.emissionRange = 0.28
            cell.yAcceleration = 5
            cell.scale = 0.20
            cell.scaleRange = 0.05
            cell.scaleSpeed = 0.13
            cell.alphaSpeed = -0.40
            cell.alphaRange = 0.10
            cell.spin = 0.15
            cell.spinRange = 0.25
            emitter.emitterCells = [cell]
            containerLayer.addSublayer(emitter)
            zzzEmitter = emitter
        } else {
            zzzEmitter?.removeFromSuperlayer()
            zzzEmitter = nil
        }
    }
}
