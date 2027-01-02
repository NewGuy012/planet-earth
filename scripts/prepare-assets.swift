#!/usr/bin/env swift
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import Compression
import CryptoKit

// MARK: - Paths

let rootURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let tmpDir = rootURL.appendingPathComponent(".tmp-assets", isDirectory: true)
let outDir = rootURL.appendingPathComponent("Sources/AtlasCore/Resources", isDirectory: true)
let packagingDir = rootURL.appendingPathComponent("Packaging", isDirectory: true)

let fm = FileManager.default
try fm.createDirectory(at: tmpDir, withIntermediateDirectories: true)
try fm.createDirectory(at: outDir, withIntermediateDirectories: true)
try fm.createDirectory(at: packagingDir, withIntermediateDirectories: true)

// MARK: - Helpers

func log(_ msg: String) {
    print("[prepare-assets] \(msg)")
    fflush(stdout)
}

// Pinned upstream GitHub commits for reproducible asset builds.
let naturalEarthCommit = "ca96624a56bd078437bca8184e78163e5039ad19"
let mledozeCommit = "195e79e85832b22213ccc6dac4bc330c30ca2bf9"
let d3CelestialCommit = "7e720a3de062059d4c5400a379146a601d9010e0"

let allowedAssetHosts: Set<String> = [
    "gibs.earthdata.nasa.gov",
    "trek.nasa.gov",
    "www.solarsystemscope.com",
    "s3.amazonaws.com",
    "raw.githubusercontent.com"
]
let maxAssetDownloadBytes = 64 * 1024 * 1024

func isAllowedAssetURL(_ url: URL) -> Bool {
    guard url.scheme?.lowercased() == "https",
          url.user == nil, url.password == nil,
          let host = url.host?.lowercased(),
          allowedAssetHosts.contains(host) else { return false }
    return url.port == nil || url.port == 443
}

final class AssetRedirectGuard: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        if let url = request.url, isAllowedAssetURL(url) {
            completionHandler(request)
        } else {
            task.cancel()
            completionHandler(nil)
        }
    }
}

let assetSession: URLSession = {
    let cfg = URLSessionConfiguration.ephemeral
    cfg.timeoutIntervalForRequest = 45
    cfg.timeoutIntervalForResource = 120
    return URLSession(configuration: cfg, delegate: AssetRedirectGuard(), delegateQueue: nil)
}()

func fetchData(from urlString: String, cacheName: String, userAgent: String = "PlanetEarthAtlasBuilder/1.0.2") throws -> Data {
    let cacheURL = tmpDir.appendingPathComponent(cacheName)
    if fm.fileExists(atPath: cacheURL.path),
       let existing = try? Data(contentsOf: cacheURL),
       existing.count > 100 {
        return existing
    }
    guard let url = URL(string: urlString), isAllowedAssetURL(url) else {
        throw NSError(domain: "AssetBuilder", code: 1, userInfo: [NSLocalizedDescriptionKey: "Disallowed HTTPS URL: \(urlString)"])
    }
    var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 45)
    req.setValue(userAgent, forHTTPHeaderField: "User-Agent")

    let sem = DispatchSemaphore(value: 0)
    var resultData: Data?
    var resultError: Error?
    var statusCode = 0
    var expectedBytes: Int64 = -1
    assetSession.dataTask(with: req) { data, resp, err in
        if let http = resp as? HTTPURLResponse {
            statusCode = http.statusCode
            expectedBytes = http.expectedContentLength
        }
        resultData = data
        resultError = err
        sem.signal()
    }.resume()
    sem.wait()

    if let err = resultError { throw err }
    guard (200...299).contains(statusCode),
          expectedBytes <= Int64(maxAssetDownloadBytes),
          let data = resultData, !data.isEmpty, data.count <= maxAssetDownloadBytes else {
        throw NSError(domain: "AssetBuilder", code: statusCode, userInfo: [NSLocalizedDescriptionKey: "HTTP \(statusCode) or oversized payload fetching \(urlString)"])
    }
    try data.write(to: cacheURL, options: .atomic)
    return data
}

func decodeCGImage(from data: Data) throws -> CGImage {
    guard let src = CGImageSourceCreateWithData(data as CFData, nil),
          let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
        throw NSError(domain: "AssetBuilder", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to decode image data (\(data.count) bytes)"])
    }
    return img
}

func writeJPEG(_ image: CGImage, to url: URL, quality: CGFloat = 0.80) throws {
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else {
        throw NSError(domain: "AssetBuilder", code: 3, userInfo: [NSLocalizedDescriptionKey: "Failed to create JPEG dest: \(url.lastPathComponent)"])
    }
    CGImageDestinationAddImage(dest, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
    guard CGImageDestinationFinalize(dest) else {
        throw NSError(domain: "AssetBuilder", code: 4, userInfo: [NSLocalizedDescriptionKey: "Failed to finalize JPEG: \(url.lastPathComponent)"])
    }
}

func writePNG(_ image: CGImage, to url: URL) throws {
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        throw NSError(domain: "AssetBuilder", code: 5, userInfo: [NSLocalizedDescriptionKey: "Failed to create PNG dest"])
    }
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else {
        throw NSError(domain: "AssetBuilder", code: 6, userInfo: [NSLocalizedDescriptionKey: "Failed to finalize PNG"])
    }
}

func zlibCompress(_ data: Data) throws -> Data {
    guard !data.isEmpty else {
        throw NSError(domain: "AssetBuilder", code: 7, userInfo: [NSLocalizedDescriptionKey: "Cannot compress empty payload"])
    }
    let dstCapacity = data.count + (data.count / 16) + 1024
    var dst = Data(count: dstCapacity)
    let written: Int = data.withUnsafeBytes { srcPtr in
        dst.withUnsafeMutableBytes { dstPtr in
            guard let dstBase = dstPtr.bindMemory(to: UInt8.self).baseAddress,
                  let srcBase = srcPtr.bindMemory(to: UInt8.self).baseAddress else { return 0 }
            return compression_encode_buffer(
                dstBase,
                dstCapacity,
                srcBase,
                data.count,
                nil,
                COMPRESSION_ZLIB
            )
        }
    }
    guard written > 0 else {
        throw NSError(domain: "AssetBuilder", code: 7, userInfo: [NSLocalizedDescriptionKey: "zlib compression failed"])
    }
    dst.count = written
    return dst
}

func makeRGBContext(width: Int, height: Int) throws -> CGContext {
    guard let ctx = CGContext(
        data: nil, width: width, height: height,
        bitsPerComponent: 8, bytesPerRow: width * 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
    ) else {
        throw NSError(domain: "AssetBuilder", code: 8, userInfo: [NSLocalizedDescriptionKey: "Failed to create RGB CGContext"])
    }
    return ctx
}

func resizeImage(_ image: CGImage, width: Int, height: Int) throws -> CGImage {
    let ctx = try makeRGBContext(width: width, height: height)
    ctx.interpolationQuality = .high
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    guard let out = ctx.makeImage() else {
        throw NSError(domain: "AssetBuilder", code: 9, userInfo: [NSLocalizedDescriptionKey: "Failed to render resized image"])
    }
    return out
}

func stitchTrekLayer(layerPath: String, cachePrefix: String, cols: Int = 8, rows: Int = 4, zoom: Int = 2) throws -> CGImage {
    let tileSize = 256
    let ctx = try makeRGBContext(width: cols * tileSize, height: rows * tileSize)
    for r in 0..<rows {
        for c in 0..<cols {
            let urlStr = "https://trek.nasa.gov/tiles/\(layerPath)/1.0.0/default/default028mm/\(zoom)/\(r)/\(c).jpg"
            let tileData = try fetchData(from: urlStr, cacheName: "\(cachePrefix)_z\(zoom)_\(r)_\(c).jpg")
            let tile = try decodeCGImage(from: tileData)
            // CoreGraphics origin is bottom-left; WMTS row 0 is top (north)
            let y = (rows - 1 - r) * tileSize
            ctx.draw(tile, in: CGRect(x: c * tileSize, y: y, width: tileSize, height: tileSize))
        }
    }
    guard let stitched = ctx.makeImage() else {
        throw NSError(domain: "AssetBuilder", code: 10, userInfo: [NSLocalizedDescriptionKey: "Failed stitching \(cachePrefix)"])
    }
    return stitched
}

