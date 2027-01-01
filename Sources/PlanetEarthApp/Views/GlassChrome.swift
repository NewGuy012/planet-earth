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

    var markerColor: Color {
        switch self {
        case .ancient: .yellow
        case .modern: .mint
        case .natural: .green
        case .landmark: .cyan
        case .building: Color(red: 0.72, green: 0.58, blue: 1.0)
        case .planetary: .orange
        }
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

extension View {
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
                .font(.system(size: 9, weight: .semibold, design: .rounded))
                .tracking(0.6)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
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
