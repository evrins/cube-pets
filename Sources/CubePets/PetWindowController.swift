import AppKit
import SceneKit
import QuartzCore
import PetCore

final class PetWindow: NSWindow {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }
}

final class PetContentView: NSView {
    weak var controller: PetWindowController?

    override var isOpaque: Bool { false }
    override var acceptsFirstResponder: Bool { false }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = superview.map { convert(point, from: $0) } ?? point
        return bounds.contains(local) ? self : nil
    }

    override func mouseDown(with event: NSEvent) {
        controller?.handleMouseDown(event)
    }

    override func mouseDragged(with event: NSEvent) {
        controller?.handleMouseDragged(event)
    }

    override func mouseUp(with event: NSEvent) {
        controller?.handleMouseUp(event)
    }

    override func rightMouseDown(with event: NSEvent) {
        controller?.handleRightMouseDown(event)
    }
}

final class PetWindowController: NSObject {
    enum PetSize: String, CaseIterable {
        case small, medium, large

        var scale: CGFloat {
            switch self {
            case .small: return 0.86
            case .medium: return 1.0
            case .large: return 1.24
            }
        }

        var title: String {
            switch self {
            case .small: return L10n.string(.sizeSmall)
            case .medium: return L10n.string(.sizeMedium)
            case .large: return L10n.string(.sizeLarge)
            }
        }
    }

    enum DefaultsKey {
        static let petID = "petID"
        static let stats = "petStats"
        static let statsSavedAt = "statsSavedAt"
        static let windowX = "windowX"
        static let windowY = "windowY"
        static let petSize = "petSize"
        static let alwaysOnTop = "alwaysOnTop"
        static let hasLaunched = "hasLaunched"
    }

    static let baseSize = CGSize(width: 300, height: 330)
    /// Distance from the bottom of the window to the pet's feet, at medium size.
    static let footInset: CGFloat = 22.5

    private let defaults = UserDefaults.standard
    let brain: PetBrain
    private(set) var pet: PetInfo
    private(set) var size: PetSize
    private(set) var alwaysOnTop: Bool
    private(set) var isHiddenByUser = false

    let window: PetWindow
    private let contentView: PetContentView
    private let scnView: SCNView
    private let stage = PetScene()
    private let bubble = BubbleView()
    private var effects: PetEffects!

    private var timer: Timer?
    private var lastTick: CFTimeInterval = CACurrentMediaTime()
    private var clock: Double = 0
    private var lastSavedAt: CFTimeInterval = 0
    private var lookVector = CGVector.zero
    /// Continuous window x. NSWindow floors frame origins to whole points, so
    /// reading `window.frame.origin.x` back would drop sub-point steps and
    /// stall movement in the positive direction.
    private var continuousX: CGFloat = 0

    // Mouse interaction
    private var mouseDownPending = false
    private var isDragging = false
    private var dragStartMouse = NSPoint.zero
    private var windowOriginAtDragStart = NSPoint.zero
    private var verticalVelocity: CGFloat = 0

    /// Set by StatusMenuController so right-clicking the pet shows the same menu.
    var contextMenuBuilder: (() -> NSMenu)?

    override init() {
        let savedID = defaults.string(forKey: DefaultsKey.petID) ?? PetCatalog.defaultPetID
        let selectedPet = PetCatalog.info(for: savedID)
        var stats = PetStats()
        if let data = defaults.data(forKey: DefaultsKey.stats),
           let decoded = try? JSONDecoder().decode(PetStats.self, from: data) {
            stats = decoded
        }
        let brain = PetBrain(stats: stats)
        let savedAt = defaults.double(forKey: DefaultsKey.statsSavedAt)
        if savedAt > 0 {
            brain.applyOfflineTime(Date().timeIntervalSince1970 - savedAt)
        }
        self.brain = brain
        self.pet = selectedPet
        self.size = PetSize(rawValue: defaults.string(forKey: DefaultsKey.petSize) ?? "") ?? .medium
        self.alwaysOnTop = defaults.object(forKey: DefaultsKey.alwaysOnTop) as? Bool ?? true

        let initialSize = CGSize(width: Self.baseSize.width * size.scale,
                                 height: Self.baseSize.height * size.scale)
        let window = PetWindow(contentRect: NSRect(origin: .zero, size: initialSize),
                               styleMask: [.borderless],
                               backing: .buffered,
                               defer: false)
        self.window = window
        self.contentView = PetContentView(frame: NSRect(origin: .zero, size: initialSize))
        self.scnView = SCNView(frame: NSRect(origin: .zero, size: initialSize), options: nil)

        super.init()

        configureWindow()
        configureContent()
        effects = PetEffects(containerLayer: contentView.layer ?? CALayer())
        stage.loadPet(pet)
        restorePosition()
        startTimer()

        NotificationCenter.default.addObserver(self, selector: #selector(handleScreenChange),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(handleWake),
                                                          name: NSWorkspace.didWakeNotification, object: nil)
    }

