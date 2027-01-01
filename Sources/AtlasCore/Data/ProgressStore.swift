import Foundation

public struct AtlasProgress: Codable, Equatable, Sendable {
    public var discoveredCountryISOs: Set<String> = []
    public var visitedLandmarkIDs: Set<String> = []
    public var visitedMissionIDs: Set<String> = []
    public var visitedBodyIDs: Set<String> = ["earth"]
    public var bestScoreByMode: [String: Int] = [:]
    public var bestStreakByMode: [String: Int] = [:]
    public var spaceXUnlocked: Bool = false
    public var plutoUnlocked: Bool = false
    public var halleyUnlocked: Bool = false
    public var overlays: MapOverlays = MapOverlays()

    public init() {}

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        discoveredCountryISOs = try c.decodeIfPresent(Set<String>.self, forKey: .discoveredCountryISOs) ?? []
        visitedLandmarkIDs = try c.decodeIfPresent(Set<String>.self, forKey: .visitedLandmarkIDs) ?? []
        visitedMissionIDs = try c.decodeIfPresent(Set<String>.self, forKey: .visitedMissionIDs) ?? []
        visitedBodyIDs = try c.decodeIfPresent(Set<String>.self, forKey: .visitedBodyIDs) ?? ["earth"]
        bestScoreByMode = try c.decodeIfPresent([String: Int].self, forKey: .bestScoreByMode) ?? [:]
        bestStreakByMode = try c.decodeIfPresent([String: Int].self, forKey: .bestStreakByMode) ?? [:]
        spaceXUnlocked = try c.decodeIfPresent(Bool.self, forKey: .spaceXUnlocked) ?? false
        plutoUnlocked = try c.decodeIfPresent(Bool.self, forKey: .plutoUnlocked) ?? false
        halleyUnlocked = try c.decodeIfPresent(Bool.self, forKey: .halleyUnlocked) ?? false
        overlays = try c.decodeIfPresent(MapOverlays.self, forKey: .overlays) ?? MapOverlays()
    }
}

public final class ProgressStore: @unchecked Sendable {
    public static let maxFileBytes = 1_048_576 // 1 MB hard bound
    public let fileURL: URL
    private let lock = NSLock()

    public init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            self.fileURL = appSupport.appendingPathComponent("PlanetEarth/progress.json")
        }
    }

    public func load() -> AtlasProgress {
        lock.lock()
        defer { lock.unlock() }
        let fm = FileManager.default
        guard fm.fileExists(atPath: fileURL.path) else { return AtlasProgress() }
        do {
            let attrs = try fm.attributesOfItem(atPath: fileURL.path)
            if let size = attrs[.size] as? Int, size > Self.maxFileBytes {
                return AtlasProgress()
            }
            let data = try Data(contentsOf: fileURL)
            guard data.count <= Self.maxFileBytes else { return AtlasProgress() }
            var decoded = try JSONDecoder().decode(AtlasProgress.self, from: data)
            // Always launch with live solar time unless user explicitly scrubs during session
            decoded.overlays.solarTimeOverride = nil
            return decoded
        } catch {
            // Safely recover from corrupted local state without crashing
            return AtlasProgress()
        }
    }

    public func save(_ progress: AtlasProgress) {
        lock.lock()
        defer { lock.unlock() }
        do {
            let fm = FileManager.default
            let dir = fileURL.deletingLastPathComponent()
            if !fm.fileExists(atPath: dir.path) {
                try fm.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            }
            var sanitized = progress
            sanitized.overlays.solarTimeOverride = nil
            let data = try JSONEncoder().encode(sanitized)
            guard data.count <= Self.maxFileBytes else { return }
            try data.write(to: fileURL, options: .atomic)
            try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: fileURL.path)
        } catch {
            // Persistence failure should never crash the interactive atlas
        }
    }
}