// MARK: - 1. Earth 4K Imagery (NASA GIBS Public Domain)

func buildEarthTextures() throws {
    log("Fetching Earth 4K textures from NASA GIBS...")
    let gibsBase = "https://gibs.earthdata.nasa.gov/wms/epsg4326/best/wms.cgi?SERVICE=WMS&VERSION=1.3.0&REQUEST=GetMap&STYLES=&CRS=EPSG:4326&BBOX=-90,-180,90,180"

    let dayOut = outDir.appendingPathComponent("earth_day.jpg")
    if !fm.fileExists(atPath: dayOut.path) {
        let dayData = try fetchData(from: "\(gibsBase)&LAYERS=BlueMarble_NextGeneration&WIDTH=4096&HEIGHT=2048&FORMAT=image/jpeg", cacheName: "gibs_earth_day.jpg")
        try writeJPEG(try decodeCGImage(from: dayData), to: dayOut, quality: 0.78)
    }

    let nightOut = outDir.appendingPathComponent("earth_night.jpg")
    if !fm.fileExists(atPath: nightOut.path) {
        let nightData = try fetchData(from: "\(gibsBase)&LAYERS=VIIRS_Black_Marble&WIDTH=4096&HEIGHT=2048&FORMAT=image/jpeg", cacheName: "gibs_earth_night.jpg")
        try writeJPEG(try decodeCGImage(from: nightData), to: nightOut, quality: 0.76)
    }

    let terrainOut = outDir.appendingPathComponent("earth_terrain.jpg")
    if !fm.fileExists(atPath: terrainOut.path) {
        let bathData = try fetchData(from: "\(gibsBase)&LAYERS=BlueMarble_ShadedRelief_Bathymetry&WIDTH=4096&HEIGHT=2048&FORMAT=image/jpeg", cacheName: "gibs_earth_bath.jpg")
        let asterData = try fetchData(from: "\(gibsBase)&LAYERS=ASTER_GDEM_Color_Shaded_Relief&WIDTH=4096&HEIGHT=2048&FORMAT=image/png&TRANSPARENT=TRUE", cacheName: "gibs_earth_aster.png")
        let bathImg = try decodeCGImage(from: bathData)
        let asterImg = try decodeCGImage(from: asterData)
        let ctx = try makeRGBContext(width: 4096, height: 2048)
        let rect = CGRect(x: 0, y: 0, width: 4096, height: 2048)
        ctx.draw(bathImg, in: rect)
        ctx.setAlpha(0.55)
        ctx.draw(asterImg, in: rect)
        ctx.setAlpha(1.0)
        guard let merged = ctx.makeImage() else {
            throw NSError(domain: "AssetBuilder", code: 11, userInfo: [NSLocalizedDescriptionKey: "Failed compositing earth_terrain"])
        }
        try writeJPEG(merged, to: terrainOut, quality: 0.76)
    }

    let weatherOut = outDir.appendingPathComponent("weather_fallback.png")
    if !fm.fileExists(atPath: weatherOut.path) {
        let wData = try fetchData(from: "\(gibsBase)&LAYERS=IMERG_Precipitation_Rate&WIDTH=2048&HEIGHT=1024&FORMAT=image/png&TRANSPARENT=TRUE", cacheName: "gibs_weather_imerg.png")
        // Verify PNG decode
        _ = try decodeCGImage(from: wData)
        try wData.write(to: weatherOut, options: .atomic)
    }
    log("Earth 4K textures ready.")
}

// MARK: - 2. Solar System Textures (NASA Treks + Solar System Scope)

func buildSolarSystemTextures() throws {
    log("Building NASA Trek textures (Mars, Moon, Mercury)...")
    let trekJobs: [(out: String, path: String, prefix: String, quality: CGFloat)] = [
        ("mars_day.jpg", "Mars/EQ/Mars_Viking_MDIM21_ClrMosaic_global_232m", "mars_viking", 0.76),
        ("mars_terrain.jpg", "Mars/EQ/Mars_MGS_MOLA_ClrShade_merge_global_463m", "mars_mola", 0.74),
        ("moon_day.jpg", "Moon/EQ/LRO_WAC_Mosaic_Global_303ppd_v02", "moon_lro", 0.76),
        ("mercury_day.jpg", "Mercury/EQ/Mercury_MESSENGER_MDIS_Basemap_EnhancedColor_Mosaic_Global_665m", "mercury_mdis", 0.76)
    ]
    for job in trekJobs {
        let url = outDir.appendingPathComponent(job.out)
        if !fm.fileExists(atPath: url.path) {
            let img = try stitchTrekLayer(layerPath: job.path, cachePrefix: job.prefix)
            try writeJPEG(img, to: url, quality: job.quality)
            log("  stitched \(job.out)")
        }
    }

    log("Fetching Solar System Scope 2K textures (CC BY 4.0)...")
    let sssJobs: [(out: String, file: String)] = [
        ("sun_day.jpg", "2k_sun.jpg"),
        ("venus_day.jpg", "2k_venus_atmosphere.jpg"),
        ("jupiter_day.jpg", "2k_jupiter.jpg"),
        ("saturn_day.jpg", "2k_saturn.jpg"),
        ("uranus_day.jpg", "2k_uranus.jpg"),
        ("neptune_day.jpg", "2k_neptune.jpg")
    ]
    for job in sssJobs {
        let url = outDir.appendingPathComponent(job.out)
        if !fm.fileExists(atPath: url.path) {
            let data = try fetchData(from: "https://www.solarsystemscope.com/textures/download/\(job.file)", cacheName: job.file)
            let img = try decodeCGImage(from: data)
            let resized = try resizeImage(img, width: 1024, height: 512)
            try writeJPEG(resized, to: url, quality: 0.78)
            log("  saved \(job.out)")
        }
    }
    log("Solar system textures ready.")
}

// MARK: - 3. Offline Global Elevation DEM (1024x512 Int16 from AWS Mapzen Terrarium z=2)

func buildElevationDEM() throws {
    let demOut = outDir.appendingPathComponent("elevation.bin")
    if fm.fileExists(atPath: demOut.path) { return }
    log("Building offline 1024x512 elevation.bin from Mapzen Terrarium DEM...")

    let gridTiles = 4 // z=2 -> 4x4 Web Mercator tiles = 1024x1024
    let tileSize = 256
    let mercW = gridTiles * tileSize
    let mercH = gridTiles * tileSize
    var rgba = [UInt8](repeating: 0, count: mercW * mercH * 4)

    guard let ctx = CGContext(
        data: &rgba, width: mercW, height: mercH,
        bitsPerComponent: 8, bytesPerRow: mercW * 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
    ) else {
        throw NSError(domain: "AssetBuilder", code: 20, userInfo: [NSLocalizedDescriptionKey: "Failed DEM CGContext"])
    }

    for ty in 0..<gridTiles {
        for tx in 0..<gridTiles {
            let data = try fetchData(
                from: "https://s3.amazonaws.com/elevation-tiles-prod/terrarium/2/\(tx)/\(ty).png",
                cacheName: "terrarium_z2_\(tx)_\(ty).png"
            )
            let img = try decodeCGImage(from: data)
            ctx.draw(img, in: CGRect(x: tx * tileSize, y: (gridTiles - 1 - ty) * tileSize, width: tileSize, height: tileSize))
        }
    }

    // Resample Web Mercator into equirectangular 1024x512 Int16 (row 0 = +90N, row 511 = -90S)
    let outW = 1024
    let outH = 512
    var samples = [Int16](repeating: 0, count: outW * outH)
    for row in 0..<outH {
        let latDeg = 90.0 - (Double(row) + 0.5) * (180.0 / Double(outH))
        let clampedLat = max(-85.0511, min(85.0511, latDeg))
        let latRad = clampedLat * .pi / 180.0
        let mercNormY = (1.0 - log(tan(latRad) + 1.0 / cos(latRad)) / .pi) * 0.5
        let srcY = max(0, min(mercH - 1, Int(mercNormY * Double(mercH))))
        for col in 0..<outW {
            let srcX = max(0, min(mercW - 1, Int((Double(col) + 0.5) / Double(outW) * Double(mercW))))
            let idx = (srcY * mercW + srcX) * 4
            let r = Double(rgba[idx])
            let g = Double(rgba[idx + 1])
            let b = Double(rgba[idx + 2])
            let meters = (r * 256.0 + g + b / 256.0) - 32768.0
            let clamped = max(-11000.0, min(9000.0, meters))
            samples[row * outW + col] = Int16(clamped.rounded()).littleEndian
        }
    }
    let raw = samples.withUnsafeBytes { Data($0) }
    let compressed = try zlibCompress(raw)
    try compressed.write(to: demOut, options: .atomic)
    log("elevation.bin ready (\(compressed.count / 1024) KB compressed).")
}

