import AppKit
import SwiftUI
import PetCore

// MARK: - Palette & per-pet tints

private enum PickerPalette {
    static let background = Color(red: 0.118, green: 0.094, blue: 0.145)
    static let ink = Color(red: 0.16, green: 0.12, blue: 0.18)
    static let paper = Color(red: 1.0, green: 0.97, blue: 0.92)
    static let muted = Color(red: 0.78, green: 0.74, blue: 0.84)
    static let sun = Color(red: 1.0, green: 0.78, blue: 0.34)
    static let coral = Color(red: 1.0, green: 0.46, blue: 0.35)
    static let teal = Color(red: 0.22, green: 0.73, blue: 0.68)
}

struct PetTint {
    let fill: Color
    let edge: Color
}

enum PetTints {
    private static var cache: [String: PetTint] = [:]

    static func tint(for pet: PetInfo) -> PetTint {
        if let cached = cache[pet.id] { return cached }
        let tint = computeTint(for: pet)
        cache[pet.id] = tint
        return tint
    }

    private static func computeTint(for pet: PetInfo) -> PetTint {
        var hue: CGFloat = fallbackHue(for: pet)
        var saturation: CGFloat = 0.3

        if let sampled = sampleColor(for: pet) {
            var h: CGFloat = 0
            var s: CGFloat = 0
            var b: CGFloat = 0
            var a: CGFloat = 0
            sampled.getHue(&h, saturation: &s, brightness: &b, alpha: &a)
            if s > 0.10 {
                hue = h
                saturation = s
            }
        }

        let pastel = NSColor(calibratedHue: hue,
                             saturation: max(0.22, min(0.42, saturation * 0.55)),
                             brightness: 0.96,
                             alpha: 1)
        let edge = NSColor(calibratedHue: hue,
                           saturation: max(0.34, min(0.60, saturation * 0.78)),
                           brightness: 0.80,
                           alpha: 1)
        return PetTint(fill: Color(nsColor: pastel), edge: Color(nsColor: edge))
    }

    private static func fallbackHue(for pet: PetInfo) -> CGFloat {
        let seed = pet.id.unicodeScalars.reduce(0) { ($0 * 31 + Int($1.value)) % 360 }
        return CGFloat(seed) / 360
    }

    private static func sampleColor(for pet: PetInfo) -> NSColor? {
        guard let url = PetCatalog.previewURL(for: pet),
              let image = NSImage(contentsOf: url),
              let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff) else { return nil }
        let width = rep.pixelsWide
        let height = rep.pixelsHigh
        guard width > 0, height > 0 else { return nil }

        var r = 0.0, g = 0.0, b = 0.0
        var weight = 0.0
        for y in stride(from: 0, to: height, by: 4) {
            for x in stride(from: 0, to: width, by: 4) {
                guard let color = rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
                let alpha = color.alphaComponent
                guard alpha > 0.6 else { continue }
                r += color.redComponent * alpha
                g += color.greenComponent * alpha
                b += color.blueComponent * alpha
                weight += alpha
            }
        }
        guard weight > 0 else { return nil }
        return NSColor(srgbRed: r / weight, green: g / weight, blue: b / weight, alpha: 1)
    }
}

// MARK: - Views

private struct CubeMark: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            var top = Path()
            top.move(to: CGPoint(x: w * 0.5, y: 0))
            top.addLine(to: CGPoint(x: w, y: h * 0.25))
            top.addLine(to: CGPoint(x: w * 0.5, y: h * 0.5))
            top.addLine(to: CGPoint(x: 0, y: h * 0.25))
            top.closeSubpath()

            var left = Path()
            left.move(to: CGPoint(x: 0, y: h * 0.25))
            left.addLine(to: CGPoint(x: w * 0.5, y: h * 0.5))
            left.addLine(to: CGPoint(x: w * 0.5, y: h))
            left.addLine(to: CGPoint(x: 0, y: h * 0.75))
            left.closeSubpath()

            var right = Path()
            right.move(to: CGPoint(x: w, y: h * 0.25))
            right.addLine(to: CGPoint(x: w * 0.5, y: h * 0.5))
            right.addLine(to: CGPoint(x: w * 0.5, y: h))
            right.addLine(to: CGPoint(x: w, y: h * 0.75))
            right.closeSubpath()

            context.fill(top, with: .color(PickerPalette.sun))
            context.fill(left, with: .color(PickerPalette.coral))
            context.fill(right, with: .color(PickerPalette.teal))

            // Two tiny eyes so the mark reads as a cube pet, not a box.
            context.fill(Path(ellipseIn: CGRect(x: w * 0.60, y: h * 0.56, width: w * 0.09, height: h * 0.10)),
                         with: .color(PickerPalette.ink))
            context.fill(Path(ellipseIn: CGRect(x: w * 0.80, y: h * 0.56, width: w * 0.09, height: h * 0.10)),
                         with: .color(PickerPalette.ink))
        }
        .frame(width: 28, height: 30)
    }
}

private struct PetTile: View {
    let pet: PetInfo
    let selected: Bool
    let tint: PetTint
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Group {
                    if let url = PetCatalog.previewURL(for: pet), let image = NSImage(contentsOf: url) {
                        Image(nsImage: image)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFit()
                    } else {
                        Color.clear
                    }
                }
                .frame(width: 66, height: 66)

