import Foundation
import Compression
import simd

public struct AtlasRepository: Sendable {
    public let resourceURL: URL
    public let countries: [Country]
    public let countryByID: [UInt8: Country]
    public let microstates: [Country]
    public let microstateVectors: [(id: UInt8, vec: SIMD3<Float>)]
    public let stars: [StarRecord]
    public let constellations: [Constellation]
    /// Precomputed unit-sphere segment pairs [a0, b0, a1, b1, ...] matching each constellation.
    public let precomputedConstellations: [(constellation: Constellation, segmentsXYZ: [SIMD3<Float>])]
    /// Precomputed unit-sphere line-pair segments [a0, b0, ...] for illustrated constellation outlines.
    public let constellationArtworkXYZ: [String: [SIMD3<Float>]]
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
        let microstateVectors: [(id: UInt8, vec: SIMD3<Float>)] = microstates.map {
            ($0.id, SphereMath.latLonToUnitXYZ(latDeg: $0.centroidLat, lonDeg: $0.centroidLon))
        }

        let celestialData = try Data(contentsOf: resourceURL.appendingPathComponent("celestial.json"))
        let celestial = try JSONDecoder().decode(CelestialCatalog.self, from: celestialData)
        let precomputedConstellations: [(constellation: Constellation, segmentsXYZ: [SIMD3<Float>])] = celestial.constellations.map { c in
            let segs = c.segments
            var pts: [SIMD3<Float>] = []
            pts.reserveCapacity(segs.count / 2)
            var i = 0
            while i + 3 < segs.count {
                pts.append(SphereMath.raDecToUnitXYZ(raDeg: Double(segs[i]), decDeg: Double(segs[i + 1])))
                pts.append(SphereMath.raDecToUnitXYZ(raDeg: Double(segs[i + 2]), decDeg: Double(segs[i + 3])))
                i += 4
            }
            return (c, pts)
        }

        let constellationArtworkXYZ: [String: [SIMD3<Float>]] = Dictionary(
            uniqueKeysWithValues: celestial.constellations.compactMap { c in
                let pts = ConstellationArtwork.unitSegmentsXYZ(for: c)
                return pts.isEmpty ? nil : (c.id, pts)
            }
        )

        let borderSegments = try loadSegments(from: resourceURL.appendingPathComponent("borders.bin"))
        let timezoneSegments = try loadSegments(from: resourceURL.appendingPathComponent("timezones.bin"))

        let countryMask = try zlibDecompressBytes(
            Data(contentsOf: resourceURL.appendingPathComponent("country_mask.bin")),
            expectedBytes: maskWidth * maskHeight
        )
        let tzMask = try zlibDecompressBytes(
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
            maskWidth: maskWidth, maskHeight: maskHeight, countryMask: countryMask,
            tzMaskWidth: tzMaskWidth, tzMaskHeight: tzMaskHeight, timezoneMask: tzMask,
            demWidth: demWidth, demHeight: demHeight, elevationMeters: demSamples
        )

