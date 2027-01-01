import Foundation
import simd

/// Keplerian orbital parameters for eccentric, inclined bodies in the 3D Solar System orrery (Pluto & Halley's Comet).
public struct EccentricOrbitSpec: Hashable, Sendable, Identifiable {
    public let id: String
    public let semiMajorAxis: Float
    public let eccentricity: Float
    public let inclinationDeg: Float
    public let ascendingNodeDeg: Float
    public let argPeriapsisDeg: Float
    public let angularSpeed: Float
    public let initialMeanAnomalyRad: Float

    public var perihelion: Float { semiMajorAxis * (1.0 - eccentricity) }
    public var aphelion: Float { semiMajorAxis * (1.0 + eccentricity) }

    public init(
        id: String,
        semiMajorAxis: Float,
        eccentricity: Float,
        inclinationDeg: Float,
        ascendingNodeDeg: Float,
        argPeriapsisDeg: Float,
        angularSpeed: Float,
        initialMeanAnomalyRad: Float
    ) {
        self.id = id
        self.semiMajorAxis = semiMajorAxis
        self.eccentricity = eccentricity
        self.inclinationDeg = inclinationDeg
        self.ascendingNodeDeg = ascendingNodeDeg
        self.argPeriapsisDeg = argPeriapsisDeg
        self.angularSpeed = angularSpeed
        self.initialMeanAnomalyRad = initialMeanAnomalyRad
    }
}

public struct SolarSystemZone: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let subtitle: String
    public let distanceLabel: String
    public let innerRadius: Float
    public let outerRadius: Float
    public let labelAngleRad: Float
    public let accentColor: SIMD3<Float>
    public let summary: String
    public let keyFacts: [String]
}

public enum HalleyCometInfo {
    public static let name = "Halley's Comet"
    public static let designation = "1P/Halley"
    public static let orbitalPeriodYears = 75.3
    public static let lastPerihelion = "Feb 9, 1986"
    public static let nextPerihelion = "Jul 28, 2061"
    public static let nucleusDimensions = "15 × 8 × 8 km"
    public static let inclinationDeg = 162.3
    public static let eccentricity = 0.967
    public static let meteorShowers = "Eta Aquariids (May) & Orionids (Oct)"
    public static let linkedMissionID = "giotto"
    public static let overview = "The archetype of short-period comets, Halley swings from beyond Neptune to inside Venus's orbit every ~75 years on a steeply tilted retrograde path. Every human generation gets roughly one shot to see it with the naked eye."
    public static let tailPhysics = "Comets actually sprout two tails that always point away from the Sun: a straight electric-blue ion tail pushed by the solar wind, and a curved golden dust tail pushed gently by sunlight pressure."
}

public struct MarsTransferState: Equatable, Sendable {
    public static let optimalPhaseDeg: Double = 44.3
    public static let windowToleranceDeg: Double = 10.0
    public static let deltaVTotalKmS: Double = 5.6
    public static let cruiseDays: Int = 259

    public var phaseAngleDeg: Double = 0
    public var isWindowOpen: Bool = false
    public var earthMarsDistanceAU: Double = 1.0
    public var oneWayLightMinutes: Double = 8.3
    public var transferProgress: Double?
    public var outcomeLabel: String?

    public init() {}
}

public enum SolarSystemEventPreset: String, CaseIterable, Identifiable, Sendable {
    case planetParade = "parade"
    case solarEclipse = "solar-eclipse"
    case lunarEclipse = "lunar-eclipse"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .planetParade: "Planet Parade"
        case .solarEclipse: "Solar Eclipse"
        case .lunarEclipse: "Lunar Eclipse"
        }
    }

    public var shortTitle: String {
        switch self {
        case .planetParade: "Parade"
        case .solarEclipse: "Solar Eclipse"
        case .lunarEclipse: "Lunar Eclipse"
        }
    }

    public var icon: String {
        switch self {
        case .planetParade: "sparkles"
        case .solarEclipse: "circle.circle.fill"
        case .lunarEclipse: "moon.fill"
        }
    }

    public var badgeLabel: String {
        switch self {
        case .planetParade: "GRAND SYZYGY"
        case .solarEclipse: "TOTAL SOLAR ECLIPSE"
        case .lunarEclipse: "TOTAL LUNAR ECLIPSE"
        }
    }

    public var scienceFact: String {
        switch self {
        case .planetParade:
            "All planets align along one heliocentric ray—a rare planetary parade echoing NASA's 1977 Voyager Grand Tour."
        case .solarEclipse:
            "The Moon is ~400× smaller than the Sun and ~400× closer, matching its ~0.5° sky width to cast a dark umbra on Earth."
        case .lunarEclipse:
            "Earth blocks direct sunlight while its atmosphere refracts long red wavelengths into the umbra, turning the Moon copper-red."
        }
    }
}

