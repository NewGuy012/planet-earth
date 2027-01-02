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
                .background(.ultraThinMaterial, in: shape)
                .overlay(shape.strokeBorder(.white.opacity(0.14), lineWidth: 0.5))
                .shadow(color: .black.opacity(0.35), radius: 18, y: 8)
        }
    }

    func atlasGlassCapsule() -> some View {
        atlasGlass(in: Capsule())
    }

    func atlasGlassCard(cornerRadius: CGFloat = 20) -> some View {
        atlasGlass(in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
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
            Text(value)
                .scaledFont(size: 13, weight: .semibold, design: .rounded)
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