// MARK: - 4. GeoJSON Geometry Helpers

struct GeoRing {
    let points: [(lon: Double, lat: Double)]
}

func extractPolygons(from geometry: [String: Any]) -> [[GeoRing]] {
    guard let type = geometry["type"] as? String else { return [] }
    func parseRing(_ arr: Any) -> GeoRing? {
        guard let coords = arr as? [[Any]] else { return nil }
        var pts: [(Double, Double)] = []
        pts.reserveCapacity(coords.count)
        for pair in coords {
            if pair.count >= 2,
               let lon = (pair[0] as? NSNumber)?.doubleValue,
               let lat = (pair[1] as? NSNumber)?.doubleValue {
                pts.append((lon, lat))
            }
        }
        return pts.count >= 3 ? GeoRing(points: pts) : nil
    }
    if type == "Polygon", let ringsArr = geometry["coordinates"] as? [Any] {
        let rings = ringsArr.compactMap(parseRing)
        return rings.isEmpty ? [] : [rings]
    } else if type == "MultiPolygon", let polysArr = geometry["coordinates"] as? [[Any]] {
        return polysArr.compactMap { ringsArr in
            let rings = ringsArr.compactMap(parseRing)
            return rings.isEmpty ? nil : rings
        }
    }
    return []
}

func appendSegments(from rings: [GeoRing], into segments: inout [Float], minStepDeg: Double = 0.0) {
    for ring in rings {
        let pts = ring.points
        guard pts.count >= 2 else { continue }
        var last = pts[0]
        for i in 1..<pts.count {
            let cur = pts[i]
            let dLon = cur.lon - last.lon
            let dLat = cur.lat - last.lat
            // Skip antimeridian seam jumps so 2D projections never streak horizontally
            if abs(dLon) > 180.0 {
                last = cur
                continue
            }
            if minStepDeg > 0 && i < pts.count - 1 && (abs(dLon) + abs(dLat)) < minStepDeg {
                continue
            }
            segments.append(Float(last.lat))
            segments.append(Float(last.lon))
            segments.append(Float(cur.lat))
            segments.append(Float(cur.lon))
            last = cur
        }
    }
}

func writeSegmentsBinary(_ segments: [Float], to url: URL) throws {
    let segCount = UInt32(segments.count / 4)
    var raw = Data(capacity: 4 + segments.count * 4)
    var leCount = segCount.littleEndian
    raw.append(contentsOf: withUnsafeBytes(of: &leCount) { Array($0) })
    segments.withUnsafeBytes { raw.append(contentsOf: $0) }
    let compressed = try zlibCompress(raw)
    var out = Data(capacity: 8 + compressed.count)
    out.append(contentsOf: [0x5A, 0x53, 0x45, 0x47]) // "ZSEG"
    var leExpected = UInt32(raw.count).littleEndian
    out.append(contentsOf: withUnsafeBytes(of: &leExpected) { Array($0) })
    out.append(compressed)
    try out.write(to: url, options: .atomic)
}

func drawPolygon(in ctx: CGContext, rings: [GeoRing], width: Int, height: Int, grayValue: UInt8) {
    guard let outer = rings.first, outer.points.count >= 3 else { return }
    let g = CGFloat(grayValue) / 255.0
    ctx.setFillColor(gray: g, alpha: 1.0)
    // Shift polygons crossing the antimeridian smoothly so islands like Fiji/Russia draw on both sides
    let path = CGMutablePath()
    for ring in rings {
        let pts = ring.points
        guard pts.count >= 3 else { continue }
        // Split longitudes only if a ring jumps >180 deg across the date line
        var unwrapped: [(x: CGFloat, y: CGFloat)] = []
        var prevLon = pts[0].lon
        var offset = 0.0
        for (i, p) in pts.enumerated() {
            if i > 0 {
                let diff = p.lon - prevLon
                if diff > 180.0 { offset -= 360.0 }
                else if diff < -180.0 { offset += 360.0 }
            }
            prevLon = p.lon
            let lonU = p.lon + offset
            let x = CGFloat((lonU + 180.0) / 360.0 * Double(width))
            // CGContext origin is bottom-left: lat +90 is top (y = height), lat -90 is bottom (y = 0)
            let y = CGFloat((p.lat + 90.0) / 180.0 * Double(height))
            unwrapped.append((x, y))
        }
        let minX = unwrapped.map(\.x).min() ?? 0
        let maxX = unwrapped.map(\.x).max() ?? 0
        let shifts: [CGFloat]
        if minX < 0 { shifts = [0, CGFloat(width)] }
        else if maxX > CGFloat(width) { shifts = [0, -CGFloat(width)] }
        else { shifts = [0] }
        for dx in shifts {
            path.move(to: CGPoint(x: unwrapped[0].x + dx, y: unwrapped[0].y))
            for idx in 1..<unwrapped.count {
                path.addLine(to: CGPoint(x: unwrapped[idx].x + dx, y: unwrapped[idx].y))
            }
            path.closeSubpath()
        }
    }
    ctx.addPath(path)
    ctx.fillPath(using: .evenOdd)
}

// MARK: - 5. Countries JSON, Borders Binary & Country Mask (1:50m Natural Earth + mledoze)

struct CountryRecord: Codable {
    let id: UInt8
    let isoA3: String
    let name: String
    let officialName: String
    let acceptedAliases: [String]
    let capital: String
    let capitalLat: Double
    let capitalLon: Double
    let centroidLat: Double
    let centroidLon: Double
    let region: String
    let subregion: String
    let population: Int64
    let areaKm2: Double
    let languages: [String]
    let currency: String
    let timezoneIdentifier: String
    let flagEmoji: String
    let summary: String
    let clues: [String]
    let isMicrostate: Bool
    let boundingSpanDeg: Double
}

func makeCountryClues(
    name: String,
    region: String,
    subregion: String,
    capital: String,
    population: Int64,
    areaKm2: Double,
    languages: [String],
    currency: String,
    landlocked: Bool,
    bordersCount: Int,
    flag: String
) -> (summary: String, clues: [String]) {
    let areaStr: String
    if areaKm2 >= 1_000_000 {
        areaStr = String(format: "%.2f million km²", areaKm2 / 1_000_000.0)
    } else if areaKm2 < 10.0 {
        areaStr = String(format: "%.2f km²", areaKm2)
    } else {
        areaStr = String(format: "%.0f km²", areaKm2)
    }
    let popStr = population >= 1_000_000
        ? String(format: "%.1f million", Double(population) / 1_000_000.0)
        : (population >= 1_000 ? String(format: "%.0f thousand", Double(population) / 1_000.0) : "\(population)")
    let geoWord = landlocked ? "landlocked" : "coastal"
    let langStr = languages.prefix(2).joined(separator: " and ")
    let borderNote = bordersCount == 0
        ? "It has no land borders."
        : "It shares land borders with \(bordersCount) neighboring \(bordersCount == 1 ? "country" : "countries")."
    let sub = subregion.isEmpty ? region : subregion
    let summary = "\(name) is a \(geoWord) sovereign state in \(sub) with its capital at \(capital). Covering \(areaStr) and home to roughly \(popStr) people, it uses the \(currency)."
    let c1 = "Located in \(sub) (\(region)); it is a \(geoWord) nation. \(borderNote)"
    let c2 = "Covers roughly \(areaStr) with a population around \(popStr)."
    let c3 = "Primary language\(languages.count > 1 ? "s" : ""): \(langStr.isEmpty ? "N/A" : langStr). Currency: \(currency)."
    let c4 = "Capital city: \(capital). Flag: \(flag)"
    return (summary, [c1, c2, c3, c4])
}

