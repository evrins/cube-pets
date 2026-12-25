import AppKit
import PetCore

final class StatusHeaderView: NSView {
    private var pet: PetInfo?
    private var stats = PetStats()

    override var isFlipped: Bool { true }

    init(pet: PetInfo, stats: PetStats) {
        self.pet = pet
        self.stats = stats
        super.init(frame: NSRect(x: 0, y: 0, width: 288, height: 88))
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard let pet else { return }

        // Preview tile
        let tileRect = NSRect(x: 8, y: 13, width: 60, height: 60)
        let tilePath = NSBezierPath(roundedRect: tileRect, xRadius: 15, yRadius: 15)
        NSColor.labelColor.withAlphaComponent(0.07).setFill()
        tilePath.fill()
        if let url = PetCatalog.previewURL(for: pet), let image = NSImage(contentsOf: url) {
            let imageRect = tileRect.insetBy(dx: 5, dy: 5)
            image.draw(in: imageRect, from: .zero, operation: .sourceOver, fraction: 1,
                       respectFlipped: true, hints: [.interpolation: NSImageInterpolation.high])
        }

        // Name + English name
        let nameAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 15, weight: .bold),
            .foregroundColor: NSColor.labelColor
        ]
        let englishAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 11, weight: .medium),
            .foregroundColor: NSColor.secondaryLabelColor
        ]
        (pet.displayName() as NSString).draw(at: NSPoint(x: 80, y: 8), withAttributes: nameAttrs)
        (pet.alternateName() as NSString).draw(at: NSPoint(x: 80, y: 27), withAttributes: englishAttrs)

        // Stat bars
        drawBar(label: L10n.string(.statsMood), value: stats.mood, y: 47,
                color: NSColor(srgbRed: 1.0, green: 0.42, blue: 0.53, alpha: 1))
        drawBar(label: L10n.string(.statsFullness), value: stats.fullness, y: 62,
                color: NSColor(srgbRed: 1.0, green: 0.65, blue: 0.26, alpha: 1))
        drawBar(label: L10n.string(.statsEnergy), value: stats.energy, y: 77,
                color: NSColor(srgbRed: 0.22, green: 0.72, blue: 0.68, alpha: 1))
    }

    private func drawBar(label: String, value: Double, y: CGFloat, color: NSColor) {
        let labelAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 10.5, weight: .medium),
            .foregroundColor: NSColor.secondaryLabelColor
        ]
        (label as NSString).draw(at: NSPoint(x: 80, y: y - 1), withAttributes: labelAttrs)

        let track = NSRect(x: 116, y: y + 2, width: 160, height: 6)
        NSColor.labelColor.withAlphaComponent(0.10).setFill()
        NSBezierPath(roundedRect: track, xRadius: 3, yRadius: 3).fill()

        let fraction = CGFloat(max(0, min(100, value)) / 100)
        let fillWidth = max(3, track.width * fraction)
        let fill = NSRect(x: track.minX, y: track.minY, width: fillWidth, height: track.height)
        color.setFill()
        NSBezierPath(roundedRect: fill, xRadius: 3, yRadius: 3).fill()
    }
}

final class StatusMenuController: NSObject, NSMenuDelegate {
    private let petController: PetWindowController
    private let statusItem: NSStatusItem
    private let statusMenu = NSMenu()
    private var pickerController: PetPickerWindowController?

    init(petController: PetWindowController) {
        self.petController = petController
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()

        statusItem.button?.image = Self.makeStatusIcon()
        statusItem.button?.toolTip = L10n.string(.appName)
        statusMenu.delegate = self
        statusMenu.autoenablesItems = false
        statusItem.menu = statusMenu

        petController.contextMenuBuilder = { [weak self] in
            self?.makeContextMenu() ?? NSMenu()
        }
    }

    deinit {
        NSStatusBar.system.removeStatusItem(statusItem)
    }

