import Darwin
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
            self.fileURL = URL.applicationSupportDirectory.appendingPathComponent("PlanetEarth/progress.json")
        }
    }

    public func load() -> AtlasProgress {
        lock.lock()
        defer { lock.unlock() }
        // O_NOFOLLOW + O_NONBLOCK prevents symlink size bypass and FIFO hangs.
        let fd = Darwin.open(fileURL.path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK)
        guard fd >= 0 else { return AtlasProgress() }
        defer { Darwin.close(fd) }
        do {
            var st = stat()
            guard fstat(fd, &st) == 0,
                  (st.st_mode & S_IFMT) == S_IFREG,
                  st.st_size >= 0,
                  st.st_size <= off_t(Self.maxFileBytes) else {
                return AtlasProgress()
            }
            var data = Data()
            data.reserveCapacity(Int(st.st_size))
            var chunk = [UInt8](repeating: 0, count: 16_384)
            while true {
                let n = chunk.withUnsafeMutableBytes { buf in
                    Darwin.read(fd, buf.baseAddress, buf.count)
                }
                if n > 0 {
                    if data.count + n > Self.maxFileBytes { return AtlasProgress() }
                    data.append(chunk, count: n)
                } else if n == 0 {
                    break
                } else if errno == EINTR {
                    continue
                } else {
                    return AtlasProgress()
                }
            }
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

            let tmpURL = dir.appendingPathComponent(".\(fileURL.lastPathComponent).tmp.\(UUID().uuidString)")
            // Create temp file directly with mode 0600 (no world-readable window before rename).
            let fd = Darwin.open(tmpURL.path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, 0o600)
            guard fd >= 0 else { return }
            var renamed = false
            defer {
                Darwin.close(fd)
                if !renamed { Darwin.unlink(tmpURL.path) }
            }
            let wroteAll = data.withUnsafeBytes { raw -> Bool in
                guard let base = raw.baseAddress else { return data.isEmpty }
                var writtenTotal = 0
                while writtenTotal < raw.count {
                    let n = Darwin.write(fd, base.advanced(by: writtenTotal), raw.count - writtenTotal)
                    if n > 0 {
                        writtenTotal += n
                    } else if n < 0 && errno == EINTR {
                        continue
                    } else {
                        return false
                    }
                }
                return true
            }
            guard wroteAll, Darwin.rename(tmpURL.path, fileURL.path) == 0 else { return }
            renamed = true
        } catch {
            // Persistence failure should never crash the interactive atlas
        }
    }
}