    deinit {
        timer?.invalidate()
        NotificationCenter.default.removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }

    // MARK: - Window setup

    private func configureWindow() {
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.title = L10n.string(.appName)
        window.isMovable = false
        window.isMovableByWindowBackground = false
        window.hidesOnDeactivate = false
        window.ignoresMouseEvents = false
        window.isReleasedWhenClosed = false
        window.animationBehavior = .none
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.level = alwaysOnTop ? .floating : .normal
        window.contentView = contentView
    }

    private func configureContent() {
        contentView.wantsLayer = true
        contentView.layer?.backgroundColor = NSColor.clear.cgColor
        contentView.layer?.isOpaque = false
        contentView.controller = self
        contentView.autoresizingMask = [.width, .height]

        scnView.frame = contentView.bounds
        scnView.autoresizingMask = [.width, .height]
        scnView.scene = stage.scene
        scnView.pointOfView = stage.cameraNode
        scnView.backgroundColor = .clear
        scnView.wantsLayer = true
        scnView.layer?.backgroundColor = NSColor.clear.cgColor
        scnView.layer?.isOpaque = false
        scnView.allowsCameraControl = false
        scnView.autoenablesDefaultLighting = false
        scnView.antialiasingMode = .multisampling4X
        scnView.preferredFramesPerSecond = 60
        scnView.rendersContinuously = true
        scnView.isPlaying = true

        contentView.addSubview(scnView)
        contentView.addSubview(bubble)
        contentView.layer?.masksToBounds = false
    }

    // MARK: - Position & screens

    private func screenContaining(_ point: NSPoint) -> NSScreen? {
        NSScreen.screens.first { NSMouseInRect(point, $0.frame, false) }
    }

    private func currentScreen() -> NSScreen {
        let center = NSPoint(x: window.frame.midX, y: window.frame.midY)
        return screenContaining(center) ?? NSScreen.main ?? NSScreen.screens[0]
    }

    private func floorY(for screen: NSScreen) -> CGFloat {
        screen.visibleFrame.minY - Self.footInset * size.scale
    }

    /// Screen under the pointer, so the first launch lands where the user is looking.
    private func preferredScreen() -> NSScreen {
        screenContaining(NSEvent.mouseLocation) ?? NSScreen.screens.first ?? NSScreen.main ?? NSScreen.screens[0]
    }

    private func restoredOrigin() -> NSPoint? {
        guard defaults.object(forKey: DefaultsKey.windowX) != nil else { return nil }
        let savedX = defaults.double(forKey: DefaultsKey.windowX)
        let savedY = defaults.object(forKey: DefaultsKey.windowY) != nil
            ? defaults.double(forKey: DefaultsKey.windowY)
            : Double((NSScreen.screens.first ?? NSScreen.main)?.visibleFrame.minY ?? 0)
        let w = window.frame.width
        let h = window.frame.height
        let probe = NSPoint(x: CGFloat(savedX) + w / 2, y: CGFloat(savedY) + h / 2)
        guard let screen = screenContaining(probe) else { return nil }
        let vf = screen.visibleFrame
        let x = min(max(CGFloat(savedX), vf.minX + 4), vf.maxX - w - 4)
        return NSPoint(x: x, y: floorY(for: screen))
    }