func timezoneForLon(_ lon: Double, isoA2: String) -> String {
    let overrides: [String: String] = [
        "US": "America/New_York", "CA": "America/Toronto", "RU": "Europe/Moscow",
        "CN": "Asia/Shanghai", "IN": "Asia/Kolkata", "AU": "Australia/Sydney",
        "BR": "America/Sao_Paulo", "GB": "Europe/London", "FR": "Europe/Paris",
        "DE": "Europe/Berlin", "JP": "Asia/Tokyo", "KR": "Asia/Seoul",
        "EG": "Africa/Cairo", "ZA": "Africa/Johannesburg", "MX": "America/Mexico_City",
        "AR": "America/Argentina/Buenos_Aires", "ID": "Asia/Jakarta", "NP": "Asia/Kathmandu",
        "NZ": "Pacific/Auckland", "IR": "Asia/Tehran", "MM": "Asia/Yangon",
        "AF": "Asia/Kabul", "VE": "America/Caracas", "IS": "Atlantic/Reykjavik",
        "MC": "Europe/Monaco", "AD": "Europe/Andorra"
    ]
    if let hit = overrides[isoA2] { return hit }
    let hours = max(-12, min(14, Int((lon / 15.0).rounded())))
    return TimeZone(secondsFromGMT: hours * 3600)?.identifier ?? "UTC"
}

func buildCountriesAndBorders() throws {
    let cOut = outDir.appendingPathComponent("countries.json")
    let bOut = outDir.appendingPathComponent("borders.bin")
    let mOut = outDir.appendingPathComponent("country_mask.bin")
    if fm.fileExists(atPath: cOut.path), fm.fileExists(atPath: bOut.path), fm.fileExists(atPath: mOut.path) {
        log("Countries, borders, and mask already built.")
        return
    }
    log("Building countries.json, borders.bin, and 4K country_mask.bin...")

    let neData = try fetchData(
        from: "https://raw.githubusercontent.com/nvkelso/natural-earth-vector/\(naturalEarthCommit)/geojson/ne_50m_admin_0_countries.geojson",
        cacheName: "ne_50m.geojson"
    )
    let placesData = try fetchData(
        from: "https://raw.githubusercontent.com/nvkelso/natural-earth-vector/\(naturalEarthCommit)/geojson/ne_50m_populated_places_simple.geojson",
        cacheName: "ne_50m_populated_places.geojson"
    )
    let mlData = try fetchData(
        from: "https://raw.githubusercontent.com/mledoze/countries/\(mledozeCommit)/countries.json",
        cacheName: "mledoze.json"
    )

    guard let neObj = try JSONSerialization.jsonObject(with: neData) as? [String: Any],
          let neFeatures = neObj["features"] as? [[String: Any]],
          let placesObj = try JSONSerialization.jsonObject(with: placesData) as? [String: Any],
          let placeFeatures = placesObj["features"] as? [[String: Any]],
          let mlArray = try JSONSerialization.jsonObject(with: mlData) as? [[String: Any]] else {
        throw NSError(domain: "AssetBuilder", code: 30, userInfo: [NSLocalizedDescriptionKey: "Invalid GeoJSON/mledoze JSON"])
    }

    // Index Public Domain Natural Earth populated places by ISO3 for real capital coordinates
    let posixLocale = Locale(identifier: "en_US_POSIX")
    func foldName(_ s: String) -> String {
        s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: posixLocale).trimmingCharacters(in: .whitespacesAndNewlines)
    }
    var placesByISO: [String: [(rank: Int, lat: Double, lon: Double, name: String, ascii: String)]] = [:]
    for feat in placeFeatures {
        guard let props = feat["properties"] as? [String: Any],
              let geom = feat["geometry"] as? [String: Any],
              let coords = geom["coordinates"] as? [NSNumber], coords.count >= 2 else { continue }
        let lon = coords[0].doubleValue, lat = coords[1].doubleValue
        let fc = props["featurecla"] as? String ?? ""
        let isCap = ((props["adm0cap"] as? NSNumber)?.intValue == 1) || fc.contains("Admin-0 capital")
        let rank = fc == "Admin-0 capital" ? 0 : (isCap ? 1 : 2)
        let nm = foldName(props["name"] as? String ?? "")
        let nma = foldName(props["nameascii"] as? String ?? "")
        let iso = ((props["adm0_a3"] as? String) ?? (props["sov_a3"] as? String) ?? "").uppercased()
        let sov = (props["sov_a3"] as? String ?? "").uppercased()
        if !iso.isEmpty { placesByISO[iso, default: []].append((rank, lat, lon, nm, nma)) }
        if !sov.isEmpty && sov != iso { placesByISO[sov, default: []].append((rank, lat, lon, nm, nma)) }
    }

    // Build Natural Earth lookup by ISO_A3_EH / ISO_A3 / ADM0_A3
    var neByISO: [String: (props: [String: Any], polys: [[GeoRing]])] = [:]
    var allBorderSegments: [Float] = []
    allBorderSegments.reserveCapacity(180_000)

    for feat in neFeatures {
        guard let props = feat["properties"] as? [String: Any],
              let geom = feat["geometry"] as? [String: Any] else { continue }
        let polys = extractPolygons(from: geom)
        // Collect world borders for all landmass features (excluding Antarctica polar box edges if desired, keep Antarctica coastline clean)
        for poly in polys {
            appendSegments(from: poly, into: &allBorderSegments, minStepDeg: 0.04)
        }
        let keys = ["ISO_A3_EH", "ISO_A3", "ADM0_A3"]
        for k in keys {
            if let code = props[k] as? String, !code.isEmpty, code != "-99" {
                if neByISO[code] == nil { neByISO[code] = (props, polys) }
            }
        }
    }

    // Filter exact 195 UN sovereign member + observer states (independent + PSE + VAT)
    let sovereign = mlArray
        .filter { dict in
            let iso3 = dict["cca3"] as? String ?? ""
            let indep = dict["independent"] as? Bool ?? false
            return indep || iso3 == "PSE" || iso3 == "VAT"
        }
        .sorted {
            let a = ($0["name"] as? [String: Any])?["common"] as? String ?? ""
            let b = ($1["name"] as? [String: Any])?["common"] as? String ?? ""
            return a < b
        }

    guard sovereign.count <= 250 else {
        throw NSError(domain: "AssetBuilder", code: 31, userInfo: [NSLocalizedDescriptionKey: "Too many countries (\(sovereign.count)) for UInt8 mask"])
    }

    // 4096x2048 non-antialiased 8-bit grayscale ID mask (0 = ocean, 1...N = country id)
    let maskW = 4096
    let maskH = 2048
    guard let maskCtx = CGContext(
        data: nil, width: maskW, height: maskH,
        bitsPerComponent: 8, bytesPerRow: maskW,
        space: CGColorSpaceCreateDeviceGray(),
        bitmapInfo: CGImageAlphaInfo.none.rawValue
    ) else {
        throw NSError(domain: "AssetBuilder", code: 32, userInfo: [NSLocalizedDescriptionKey: "Failed mask CGContext"])
    }
    maskCtx.setAllowsAntialiasing(false)
    maskCtx.setShouldAntialias(false)
    maskCtx.interpolationQuality = .none
    maskCtx.setFillColor(gray: 0, alpha: 1)
    maskCtx.fill(CGRect(x: 0, y: 0, width: maskW, height: maskH))

    let extraAliases: [String: [String]] = [
        "USA": ["US", "USA", "United States of America", "America"],
        "GBR": ["UK", "U.K.", "Britain", "Great Britain", "United Kingdom of Great Britain"],
        "ARE": ["UAE", "Emirates"],
        "KOR": ["ROK", "Korea"],
        "PRK": ["DPRK"],
        "CZE": ["Czech Republic"],
        "COD": ["DRC", "Congo-Kinshasa", "DR Congo"],
        "COG": ["Congo", "Republic of Congo", "Congo-Brazzaville"],
        "CIV": ["Ivory Coast"],
        "VAT": ["Vatican", "Holy See"],
        "TLS": ["East Timor"],
        "SWZ": ["Swaziland"],
        "MKD": ["Macedonia"],
        "NLD": ["Holland"],
        "FSM": ["Micronesia"],
        "RUS": ["Russian Federation"]
    ]

    var records: [CountryRecord] = []
    // Paint larger countries first so enclaves (Lesotho, San Marino, Vatican) overwrite outer states cleanly
    let sortedForMask = sovereign.enumerated().sorted { a, b in
        let areaA = (a.element["area"] as? NSNumber)?.doubleValue ?? 0
        let areaB = (b.element["area"] as? NSNumber)?.doubleValue ?? 0
        return areaA > areaB
    }

    var idMap: [String: UInt8] = [:]
    for (idx, item) in sovereign.enumerated() {
        let iso3 = item["cca3"] as? String ?? ""
        idMap[iso3] = UInt8(idx + 1)
    }

    for (_, item) in sortedForMask {
        let iso3 = item["cca3"] as? String ?? ""
        guard let cid = idMap[iso3], let ne = neByISO[iso3] else { continue }
        for poly in ne.polys {
            drawPolygon(in: maskCtx, rings: poly, width: maskW, height: maskH, grayValue: cid)
        }
    }

    for (idx, item) in sovereign.enumerated() {
        let cid = UInt8(idx + 1)
        let iso2 = item["cca2"] as? String ?? ""
        let iso3 = item["cca3"] as? String ?? ""
        let nameObj = item["name"] as? [String: Any]
        let commonName = nameObj?["common"] as? String ?? iso3
        let officialName = nameObj?["official"] as? String ?? commonName
        let capitals = item["capital"] as? [String] ?? []
        let capital = capitals.first ?? "N/A"
        let latlng = (item["latlng"] as? [NSNumber])?.map(\.doubleValue) ?? [0, 0]
        let centroidLat = latlng.count >= 2 ? latlng[0] : 0
        let centroidLon = latlng.count >= 2 ? latlng[1] : 0
        let region = item["region"] as? String ?? "World"
        let subregion = item["subregion"] as? String ?? region
        let areaKm2 = (item["area"] as? NSNumber)?.doubleValue ?? 0
        let neEntry = neByISO[iso3]
        let popEstimate = (neEntry?.props["POP_EST"] as? NSNumber)?.int64Value ?? 0
        let langsDict = item["languages"] as? [String: String] ?? [:]
        let languages = Array(langsDict.values).sorted()
        let currDict = item["currencies"] as? [String: [String: Any]] ?? [:]
        let currKeys = currDict.keys.sorted()
        let chosenCurrKey = currKeys.first(where: { !iso2.isEmpty && $0.hasPrefix(iso2) }) ?? currKeys.first
        let currency = chosenCurrKey.flatMap { currDict[$0]?["name"] as? String } ?? "Local currency"
        let flag = item["flag"] as? String ?? "🏳️"
        let landlocked = item["landlocked"] as? Bool ?? false
        let bordersCount = (item["borders"] as? [String])?.count ?? 0

        // Compute bounding span from NE polygons for framing zoom & microstate detection
        var minLat = 90.0, maxLat = -90.0, minLon = 180.0, maxLon = -180.0
        var capitalLat = centroidLat, capitalLon = centroidLon
        let capFold = foldName(capital)
        let isoPlaces = (placesByISO[iso3] ?? []).sorted { $0.rank < $1.rank }
        if let hit = isoPlaces.first(where: { !capFold.isEmpty && ($0.name == capFold || $0.ascii == capFold || capFold.contains($0.name) || $0.name.contains(capFold)) })
            ?? isoPlaces.first(where: { $0.rank <= 1 }) {
            capitalLat = (hit.lat * 10_000.0).rounded() / 10_000.0
            capitalLon = (hit.lon * 10_000.0).rounded() / 10_000.0
        }
        if let polys = neEntry?.polys {
            for poly in polys {
                if let outer = poly.first {
                    for p in outer.points {
                        minLat = min(minLat, p.lat); maxLat = max(maxLat, p.lat)
                        minLon = min(minLon, p.lon); maxLon = max(maxLon, p.lon)
                    }
                }
            }
        }
        let spanDeg = min(140.0, max(0.5, max(maxLat - minLat, (maxLon - minLon) > 180 ? 60.0 : (maxLon - minLon))))
        let isMicrostate = areaKm2 < 2500.0 || spanDeg < 1.2

        var aliasSet = Set<String>([commonName, officialName, iso2, iso3])
        if let alts = item["altSpellings"] as? [String] {
            for a in alts where a.count >= 2 && a.count <= 40 { aliasSet.insert(a) }
        }
        if let extras = extraAliases[iso3] {
            for e in extras { aliasSet.insert(e) }
        }
        aliasSet.remove(commonName)

        let text = makeCountryClues(
            name: commonName, region: region, subregion: subregion, capital: capital,
            population: popEstimate, areaKm2: areaKm2, languages: languages,
            currency: currency, landlocked: landlocked, bordersCount: bordersCount, flag: flag
        )

        records.append(CountryRecord(
            id: cid, isoA3: iso3, name: commonName, officialName: officialName,
            acceptedAliases: Array(aliasSet).sorted(),
            capital: capital, capitalLat: capitalLat, capitalLon: capitalLon,
            centroidLat: centroidLat, centroidLon: centroidLon,
            region: region, subregion: subregion, population: popEstimate,
            areaKm2: areaKm2, languages: languages, currency: currency,
            timezoneIdentifier: timezoneForLon(centroidLon, isoA2: iso2),
            flagEmoji: flag,
            summary: text.summary, clues: text.clues,
            isMicrostate: isMicrostate, boundingSpanDeg: spanDeg
        ))
    }

    // Write minified deterministic countries.json
    let enc = JSONEncoder()
    enc.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    try enc.encode(records).write(to: cOut, options: .atomic)

    // Write borders.bin
    try writeSegmentsBinary(allBorderSegments, to: bOut)

    // Extract raw mask bytes (row 0 = top / north +90°, already matching UV v=0 top)
    guard let maskPtr = maskCtx.data else {
        throw NSError(domain: "AssetBuilder", code: 33, userInfo: [NSLocalizedDescriptionKey: "Null mask buffer"])
    }
    let maskBytes = Data(bytes: maskPtr, count: maskW * maskH)
    let compressedMask = try zlibCompress(maskBytes)
    try compressedMask.write(to: mOut, options: .atomic)

    log("Built \(records.count) countries, \(allBorderSegments.count / 4) border segments, mask \(compressedMask.count / 1024) KB compressed.")
}

