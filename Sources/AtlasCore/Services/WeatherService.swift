import Foundation
import CoreGraphics
import ImageIO

public struct GlobalWeatherGrid: Sendable {
    public let width: Int
    public let height: Int
    /// Row-major RGBA8 bytes encoding R=temperature(0..255 mapped -45..+45°C), G=cloudCover(0..255), B=humidity/thermal tint, A=255
    public let rgbaBytes: [UInt8]
    public let fetchedAt: Date
    public let isLive: Bool
}

public actor WeatherService {
    public static let maxPrecipBytes = 5_000_000
    public static let maxGridBytes = 256_000
    public static let maxSmallJSONBytes = 16_384
    private static let maxCapitalCacheEntries = 256

    private static let utcCalendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal
    }()

    public static let gibsPrecipURL = URL(string: "https://gibs.earthdata.nasa.gov/wms/epsg4326/best/wms.cgi?SERVICE=WMS&VERSION=1.3.0&REQUEST=GetMap&LAYERS=IMERG_Precipitation_Rate&STYLES=&CRS=EPSG:4326&BBOX=-90,-180,90,180&WIDTH=2048&HEIGHT=1024&FORMAT=image/png&TRANSPARENT=TRUE")!

    private let http: SafeURLSession
    private var cachedPrecip: (data: Data, fetchedAt: Date)?
    private var inFlightPrecip: Task<Data?, Never>?
    private var cachedGrid: GlobalWeatherGrid?
    private var inFlightGrid: Task<GlobalWeatherGrid, Never>?
    private var capitalCache: [String: CapitalWeather] = [:]

    public init(http: SafeURLSession = SafeURLSession()) {
        self.http = http
    }

    private static func isFresh(_ fetchedAt: Date, ttl: TimeInterval) -> Bool {
        let age = Date().timeIntervalSince(fetchedAt)
        return age >= 0 && age < ttl
    }

    /// Validates PNG magic signature and bounded pixel dimensions to defend against decompression bombs.
    public static func isValidPNG(_ data: Data, maxWidth: Int = 4096, maxHeight: Int = 2048) -> Bool {
        let pngSig: [UInt8] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]
        guard data.count >= 24, Array(data.prefix(8)) == pngSig else { return false }
        guard let src = CGImageSourceCreateWithData(data as CFData, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
              let w = props[kCGImagePropertyPixelWidth] as? Int,
              let h = props[kCGImagePropertyPixelHeight] as? Int,
              w > 0, h > 0, w <= maxWidth, h <= maxHeight else {
            return false
        }
        return true
    }

    /// Fetches live NASA GIBS IMERG precipitation overlay PNG, returning nil on error so caller falls back offline.
    public func fetchGlobalPrecipitationPNG() async -> Data? {
        if let cached = cachedPrecip, Self.isFresh(cached.fetchedAt, ttl: 1_800) {
            return cached.data
        }
        if let task = inFlightPrecip { return await task.value }
        let http = self.http
        let task = Task<Data?, Never> {
            do {
                let data = try await http.fetchBounded(
                    url: Self.gibsPrecipURL,
                    maxBytes: Self.maxPrecipBytes,
                    expectedContentTypePrefix: "image/png"
                )
                return Self.isValidPNG(data) ? data : nil
            } catch {
                return nil
            }
        }
        inFlightPrecip = task
        let result = await task.value
        inFlightPrecip = nil
        if let result { cachedPrecip = (result, .now) }
        return result
    }

    /// Fetches live 12x6 global temperature & cloud grid from Open-Meteo in one batched call.
    public func fetchGlobalWeatherGrid() async -> GlobalWeatherGrid {
        if let cached = cachedGrid, cached.isLive, Self.isFresh(cached.fetchedAt, ttl: 1_800) {
            return cached
        }
        if let task = inFlightGrid { return await task.value }
        let cols = 12
        let rows = 6
        var lats: [String] = []
        var lons: [String] = []
        lats.reserveCapacity(cols * rows)
        lons.reserveCapacity(cols * rows)
        for r in 0..<rows {
            let lat = 75.0 - Double(r) * 30.0
            for c in 0..<cols {
                let lon = -165.0 + Double(c) * 30.0
                lats.append(String(format: "%.1f", lat))
                lons.append(String(format: "%.1f", lon))
            }
        }
        var comps = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        comps.queryItems = [
            URLQueryItem(name: "latitude", value: lats.joined(separator: ",")),
            URLQueryItem(name: "longitude", value: lons.joined(separator: ",")),
            URLQueryItem(name: "current", value: "temperature_2m,cloud_cover")
        ]
        guard let url = comps.url else {
            return Self.offlineSeasonalWeatherGrid()
        }
        let http = self.http
        let task = Task<GlobalWeatherGrid, Never> {
            do {
                let data = try await http.fetchBounded(
                    url: url,
                    maxBytes: Self.maxGridBytes,
                    expectedContentTypePrefix: "application/json"
                )
                struct Entry: Decodable {
                    struct Current: Decodable {
                        let temperature_2m: Double?
                        let cloud_cover: Double?
                    }
                    let current: Current?
                }
                let entries = try JSONDecoder().decode([Entry].self, from: data)
                guard entries.count == cols * rows else {
                    return Self.offlineSeasonalWeatherGrid()
                }
                var rgba = [UInt8](repeating: 255, count: cols * rows * 4)
                for i in 0..<(cols * rows) {
                    let rawTemp = entries[i].current?.temperature_2m ?? 12.0
                    let rawCloud = entries[i].current?.cloud_cover ?? 35.0
                    guard rawTemp.isFinite, rawTemp >= -100, rawTemp <= 70,
                          rawCloud.isFinite, rawCloud >= 0, rawCloud <= 100 else {
                        return Self.offlineSeasonalWeatherGrid()
                    }
                    let tNorm = max(0.0, min(1.0, (rawTemp + 45.0) / 90.0))
                    let cNorm = max(0.0, min(1.0, rawCloud / 100.0))
                    rgba[i * 4 + 0] = UInt8((tNorm * 255.0).rounded())
                    rgba[i * 4 + 1] = UInt8((cNorm * 255.0).rounded())
                    rgba[i * 4 + 2] = 0
                    rgba[i * 4 + 3] = 255
                }
                return GlobalWeatherGrid(width: cols, height: rows, rgbaBytes: rgba, fetchedAt: .now, isLive: true)
            } catch {
                return Self.offlineSeasonalWeatherGrid()
            }
        }
        inFlightGrid = task
        let grid = await task.value
        inFlightGrid = nil
        if grid.isLive { cachedGrid = grid }
        return grid
    }

    public static func offlineSeasonalWeatherGrid(date: Date = .now) -> GlobalWeatherGrid {
        let cols = 12
        let rows = 6
        let day = Double(utcCalendar.ordinality(of: .day, in: .year, for: date) ?? 180)
        let seasonShift = -20.0 * cos(2.0 * .pi * (day + 10.0) / 365.24)
        var rgba = [UInt8](repeating: 255, count: cols * rows * 4)
        for r in 0..<rows {
            let lat = 75.0 - Double(r) * 30.0
            let effLat = abs(lat - seasonShift * 0.6)
            let estTemp = 30.0 - effLat * 0.72
            let tNorm = max(0.0, min(1.0, (estTemp + 45.0) / 90.0))
            // ITCZ tropical band + mid-latitude storm tracks for plausible offline clouds
            let itcz = exp(-pow((lat - seasonShift * 0.35) / 14.0, 2.0)) * 0.62
            let storm = exp(-pow((abs(lat) - 50.0) / 14.0, 2.0)) * 0.55
            for c in 0..<cols {
                let lon = -165.0 + Double(c) * 30.0
                let wave = 0.14 * sin((lon + day * 3.0) * .pi / 90.0)
                let cNorm = max(0.05, min(0.9, itcz + storm + wave))
                let idx = (r * cols + c) * 4
                rgba[idx + 0] = UInt8((tNorm * 255.0).rounded())
                rgba[idx + 1] = UInt8((cNorm * 255.0).rounded())
                rgba[idx + 2] = 0
                rgba[idx + 3] = 255
            }
        }
        return GlobalWeatherGrid(width: cols, height: rows, rgbaBytes: rgba, fetchedAt: date, isLive: false)
    }

    public func fetchCapitalWeather(countryISO: String, lat: Double, lon: Double) async -> CapitalWeather? {
        guard lat.isFinite, lon.isFinite, abs(lat) <= 90, abs(lon) <= 180 else { return nil }
        if let cached = capitalCache[countryISO], Self.isFresh(cached.fetchedAt, ttl: 900) {
            return cached
        }
        var comps = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        comps.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.3f", lat)),
            URLQueryItem(name: "longitude", value: String(format: "%.3f", lon)),
            URLQueryItem(name: "current", value: "temperature_2m,relative_humidity_2m,weather_code,wind_speed_10m")
        ]
        guard let url = comps.url else { return nil }
        do {
            let data = try await http.fetchBounded(
                url: url,
                maxBytes: Self.maxSmallJSONBytes,
                expectedContentTypePrefix: "application/json"
            )
            struct Resp: Decodable {
                struct Current: Decodable {
                    let temperature_2m: Double
                    let relative_humidity_2m: Double
                    let weather_code: Int
                    let wind_speed_10m: Double
                }
                let current: Current
            }
            let decoded = try JSONDecoder().decode(Resp.self, from: data)
            let c = decoded.current
            guard c.temperature_2m.isFinite, c.temperature_2m >= -100, c.temperature_2m <= 70,
                  c.relative_humidity_2m.isFinite, c.relative_humidity_2m >= 0, c.relative_humidity_2m <= 100,
                  c.wind_speed_10m.isFinite, c.wind_speed_10m >= 0, c.wind_speed_10m <= 500 else {
                return nil
            }
            let result = CapitalWeather(
                temperatureC: c.temperature_2m,
                windSpeedKmh: c.wind_speed_10m,
                weatherCode: c.weather_code,
                fetchedAt: .now
            )
            if capitalCache.count >= Self.maxCapitalCacheEntries {
                capitalCache = capitalCache.filter { Self.isFresh($0.value.fetchedAt, ttl: 900) }
                if capitalCache.count >= Self.maxCapitalCacheEntries,
                   let oldestKey = capitalCache.min(by: { $0.value.fetchedAt < $1.value.fetchedAt })?.key {
                    capitalCache.removeValue(forKey: oldestKey)
                }
            }
            capitalCache[countryISO] = result
            return result
        } catch {
            return nil
        }
    }

    /// Upgrades offline DEM elevation samples along a route or point to 90m Copernicus DEM via Open-Meteo.
    public func fetchPreciseElevations(points: [GeoPoint]) async -> [Double]? {
        guard !points.isEmpty, points.count <= 48,
              points.allSatisfy({ $0.lat.isFinite && $0.lon.isFinite && abs($0.lat) <= 90 && abs($0.lon) <= 180 }) else {
            return nil
        }
        let latList = points.map { String(format: "%.3f", $0.lat) }.joined(separator: ",")
        let lonList = points.map { String(format: "%.3f", $0.lon) }.joined(separator: ",")
        var comps = URLComponents(string: "https://api.open-meteo.com/v1/elevation")!
        comps.queryItems = [
            URLQueryItem(name: "latitude", value: latList),
            URLQueryItem(name: "longitude", value: lonList)
        ]
        guard let url = comps.url else { return nil }
        do {
            let data = try await http.fetchBounded(
                url: url,
                maxBytes: Self.maxSmallJSONBytes,
                expectedContentTypePrefix: "application/json"
            )
            struct Resp: Decodable {
                let elevation: [Double]
            }
            let decoded = try JSONDecoder().decode(Resp.self, from: data)
            guard decoded.elevation.count == points.count,
                  decoded.elevation.allSatisfy({ $0.isFinite && $0 >= -12_000 && $0 <= 9_500 }) else {
                return nil
            }
            return decoded.elevation
        } catch {
            return nil
        }
    }
}
