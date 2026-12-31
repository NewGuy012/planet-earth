import Foundation
import Compression

public struct AtlasRepository: Sendable {
    public let resourceURL: URL
    public let countries: [Country]
    public let countryByID: [UInt8: Country]
    public let microstates: [Country]
    public let stars: [StarRecord]
    public let constellations: [Constellation]
    /// Raw flat segments [lat1, lon1, lat2, lon2, ...]
    public let borderSegments: [Float]
    public let timezoneSegments: [Float]
    public let hitTest: BodyHitTest

    public static let maskWidth = 4096
    public static let maskHeight = 2048
    public static let tzMaskWidth = 2048
    public static let tzMaskHeight = 1024
    public static let demWidth = 1024
    public static let demHeight = 512

    public static func loadBundled() throws -> AtlasRepository {
        guard let resURL = Bundle.module.url(forResource: "Resources", withExtension: nil) else {
            throw NSError(domain: "AtlasRepository", code: 1, userInfo: [NSLocalizedDescriptionKey: "Missing bundled Resources directory"])
        }
        return try load(from: resURL)
    }

    public static func load(from resourceURL: URL) throws -> AtlasRepository {
        let countriesData = try Data(contentsOf: resourceURL.appendingPathComponent("countries.json"))
        let countries = try JSONDecoder().decode([Country].self, from: countriesData)
        let countryByID = Dictionary(uniqueKeysWithValues: countries.map { ($0.id, $0) })
        let microstates = countries.filter(\.isMicrostate)

        let celestialData = try Data(contentsOf: resourceURL.appendingPathComponent("celestial.json"))
        let celestial = try JSONDecoder().decode(CelestialCatalog.self, from: celestialData)

        let borderSegments = try loadSegments(from: resourceURL.appendingPathComponent("borders.bin"))
        let timezoneSegments = try loadSegments(from: resourceURL.appendingPathComponent("timezones.bin"))

        let countryMaskData = try zlibDecompress(
            Data(contentsOf: resourceURL.appendingPathComponent("country_mask.bin")),
            expectedBytes: maskWidth * maskHeight
        )
        let tzMaskData = try zlibDecompress(
            Data(contentsOf: resourceURL.appendingPathComponent("timezone_mask.bin")),
            expectedBytes: tzMaskWidth * tzMaskHeight
        )
        let demRaw = try zlibDecompress(
            Data(contentsOf: resourceURL.appendingPathComponent("elevation.bin")),
            expectedBytes: demWidth * demHeight * 2
        )
        let demSamples: [Int16] = demRaw.withUnsafeBytes { buf in
            let ptr = buf.bindMemory(to: Int16.self)
            return ptr.map { Int16(littleEndian: $0) }
        }

        let hitTest = BodyHitTest(
            maskWidth: maskWidth, maskHeight: maskHeight, countryMask: [UInt8](countryMaskData),
            tzMaskWidth: tzMaskWidth, tzMaskHeight: tzMaskHeight, timezoneMask: [UInt8](tzMaskData),
            demWidth: demWidth, demHeight: demHeight, elevationMeters: demSamples
        )

        return AtlasRepository(
            resourceURL: resourceURL,
            countries: countries,
            countryByID: countryByID,
            microstates: microstates,
            stars: celestial.stars,
            constellations: celestial.constellations,
            borderSegments: borderSegments,
            timezoneSegments: timezoneSegments,
            hitTest: hitTest
        )
    }