    private static func makeStatusIcon() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            let face = NSBezierPath(roundedRect: NSRect(x: 2.2, y: 2.6, width: 13.6, height: 13.0),
                                    xRadius: 3.8, yRadius: 3.8)
            face.appendOval(in: NSRect(x: 5.4, y: 9.2, width: 2.2, height: 2.4))
            face.appendOval(in: NSRect(x: 10.4, y: 9.2, width: 2.2, height: 2.4))
            face.appendOval(in: NSRect(x: 7.9, y: 6.0, width: 2.2, height: 2.0))
            face.windingRule = .evenOdd
            NSColor.black.setFill()
            face.fill()
            return true
        }
        image.isTemplate = true
        return image
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        populate(menu)
    }

    func makeContextMenu() -> NSMenu {
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        populate(menu)
        return menu
    }

    private func populate(_ menu: NSMenu) {
        menu.removeAllItems()

        let headerItem = NSMenuItem()
        headerItem.view = StatusHeaderView(pet: petController.pet, stats: petController.brain.stats)
        headerItem.isEnabled = true
        menu.addItem(headerItem)
        menu.addItem(.separator())

        addAction(to: menu, title: L10n.string(.menuPet), symbol: "hand.raised.fill", action: #selector(petAction))
        addAction(to: menu, title: L10n.string(.menuFeed), symbol: "fork.knife", action: #selector(feedAction))
        addAction(to: menu, title: L10n.string(.menuPlay), symbol: "tennisball.fill", action: #selector(playAction))
        let sleeping = petController.brain.activity.kind == .sleeping
        addAction(to: menu, title: L10n.string(sleeping ? .menuWake : .menuSleep),
                  symbol: sleeping ? "sun.max.fill" : "moon.zzz.fill",
                  action: #selector(sleepAction))
        menu.addItem(.separator())

        addAction(to: menu, title: L10n.string(.menuChangePet), symbol: "square.grid.2x2.fill", action: #selector(openPicker))
        addAction(to: menu, title: L10n.string(.menuResetPosition), symbol: "arrow.down.to.line", action: #selector(resetPosition))

        let sizeItem = NSMenuItem(title: L10n.string(.menuSize), action: nil, keyEquivalent: "")
        sizeItem.image = NSImage(systemSymbolName: "arrow.up.left.and.arrow.down.right", accessibilityDescription: nil)
        let sizeMenu = NSMenu()
        for size in PetWindowController.PetSize.allCases {
            let item = NSMenuItem(title: size.title, action: #selector(changeSize(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = size.rawValue
            item.state = petController.size == size ? .on : .off
            sizeMenu.addItem(item)
        }
        sizeItem.submenu = sizeMenu
        menu.addItem(sizeItem)

        let onTopItem = NSMenuItem(title: L10n.string(.menuAlwaysOnTop), action: #selector(toggleOnTop), keyEquivalent: "")
        onTopItem.target = self
        onTopItem.image = NSImage(systemSymbolName: "pin.fill", accessibilityDescription: nil)
        onTopItem.state = petController.alwaysOnTop ? .on : .off
        menu.addItem(onTopItem)

        let fullscreenItem = NSMenuItem(title: L10n.string(.menuHideInFullscreen),
                                        action: #selector(toggleHideInFullscreen), keyEquivalent: "")
        fullscreenItem.target = self
        fullscreenItem.image = NSImage(systemSymbolName: "rectangle.inset.filled", accessibilityDescription: nil)
        fullscreenItem.state = petController.hideInFullscreen ? .on : .off
        menu.addItem(fullscreenItem)

        let languageItem = NSMenuItem(title: L10n.string(.menuLanguage), action: nil, keyEquivalent: "")
        languageItem.image = NSImage(systemSymbolName: "globe", accessibilityDescription: nil)
        let languageMenu = NSMenu()
        let currentPreference = L10n.preference
        for preference in LanguagePreference.allCases {
            let item = NSMenuItem(title: Self.title(for: preference),
                                  action: #selector(changeLanguage(_:)),
                                  keyEquivalent: "")
            item.target = self
            item.representedObject = preference.rawValue
            item.state = currentPreference == preference ? .on : .off
            languageMenu.addItem(item)
        }
        languageItem.submenu = languageMenu
        menu.addItem(languageItem)

        menu.addItem(.separator())
        let hidden = petController.isHiddenByUser
        addAction(to: menu, title: L10n.string(hidden ? .menuShowPet : .menuHidePet),
                  symbol: hidden ? "eye.fill" : "eye.slash.fill",
                  action: #selector(toggleHidden))

        let quitItem = NSMenuItem(title: L10n.string(.menuQuit), action: #selector(quit), keyEquivalent: "q")
        quitItem.keyEquivalentModifierMask = .command
        quitItem.target = self
        quitItem.image = NSImage(systemSymbolName: "power", accessibilityDescription: nil)
        menu.addItem(quitItem)
    }

    private static func title(for preference: LanguagePreference) -> String {
        switch preference {
        case .system: return L10n.string(.languageSystem)
        case .zhHans: return L10n.string(.languageZhHans)
        case .en: return L10n.string(.languageEnglish)
        }
    }

    private func addAction(to menu: NSMenu, title: String, symbol: String, action: Selector) {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        menu.addItem(item)
    }

    // MARK: - Actions

    @objc private func petAction() { petController.petPet() }
    @objc private func feedAction() { petController.feed() }
    @objc private func playAction() { petController.play() }
    @objc private func sleepAction() { petController.toggleSleep() }
    @objc private func resetPosition() { petController.resetPosition() }
    @objc private func toggleHidden() { petController.toggleHidden() }

    @objc private func changeSize(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let size = PetWindowController.PetSize(rawValue: raw) else { return }
        petController.setSize(size)
    }

    @objc private func toggleOnTop() {
        petController.setAlwaysOnTop(!petController.alwaysOnTop)
    }

    @objc private func toggleHideInFullscreen() {
        petController.setHideInFullscreen(!petController.hideInFullscreen)
    }

    @objc private func changeLanguage(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let preference = LanguagePreference(rawValue: raw) else { return }
        L10n.preference = preference
        statusItem.button?.toolTip = L10n.string(.appName)
        if let picker = pickerController {
            picker.close()
            pickerController = nil
        }
        petController.localizationDidChange()
    }

    @objc private func openPicker() {
        if pickerController == nil {
            pickerController = PetPickerWindowController(petController: petController)
        }
        pickerController?.show()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