    private func setWindowOrigin(x: CGFloat, y: CGFloat) {
        continuousX = x
        window.setFrameOrigin(NSPoint(x: x.rounded(), y: y))
    }

    private func restorePosition() {
        if let origin = restoredOrigin() {
            setWindowOrigin(x: origin.x, y: origin.y)
        } else {
            let screen = preferredScreen()
            let vf = screen.visibleFrame
            let x = vf.maxX - window.frame.width - 64
            setWindowOrigin(x: x, y: floorY(for: screen))
        }
    }

    func resetPosition() {
        let screen = currentScreen()
        let vf = screen.visibleFrame
        let x = vf.maxX - window.frame.width - 64
        let target = NSPoint(x: x, y: floorY(for: screen))
        if brain.activity.kind == .falling {
            setWindowOrigin(x: target.x, y: window.frame.origin.y)
            return
        }
        setWindowOrigin(x: target.x, y: target.y)
        verticalVelocity = 0
        saveState()
    }

    @objc private func handleScreenChange() {
        guard !isDragging, brain.activity.kind != .falling, brain.activity.kind != .dragged else { return }
        let screen = currentScreen()
        let vf = screen.visibleFrame
        var origin = window.frame.origin
        let w = window.frame.width
        let maxX = max(vf.minX + 4, vf.maxX - w - 4)
        origin.x = min(max(origin.x, vf.minX + 4), maxX)
        if brain.activity.kind != .walking {
            origin.y = floorY(for: screen)
        }
        setWindowOrigin(x: origin.x, y: origin.y)
        if brain.activity.kind == .walking, origin.x >= maxX {
            brain.reverseWalking()
        }
    }

    @objc private func handleWake() {
        lastTick = CACurrentMediaTime()
    }

    // MARK: - Public actions

    func showInitialGreeting() {
        if defaults.bool(forKey: DefaultsKey.hasLaunched) {
            say(L10n.string(.speechGreetingBack))
        } else {
            defaults.set(true, forKey: DefaultsKey.hasLaunched)
            say(L10n.format(.speechGreetingFirst, pet.displayName()))
        }
    }

    func localizationDidChange() {
        window.title = L10n.string(.appName)
        updateBubblePosition()
    }

    func petPet() {
        if isHiddenByUser { setHidden(false) }
        handle(brain.pet())
    }

    func feed() {
        if isHiddenByUser { setHidden(false) }
        handle(brain.feed())
    }

    func play() {
        if isHiddenByUser { setHidden(false) }
        handle(brain.play())
    }

    func toggleSleep() {
        if isHiddenByUser { setHidden(false) }
        handle(brain.toggleSleep())
    }

    func selectPet(_ newPet: PetInfo) {
        guard newPet.id != pet.id else { return }
        let wasSleeping = brain.activity.kind == .sleeping
        if wasSleeping {
            handle(brain.toggleSleep())
        }
        pet = newPet
        stage.loadPet(newPet)
        defaults.set(newPet.id, forKey: DefaultsKey.petID)
        if isHiddenByUser { setHidden(false) }
        say(L10n.format(.speechGreetingNewPet, newPet.displayName()))
        burstSparkles()
        saveState()
    }

    func setSize(_ newSize: PetSize) {
        guard newSize != size else { return }
        let screen = currentScreen()
        let centerX = window.frame.midX
        size = newSize
        let newFrameSize = CGSize(width: Self.baseSize.width * newSize.scale,
                                  height: Self.baseSize.height * newSize.scale)
        let vf = screen.visibleFrame
        let maxX = max(vf.minX + 4, vf.maxX - newFrameSize.width - 4)
        let x = min(max(centerX - newFrameSize.width / 2, vf.minX + 4), maxX)
        let y = floorY(for: screen)
        let originX = x.rounded()
        continuousX = originX
        window.setFrame(NSRect(origin: NSPoint(x: originX, y: y), size: newFrameSize), display: true)
        contentView.frame = NSRect(origin: .zero, size: newFrameSize)
        scnView.frame = contentView.bounds
        defaults.set(newSize.rawValue, forKey: DefaultsKey.petSize)
        updateBubblePosition()
        updateZzzPositionIfNeeded()
        saveState()
    }