// MARK: - 6. Natural Earth 1:10m Political Time Zones

func buildTimeZones() throws {
    let bOut = outDir.appendingPathComponent("timezones.bin")
    let mOut = outDir.appendingPathComponent("timezone_mask.bin")
    if fm.fileExists(atPath: bOut.path), fm.fileExists(atPath: mOut.path) {
        log("Time zones already built.")
        return
    }
    log("Building political timezones.bin and timezone_mask.bin...")

    let tzData = try fetchData(
        from: "https://raw.githubusercontent.com/nvkelso/natural-earth-vector/\(naturalEarthCommit)/geojson/ne_10m_time_zones.geojson",
        cacheName: "ne_tz.geojson"
    )
    guard let tzObj = try JSONSerialization.jsonObject(with: tzData) as? [String: Any],
          let features = tzObj["features"] as? [[String: Any]] else {
        throw NSError(domain: "AssetBuilder", code: 40, userInfo: [NSLocalizedDescriptionKey: "Invalid timezones GeoJSON"])
    }

    let maskW = 2048
    let maskH = 1024
    guard let maskCtx = CGContext(
        data: nil, width: maskW, height: maskH,
        bitsPerComponent: 8, bytesPerRow: maskW,
        space: CGColorSpaceCreateDeviceGray(),
        bitmapInfo: CGImageAlphaInfo.none.rawValue
    ) else {
        throw NSError(domain: "AssetBuilder", code: 41, userInfo: [NSLocalizedDescriptionKey: "Failed timezone mask CGContext"])
    }
    maskCtx.setAllowsAntialiasing(false)
    maskCtx.setShouldAntialias(false)
    maskCtx.interpolationQuality = .none
    // Encode quarter-hour offset biased by +128: offset = Int(byte) - 128; 0 means unset
    maskCtx.setFillColor(gray: 0, alpha: 1)
    maskCtx.fill(CGRect(x: 0, y: 0, width: maskW, height: maskH))

    var segments: [Float] = []
    segments.reserveCapacity(120_000)

    for feat in features {
        guard let props = feat["properties"] as? [String: Any],
              let geom = feat["geometry"] as? [String: Any],
              let zoneVal = (props["zone"] as? NSNumber)?.doubleValue else { continue }
        let quarters = max(-48, min(56, Int((zoneVal * 4.0).rounded())))
        let encoded = UInt8(quarters + 128) // range 80...184
        let polys = extractPolygons(from: geom)
        for poly in polys {
            drawPolygon(in: maskCtx, rings: poly, width: maskW, height: maskH, grayValue: encoded)
            appendSegments(from: poly, into: &segments, minStepDeg: 0.12)
        }
    }

    try writeSegmentsBinary(segments, to: bOut)
    guard let ptr = maskCtx.data else {
        throw NSError(domain: "AssetBuilder", code: 42, userInfo: [NSLocalizedDescriptionKey: "Null tz mask buffer"])
    }
    let raw = Data(bytes: ptr, count: maskW * maskH)
    let compressed = try zlibCompress(raw)
    try compressed.write(to: mOut, options: .atomic)
    log("Built \(segments.count / 4) timezone boundary segments, mask \(compressed.count / 1024) KB compressed.")
}