public struct SolarEventState: Equatable, Sendable {
    public var preset: SolarSystemEventPreset
    /// -1.0 (approaching) ... 0.0 (peak syzygy / totality) ... +1.0 (departing)
    public var phase: Double
    public var isSweeping: Bool

    public init(preset: SolarSystemEventPreset = .planetParade, phase: Double = 0.0, isSweeping: Bool = false) {
        self.preset = preset
        self.phase = phase
        self.isSweeping = isSweeping
    }

    public var phaseStatusLabel: String {
        let absP = abs(phase)
        switch preset {
        case .planetParade:
            if absP < 0.06 { return "Exact Syzygy" }
            if absP < 0.35 { return "Tight Alignment" }
            return phase < 0 ? "Converging" : "Drifting Apart"
        case .solarEclipse:
            if absP < 0.09 { return "Peak Totality" }
            if absP < 0.42 { return "Partial Eclipse" }
            return phase < 0 ? "Approaching" : "Departing"
        case .lunarEclipse:
            if absP < 0.16 { return "Blood Moon Totality" }
            if absP < 0.48 { return "Partial Umbra" }
            return phase < 0 ? "Entering Shadow" : "Exiting Shadow"
        }
    }
}

public enum SizeLineupFocus: String, CaseIterable, Identifiable, Sendable {
    case allWithSun = "sun"
    case planets = "planets"
    case rockyWorlds = "rocky"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .allWithSun: "All + Sun"
        case .planets: "Planets"
        case .rockyWorlds: "Rocky Worlds"
        }
    }

    public var icon: String {
        switch self {
        case .allWithSun: "sun.max.fill"
        case .planets: "globe.americas.fill"
        case .rockyWorlds: "circle.grid.2x2.fill"
        }
    }
}

public struct SizeLineupEntry: Equatable, Sendable {
    public let bodyID: String
    public let position: SIMD3<Float>
    public let visualRadius: Float
    public let earthDiameterRatio: Double
    public let earthVolumeRatio: Double

    public init(
        bodyID: String,
        position: SIMD3<Float>,
        visualRadius: Float,
        earthDiameterRatio: Double,
        earthVolumeRatio: Double
    ) {
        self.bodyID = bodyID
        self.position = position
        self.visualRadius = visualRadius
        self.earthDiameterRatio = earthDiameterRatio
        self.earthVolumeRatio = earthVolumeRatio
    }

    public static func comparisonSubtitle(for body: PlanetaryBody) -> String {
        let earthR = SolarSystemCatalog.earth.meanRadiusKm
        let dRatio = body.meanRadiusKm / earthR
        let vRatio = dRatio * dRatio * dRatio
        if body.id == "earth" {
            return "1.00× Reference · \(Int(body.diameterKm.rounded()).formatted()) km diameter"
        }
        let dStr = dRatio >= 10.0 ? String(format: "%.1f×", dRatio) : String(format: "%.2f×", dRatio)
        let vStr: String
        if vRatio >= 2.0 {
            vStr = "\(Int(vRatio.rounded()).formatted()) Earths by volume"
        } else if vRatio >= 0.85 {
            vStr = "≈ Earth's twin by volume"
        } else {
            let inv = Int((1.0 / max(1e-6, vRatio)).rounded())
            vStr = "\(inv.formatted())× smaller by volume"
        }
        return "\(dStr) Earth width · \(vStr)"
    }
}

public enum SolarSystemPhenomenaCatalog {
    /// Pluto crosses inside Neptune's orrery radius (14.90) at perihelion (13.24) while tilted 17.16°.
    public static let plutoOrbit = EccentricOrbitSpec(
        id: "pluto",
        semiMajorAxis: 17.6,
        eccentricity: 0.248,
        inclinationDeg: 17.16,
        ascendingNodeDeg: 110.3,
        argPeriapsisDeg: 113.8,
        angularSpeed: 0.032,
        initialMeanAnomalyRad: 1.05
    )