        return AtlasRepository(
            resourceURL: resourceURL,
            countries: countries,
            countryByID: countryByID,
            microstates: microstates,
            microstateVectors: microstateVectors,
            stars: celestial.stars,
            constellations: celestial.constellations,
            precomputedConstellations: precomputedConstellations,
            constellationArtworkXYZ: constellationArtworkXYZ,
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

    public func landmarkImageURL(id: String) -> URL? {
        // Allow only alphanumeric + hyphen IDs to prevent path traversal
        guard !id.isEmpty, id.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" }) else { return nil }
        let url = resourceURL
            .appendingPathComponent("landmarks", isDirectory: true)
            .appendingPathComponent("\(id).jpg")
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    public func spaceXFlightImageURL(vehicle: SpaceXFlightVehicle) -> URL? {
        let url = resourceURL
            .appendingPathComponent("spacex", isDirectory: true)
            .appendingPathComponent("\(vehicle.rawValue).png")
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    public func weatherFallbackPNGData() -> Data? {
        let url = resourceURL.appendingPathComponent("weather_fallback.png")
        return try? Data(contentsOf: url)
    }

    public func nearestCountryByArea(_ areaKm2: Double) -> (country: Country, ratio: Double)? {
        guard areaKm2.isFinite, areaKm2 > 1, !countries.isEmpty else { return nil }
        let best = countries.min {
            abs(log(max(0.01, $0.areaKm2) / areaKm2)) < abs(log(max(0.01, $1.areaKm2) / areaKm2))
        }
        guard let c = best, c.areaKm2.isFinite, c.areaKm2 > 0 else { return nil }
        return (c, areaKm2 / c.areaKm2)
    }

    public static func formattedUTCOffset(hours offset: Double) -> String {
        guard offset.isFinite else { return "UTC+0" }
        let clamped = max(-14.0, min(14.0, offset))
        let totalMinutes = Int((clamped * 60.0).rounded())
        guard totalMinutes != 0 else { return "UTC+0" }
        let sign = totalMinutes > 0 ? "+" : "-"
        let absMinutes = abs(totalMinutes)
        let hours = absMinutes / 60
        let mins = absMinutes % 60
        return mins == 0 ? "UTC\(sign)\(hours)" : String(format: "UTC%@%d:%02d", sign, hours, mins)
    }

    public func formattedUTCOffset(at point: GeoPoint) -> String {
        Self.formattedUTCOffset(hours: hitTest.utcOffsetHours(at: point))
    }

    public static func formatHHMM(referenceDate: Date, offsetSeconds: Int) -> String {
        let t = referenceDate.timeIntervalSince1970
        guard t.isFinite else { return "00:00" }
        let clampedOffset = max(-86_400, min(86_400, offsetSeconds))
        let secBase = Int((t.truncatingRemainder(dividingBy: 86_400.0)).rounded(.down))
        let secInDay = ((secBase + clampedOffset) % 86_400 + 86_400) % 86_400
        return String(format: "%02d:%02d", secInDay / 3600, (secInDay % 3600) / 60)
    }

    public static func localTimeString(offsetHours offset: Double, referenceDate: Date = .now) -> String {
        guard offset.isFinite else { return formatHHMM(referenceDate: referenceDate, offsetSeconds: 0) }
        let clamped = max(-14.0, min(14.0, offset))
        let offsetSeconds = Int((clamped * 3600.0).rounded())
        return formatHHMM(referenceDate: referenceDate, offsetSeconds: offsetSeconds)
    }

    public func localTimeString(at point: GeoPoint, referenceDate: Date = .now) -> String {
        Self.localTimeString(offsetHours: hitTest.utcOffsetHours(at: point), referenceDate: referenceDate)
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

    private static func validateZlibInputs(_ compressed: Data, expectedBytes: Int) throws {
        guard !compressed.isEmpty else {
            throw NSError(domain: "AtlasRepository", code: 5, userInfo: [NSLocalizedDescriptionKey: "Empty compressed payload"])
        }
        guard expectedBytes > 0, expectedBytes <= 64 * 1024 * 1024 else {
            throw NSError(domain: "AtlasRepository", code: 4, userInfo: [NSLocalizedDescriptionKey: "Decompression cap exceeded"])
        }
    }

    private static func decodeZlib(
        _ compressed: Data,
        expectedBytes: Int,
        capacity: Int,
        into dstBase: UnsafeMutablePointer<UInt8>
    ) throws {
        // Decoding into expectedBytes + 1 detects oversized streams that compression_decode_buffer would otherwise silently truncate.
        let written: Int = compressed.withUnsafeBytes { srcPtr in
            guard let srcBase = srcPtr.bindMemory(to: UInt8.self).baseAddress else { return 0 }
            return compression_decode_buffer(dstBase, capacity, srcBase, compressed.count, nil, COMPRESSION_ZLIB)
        }
        guard written == expectedBytes else {
            throw NSError(domain: "AtlasRepository", code: 5, userInfo: [NSLocalizedDescriptionKey: "Decompressed size mismatch (\(written) != \(expectedBytes))"])
        }
    }

    private static func zlibDecompressBytes(_ compressed: Data, expectedBytes: Int) throws -> [UInt8] {
        try validateZlibInputs(compressed, expectedBytes: expectedBytes)
        let capacity = expectedBytes + 1
        return try [UInt8](unsafeUninitializedCapacity: capacity) { buf, initializedCount in
            guard let base = buf.baseAddress else {
                throw NSError(domain: "AtlasRepository", code: 5, userInfo: [NSLocalizedDescriptionKey: "Buffer allocation failed"])
            }
            try decodeZlib(compressed, expectedBytes: expectedBytes, capacity: capacity, into: base)
            initializedCount = expectedBytes
        }
    }

    public static func zlibDecompress(_ compressed: Data, expectedBytes: Int) throws -> Data {
        try validateZlibInputs(compressed, expectedBytes: expectedBytes)
        let capacity = expectedBytes + 1
        var dst = Data(count: capacity)
        try dst.withUnsafeMutableBytes { dstPtr in
            guard let dstBase = dstPtr.bindMemory(to: UInt8.self).baseAddress else {
                throw NSError(domain: "AtlasRepository", code: 5, userInfo: [NSLocalizedDescriptionKey: "Buffer allocation failed"])
            }
            try decodeZlib(compressed, expectedBytes: expectedBytes, capacity: capacity, into: dstBase)
        }
        dst.count = expectedBytes
        return dst
    }
}
