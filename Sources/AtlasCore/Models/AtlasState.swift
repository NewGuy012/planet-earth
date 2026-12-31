import Foundation

public struct MapOverlays: Codable, Hashable, Sendable {
    public var borders: Bool = true
    public var terrain: Bool = false
    public var weather: Bool = false
    public var timeZones: Bool = false
    public var wonders: Bool = true
    public var moons: Bool = true
    public var spaceMissions: Bool = true
    public var constellations: Bool = true
    public var dayNight: Bool = true
    public var spaceXEasterEgg: Bool = false
    /// When nil, uses live system UTC time for the solar terminator.
    public var solarTimeOverride: Date? = nil

    public init() {}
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

    public var subtitle: String {
        switch self {
        case .locateOnGlobe: "Spin & click the target"
        case .nameHighlighted: "Identify the highlighted nation"
        case .clueDeduction: "Deduce from progressive clues"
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

    public var categoryTitle: String {
        switch self {
        case .explore: "Explore"
        case .measure: "Measure"
        case .quiz: "Quiz"
        }
    }
}

public enum SelectionTarget: Hashable, Sendable {
    case country(Country)
    case body(PlanetaryBody)
    case landmark(PlanetaryLandmark)
    case mission(SpaceMission)
    case constellation(Constellation)
}

public enum WeatherDataSourceStatus: Equatable, Sendable {
    case idle
    case loading
    case live(Date)
    case offlineFallback(String)

    public var label: String {
        switch self {
        case .idle: "Weather Off"
        case .loading: "Syncing NOAA/NASA…"
        case .live(let date):
            "Live · \(date.formatted(date: .omitted, time: .shortened))"
        case .offlineFallback:
            "Offline Snapshot"
        }
    }
}

public struct CapitalWeather: Equatable, Sendable {
    public let temperatureC: Double
    public let humidityPercent: Int
    public let windSpeedKmh: Double
    public let weatherCode: Int
    public let fetchedAt: Date

    public init(temperatureC: Double, humidityPercent: Int, windSpeedKmh: Double, weatherCode: Int, fetchedAt: Date = .now) {
        self.temperatureC = temperatureC
        self.humidityPercent = humidityPercent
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

    public var conditionLabel: String {
        switch weatherCode {
        case 0: "Clear Sky"
        case 1: "Mainly Clear"
        case 2: "Partly Cloudy"
        case 3: "Overcast"
        case 45, 48: "Fog"
        case 51...57: "Drizzle"
        case 61...67: "Rain"
        case 71...77, 85, 86: "Snow"
        case 80...82: "Showers"
        case 95...99: "Thunderstorm"
        default: "Clear"
        }
    }
}
