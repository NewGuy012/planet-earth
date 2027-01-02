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
    /// Precomputed unit-sphere segment pairs [a0, b0, a1, b1, ...] plus bounding cone matching each constellation.
    public let precomputedConstellations: [(constellation: Constellation, segmentsXYZ: [SIMD3<Float>], boundCenter: SIMD3<Float>, boundRadius: Float)]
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

    private final class LoadBox<T>: @unchecked Sendable {
        var result: Result<T, Error>?
    }

    public static func load(from resourceURL: URL) throws -> AtlasRepository {
        let countriesBox = LoadBox<[Country]>()
        let celestialBox = LoadBox<(CelestialCatalog, [(constellation: Constellation, segmentsXYZ: [SIMD3<Float>], boundCenter: SIMD3<Float>, boundRadius: Float)], [String: [SIMD3<Float>]])>()
        let bordersBox = LoadBox<[Float]>()
        let tzSegsBox = LoadBox<[Float]>()
        let countryMaskBox = LoadBox<[UInt8]>()
        let tzMaskBox = LoadBox<[UInt8]>()
        let demBox = LoadBox<[Int16]>()

        DispatchQueue.concurrentPerform(iterations: 7) { idx in
            switch idx {
            case 0:
                countriesBox.result = Result {
                    let data = try Data(contentsOf: resourceURL.appendingPathComponent("countries.json"))
                    return try JSONDecoder().decode([Country].self, from: data)
                }
            case 1:
                celestialBox.result = Result {
                    let data = try Data(contentsOf: resourceURL.appendingPathComponent("celestial.json"))
                    let celestial = try JSONDecoder().decode(CelestialCatalog.self, from: data)
                    var artwork: [String: [SIMD3<Float>]] = [:]
                    let precomputed: [(constellation: Constellation, segmentsXYZ: [SIMD3<Float>], boundCenter: SIMD3<Float>, boundRadius: Float)] = celestial.constellations.map { c in
                        let segs = c.segments
                        var pts: [SIMD3<Float>] = []
                        pts.reserveCapacity(segs.count / 2)
                        var i = 0
                        while i + 3 < segs.count {
                            pts.append(SphereMath.raDecToUnitXYZ(raDeg: Double(segs[i]), decDeg: Double(segs[i + 1])))
                            pts.append(SphereMath.raDecToUnitXYZ(raDeg: Double(segs[i + 2]), decDeg: Double(segs[i + 3])))
                            i += 4
                        }
                        let center = SphereMath.raDecToUnitXYZ(raDeg: Double(c.centroidRA), decDeg: Double(c.centroidDec))
                        var minDot: Float = 1.0
                        for p in pts { minDot = min(minDot, simd_dot(center, p)) }
                        let boundRadius = acos(max(-1.0, min(1.0, minDot)))
                        let artPts = ConstellationArtwork.unitSegmentsXYZ(for: c, center: center, pointsXYZ: pts)
                        if !artPts.isEmpty { artwork[c.id] = artPts }
                        return (c, pts, center, boundRadius)
                    }
                    return (celestial, precomputed, artwork)
                }
            case 2:
                bordersBox.result = Result { try loadSegments(from: resourceURL.appendingPathComponent("borders.bin")) }
            case 3:
                tzSegsBox.result = Result { try loadSegments(from: resourceURL.appendingPathComponent("timezones.bin")) }
            case 4:
                countryMaskBox.result = Result {
                    try zlibDecompressBytes(
                        Data(contentsOf: resourceURL.appendingPathComponent("country_mask.bin")),
                        expectedBytes: maskWidth * maskHeight
                    )
                }
            case 5:
                tzMaskBox.result = Result {
                    try zlibDecompressBytes(
                        Data(contentsOf: resourceURL.appendingPathComponent("timezone_mask.bin")),
                        expectedBytes: tzMaskWidth * tzMaskHeight
                    )
                }
            default:
                demBox.result = Result {
                    let compressed = try Data(contentsOf: resourceURL.appendingPathComponent("elevation.bin"))
                    let sampleCount = demWidth * demHeight
                    let expectedBytes = sampleCount * 2
                    try validateZlibInputs(compressed, expectedBytes: expectedBytes)
                    // Allocate sampleCount + 1 Int16s (>= expectedBytes + 1 bytes) to avoid an intermediate Data copy.
                    return try [Int16](unsafeUninitializedCapacity: sampleCount + 1) { buf, initializedCount in
                        guard let base = buf.baseAddress else {
                            throw NSError(domain: "AtlasRepository", code: 5, userInfo: [NSLocalizedDescriptionKey: "Buffer allocation failed"])
                        }
                        try base.withMemoryRebound(to: UInt8.self, capacity: (sampleCount + 1) * 2) { rawBase in
                            try decodeZlib(compressed, expectedBytes: expectedBytes, capacity: expectedBytes + 1, into: rawBase)
                        }
                        #if _endian(big)
                        for i in 0..<sampleCount { buf[i] = Int16(littleEndian: buf[i]) }
                        #endif
                        initializedCount = sampleCount
                    }
                }
            }
        }

        let countries = try countriesBox.result!.get()
        let countryByID = Dictionary(uniqueKeysWithValues: countries.map { ($0.id, $0) })
        let microstates = countries.filter(\.isMicrostate)
        let microstateVectors: [(id: UInt8, vec: SIMD3<Float>)] = microstates.map {
            ($0.id, SphereMath.latLonToUnitXYZ(latDeg: $0.centroidLat, lonDeg: $0.centroidLon))
        }
        let (celestial, precomputedConstellations, constellationArtworkXYZ) = try celestialBox.result!.get()
        let borderSegments = try bordersBox.result!.get()
        let timezoneSegments = try tzSegsBox.result!.get()
        let countryMask = try countryMaskBox.result!.get()
        let tzMask = try tzMaskBox.result!.get()
        let demSamples = try demBox.result!.get()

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

    // MARK: - Binary Loaders

    private static func loadSegments(from url: URL) throws -> [Float] {
        let raw = try Data(contentsOf: url)
        let data: Data
        // "ZSEG" + UInt32 LE expectedBytes + zlib stream; raw segment counts are capped at 500_000 so magic never collides.
        if raw.count >= 8, raw.starts(with: [0x5A, 0x53, 0x45, 0x47]) {
            let expectedBytes = raw.withUnsafeBytes { ptr -> Int in
                Int(UInt32(littleEndian: ptr.loadUnaligned(fromByteOffset: 4, as: UInt32.self)))
            }
            guard expectedBytes >= 4, (expectedBytes - 4) % 16 == 0 else {
                throw NSError(domain: "AtlasRepository", code: 3, userInfo: [NSLocalizedDescriptionKey: "Invalid compressed segment header: \(url.lastPathComponent)"])
            }
            data = try zlibDecompress(raw.subdata(in: 8..<raw.count), expectedBytes: expectedBytes)
        } else {
            data = raw
        }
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
        let floatCount = Int(segCount) * 4
        let payloadBytes = expectedBytes - 4
        return [Float](unsafeUninitializedCapacity: floatCount) { dstBuf, initializedCount in
            data.withUnsafeBytes { raw in
                guard let base = raw.baseAddress, let dstBase = dstBuf.baseAddress else {
                    initializedCount = 0
                    return
                }
                UnsafeMutableRawBufferPointer(start: dstBase, count: payloadBytes)
                    .copyMemory(from: UnsafeRawBufferPointer(start: base.advanced(by: 4), count: payloadBytes))
                initializedCount = floatCount
            }
        }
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