    public func textureURL(named name: String, ext: String = "jpg") -> URL? {
        // Prevent path traversal by allowing only simple alphanumeric + underscore filenames
        guard !name.isEmpty, name.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "_" }),
              !ext.isEmpty, ext.allSatisfy({ $0.isLetter || $0.isNumber }) else { return nil }
        let url = resourceURL.appendingPathComponent("\(name).\(ext)")
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    public func weatherFallbackPNGData() -> Data? {
        let url = resourceURL.appendingPathComponent("weather_fallback.png")
        return try? Data(contentsOf: url)
    }

    public func nearestCountryByArea(_ areaKm2: Double) -> (country: Country, ratio: Double)? {
        guard areaKm2 > 1, !countries.isEmpty else { return nil }
        let best = countries.min { abs(log(max(1, $0.areaKm2) / areaKm2)) < abs(log(max(1, $1.areaKm2) / areaKm2)) }
        guard let c = best, c.areaKm2 > 0 else { return nil }
        return (c, areaKm2 / c.areaKm2)
    }

    public func formattedUTCOffset(at point: GeoPoint) -> String {
        let offset = hitTest.utcOffsetHours(at: point)
        let sign = offset >= 0 ? "+" : "-"
        let absVal = abs(offset)
        let hours = Int(floor(absVal))
        let mins = Int(((absVal - Double(hours)) * 60.0).rounded())
        return mins == 0 ? "UTC\(sign)\(hours)" : String(format: "UTC%@%d:%02d", sign, hours, mins)
    }

    public static func formatHHMM(referenceDate: Date, offsetSeconds: Int) -> String {
        let secs = Int(floor(referenceDate.timeIntervalSince1970))
        let secInDay = ((secs + offsetSeconds) % 86_400 + 86_400) % 86_400
        return String(format: "%02d:%02d", secInDay / 3600, (secInDay % 3600) / 60)
    }

    public func localTimeString(at point: GeoPoint, referenceDate: Date = .now) -> String {
        let offsetSeconds = Int((hitTest.utcOffsetHours(at: point) * 3600.0).rounded())
        return Self.formatHHMM(referenceDate: referenceDate, offsetSeconds: offsetSeconds)
    }

    // MARK: - Binary Loaders

    private static func loadSegments(from url: URL) throws -> [Float] {
        let data = try Data(contentsOf: url)
        guard data.count >= 4 else {
            throw NSError(domain: "AtlasRepository", code: 2, userInfo: [NSLocalizedDescriptionKey: "Truncated segments file: \(url.lastPathComponent)"])
        }
        let segCount = data.withUnsafeBytes { ptr -> UInt32 in
            UInt32(littleEndian: ptr.loadUnaligned(as: UInt32.self))
        }
        guard segCount <= 500_000 else {
            throw NSError(domain: "AtlasRepository", code: 3, userInfo: [NSLocalizedDescriptionKey: "Invalid segment file header: \(url.lastPathComponent)"])
        }
        let expectedBytes = 4 + Int(segCount) * 16
        guard data.count == expectedBytes else {
            throw NSError(domain: "AtlasRepository", code: 3, userInfo: [NSLocalizedDescriptionKey: "Invalid segment file header: \(url.lastPathComponent)"])
        }
        guard segCount > 0 else { return [] }
        var floats = [Float](repeating: 0, count: Int(segCount) * 4)
        data.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { return }
            let src = base.advanced(by: 4)
            floats.withUnsafeMutableBytes { dst in
                dst.copyMemory(from: UnsafeRawBufferPointer(start: src, count: expectedBytes - 4))
            }
        }
        return floats
    }

    public static func zlibDecompress(_ compressed: Data, expectedBytes: Int) throws -> Data {
        guard !compressed.isEmpty else {
            throw NSError(domain: "AtlasRepository", code: 5, userInfo: [NSLocalizedDescriptionKey: "Empty compressed payload"])
        }
        guard expectedBytes > 0, expectedBytes <= 64 * 1024 * 1024 else {
            throw NSError(domain: "AtlasRepository", code: 4, userInfo: [NSLocalizedDescriptionKey: "Decompression cap exceeded"])
        }
        var dst = Data(count: expectedBytes)
        let written: Int = compressed.withUnsafeBytes { srcPtr in
            dst.withUnsafeMutableBytes { dstPtr in
                guard let srcBase = srcPtr.bindMemory(to: UInt8.self).baseAddress,
                      let dstBase = dstPtr.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                return compression_decode_buffer(
                    dstBase,
                    expectedBytes,
                    srcBase,
                    compressed.count,
                    nil,
                    COMPRESSION_ZLIB
                )
            }
        }
        guard written == expectedBytes else {
            throw NSError(domain: "AtlasRepository", code: 5, userInfo: [NSLocalizedDescriptionKey: "Decompressed size mismatch (\(written) != \(expectedBytes))"])
        }
        return dst
    }
}
