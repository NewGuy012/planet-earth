import Foundation

public struct MapOverlays: Codable, Hashable, Sendable {
    public var borders: Bool = true
    public var countryMap: Bool = false
    public var terrain: Bool = false
    public var weather: Bool = false
    public var timeZones: Bool = false
    public var wonders: Bool = true
    public var moons: Bool = true
    public var parentBody: Bool = true
    public var moonLabels: Bool = false
    public var missions: Bool = false
    public var constellations: Bool = false
    public var dayNight: Bool = true
    public var autoRotate: Bool = false
    public var interiorCutaway: Bool = false
    public var solarZones: Bool = false
    public var marsLaunchWindow: Bool = false
    public var spaceXEasterEgg: Bool = false
    /// When nil, uses live system UTC time for the solar terminator.
    public var solarTimeOverride: Date? = nil

    private enum CodingKeys: String, CodingKey {
        case borders, countryMap, terrain, weather, timeZones, wonders, moons, parentBody
        case moonLabels, missions, constellations, dayNight, autoRotate, interiorCutaway
        case solarZones, marsLaunchWindow, spaceXEasterEgg
    }

    public init() {}

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        borders = try c.decodeIfPresent(Bool.self, forKey: .borders) ?? true
        countryMap = try c.decodeIfPresent(Bool.self, forKey: .countryMap) ?? false
        terrain = try c.decodeIfPresent(Bool.self, forKey: .terrain) ?? false
        weather = try c.decodeIfPresent(Bool.self, forKey: .weather) ?? false
        timeZones = try c.decodeIfPresent(Bool.self, forKey: .timeZones) ?? false
        wonders = try c.decodeIfPresent(Bool.self, forKey: .wonders) ?? true
        moons = try c.decodeIfPresent(Bool.self, forKey: .moons) ?? true
        parentBody = try c.decodeIfPresent(Bool.self, forKey: .parentBody) ?? true
        moonLabels = try c.decodeIfPresent(Bool.self, forKey: .moonLabels) ?? false
        missions = try c.decodeIfPresent(Bool.self, forKey: .missions) ?? false
        constellations = try c.decodeIfPresent(Bool.self, forKey: .constellations) ?? false
        dayNight = try c.decodeIfPresent(Bool.self, forKey: .dayNight) ?? true
        // Default off so existing saved progress.json files without these keys decode cleanly.
        autoRotate = try c.decodeIfPresent(Bool.self, forKey: .autoRotate) ?? false
        interiorCutaway = try c.decodeIfPresent(Bool.self, forKey: .interiorCutaway) ?? false
        solarZones = try c.decodeIfPresent(Bool.self, forKey: .solarZones) ?? false
        marsLaunchWindow = try c.decodeIfPresent(Bool.self, forKey: .marsLaunchWindow) ?? false
        spaceXEasterEgg = try c.decodeIfPresent(Bool.self, forKey: .spaceXEasterEgg) ?? false
    }
}

public enum QuizMode: String, CaseIterable, Identifiable, Sendable {
    case locateOnGlobe = "locate"
    case nameHighlighted = "name"
    case clueDeduction = "clue"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .locateOnGlobe: "Locate on Globe"
        case .nameHighlighted: "Name Country"
        case .clueDeduction: "Clue Deduction"
        }
    }

    public var systemImage: String {
        switch self {
        case .locateOnGlobe: "scope"
        case .nameHighlighted: "questionmark.diamond"
        case .clueDeduction: "sparkles.rectangle.stack"
        }
    }
}

public enum QuizRegion: String, CaseIterable, Identifiable, Sendable {
    case world = "World"
    case europe = "Europe"
    case asia = "Asia"
    case africa = "Africa"
    case americas = "Americas"
    case oceania = "Oceania"
    case wonders = "Wonders"

    public var id: String { rawValue }
}

public enum QuizAnswerStyle: String, CaseIterable, Identifiable, Sendable {
    case multipleChoice = "Choices"
    case typed = "Type"
    public var id: String { rawValue }
}

public enum AppMode: Hashable, Sendable {
    case explore
    case measure(MeasurementTool)
    case quiz(QuizMode)
}

public enum SelectionTarget: Hashable, Sendable {
    case country(Country)
    case body(PlanetaryBody)
    case landmark(PlanetaryLandmark)
    case mission(SpaceMission)
    case constellation(Constellation)
    case solarZone(SolarSystemZone)
    case halleyComet
}

public enum WeatherDataSourceStatus: Equatable, Sendable {
    case idle
    case loading
    case live(Date)
    case offlineFallback

    public var label: String {
        switch self {
        case .idle: "Weather Off"
        case .loading: "Syncing NASA/Open-Meteo…"
        case .live(let date):
            "Live · \(date.formatted(date: .omitted, time: .shortened))"
        case .offlineFallback:
            "Offline Snapshot"
        }
    }
}

public struct CapitalWeather: Equatable, Sendable {
    public let temperatureC: Double
    public let windSpeedKmh: Double
    public let weatherCode: Int
    public let fetchedAt: Date

    public init(temperatureC: Double, windSpeedKmh: Double, weatherCode: Int, fetchedAt: Date = .now) {
        self.temperatureC = temperatureC
        self.windSpeedKmh = windSpeedKmh
        self.weatherCode = weatherCode
        self.fetchedAt = fetchedAt
    }

    public var symbolName: String {
        switch weatherCode {
        case 0: "sun.max.fill"
        case 1, 2: "cloud.sun.fill"
        case 3: "cloud.fill"
        case 45, 48: "cloud.fog.fill"
        case 51...57: "cloud.drizzle.fill"
        case 61...67: "cloud.rain.fill"
        case 71...77, 85, 86: "snowflake"
        case 80...82: "cloud.heavyrain.fill"
        case 95...99: "cloud.bolt.rain.fill"
        default: "cloud.sun.fill"
        }
    }
}

public enum UIFontScale {
    public static let storageKey = "uiFontScale"
    public static let defaultScale: Double = 1.0
    public static let minScale: Double = 0.8
    public static let maxScale: Double = 1.4
    public static let step: Double = 0.1

    public static func clamp(_ value: Double) -> Double {
        guard value.isFinite else { return defaultScale }
        let clamped = min(maxScale, max(minScale, value))
        return (clamped * 100.0).rounded() / 100.0
    }

    public static func stepped(_ value: Double, delta: Double) -> Double {
        guard delta.isFinite else { return clamp(value) }
        return clamp(clamp(value) + delta)
    }
}
