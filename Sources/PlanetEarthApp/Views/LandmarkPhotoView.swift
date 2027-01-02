import SwiftUI
import AppKit
import ImageIO
import AtlasCore

@MainActor
enum LandmarkImageCache {
    private static let cache: NSCache<NSString, NSImage> = {
        let c = NSCache<NSString, NSImage>()
        c.countLimit = 24
        c.totalCostLimit = 48 * 1024 * 1024
        return c
    }()
    private static var missingIDs: Set<String> = []
    private static var inFlight: [String: Task<NSImage?, Never>] = [:]

    static func cachedImage(for landmarkID: String) -> NSImage? {
        cache.object(forKey: landmarkID as NSString)
    }

    static func loadImage(for landmarkID: String, repository: AtlasRepository) async -> NSImage? {
        if let hit = cachedImage(for: landmarkID) { return hit }
        if missingIDs.contains(landmarkID) { return nil }
        if let existing = inFlight[landmarkID] {
            return await existing.value
        }
        let task = Task<NSImage?, Never> {
            let decoded: (cgImage: CGImage, cost: Int)? = await Task.detached(priority: .userInitiated) {
                guard let url = repository.landmarkImageURL(id: landmarkID),
                      let src = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary),
                      let cg = CGImageSourceCreateImageAtIndex(src, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary) else {
                    return nil
                }
                return (cg, cg.bytesPerRow * cg.height)
            }.value
            inFlight[landmarkID] = nil
            guard let decoded else {
                missingIDs.insert(landmarkID)
                return nil
            }
            let img = NSImage(cgImage: decoded.cgImage, size: NSSize(width: decoded.cgImage.width, height: decoded.cgImage.height))
            cache.setObject(img, forKey: landmarkID as NSString, cost: decoded.cost)
            return img
        }
        inFlight[landmarkID] = task
        return await task.value
    }
}

struct LandmarkHeroPhotoView: View {
    let landmark: PlanetaryLandmark
    let repository: AtlasRepository
    let onExpand: () -> Void

    @State private var isHovering = false
    @State private var loaded: (id: String, image: NSImage)?

    private var image: NSImage? {
        LandmarkImageCache.cachedImage(for: landmark.id) ?? (loaded?.id == landmark.id ? loaded?.image : nil)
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
        .task(id: landmark.id) {
            let targetID = landmark.id
            if LandmarkImageCache.cachedImage(for: targetID) != nil { return }
            let img = await LandmarkImageCache.loadImage(for: targetID, repository: repository)
            guard !Task.isCancelled, targetID == landmark.id else { return }
            loaded = img.map { (targetID, $0) }
        }
    }
}

struct LandmarkLightboxView: View {
    let vm: AtlasViewModel
    let landmark: PlanetaryLandmark
    @State private var loaded: (id: String, image: NSImage)?

    private var image: NSImage? {
        LandmarkImageCache.cachedImage(for: landmark.id) ?? (loaded?.id == landmark.id ? loaded?.image : nil)
    }

    private var validatedSourceURL: URL? {
        guard let url = URL(string: landmark.imageSourceURL),
              url.scheme?.lowercased() == "https",
              let host = url.host?.lowercased(),
              host == "commons.wikimedia.org" || host == "nasa.gov" || host.hasSuffix(".nasa.gov") else {
            return nil
        }
        return url
    }

    private var canStep: Bool {
        LandmarkCatalog.landmarks(for: landmark.bodyID).count > 1
    }

    private func step(_ delta: Int) {
        guard canStep else { return }
        vm.stepLandmark(delta: delta)
        if case .landmark(let next) = vm.selection {
            vm.lightboxLandmark = next
        }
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
                    .keyboardShortcut(.cancelAction)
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

                    if canStep {
                        StepNavigationButtons(
                            onPrev: { step(-1) },
                            onNext: { step(1) },
                            spacerBetween: false,
                            enableArrows: true
                        )
                    }
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .atlasGlassCard(cornerRadius: 22)
            .foregroundStyle(.white)
            .padding(.horizontal, 28)
            .padding(.vertical, 20)
        }
        .excludeFromTitlebarDoubleClick()
        .task(id: landmark.id) {
            let targetID = landmark.id
            if LandmarkImageCache.cachedImage(for: targetID) != nil { return }
            let img = await LandmarkImageCache.loadImage(for: targetID, repository: vm.repository)
            guard !Task.isCancelled, targetID == landmark.id else { return }
            loaded = img.map { (targetID, $0) }
        }
    }
}