// MARK: - 7. Celestial Catalog (d3-celestial stars + 88 IAU constellations)

struct StarRecord: Codable {
    let raDeg: Float
    let decDeg: Float
    let mag: Float
    let bv: Float
}

struct ConstellationRecord: Codable {
    let id: String
    let name: String
    let englishName: String
    let brightestStar: String
    let season: String
    let mythology: String
    let centroidRA: Float
    let centroidDec: Float
    // Flat pairs: [ra1, dec1, ra2, dec2, ...]
    let segments: [Float]
}

struct CelestialCatalog: Codable {
    let stars: [StarRecord]
    let constellations: [ConstellationRecord]
}

func buildCelestialCatalog() throws {
    let out = outDir.appendingPathComponent("celestial.json")
    if fm.fileExists(atPath: out.path) {
        log("celestial.json already built.")
        return
    }
    log("Building celestial.json (~2,800 bright stars + 88 IAU constellations)...")

    let starsData = try fetchData(from: "https://raw.githubusercontent.com/ofrohn/d3-celestial/\(d3CelestialCommit)/data/stars.6.json", cacheName: "stars.json")
    let linesData = try fetchData(from: "https://raw.githubusercontent.com/ofrohn/d3-celestial/\(d3CelestialCommit)/data/constellations.lines.json", cacheName: "const_lines.json")
    let metaData = try fetchData(from: "https://raw.githubusercontent.com/ofrohn/d3-celestial/\(d3CelestialCommit)/data/constellations.json", cacheName: "const_meta.json")

    guard let starsObj = try JSONSerialization.jsonObject(with: starsData) as? [String: Any],
          let starFeats = starsObj["features"] as? [[String: Any]],
          let linesObj = try JSONSerialization.jsonObject(with: linesData) as? [String: Any],
          let lineFeats = linesObj["features"] as? [[String: Any]],
          let metaObj = try JSONSerialization.jsonObject(with: metaData) as? [String: Any],
          let metaFeats = metaObj["features"] as? [[String: Any]] else {
        throw NSError(domain: "AssetBuilder", code: 50, userInfo: [NSLocalizedDescriptionKey: "Invalid d3-celestial JSON"])
    }

    var stars: [StarRecord] = []
    for f in starFeats {
        guard let props = f["properties"] as? [String: Any],
              let geom = f["geometry"] as? [String: Any],
              let coords = geom["coordinates"] as? [NSNumber], coords.count >= 2,
              let mag = (props["mag"] as? NSNumber)?.doubleValue, mag <= 5.65 else { continue }
        let raRaw = coords[0].doubleValue
        let ra = raRaw < 0 ? raRaw + 360.0 : raRaw
        let dec = coords[1].doubleValue
        let bvStr = props["bv"] as? String ?? "0.6"
        let bv = Float(Double(bvStr) ?? 0.6)
        stars.append(StarRecord(raDeg: Float(ra), decDeg: Float(dec), mag: Float(mag), bv: bv))
    }
    stars.sort { $0.mag < $1.mag }
    if stars.count > 2800 { stars = Array(stars.prefix(2800)) }

    // Curated highlights for the most famous constellations
    let curated: [String: (brightest: String, season: String, myth: String)] = [
        "Ori": ("Rigel", "Winter", "The hunter of Greek myth, anchored by Betelgeuse, Rigel, and the iconic three-star Belt framing the Orion Nebula."),
        "UMa": ("Alioth", "Spring", "The Great Bear contains the Big Dipper asterism whose pointer stars Merak and Dubhe guide navigators straight to Polaris."),
        "UMi": ("Polaris", "Circumpolar", "The Little Bear holds Polaris, Earth's current north celestial pole star."),
        "Cas": ("Schedar", "Autumn", "The vain queen of Ethiopia, instantly recognizable by its luminous W-shaped asterism in the Milky Way."),
        "Cyg": ("Deneb", "Summer", "The Swan soars along the galactic plane with the Northern Cross and forms the Summer Triangle with Vega and Altair."),
        "Lyr": ("Vega", "Summer", "Orpheus's lyre, crowned by brilliant blue-white Vega and cradling the Ring Nebula."),
        "Aql": ("Altair", "Summer", "Zeus's eagle gliding across the Milky Way, anchored by rapidly spinning star Altair."),
        "Sco": ("Antares", "Summer", "The scorpion guarding the southern Milky Way core around the glowing red supergiant Antares."),
        "Sgr": ("Kaus Australis", "Summer", "The archer pointing directly toward Sagittarius A*, the supermassive black hole at our galaxy's heart."),
        "Tau": ("Aldebaran", "Winter", "The bull charging toward Orion, home to the Pleiades open cluster and fiery giant Aldebaran."),
        "Gem": ("Pollux", "Winter", "The twin stars Castor and Pollux crowning two parallel chains in the northern winter sky."),
        "Leo": ("Regulus", "Spring", "The Nemean lion marked by the sickle-shaped mane and bright star Regulus."),
        "Cru": ("Acrux", "Southern Autumn", "The Southern Cross — smallest of the 88 constellations, prized for centuries as the southern pole pointer."),
        "CMa": ("Sirius", "Winter", "Orion's great hound, home to Sirius — the brightest star in Earth's night sky."),
        "And": ("Alpheratz", "Autumn", "The chained princess hosting the Andromeda Galaxy (M31), our closest major spiral neighbor."),
        "Peg": ("Enif", "Autumn", "The winged horse outlined by the expansive Great Square of Pegasus."),
        "Aur": ("Capella", "Winter", "The charioteer guided by golden Capella, a quadruple star system high in winter skies."),
        "Boo": ("Arcturus", "Spring", "The herdsman following the Great Bear, led by brilliant orange giant Arcturus."),
        "Cen": ("Alpha Centauri", "Southern Spring", "The centaur holding Alpha Centauri, the closest star system to our Sun at 4.37 light-years."),
        "Vir": ("Spica", "Spring", "The maiden marking the ecliptic and framing the dense Virgo Galaxy Cluster.")
    ]

    var segmentsByID: [String: [Float]] = [:]
    for f in lineFeats {
        guard let rawID = f["id"] as? String,
              let geom = f["geometry"] as? [String: Any],
              let lines = geom["coordinates"] as? [[[NSNumber]]] else { continue }
        let cid = rawID.hasPrefix("Ser") ? "Ser" : rawID
        var segs = segmentsByID[cid] ?? []
        for line in lines where line.count >= 2 {
            for i in 0..<(line.count - 1) {
                let a = line[i], b = line[i + 1]
                guard a.count >= 2, b.count >= 2 else { continue }
                let ra1 = a[0].doubleValue < 0 ? a[0].doubleValue + 360.0 : a[0].doubleValue
                let ra2 = b[0].doubleValue < 0 ? b[0].doubleValue + 360.0 : b[0].doubleValue
                segs.append(Float(ra1))
                segs.append(Float(a[1].doubleValue))
                segs.append(Float(ra2))
                segs.append(Float(b[1].doubleValue))
            }
        }
        segmentsByID[cid] = segs
    }

    var constellations: [ConstellationRecord] = []
    var seenIDs = Set<String>()
    for f in metaFeats {
        guard let rawID = f["id"] as? String,
              let props = f["properties"] as? [String: Any],
              let geom = f["geometry"] as? [String: Any],
              let coords = geom["coordinates"] as? [NSNumber], coords.count >= 2 else { continue }
        let cid = rawID.hasPrefix("Ser") ? "Ser" : rawID
        if seenIDs.contains(cid) { continue }
        seenIDs.insert(cid)

        let name = props["name"] as? String ?? cid
        let english = props["en"] as? String ?? name
        let raRaw = coords[0].doubleValue
        let ra = Float(raRaw < 0 ? raRaw + 360.0 : raRaw)
        let dec = Float(coords[1].doubleValue)
        let segs = segmentsByID[cid] ?? []
        let info = curated[cid]
        let defaultSeason: String
        if dec < -45 { defaultSeason = "Southern Sky" }
        else if ra < 90 { defaultSeason = "Autumn" }
        else if ra < 180 { defaultSeason = "Winter" }
        else if ra < 270 { defaultSeason = "Spring" }
        else { defaultSeason = "Summer" }

        constellations.append(ConstellationRecord(
            id: cid,
            name: name,
            englishName: english,
            brightestStar: info?.brightest ?? "α \(name)",
            season: info?.season ?? defaultSeason,
            mythology: info?.myth ?? "One of the 88 official IAU constellations covering the celestial sphere. Centered near RA \(Int(ra))° / Dec \(Int(dec))°.",
            centroidRA: ra,
            centroidDec: dec,
            segments: segs
        ))
    }
    constellations.sort { $0.name < $1.name }

    let enc = JSONEncoder()
    enc.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    try enc.encode(CelestialCatalog(stars: stars, constellations: constellations)).write(to: out, options: .atomic)
    log("Built \(stars.count) stars and \(constellations.count) IAU constellations.")
}

