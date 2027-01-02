import SwiftUI
import simd
import AtlasCore

extension Color {
    init(rgb: SIMD3<Float>) {
        self.init(red: Double(rgb.x), green: Double(rgb.y), blue: Double(rgb.z))
    }
}

extension WonderEra {
    var markerIcon: String {
        switch self {
        case .ancient: "sparkle"
        case .modern: "diamond.fill"
        case .natural: "mountain.2.fill"
        case .landmark: "building.columns.fill"
        case .building: "building.2.fill"
        case .planetary: "mappin.circle.fill"
        }
    }

    var markerRGB: SIMD3<Float> {
        switch self {
        case .ancient: SIMD3(1.00, 0.84, 0.08)
        case .modern: SIMD3(0.39, 0.90, 0.85)
        case .natural: SIMD3(0.22, 0.84, 0.38)
        case .landmark: SIMD3(0.38, 0.82, 1.00)
        case .building: SIMD3(0.72, 0.58, 1.00)
        case .planetary: SIMD3(1.00, 0.62, 0.08)
        }
    }

    var markerColor: Color {
        Color(rgb: markerRGB)
    }

    var shortLabel: String {
        switch self {
        case .ancient: "Ancient"
        case .modern: "New 7"
        case .natural: "Natural"
        case .landmark: "Landmark"
        case .building: "Building"
        case .planetary: "Planetary"
        }
    }
}

extension EnvironmentValues {
    @Entry var uiFontScale: CGFloat = 1.0
    var uiUpScale: CGFloat { max(1.0, uiFontScale) }
}

enum AtlasLayout {
    static let twoColumns = [GridItem(.flexible()), GridItem(.flexible())]
}

private struct ScaledSystemFontModifier: ViewModifier {
    @Environment(\.uiFontScale) private var scale
    let size: CGFloat
    let weight: Font.Weight?
    let design: Font.Design?

    func body(content: Content) -> some View {
        content.font(.system(size: size * scale, weight: weight, design: design))
    }
}

extension View {
    func scaledFont(
        size: CGFloat,
        weight: Font.Weight? = nil,
        design: Font.Design? = nil
    ) -> some View {
        modifier(ScaledSystemFontModifier(size: size, weight: weight, design: design))
    }

    /// Sleek Apple-native glass surface: uses Liquid Glass on macOS 26+ with graceful ultraThinMaterial fallback on macOS 15.
    @ViewBuilder
    func atlasGlass<S: InsettableShape>(in shape: S) -> some View {
        if #available(macOS 26.0, *) {
            self
                .glassEffect(.regular, in: shape)
        } else {
            self
                .background {
                    shape.fill(.ultraThinMaterial)
                        .shadow(color: .black.opacity(0.35), radius: 18, y: 8)
                }
                .overlay(shape.strokeBorder(.white.opacity(0.14), lineWidth: 0.5))
        }
    }

    func atlasGlassCapsule() -> some View {
        atlasGlass(in: Capsule())
    }

    func atlasGlassCard(cornerRadius: CGFloat = 20) -> some View {
        atlasGlass(in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    func markerCapsule(
        fillOpacity: Double = 0.62,
        stroke: Color = .white.opacity(0.18),
        lineWidth: CGFloat = 0.5,
        horizontalPadding: CGFloat = 6,
        verticalPadding: CGFloat = 2.5
    ) -> some View {
        padding(.horizontal, horizontalPadding)
            .padding(.vertical, verticalPadding)
            .background(.black.opacity(fillOpacity), in: Capsule())
            .overlay(Capsule().strokeBorder(stroke, lineWidth: lineWidth))
    }
}

struct AtlasChipButton: View {
    let title: String
    var icon: String? = nil
    let isActive: Bool
    var tint: Color = .cyan
    var inactiveFill: Color = .white.opacity(0.07)
    var fontSize: CGFloat = 10.5
    var horizontalPadding: CGFloat = 9
    var verticalPadding: CGFloat = 4.5
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if let icon {
                    Image(systemName: icon)
                        .scaledFont(size: max(8.5, fontSize - 1))
                }
                Text(title)
                    .scaledFont(size: fontSize, weight: isActive ? .semibold : .medium)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .fixedSize()
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, verticalPadding)
            .background(isActive ? tint.opacity(0.24) : inactiveFill, in: Capsule())
            .foregroundStyle(isActive ? tint : .white.opacity(0.78))
        }
        .buttonStyle(.plain)
    }
}

struct PopoverSectionHeader: View {
    let title: String
    var horizontalPadding: CGFloat = 8

    var body: some View {
        Text(title)
            .scaledFont(size: 9, weight: .bold, design: .rounded)
            .tracking(0.9)
            .foregroundStyle(.secondary)
            .padding(.horizontal, horizontalPadding)
            .padding(.bottom, 3)
    }
}

struct PopoverToggleRow: View {
    @Environment(\.uiUpScale) private var upScale
    let title: String
    let icon: String
    var shortcut: String? = nil
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .scaledFont(size: 11.5)
                    .foregroundStyle(isOn ? .cyan : .secondary)
                    .frame(width: 16 * upScale)
                Text(title)
                    .scaledFont(size: 12.5, weight: isOn ? .semibold : .medium)
                    .foregroundStyle(isOn ? .white : .white.opacity(0.84))
                Spacer()
                if let shortcut {
                    Text(shortcut)
                        .scaledFont(size: 9.5, weight: .semibold, design: .rounded)
                        .foregroundStyle(.secondary)
                }
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .scaledFont(size: 12)
                    .foregroundStyle(isOn ? .cyan : .white.opacity(0.28))
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(isOn ? Color.cyan.opacity(0.14) : Color.white.opacity(0.03), in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct StepNavigationButtons: View {
    let onPrev: () -> Void
    let onNext: () -> Void
    var spacerBetween: Bool = true
    var enableArrows: Bool = false

    var body: some View {
        HStack(spacing: 8) {
            prevButton
            if spacerBetween { Spacer() }
            nextButton
        }
        .scaledFont(size: 11)
        .buttonStyle(.bordered)
        .controlSize(.small)
    }

    @ViewBuilder
    private var prevButton: some View {
        let btn = Button(action: onPrev) { Label("Prev", systemImage: "chevron.left") }
        if enableArrows { btn.keyboardShortcut(.leftArrow, modifiers: []) } else { btn }
    }

    @ViewBuilder
    private var nextButton: some View {
        let btn = Button(action: onNext) { HStack(spacing: 4) { Text("Next"); Image(systemName: "chevron.right") } }
        if enableArrows { btn.keyboardShortcut(.rightArrow, modifiers: []) } else { btn }
    }
}

struct StatTile: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label.uppercased())
                .scaledFont(size: 9, weight: .semibold, design: .rounded)
                .tracking(0.6)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(value)
                .scaledFont(size: 13, weight: .semibold, design: .rounded)
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
