import SwiftUI
import AppKit
import AtlasCore

@MainActor
enum LandmarkImageCache {
    private static let cache: NSCache<NSString, NSImage> = {
        let c = NSCache<NSString, NSImage>()
        c.countLimit = 24
        return c
    }()

    static func image(for landmarkID: String, repository: AtlasRepository) -> NSImage? {
        let key = landmarkID as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }
        guard let url = repository.landmarkImageURL(id: landmarkID),
              let img = NSImage(contentsOf: url) else {
            return nil
        }
        cache.setObject(img, forKey: key)
        return img
    }
}

struct LandmarkHeroPhotoView: View {
    let landmark: PlanetaryLandmark
    let repository: AtlasRepository
    let onExpand: () -> Void

    @State private var isHovering = false

    private var image: NSImage? {
        LandmarkImageCache.image(for: landmark.id, repository: repository)
    }

    var body: some View {
        Button(action: onExpand) {
            ZStack {
                if let img = image {
                    Image(nsImage: img)
                        .resizable()
                        .scaledToFill()
                } else {
                    LinearGradient(
                        colors: [Color(red: 0.08, green: 0.14, blue: 0.24), Color(red: 0.03, green: 0.05, blue: 0.10)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    .overlay {
                        Image(systemName: "photo")
                            .scaledFont(size: 26, weight: .light)
                            .foregroundStyle(.white.opacity(0.32))
                    }
                }

                // Subtle bottom scrim so attribution text stays legible over bright snow/sky photos
                VStack {
                    HStack {
                        Spacer()
                        if isHovering {
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .scaledFont(size: 9.5, weight: .semibold)
                                .foregroundStyle(.white)
                                .padding(5)
                                .background(.black.opacity(0.55), in: Circle())
                                .padding(7)
                                .transition(.opacity.combined(with: .scale(scale: 0.85)))
                        }
                    }
                    Spacer()
                    HStack {
                        Spacer(minLength: 0)
                        Text("\(landmark.imageLicense) · \(landmark.imageCredit)")
                            .scaledFont(size: 8.5, weight: .medium)
                            .foregroundStyle(.white.opacity(0.88))
                            .lineLimit(1)
                            .truncationMode(.tail)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2.5)
                            .background(.black.opacity(0.52), in: Capsule())
                    }
                    .padding(6)
                    .background(
                        LinearGradient(
                            colors: [.clear, .black.opacity(0.45)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 170)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(.white.opacity(isHovering ? 0.30 : 0.12), lineWidth: isHovering ? 0.9 : 0.6)
            )
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.15)) {
                isHovering = hovering
            }
        }
        .help("Click to enlarge photo")
        .accessibilityLabel("Enlarge photo of \(landmark.name)")
    }
}

struct LandmarkLightboxView: View {
    @Bindable var vm: AtlasViewModel
    let landmark: PlanetaryLandmark

    private var image: NSImage? {
        LandmarkImageCache.image(for: landmark.id, repository: vm.repository)
    }

    private var validatedSourceURL: URL? {
        guard let url = URL(string: landmark.imageSourceURL),
              url.scheme?.lowercased() == "https",
              let host = url.host?.lowercased(),
              host == "commons.wikimedia.org" || host.hasSuffix(".nasa.gov") else {
            return nil
        }
        return url
    }

    private func step(_ delta: Int) {
        let list = LandmarkCatalog.landmarks(for: landmark.bodyID)
        guard let idx = list.firstIndex(of: landmark) else { return }
        let next = list[(idx + delta + list.count) % list.count]
        vm.selectLandmark(next)
        vm.lightboxLandmark = next
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.76)
                .ignoresSafeArea()
                .onTapGesture { vm.lightboxLandmark = nil }

            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Image(systemName: landmark.era.markerIcon)
                                .scaledFont(size: 10, weight: .semibold)
                                .foregroundStyle(landmark.era.markerColor)
                            Text(landmark.era.rawValue.uppercased())
                                .scaledFont(size: 9.5, weight: .bold, design: .rounded)
                                .tracking(0.8)
                                .foregroundStyle(landmark.era.markerColor)
                        }
                        Text(landmark.name)
                            .scaledFont(size: 20, weight: .semibold, design: .rounded)
                        Text("\(landmark.locationName) · \(landmark.dimensions)")
                            .scaledFont(size: 11.5)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        vm.lightboxLandmark = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .scaledFont(size: 22)
                            .foregroundStyle(.white.opacity(0.65))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Close photo preview")
                }

                Group {
                    if let img = image {
                        Image(nsImage: img)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFit()
                    } else {
                        ZStack {
                            Color.black.opacity(0.4)
                            Image(systemName: "photo")
                                .scaledFont(size: 40, weight: .light)
                                .foregroundStyle(.white.opacity(0.35))
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.black.opacity(0.35))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(.white.opacity(0.12), lineWidth: 0.6)
                )

                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Photo: \(landmark.imageCredit) · \(landmark.imageLicense)")
                            .scaledFont(size: 11)
                            .foregroundStyle(.white.opacity(0.80))
                            .lineLimit(2)
                        if let sourceURL = validatedSourceURL {
                            Link(destination: sourceURL) {
                                HStack(spacing: 3) {
                                    Text(sourceURL.host?.lowercased() == "commons.wikimedia.org"
                                         ? "View source on Wikimedia Commons"
                                         : "View source on NASA")
                                    Image(systemName: "arrow.up.right")
                                        .scaledFont(size: 9)
                                }
                                .scaledFont(size: 10.5, weight: .medium)
                                .foregroundStyle(.cyan.opacity(0.92))
                            }
                        }
                    }

                    Spacer()

                    HStack(spacing: 8) {
                        Button { step(-1) } label: {
                            Label("Prev", systemImage: "chevron.left")
                        }
                        Button { step(1) } label: {
                            HStack(spacing: 4) { Text("Next"); Image(systemName: "chevron.right") }
                        }
                    }
                    .scaledFont(size: 11)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .atlasGlassCard(cornerRadius: 22)
            .foregroundStyle(.white)
            .padding(.horizontal, 28)
            .padding(.vertical, 20)
        }
    }
}