// MARK: - 8. Sleek Minimalist Photorealistic macOS App Icon (Orthographic NASA Earth)

func buildAppIcon(force: Bool = false) throws {
    let icnsURL = packagingDir.appendingPathComponent("AppIcon.icns")
    if !force && fm.fileExists(atPath: icnsURL.path) { return }
    log("Generating sleek photorealistic Packaging/AppIcon.icns...")

    let iconsetDir = tmpDir.appendingPathComponent("AppIcon.iconset", isDirectory: true)
    try? fm.removeItem(at: iconsetDir)
    try fm.createDirectory(at: iconsetDir, withIntermediateDirectories: true)

    // Load bundled 4K Earth day + night textures for crisp ray-traced sphere icon
    let dayImg = try decodeCGImage(from: Data(contentsOf: outDir.appendingPathComponent("earth_day.jpg")))
    let nightImg = try decodeCGImage(from: Data(contentsOf: outDir.appendingPathComponent("earth_night.jpg")))

    func extractRGBA(_ img: CGImage, w: Int, h: Int) throws -> [UInt8] {
        var buf = [UInt8](repeating: 0, count: w * h * 4)
        guard let c = CGContext(
            data: &buf, width: w, height: h,
            bitsPerComponent: 8, bytesPerRow: w * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else {
            throw NSError(domain: "AssetBuilder", code: 60, userInfo: [NSLocalizedDescriptionKey: "Failed tex ctx"])
        }
        c.interpolationQuality = .high
        c.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
        return buf
    }

    let texW = 1024
    let texH = 512
    let dayBuf = try extractRGBA(dayImg, w: texW, h: texH)
    let nightBuf = try extractRGBA(nightImg, w: texW, h: texH)

    // Render crisp 1024x1024 master once, then downsample cleanly for all macOS icon sizes
    let masterSize = 1024
    var pixels = [UInt8](repeating: 0, count: masterSize * masterSize * 4)

    let cx = Double(masterSize) * 0.5
    let cy = Double(masterSize) * 0.5
    let globeR = Double(masterSize) * 0.305

    // Camera centered over North Atlantic / Western Europe / Americas crescent
    let camLat = 26.0 * Double.pi / 180.0
    let camLon = -38.0 * Double.pi / 180.0
    // Dramatic sunlit top-left crescent with soft night city lights on bottom-right
    let sunLen = sqrt(0.58 * 0.58 + 0.42 * 0.42 + 0.69 * 0.69)
    let sun = (x: -0.58 / sunLen, y: -0.42 / sunLen, z: 0.69 / sunLen) // screen coords: y down

    func sampleBilinear(_ buf: [UInt8], u: Double, v: Double) -> (Double, Double, Double) {
        let fx = ((u.truncatingRemainder(dividingBy: 1.0)) + 1.0).truncatingRemainder(dividingBy: 1.0) * Double(texW - 1)
        let fy = max(0.0, min(1.0, v)) * Double(texH - 1)
        let x0 = Int(fx), y0 = Int(fy)
        let x1 = min(texW - 1, x0 + 1), y1 = min(texH - 1, y0 + 1)
        let tx = fx - Double(x0), ty = fy - Double(y0)
        func px(_ x: Int, _ y: Int) -> (Double, Double, Double) {
            let i = (y * texW + x) * 4
            return (Double(buf[i]) / 255.0, Double(buf[i + 1]) / 255.0, Double(buf[i + 2]) / 255.0)
        }
        let c00 = px(x0, y0), c10 = px(x1, y0), c01 = px(x0, y1), c11 = px(x1, y1)
        let r = (c00.0 * (1 - tx) + c10.0 * tx) * (1 - ty) + (c01.0 * (1 - tx) + c11.0 * tx) * ty
        let g = (c00.1 * (1 - tx) + c10.1 * tx) * (1 - ty) + (c01.1 * (1 - tx) + c11.1 * tx) * ty
        let b = (c00.2 * (1 - tx) + c10.2 * tx) * (1 - ty) + (c01.2 * (1 - tx) + c11.2 * tx) * ty
        return (r, g, b)
    }

    for py in 0..<masterSize {
        let dy = Double(py) - cy
        for px in 0..<masterSize {
            let dx = Double(px) - cx
            let dist = sqrt(dx * dx + dy * dy)
            let normR = dist / globeR

            // Obsidian-midnight space backdrop with subtle cool zenith tint
            let bgGrad = Double(py) / Double(masterSize)
            var r = 0.020 + (1.0 - bgGrad) * 0.018
            var g = 0.026 + (1.0 - bgGrad) * 0.024
            var b = 0.048 + (1.0 - bgGrad) * 0.042

            // Smooth outer atmospheric halo (subtle Rayleigh blue fade)
            if normR >= 0.96 && normR <= 1.38 {
                let t = max(0.0, (normR - 0.985) / 0.34)
                let halo = exp(-t * t * 5.2)
                let sunAlign = max(0.0, (-dx / max(1.0, dist)) * 0.62 + (-dy / max(1.0, dist)) * 0.45 + 0.32)
                let hAmt = halo * (0.14 + 0.46 * min(1.0, sunAlign))
                r += 0.22 * hAmt
                g += 0.56 * hAmt
                b += 1.00 * hAmt
            }

            // Anti-aliased ray-traced Earth sphere
            if normR <= 1.01 {
                let edgeAlpha = max(0.0, min(1.0, (1.004 - normR) * globeR * 0.5))
                let sx = dx / globeR
                let sy = dy / globeR // +down on screen
                let r2 = sx * sx + sy * sy
                let sz = r2 < 1.0 ? sqrt(1.0 - r2) : 0.0

                // Rotate screen normal (sx, -sy, sz) by camLat & camLon to geographic (lat, lon)
                let ny0 = -sy
                let ry = ny0 * cos(camLat) + sz * sin(camLat)
                let rz = -ny0 * sin(camLat) + sz * cos(camLat)
                let lat = asin(max(-1.0, min(1.0, ry)))
                let lon = atan2(sx, rz) + camLon

                let u = (lon / Double.pi + 1.0) * 0.5
                let v = 0.5 - lat / Double.pi // v=0 at top (+90N)

                let day = sampleBilinear(dayBuf, u: u, v: v)
                let night = sampleBilinear(nightBuf, u: u, v: v)

                let ndl = sx * sun.x + sy * sun.y + sz * sun.z
                let lit = max(0.0, min(1.0, (ndl + 0.16) / 0.42))
                let smoothLit = lit * lit * (3.0 - 2.0 * lit)

                // Rich NASA color grade + deep night contrast
                var er = day.0 * (0.04 + 1.12 * smoothLit)
                var eg = day.1 * (0.05 + 1.12 * smoothLit)
                var eb = day.2 * (0.09 + 1.10 * smoothLit)

                // Subtle golden city lights on night side
                let nightMask = pow(max(0.0, 1.0 - smoothLit), 1.6)
                er += night.0 * 1.15 * nightMask
                eg += night.1 * 0.90 * nightMask
                eb += night.2 * 0.55 * nightMask

                // Crisp atmospheric Fresnel rim glow inside sphere edge
                let rim = pow(max(0.0, 1.0 - sz), 3.3)
                let rimSun = 0.18 + 0.82 * smoothLit
                er += 0.24 * rim * rimSun * 0.85
                eg += 0.58 * rim * rimSun * 0.92
                eb += 1.00 * rim * rimSun * 1.00

                r = r * (1.0 - edgeAlpha) + min(1.0, er) * edgeAlpha
                g = g * (1.0 - edgeAlpha) + min(1.0, eg) * edgeAlpha
                b = b * (1.0 - edgeAlpha) + min(1.0, eb) * edgeAlpha
            }

            let outIdx = (py * masterSize + px) * 4
            pixels[outIdx + 0] = UInt8(max(0, min(255, (r * 255.0).rounded())))
            pixels[outIdx + 1] = UInt8(max(0, min(255, (g * 255.0).rounded())))
            pixels[outIdx + 2] = UInt8(max(0, min(255, (b * 255.0).rounded())))
            pixels[outIdx + 3] = 255
        }
    }

    // Wrap into macOS squircle with subtle top specular hairline + ultra-minimal front orbital arc
    guard let sphereProvider = CGDataProvider(data: Data(pixels) as CFData),
          let sphereCG = CGImage(
              width: masterSize, height: masterSize, bitsPerComponent: 8, bitsPerPixel: 32,
              bytesPerRow: masterSize * 4, space: CGColorSpaceCreateDeviceRGB(),
              bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
              provider: sphereProvider, decode: nil, shouldInterpolate: true, intent: .defaultIntent
          ) else {
        throw NSError(domain: "AssetBuilder", code: 60, userInfo: [NSLocalizedDescriptionKey: "Failed creating master icon"])
    }

    guard let mCtx = CGContext(
        data: nil, width: masterSize, height: masterSize,
        bitsPerComponent: 8, bytesPerRow: masterSize * 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        throw NSError(domain: "AssetBuilder", code: 61, userInfo: [NSLocalizedDescriptionKey: "Failed master CGContext"])
    }
    let s = CGFloat(masterSize)
    let pad = s * 0.095
    let rect = CGRect(x: pad, y: pad, width: s - pad * 2, height: s - pad * 2)
    let squircle = CGPath(roundedRect: rect, cornerWidth: s * 0.195, cornerHeight: s * 0.195, transform: nil)
    mCtx.addPath(squircle)
    mCtx.clip()
    mCtx.draw(sphereCG, in: CGRect(x: 0, y: 0, width: s, height: s))

    // Delicate top-to-bottom subtle rim glass stroke
    mCtx.setStrokeColor(red: 1, green: 1, blue: 1, alpha: 0.14)
    mCtx.setLineWidth(3.0)
    mCtx.addPath(squircle)
    mCtx.strokePath()

    // One ultra-clean tilted orbital hairline + tiny luminous pearl (front half only)
    mCtx.saveGState()
    mCtx.translateBy(x: s * 0.5, y: s * 0.5)
    mCtx.rotate(by: -0.34)
    let rx = s * 0.365
    let ry = s * 0.095
    let arcPath = CGMutablePath()
    arcPath.addArc(center: .zero, radius: 1.0, startAngle: .pi * 1.05, endAngle: .pi * 1.98, clockwise: false, transform: CGAffineTransform(scaleX: rx, y: ry))
    mCtx.setStrokeColor(red: 0.88, green: 0.94, blue: 1.0, alpha: 0.42)
    mCtx.setLineWidth(3.2)
    mCtx.setLineCap(.round)
    mCtx.addPath(arcPath)
    mCtx.strokePath()
    let moonX = rx * cos(Double.pi * 1.80)
    let moonY = ry * sin(Double.pi * 1.80)
    let dotR: CGFloat = 11.5
    mCtx.setShadow(offset: .zero, blur: 14, color: CGColor(srgbRed: 0.72, green: 0.88, blue: 1.0, alpha: 0.85))
    mCtx.setFillColor(red: 1, green: 1, blue: 1, alpha: 0.98)
    mCtx.fillEllipse(in: CGRect(x: moonX - dotR, y: moonY - dotR, width: dotR * 2, height: dotR * 2))
    mCtx.restoreGState()

    guard let masterIcon = mCtx.makeImage() else {
        throw NSError(domain: "AssetBuilder", code: 62, userInfo: [NSLocalizedDescriptionKey: "Failed master makeImage"])
    }
    try writePNG(masterIcon, to: tmpDir.appendingPathComponent("icon_preview.png"))

    let sizes: [(String, Int)] = [
        ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32),
        ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
        ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256),
        ("icon_256x256.png", 256), ("icon_256x256@2x.png", 512),
        ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024)
    ]
    for (name, px) in sizes {
        guard let c = CGContext(
            data: nil, width: px, height: px,
            bitsPerComponent: 8, bytesPerRow: px * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { continue }
        c.interpolationQuality = .high
        c.draw(masterIcon, in: CGRect(x: 0, y: 0, width: px, height: px))
        if let resized = c.makeImage() {
            try writePNG(resized, to: iconsetDir.appendingPathComponent(name))
        }
    }

    try? fm.removeItem(at: icnsURL)
    let proc = Process()
    proc.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
    proc.arguments = ["-c", "icns", iconsetDir.path, "-o", icnsURL.path]
    try proc.run()
    proc.waitUntilExit()
    guard proc.terminationStatus == 0 else {
        throw NSError(domain: "AssetBuilder", code: 63, userInfo: [NSLocalizedDescriptionKey: "iconutil failed"])
    }
    log("AppIcon.icns ready.")
}