    func setAlwaysOnTop(_ onTop: Bool) {
        alwaysOnTop = onTop
        window.level = onTop ? .floating : .normal
        defaults.set(onTop, forKey: DefaultsKey.alwaysOnTop)
    }

    func setHidden(_ hidden: Bool) {
        guard hidden != isHiddenByUser else { return }
        isHiddenByUser = hidden
        if hidden {
            window.orderOut(nil)
        } else {
            lastTick = CACurrentMediaTime()
            window.orderFrontRegardless()
            say(L10n.string(.speechGreetingBack))
        }
    }

    func toggleHidden() {
        setHidden(!isHiddenByUser)
    }

    func saveState() {
        let encoder = JSONEncoder()
        if let data = try? encoder.encode(brain.stats) {
            defaults.set(data, forKey: DefaultsKey.stats)
        }
        defaults.set(Date().timeIntervalSince1970, forKey: DefaultsKey.statsSavedAt)
        if !isDragging, brain.activity.kind != .falling, brain.activity.kind != .dragged {
            defaults.set(Double(window.frame.origin.x), forKey: DefaultsKey.windowX)
            defaults.set(Double(window.frame.origin.y), forKey: DefaultsKey.windowY)
        }
        lastSavedAt = CACurrentMediaTime()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        saveState()
    }

    // MARK: - Main loop