                Text(pet.displayName())
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .foregroundStyle(PickerPalette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Text(pet.alternateName())
                    .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(PickerPalette.ink.opacity(0.55))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 11)
            .padding(.bottom, 9)
            .padding(.horizontal, 4)
            .background {
                ZStack {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(tint.edge)
                        .offset(y: 3.5)
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(tint.fill)
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(selected ? PickerPalette.ink : Color.clear, lineWidth: 3)
            }
            .overlay(alignment: .topTrailing) {
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 9, weight: .black))
                        .foregroundStyle(PickerPalette.ink)
                        .frame(width: 20, height: 20)
                        .background(Circle().fill(PickerPalette.sun))
                        .overlay(Circle().strokeBorder(PickerPalette.ink, lineWidth: 2))
                        .offset(x: 5, y: -5)
                }
            }
            .scaleEffect(selected ? 1.035 : (hovering ? 1.025 : 1.0))
            .offset(y: selected ? -1 : (hovering ? -2 : 0))
            .shadow(color: Color.black.opacity(hovering || selected ? 0.28 : 0.16),
                    radius: hovering || selected ? 10 : 5,
                    x: 0, y: hovering || selected ? 7 : 4)
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(.spring(response: 0.28, dampingFraction: 0.72), value: hovering)
        .animation(.spring(response: 0.28, dampingFraction: 0.72), value: selected)
        .accessibilityLabel("\(pet.displayName()) \(pet.alternateName())")
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}

struct PetPickerView: View {
    let pets: [PetInfo]
    let onSelect: (PetInfo) -> Void
    let onClose: () -> Void
    @State private var query = ""
    @State private var selectedID: String

    init(pets: [PetInfo], selectedID: String, onSelect: @escaping (PetInfo) -> Void, onClose: @escaping () -> Void) {
        self.pets = pets
        self.onSelect = onSelect
        self.onClose = onClose
        self._selectedID = State(initialValue: selectedID)
    }

    private var filteredPets: [PetInfo] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !needle.isEmpty else { return pets }
        return pets.filter { $0.searchText.contains(needle) }
    }

    var body: some View {
        ZStack {
            PickerPalette.background.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 0) {
                header
                searchBar

                if filteredPets.isEmpty {
                    emptyState
                } else {
                    ScrollView {
                        LazyVGrid(
                            columns: [GridItem(.adaptive(minimum: 96, maximum: 116), spacing: 12, alignment: .top)],
                            alignment: .center,
                            spacing: 14
                        ) {
                            ForEach(filteredPets) { pet in
                                PetTile(pet: pet,
                                        selected: pet.id == selectedID,
                                        tint: PetTints.tint(for: pet)) {
                                    selectedID = pet.id
                                    onSelect(pet)
                                }
                            }
                        }
                        .padding(.horizontal, 24)
                        .padding(.top, 4)
                        .padding(.bottom, 22)
                    }
                }
            }
        }
        .frame(minWidth: 540, minHeight: 440)
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            CubeMark()
            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.string(.pickerTitle))
                    .font(.system(size: 27, weight: .heavy, design: .rounded))
                    .foregroundStyle(PickerPalette.paper)
                Text(L10n.string(.pickerSubtitle))
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(PickerPalette.muted)
            }
            Spacer(minLength: 12)
            Button(action: onClose) {
                Text(L10n.string(.pickerDone))
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(PickerPalette.ink)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 9)
                    .background(Capsule().fill(PickerPalette.sun))
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.escape, modifiers: [])
            .accessibilityLabel(L10n.string(.pickerDoneAccessibility))
        }
        .padding(.top, 34)
        .padding(.horizontal, 24)
    }

    private var searchBar: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(PickerPalette.muted)
            TextField(L10n.string(.pickerSearchPlaceholder), text: $query)
                .textFieldStyle(.plain)
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(PickerPalette.paper)
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(PickerPalette.muted)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.string(.pickerClearSearch))
            }
            Text("\(filteredPets.count) / \(pets.count)")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(PickerPalette.muted)
                .monospacedDigit()
        }
        .padding(.horizontal, 14)
        .frame(height: 40)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white.opacity(0.07))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.white.opacity(0.10), lineWidth: 1)
        )
        .padding(.horizontal, 24)
        .padding(.top, 18)
        .padding(.bottom, 14)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "pawprint.fill")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(PickerPalette.sun)
            Text(L10n.string(.pickerEmptyTitle))
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundStyle(PickerPalette.paper)
            Text(L10n.string(.pickerEmptyHint))
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(PickerPalette.muted)
            Button(L10n.string(.pickerClearButton)) { query = "" }
                .buttonStyle(.plain)
                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                .foregroundStyle(PickerPalette.ink)
                .padding(.horizontal, 16)
                .padding(.vertical, 7)
                .background(Capsule().fill(PickerPalette.sun))
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.bottom, 30)
    }
}

// MARK: - Window controller

final class PetPickerWindowController: NSWindowController {
    private final class WindowBox {
        weak var window: NSWindow?
    }

    init(petController: PetWindowController) {
        let box = WindowBox()
        let view = PetPickerView(
            pets: PetCatalog.all,
            selectedID: petController.pet.id,
            onSelect: { [weak petController] pet in
                petController?.selectPet(pet)
            },
            onClose: { [weak box] in
                box?.window?.close()
            }
        )
        let hosting = NSHostingController(rootView: view)
        let window = NSWindow(contentViewController: hosting)
        window.title = L10n.string(.pickerWindowTitle)
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        window.backgroundColor = NSColor(srgbRed: 0.118, green: 0.094, blue: 0.145, alpha: 1)
        window.setContentSize(NSSize(width: 640, height: 640))
        window.minSize = NSSize(width: 540, height: 440)
        window.level = .floating
        window.center()
        box.window = window
        super.init(window: window)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func show() {
        guard let window else { return }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }
}