    /// Halley's Comet retrograde (162.3° inclination) orbit sweeping from Mercury's neighborhood past Neptune.
    public static let halleyOrbit = EccentricOrbitSpec(
        id: "halley",
        semiMajorAxis: 11.6,
        eccentricity: 0.78,
        inclinationDeg: 162.3,
        ascendingNodeDeg: 58.4,
        argPeriapsisDeg: 111.3,
        angularSpeed: 0.145,
        initialMeanAnomalyRad: 0.82
    )

    public static let zones: [SolarSystemZone] = [
        SolarSystemZone(
            id: "habitable-zone",
            name: "Habitable Zone",
            subtitle: "Goldilocks Region",
            distanceLabel: "0.95 – 1.37 AU",
            innerRadius: 3.95,
            outerRadius: 5.55,
            labelAngleRad: 2.35,
            accentColor: SIMD3(0.22, 0.88, 0.56),
            summary: "The orbital shell where solar irradiance allows liquid water to persist on a rocky planet's surface given sufficient atmospheric pressure. Earth sits comfortably inside; Mars hovers near the cold outer edge.",
            keyFacts: [
                "Venus lies too close (0.72 AU), triggering a runaway CO₂ greenhouse.",
                "Mars (1.52 AU) once hosted rivers and lakes with a thicker atmosphere.",
                "Ice moons like Europa & Enceladus prove tidal heating creates habitable oceans well outside this band."
            ]
        ),
        SolarSystemZone(
            id: "frost-line",
            name: "Frost Line",
            subtitle: "Snow Line Condensation Boundary",
            distanceLabel: "~2.7 AU",
            innerRadius: 6.45,
            outerRadius: 6.45,
            labelAngleRad: 0.55,
            accentColor: SIMD3(0.36, 0.86, 1.0),
            summary: "The distance from the young Sun where temperatures dropped low enough for water, ammonia, and methane to freeze into solid ice grains — explaining why rocky worlds formed inside and giant planets grew outside.",
            keyFacts: [
                "Beyond this line, abundant ice accelerated planetary core growth to >10 Earth masses.",
                "Massive outer cores rapidly captured hydrogen & helium to become Jupiter and Saturn.",
                "Ceres and hydrated carbonaceous asteroids preserve water right across this boundary."
            ]
        ),
        SolarSystemZone(
            id: "asteroid-belt",
            name: "Main Asteroid Belt",
            subtitle: "Rocky Remnants Between Mars & Jupiter",
            distanceLabel: "2.2 – 3.2 AU",
            innerRadius: 6.05,
            outerRadius: 6.95,
            labelAngleRad: -0.95,
            accentColor: SIMD3(0.76, 0.70, 0.60),
            summary: "Millions of rocky and metallic planetesimals prevented from coalescing into a planet by Jupiter's relentless gravitational resonances. Despite Hollywood myths, asteroids are separated by millions of kilometers.",
            keyFacts: [
                "Total mass is only ~3% of Earth's Moon — Ceres alone holds roughly one-third.",
                "Kirkwood gaps mark orbital resonances cleared by Jupiter's gravity.",
                "Spacecraft like Dawn, Lucy, and Psyche fly through it effortlessly."
            ]
        ),
        SolarSystemZone(
            id: "kuiper-belt",
            name: "Kuiper Belt",
            subtitle: "Icy Outer Reservoir Beyond Neptune",
            distanceLabel: "30 – 50 AU",
            innerRadius: 15.8,
            outerRadius: 20.8,
            labelAngleRad: -2.25,
            accentColor: SIMD3(0.56, 0.76, 1.0),
            summary: "A vast torus of frozen methane, ammonia, and water-ice bodies sculpted by Neptune's migration. It is the source of short-period comets and home to dwarf planets like Pluto, Haumea, Makemake, and Eris.",
            keyFacts: [
                "20× wider and roughly 20–200× more massive than the Main Asteroid Belt.",
                "New Horizons explored Pluto (2015) and contact binary Arrokoth (2019).",
                "Wait — look closely out beyond Neptune when zoomed far out for faint deep-space signals."
            ]
        )
    ]

    public static func zone(id: String) -> SolarSystemZone? {
        zones.first { $0.id == id }
    }
}