    private func startTimer() {
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            self?.tick()
        }
        timer.tolerance = 0.002
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        lastTick = CACurrentMediaTime()
    }

    private func tick() {
        let now = CACurrentMediaTime()
        let dt = min(0.05, max(0, now - lastTick))
        lastTick = now
        clock += dt

        handle(brain.update(dt: dt))
        updateMovement(dt: dt)
        updateLook()
        stage.update(activity: brain.activity,
                     activityTime: brain.activityTime,
                     time: clock,
                     dt: dt,
                     look: lookVector)
        updateBubblePosition()

        if now - lastSavedAt > 6 {
            saveState()
        }
    }

    private func updateLook() {
        let mouse = NSEvent.mouseLocation
        let frame = window.frame
        let feetY = frame.origin.y + Self.footInset * size.scale
        let headY = feetY + 150 * size.scale
        let dx = (mouse.x - frame.midX) / (420 * size.scale)
        let dy = (mouse.y - headY) / (420 * size.scale)
        lookVector = CGVector(dx: max(-1, min(1, dx)), dy: max(-1, min(1, dy)))
    }

    private func updateMovement(dt: Double) {
        switch brain.activity {
        case .walking(let direction):
            guard !isDragging else { return }
            let screen = currentScreen()
            let vf = screen.visibleFrame
            let speed = 44 * size.scale
            var x = continuousX + CGFloat(direction) * speed * CGFloat(dt)
            let minX = vf.minX + 4
            let maxX = max(minX, vf.maxX - window.frame.width - 4)
            if x <= minX {
                x = minX
                if direction < 0 { brain.reverseWalking() }
            } else if x >= maxX {
                x = maxX
                if direction > 0 { brain.reverseWalking() }
            }
            setWindowOrigin(x: x, y: floorY(for: screen))

        case .falling:
            let screen = currentScreen()
            let vf = screen.visibleFrame
            var origin = window.frame.origin
            let minX = vf.minX + 4
            let maxX = max(minX, vf.maxX - window.frame.width - 4)
            origin.x = min(max(origin.x, minX), maxX)
            verticalVelocity -= 2300 * CGFloat(dt)
            origin.y += verticalVelocity * CGFloat(dt)
            let floor = floorY(for: screen)
            if origin.y <= floor {
                origin.y = floor
                if verticalVelocity < -260 {
                    verticalVelocity = -verticalVelocity * 0.30
                    setWindowOrigin(x: origin.x, y: origin.y)
                    effects.burst(.sparkles,
                                  at: CGPoint(x: contentView.bounds.midX, y: 16),
                                  size: CGSize(width: 70, height: 10))
                } else {
                    verticalVelocity = 0
                    setWindowOrigin(x: origin.x, y: origin.y)
                    handle(brain.land())
                }
            } else {
                setWindowOrigin(x: origin.x, y: origin.y)
            }

        default:
            break
        }
    }

    // MARK: - Events & feedback

    private func handle(_ events: [PetEvent]) {
        for event in events {
            switch event {
            case .entered(let activity):
                if activity.kind == .sleeping {
                    effects.setSleeping(true, headPoint: zzzPoint())
                }
            case .left(let activity):
                if activity.kind == .sleeping {
                    effects.setSleeping(false, headPoint: .zero)
                }
            case .speak(let text):
                say(text)
            case .hearts(let count):
                effects.burst(.hearts,
                              count: count,
                              at: CGPoint(x: contentView.bounds.midX, y: contentView.bounds.height * 0.48),
                              size: CGSize(width: 42, height: 10))
            case .sparkles:
                burstSparkles()
            }
        }
    }

    private func burstSparkles() {
        effects.burst(.sparkles,
                      at: CGPoint(x: contentView.bounds.midX, y: contentView.bounds.height * 0.43),
                      size: CGSize(width: 150 * size.scale, height: 80 * size.scale))
    }

    private func say(_ text: String) {
        let duration = min(4.6, 1.7 + Double(text.count) * 0.075)
        bubble.show(text: text, duration: duration)
        updateBubblePosition()
    }

    private func zzzPoint() -> CGPoint {
        CGPoint(x: contentView.bounds.midX + contentView.bounds.width * 0.30,
                y: contentView.bounds.height * 0.58)
    }

    private func updateBubblePosition() {
        guard !bubble.isHidden else { return }
        let bounds = contentView.bounds
        let size = bubble.frame.size
        let x = round((bounds.width - size.width) / 2)
        let petTop = stage.visualTopInView(scnView) ?? (bounds.height * 0.72)
        let maxY = bounds.height - size.height - 4
        let y = max(4, min(maxY, petTop + 8))
        bubble.frame.origin = NSPoint(x: x, y: round(y))
    }

    private func updateZzzPositionIfNeeded() {
        guard brain.activity.kind == .sleeping else { return }
        effects.setSleeping(false, headPoint: .zero)
        effects.setSleeping(true, headPoint: zzzPoint())
    }

    // MARK: - Mouse

    func handleMouseDown(_ event: NSEvent) {
        if event.clickCount >= 2 {
            mouseDownPending = false
            handle(brain.play())
            return
        }
        mouseDownPending = true
        isDragging = false
        dragStartMouse = NSEvent.mouseLocation
        windowOriginAtDragStart = window.frame.origin
    }

    func handleMouseDragged(_ event: NSEvent) {
        guard mouseDownPending else { return }
        let mouse = NSEvent.mouseLocation
        let dx = mouse.x - dragStartMouse.x
        let dy = mouse.y - dragStartMouse.y
        if !isDragging, hypot(dx, dy) > 3.5 {
            isDragging = true
            verticalVelocity = 0
            handle(brain.beginDrag())
            if bubble.isHidden, brain.activityTime < 0.05 {
                say(L10n.string(.speechPutDown))
            }
        }
        guard isDragging else { return }

        var origin = NSPoint(x: windowOriginAtDragStart.x + dx, y: windowOriginAtDragStart.y + dy)
        let screen = screenContaining(mouse) ?? currentScreen()
        let vf = screen.visibleFrame
        let w = window.frame.width
        let h = window.frame.height
        origin.x = min(max(origin.x, vf.minX - w * 0.35), vf.maxX - w * 0.65)
        origin.y = min(max(origin.y, vf.minY - h * 0.55), vf.maxY - h * 0.35)
        setWindowOrigin(x: origin.x, y: origin.y)
    }

    func handleMouseUp(_ event: NSEvent) {
        guard mouseDownPending else { return }
        mouseDownPending = false
        if isDragging {
            isDragging = false
            handle(brain.endDrag())
        } else {
            handle(brain.pet())
        }
    }

    func handleRightMouseDown(_ event: NSEvent) {
        guard let menu = contextMenuBuilder?() else { return }
        let point = contentView.convert(event.locationInWindow, from: nil)
        menu.popUp(positioning: nil, at: point, in: contentView)
    }
}