// MARK: - 9. SHA-256 Integrity Manifest

func writeManifest() throws {
    let enumerator = fm.enumerator(
        at: outDir,
        includingPropertiesForKeys: [.isRegularFileKey],
        options: [.skipsHiddenFiles]
    )
    var entries: [(relPath: String, url: URL)] = []
    let basePath = outDir.standardizedFileURL.path + "/"
    while let url = enumerator?.nextObject() as? URL {
        guard (try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true else { continue }
        guard url.lastPathComponent != "manifest.sha256" else { continue }
        let stdPath = url.standardizedFileURL.path
        guard stdPath.hasPrefix(basePath) else { continue }
        entries.append((String(stdPath.dropFirst(basePath.count)), url))
    }
    entries.sort { $0.relPath < $1.relPath }
    var lines: [String] = []
    var totalBytes = 0
    for entry in entries {
        let data = try Data(contentsOf: entry.url)
        totalBytes += data.count
        let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        lines.append("\(digest)  Sources/AtlasCore/Resources/\(entry.relPath)")
    }
    let text = lines.joined(separator: "\n") + "\n"
    try text.write(to: packagingDir.appendingPathComponent("resources.sha256"), atomically: true, encoding: .utf8)
    log(String(format: "Wrote Packaging/resources.sha256 (%d assets, %.2f MB total).", entries.count, Double(totalBytes) / (1024 * 1024)))
}

// MARK: - Main

do {
    try buildEarthTextures()
    try buildSolarSystemTextures()
    try buildElevationDEM()
    try buildCountriesAndBorders()
    try buildTimeZones()
    try buildCelestialCatalog()
    try buildAppIcon(force: CommandLine.arguments.contains("--rebuild-icon"))
    try writeManifest()
    log("All assets prepared successfully.")
} catch {
    fputs("[prepare-assets] ERROR: \(error)\n", stderr)
    exit(1)
}
