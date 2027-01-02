import Foundation

public struct Country: Codable, Identifiable, Hashable, Sendable {
    public let id: UInt8
    public let isoA3: String
    public let name: String
    public let officialName: String
    public let acceptedAliases: [String]
    public let capital: String
    public let capitalLat: Double
    public let capitalLon: Double
    public let centroidLat: Double
    public let centroidLon: Double
    public let region: String
    public let subregion: String
    public let population: Int64
    public let areaKm2: Double
    public let languages: [String]
    public let currency: String
    public let timezoneIdentifier: String
    public let flagEmoji: String
    public let summary: String
    public let clues: [String]
    public let isMicrostate: Bool
    public let boundingSpanDeg: Double

    public var formattedPopulation: String {
        if population >= 1_000_000_000 {
            return String(format: "%.2fB", Double(population) / 1_000_000_000.0)
        } else if population >= 1_000_000 {
            return String(format: "%.1fM", Double(population) / 1_000_000.0)
        } else if population >= 1_000 {
            return String(format: "%.0fK", Double(population) / 1_000.0)
        }
        return "\(population)"
    }

    public var formattedArea: String {
        guard areaKm2.isFinite, areaKm2 >= 0 else { return "0 km²" }
        if areaKm2 >= 1_000_000 {
            return String(format: "%.2fM km²", areaKm2 / 1_000_000.0)
        }
        if areaKm2 < 10 {
            return String(format: "%.2f km²", areaKm2)
        }
        return "\(Int(areaKm2.rounded()).formatted()) km²"
    }

    public func currentLocalTimeString(referenceDate: Date = .now) -> String {
        let safeLon = centroidLon.isFinite ? max(-180.0, min(180.0, centroidLon)) : 0.0
        let offsetSeconds = TimeZone(identifier: timezoneIdentifier)?.secondsFromGMT(for: referenceDate)
            ?? (Int((safeLon / 15.0).rounded()) * 3600)
        return AtlasRepository.formatHHMM(referenceDate: referenceDate, offsetSeconds: offsetSeconds)
    }
}
