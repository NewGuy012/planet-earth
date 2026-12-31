import Foundation
import simd

public enum BodyKind: String, Codable, Sendable, CaseIterable {
    case star
    case planet
    case moon
}

public struct BodyCapabilities: OptionSet, Codable, Sendable, Hashable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let countries      = BodyCapabilities(rawValue: 1 << 0)
    public static let borders        = BodyCapabilities(rawValue: 1 << 1)
    public static let terrain        = BodyCapabilities(rawValue: 1 << 2)
    public static let weather        = BodyCapabilities(rawValue: 1 << 3)
    public static let timeZones      = BodyCapabilities(rawValue: 1 << 4)
    public static let wonders        = BodyCapabilities(rawValue: 1 << 5)
    public static let landmarks      = BodyCapabilities(rawValue: 1 << 6)
    public static let quiz           = BodyCapabilities(rawValue: 1 << 7)
    public static let moons          = BodyCapabilities(rawValue: 1 << 8)
    public static let spaceMissions  = BodyCapabilities(rawValue: 1 << 9)
    public static let elevationDEM   = BodyCapabilities(rawValue: 1 << 10)
    public static let dayNight       = BodyCapabilities(rawValue: 1 << 11)
}

public enum SurfaceShaderStyle: String, Codable, Sendable {
    case textured          // Standard day (+ optional night/terrain) equirectangular texture
    case solarPlasma       // Self-lit animated granulation & corona for the Sun
    case proceduralIo      // Volcanic sulfur & silicate calderas
    case proceduralEuropa  // Pale water-ice shell with reddish-brown lineae cracks
    case proceduralGanymede // Grooved icy/dark cratered terrain
    case proceduralCallisto // Dark heavily cratered ice-rock crust
    case proceduralTitan   // Dense amber nitrogen-methane haze
    case proceduralEnceladus // Bright white ice with blue tiger-stripe plumes
    case proceduralRocky   // Cratered rocky grey/dusty moon surface (Phobos, Deimos, Mimas, Titania, Miranda, Rhea, Triton)
}

public struct PlanetaryBody: Identifiable, Hashable, Sendable {
    public let id: String
    public let kind: BodyKind
    public let parentID: String?
    public let name: String
    public let subtitle: String
    public let meanRadiusKm: Double
    public let gravityMS2: Double
    public let meanTempC: Double
    public let axialTiltDeg: Double
    public let rotationPeriodHours: Double
    public let orbitalPeriodDays: Double
    public let distanceFromParentLabel: String
    public let atmosphereSummary: String
    public let atmosphereColor: SIMD3<Float>
    public let atmosphereIntensity: Float
    public let accentTint: SIMD3<Float> // Used for procedural moons & UI dots
    public let hasRings: Bool
    public let ringInnerRadius: Float   // Relative to body radius = 1.0
    public let ringOuterRadius: Float
    public let ringTint: SIMD3<Float>
    public let surfaceShaderStyle: SurfaceShaderStyle
    public let dayTextureName: String?
    public let nightTextureName: String?
    public let terrainTextureName: String?
    public let capabilities: BodyCapabilities
    public let overview: String
    public let funFacts: [String]
    // Visual orbital parameters when rendered as a moon around its parent planet
    public let visualOrbitRadius: Float
    public let visualOrbitInclinationDeg: Float
    public let visualOrbitSpeed: Float
    public let visualInitialPhaseRad: Float
    public let visualScaleRelativeToParent: Float

    public var isStar: Bool { kind == .star }
    public var isEarth: Bool { id == "earth" }
    public var supportsFlatProjections: Bool { kind != .star }
    public var diameterKm: Double { meanRadiusKm * 2.0 }
}

public enum SolarSystemCatalog {
    public static let allBodies: [PlanetaryBody] = [
        // MARK: - Star
        PlanetaryBody(
            id: "sun", kind: .star, parentID: nil,
            name: "Sun", subtitle: "G-Type Main-Sequence Star",
            meanRadiusKm: 696_340, gravityMS2: 274.0, meanTempC: 5_505,
            axialTiltDeg: 7.25, rotationPeriodHours: 609.12, orbitalPeriodDays: 0,
            distanceFromParentLabel: "Solar System Barycenter",
            atmosphereSummary: "Hydrogen (73%) & Helium (25%) plasma corona",
            atmosphereColor: SIMD3(1.0, 0.56, 0.16), atmosphereIntensity: 1.35,
            accentTint: SIMD3(1.0, 0.72, 0.25),
            hasRings: false, ringInnerRadius: 0, ringOuterRadius: 0, ringTint: .zero,
            surfaceShaderStyle: .solarPlasma,
            dayTextureName: "sun_day", nightTextureName: nil, terrainTextureName: nil,
            capabilities: [.spaceMissions],
            overview: "Contains 99.86% of the entire Solar System's mass. Nuclear fusion in its 15-million-°C core converts 600 million tons of hydrogen into helium every second, driving space weather and sustaining life on Earth.",
            funFacts: [
                "Light from the Sun reaches Earth in 8 minutes 20 seconds.",
                "Roughly 1.3 million Earths could fit inside the Sun.",
                "The Parker Solar Probe flies through its outer corona."
            ],
            visualOrbitRadius: 0, visualOrbitInclinationDeg: 0, visualOrbitSpeed: 0, visualInitialPhaseRad: 0, visualScaleRelativeToParent: 1
        ),

        // MARK: - Planets
        PlanetaryBody(
            id: "mercury", kind: .planet, parentID: "sun",
            name: "Mercury", subtitle: "Innermost Terrestrial Planet",
            meanRadiusKm: 2_439.7, gravityMS2: 3.7, meanTempC: 167,
            axialTiltDeg: 0.03, rotationPeriodHours: 1_407.6, orbitalPeriodDays: 87.97,
            distanceFromParentLabel: "57.9M km (0.39 AU)",
            atmosphereSummary: "Ultra-thin exosphere (O₂, Na, H₂, He)",
            atmosphereColor: SIMD3(0.68, 0.66, 0.62), atmosphereIntensity: 0.10,
            accentTint: SIMD3(0.70, 0.68, 0.64),
            hasRings: false, ringInnerRadius: 0, ringOuterRadius: 0, ringTint: .zero,
            surfaceShaderStyle: .textured,
            dayTextureName: "mercury_day", nightTextureName: nil, terrainTextureName: nil,
            capabilities: [.landmarks, .spaceMissions, .dayNight],
            overview: "The smallest and fastest planet in the Solar System, orbiting the Sun every 88 days. Its ancient, cratered crust conceals an oversized iron core spanning roughly 85% of the planet's radius.",
            funFacts: [
                "Surface temperatures swing from -180°C at night to +430°C by day.",
                "A single solar day on Mercury lasts 176 Earth days.",
                "Caloris Basin is a 1,550 km impact crater ringed by 2 km mountains."
            ],
            visualOrbitRadius: 0, visualOrbitInclinationDeg: 0, visualOrbitSpeed: 0, visualInitialPhaseRad: 0, visualScaleRelativeToParent: 1
        ),

        PlanetaryBody(
            id: "venus", kind: .planet, parentID: "sun",
            name: "Venus", subtitle: "Super-Greenhouse Terrestrial Planet",
            meanRadiusKm: 6_051.8, gravityMS2: 8.87, meanTempC: 464,
            axialTiltDeg: 177.4, rotationPeriodHours: -5_832.5, orbitalPeriodDays: 224.7,
            distanceFromParentLabel: "108.2M km (0.72 AU)",
            atmosphereSummary: "96.5% CO₂, sulfuric acid clouds (92 bar)",
            atmosphereColor: SIMD3(0.95, 0.78, 0.45), atmosphereIntensity: 0.90,
            accentTint: SIMD3(0.93, 0.78, 0.50),
            hasRings: false, ringInnerRadius: 0, ringOuterRadius: 0, ringTint: .zero,
            surfaceShaderStyle: .textured,
            dayTextureName: "venus_day", nightTextureName: nil, terrainTextureName: nil,
            capabilities: [.landmarks, .dayNight],
            overview: "Often called Earth's twin in size and density, Venus hides beneath crushing sulfuric-acid cloud decks that trap heat in a runaway greenhouse effect — making it hotter than Mercury.",
            funFacts: [
                "Venus rotates backward (retrograde) so slowly that a day exceeds its year.",
                "Surface atmospheric pressure equals being 900 m beneath Earth's ocean.",
                "Maxwell Montes towers 11 km above mean planetary radius."
            ],
            visualOrbitRadius: 0, visualOrbitInclinationDeg: 0, visualOrbitSpeed: 0, visualInitialPhaseRad: 0, visualScaleRelativeToParent: 1
        ),

        PlanetaryBody(
            id: "earth", kind: .planet, parentID: "sun",
            name: "Earth", subtitle: "Ocean World · Flagship Atlas",
            meanRadiusKm: 6_371.0088, gravityMS2: 9.807, meanTempC: 15,
            axialTiltDeg: 23.44, rotationPeriodHours: 23.934, orbitalPeriodDays: 365.256,
            distanceFromParentLabel: "149.6M km (1.00 AU)",
            atmosphereSummary: "78% N₂, 21% O₂, 1% Ar (1.013 bar)",
            atmosphereColor: SIMD3(0.28, 0.64, 1.0), atmosphereIntensity: 1.0,
            accentTint: SIMD3(0.28, 0.68, 1.0),
            hasRings: false, ringInnerRadius: 0, ringOuterRadius: 0, ringTint: .zero,
            surfaceShaderStyle: .textured,
            dayTextureName: "earth_day", nightTextureName: "earth_night", terrainTextureName: "earth_terrain",
            capabilities: [.countries, .borders, .terrain, .weather, .timeZones, .wonders, .landmarks, .quiz, .moons, .spaceMissions, .elevationDEM, .dayNight],
            overview: "The largest terrestrial planet and the only known world harboring life, liquid surface oceans (71%), active plate tectonics, a protective dipolar magnetosphere, and 195 sovereign nations.",
            funFacts: [
                "Axial tilt of 23.44° drives seasonal cycles across both hemispheres.",
                "The Moon stabilizes Earth's tilt and generates ocean tides.",
                "Home to the Mariana Trench (-10,984 m) and Mount Everest (+8,849 m)."
            ],
            visualOrbitRadius: 0, visualOrbitInclinationDeg: 0, visualOrbitSpeed: 0, visualInitialPhaseRad: 0, visualScaleRelativeToParent: 1
        ),

        PlanetaryBody(
            id: "mars", kind: .planet, parentID: "sun",
            name: "Mars", subtitle: "The Red Planet",
            meanRadiusKm: 3_389.5, gravityMS2: 3.721, meanTempC: -65,
            axialTiltDeg: 25.19, rotationPeriodHours: 24.623, orbitalPeriodDays: 686.98,
            distanceFromParentLabel: "227.9M km (1.52 AU)",
            atmosphereSummary: "95% CO₂, 2.6% N₂, 1.9% Ar (0.006 bar)",
            atmosphereColor: SIMD3(0.92, 0.50, 0.30), atmosphereIntensity: 0.55,
            accentTint: SIMD3(0.90, 0.44, 0.28),
            hasRings: false, ringInnerRadius: 0, ringOuterRadius: 0, ringTint: .zero,
            surfaceShaderStyle: .textured,
            dayTextureName: "mars_day", nightTextureName: nil, terrainTextureName: "mars_terrain",
            capabilities: [.terrain, .landmarks, .moons, .spaceMissions, .dayNight],
            overview: "A cold iron-oxide desert world sculpted by ancient rivers, colossal shield volcanoes, and canyon systems. Active NASA rovers explore Jezero and Gale Craters while SpaceX targets Arcadia Planitia for future Starship landings.",
            funFacts: [
                "Olympus Mons rises 21.9 km — nearly 2.5× the height of Mount Everest.",
                "Valles Marineris stretches 4,000 km — the width of the continental US.",
                "A Martian day (Sol) lasts 24 hours, 39 minutes, 35 seconds."
            ],
            visualOrbitRadius: 0, visualOrbitInclinationDeg: 0, visualOrbitSpeed: 0, visualInitialPhaseRad: 0, visualScaleRelativeToParent: 1
        ),

        PlanetaryBody(
            id: "jupiter", kind: .planet, parentID: "sun",
            name: "Jupiter", subtitle: "King of the Gas Giants",
            meanRadiusKm: 69_911, gravityMS2: 24.79, meanTempC: -110,
            axialTiltDeg: 3.13, rotationPeriodHours: 9.925, orbitalPeriodDays: 4_332.59,
            distanceFromParentLabel: "778.5M km (5.20 AU)",
            atmosphereSummary: "90% H₂, 10% He, ammonia cloud bands",
            atmosphereColor: SIMD3(0.86, 0.72, 0.54), atmosphereIntensity: 0.48,
            accentTint: SIMD3(0.86, 0.68, 0.50),
            hasRings: false, ringInnerRadius: 0, ringOuterRadius: 0, ringTint: .zero,
            surfaceShaderStyle: .textured,
            dayTextureName: "jupiter_day", nightTextureName: nil, terrainTextureName: nil,
            capabilities: [.landmarks, .moons, .spaceMissions, .dayNight],
            overview: "More than twice as massive as all other planets combined. Rapid 10-hour rotation whips its atmosphere into jet-stream bands and giant anticyclones like the centuries-old Great Red Spot.",
            funFacts: [
                "The Great Red Spot storm is wider than planet Earth.",
                "Four large Galilean moons — Io, Europa, Ganymede, and Callisto — orbit it.",
                "Has the shortest day of any planet at 9 hours 55 minutes."
            ],
            visualOrbitRadius: 0, visualOrbitInclinationDeg: 0, visualOrbitSpeed: 0, visualInitialPhaseRad: 0, visualScaleRelativeToParent: 1
        ),

        PlanetaryBody(
            id: "saturn", kind: .planet, parentID: "sun",
            name: "Saturn", subtitle: "Ringed Gas Giant",
            meanRadiusKm: 58_232, gravityMS2: 10.44, meanTempC: -140,
            axialTiltDeg: 26.73, rotationPeriodHours: 10.656, orbitalPeriodDays: 10_759.22,
            distanceFromParentLabel: "1.43B km (9.58 AU)",
            atmosphereSummary: "96% H₂, 3% He, pale gold ammonia haze",
            atmosphereColor: SIMD3(0.92, 0.84, 0.62), atmosphereIntensity: 0.45,
            accentTint: SIMD3(0.92, 0.82, 0.58),
            hasRings: true, ringInnerRadius: 1.28, ringOuterRadius: 2.38, ringTint: SIMD3(0.86, 0.78, 0.62),
            surfaceShaderStyle: .textured,
            dayTextureName: "saturn_day", nightTextureName: nil, terrainTextureName: nil,
            capabilities: [.moons, .spaceMissions, .dayNight],
            overview: "Adorned by the Solar System's brightest and broadest ring system — billions of water-ice particles spanning 282,000 km across yet averaging only tens of meters thick.",
            funFacts: [
                "Saturn's mean density (0.687 g/cm³) is less than liquid water.",
                "A hexagonal jet stream wraps cleanly around its north pole.",
                "Titan, its largest moon, hosts thick atmosphere and methane lakes."
            ],
            visualOrbitRadius: 0, visualOrbitInclinationDeg: 0, visualOrbitSpeed: 0, visualInitialPhaseRad: 0, visualScaleRelativeToParent: 1
        ),

        PlanetaryBody(
            id: "uranus", kind: .planet, parentID: "sun",
            name: "Uranus", subtitle: "Sideways Ice Giant",
            meanRadiusKm: 25_362, gravityMS2: 8.69, meanTempC: -195,
            axialTiltDeg: 97.77, rotationPeriodHours: -17.24, orbitalPeriodDays: 30_688.5,
            distanceFromParentLabel: "2.87B km (19.2 AU)",
            atmosphereSummary: "83% H₂, 15% He, 2.3% methane (cyan tint)",
            atmosphereColor: SIMD3(0.55, 0.88, 0.92), atmosphereIntensity: 0.58,
            accentTint: SIMD3(0.55, 0.88, 0.92),
            hasRings: true, ringInnerRadius: 1.48, ringOuterRadius: 1.88, ringTint: SIMD3(0.68, 0.84, 0.88),
            surfaceShaderStyle: .textured,
            dayTextureName: "uranus_day", nightTextureName: nil, terrainTextureName: nil,
            capabilities: [.moons, .dayNight],
            overview: "Tipped nearly flat onto its side with a 97.8° axial tilt, Uranus effectively rolls around the Sun, plunging each pole into 42 years of continuous sunlight followed by 42 years of night.",
            funFacts: [
                "Records the coldest planetary atmosphere temperature at -224°C.",
                "Its moons are named after characters from Shakespeare and Alexander Pope.",
                "Encircled by 13 narrow, faint vertical rings."
            ],
            visualOrbitRadius: 0, visualOrbitInclinationDeg: 0, visualOrbitSpeed: 0, visualInitialPhaseRad: 0, visualScaleRelativeToParent: 1
        ),

        PlanetaryBody(
            id: "neptune", kind: .planet, parentID: "sun",
            name: "Neptune", subtitle: "Windy Outermost Ice Giant",
            meanRadiusKm: 24_622, gravityMS2: 11.15, meanTempC: -200,
            axialTiltDeg: 28.32, rotationPeriodHours: 16.11, orbitalPeriodDays: 60_182,
            distanceFromParentLabel: "4.50B km (30.1 AU)",
            atmosphereSummary: "80% H₂, 19% He, methane + supersonic winds",
            atmosphereColor: SIMD3(0.26, 0.48, 0.98), atmosphereIntensity: 0.68,
            accentTint: SIMD3(0.28, 0.52, 0.98),
            hasRings: false, ringInnerRadius: 0, ringOuterRadius: 0, ringTint: .zero,
            surfaceShaderStyle: .textured,
            dayTextureName: "neptune_day", nightTextureName: nil, terrainTextureName: nil,
            capabilities: [.moons, .spaceMissions, .dayNight],
            overview: "The first planet discovered by mathematical prediction rather than direct observation. Supersonic winds roar past 2,100 km/h across its cobalt-blue methane cloud tops.",
            funFacts: [
                "Completed its first full orbit since discovery (1846) in July 2011.",
                "Triton orbits Neptune backward and erupts icy nitrogen geysers.",
                "Sunlight at Neptune is 900× dimmer than on Earth."
            ],
            visualOrbitRadius: 0, visualOrbitInclinationDeg: 0, visualOrbitSpeed: 0, visualInitialPhaseRad: 0, visualScaleRelativeToParent: 1
        ),

        // MARK: - Moons / Natural Satellites (14 Major Moons)
        PlanetaryBody(
            id: "moon", kind: .moon, parentID: "earth",
            name: "Moon", subtitle: "Earth's Natural Satellite",
            meanRadiusKm: 1_737.4, gravityMS2: 1.62, meanTempC: -20,
            axialTiltDeg: 6.68, rotationPeriodHours: 655.7, orbitalPeriodDays: 27.32,
            distanceFromParentLabel: "384,400 km from Earth",
            atmosphereSummary: "Hard vacuum (trace exosphere)",
            atmosphereColor: SIMD3(0.6, 0.65, 0.72), atmosphereIntensity: 0.0,
            accentTint: SIMD3(0.82, 0.82, 0.80),
            hasRings: false, ringInnerRadius: 0, ringOuterRadius: 0, ringTint: .zero,
            surfaceShaderStyle: .textured,
            dayTextureName: "moon_day", nightTextureName: nil, terrainTextureName: nil,
            capabilities: [.landmarks, .spaceMissions, .dayNight],
            overview: "Tidally locked to Earth, the Moon formed ~4.5 billion years ago from debris ejected by a giant Mars-sized impact. Its ancient highlands and dark basaltic maria preserve early Solar System history.",
            funFacts: [
                "Apollo 11 landed in the Sea of Tranquility on July 20, 1969.",
                "Drifts away from Earth at roughly 3.8 cm per year.",
                "Shackleton Crater's permanently shadowed floor holds water ice."
            ],
            visualOrbitRadius: 1.95, visualOrbitInclinationDeg: 5.1, visualOrbitSpeed: 0.14, visualInitialPhaseRad: 0.8, visualScaleRelativeToParent: 0.11
        ),

        PlanetaryBody(
            id: "phobos", kind: .moon, parentID: "mars",
            name: "Phobos", subtitle: "Inner Moon of Mars",
            meanRadiusKm: 11.27, gravityMS2: 0.0057, meanTempC: -40,
            axialTiltDeg: 0, rotationPeriodHours: 7.65, orbitalPeriodDays: 0.319,
            distanceFromParentLabel: "9,376 km from Mars",
            atmosphereSummary: "None (airless captured asteroid-like body)",
            atmosphereColor: .zero, atmosphereIntensity: 0,
            accentTint: SIMD3(0.64, 0.56, 0.50),
            hasRings: false, ringInnerRadius: 0, ringOuterRadius: 0, ringTint: .zero,
            surfaceShaderStyle: .proceduralRocky,
            dayTextureName: nil, nightTextureName: nil, terrainTextureName: nil,
            capabilities: [.dayNight],
            overview: "Orbits closer to its planet than any other known moon — rising in the west and setting in the east twice each Martian day. Stickney Crater spans nearly half its width.",
            funFacts: ["Tidal forces slowly pull Phobos inward toward Mars.", "Escape velocity is just 11.4 m/s (a strong leap!)."],
            visualOrbitRadius: 1.52, visualOrbitInclinationDeg: 1.1, visualOrbitSpeed: 0.42, visualInitialPhaseRad: 0.4, visualScaleRelativeToParent: 0.055
        ),

        PlanetaryBody(
            id: "deimos", kind: .moon, parentID: "mars",
            name: "Deimos", subtitle: "Outer Moon of Mars",
            meanRadiusKm: 6.2, gravityMS2: 0.003, meanTempC: -40,
            axialTiltDeg: 0, rotationPeriodHours: 30.3, orbitalPeriodDays: 1.263,
            distanceFromParentLabel: "23,463 km from Mars",
            atmosphereSummary: "None (airless)",
            atmosphereColor: .zero, atmosphereIntensity: 0,
            accentTint: SIMD3(0.72, 0.64, 0.55),
            hasRings: false, ringInnerRadius: 0, ringOuterRadius: 0, ringTint: .zero,
            surfaceShaderStyle: .proceduralRocky,
            dayTextureName: nil, nightTextureName: nil, terrainTextureName: nil,
            capabilities: [.dayNight],
            overview: "Mars's smaller, smoother outer satellite, blanketed in fine regolith that softens its impact craters. Appears star-like from the Martian surface.",
            funFacts: ["Takes 30.3 hours to complete one orbit around Mars.", "Named after the Greek figure representing dread."],
            visualOrbitRadius: 1.98, visualOrbitInclinationDeg: 1.8, visualOrbitSpeed: 0.22, visualInitialPhaseRad: 2.5, visualScaleRelativeToParent: 0.042
        ),

        PlanetaryBody(
            id: "io", kind: .moon, parentID: "jupiter",
            name: "Io", subtitle: "Volcanic Galilean Moon",
            meanRadiusKm: 1_821.6, gravityMS2: 1.796, meanTempC: -143,
            axialTiltDeg: 0.05, rotationPeriodHours: 42.46, orbitalPeriodDays: 1.769,
            distanceFromParentLabel: "421,700 km from Jupiter",
            atmosphereSummary: "Thin sulfur dioxide (SO₂) volcanic gas",
            atmosphereColor: SIMD3(0.95, 0.85, 0.30), atmosphereIntensity: 0.14,
            accentTint: SIMD3(0.95, 0.82, 0.28),
            hasRings: false, ringInnerRadius: 0, ringOuterRadius: 0, ringTint: .zero,
            surfaceShaderStyle: .proceduralIo,
            dayTextureName: nil, nightTextureName: nil, terrainTextureName: nil,
            capabilities: [.dayNight],
            overview: "The most volcanically active world in the Solar System, flexed continuously by tidal heating from Jupiter, Europa, and Ganymede. Over 400 active volcanoes resurface it in golden sulfur.",
            funFacts: ["Volcanic plumes erupt up to 500 km into space.", "Locked in a 4:2:1 Laplace orbital resonance with Europa & Ganymede."],
            visualOrbitRadius: 1.48, visualOrbitInclinationDeg: 0.5, visualOrbitSpeed: 0.38, visualInitialPhaseRad: 0.2, visualScaleRelativeToParent: 0.068
        ),

        PlanetaryBody(
            id: "europa", kind: .moon, parentID: "jupiter",
            name: "Europa", subtitle: "Ocean-Bearing Ice Moon",
            meanRadiusKm: 1_560.8, gravityMS2: 1.315, meanTempC: -171,
            axialTiltDeg: 0.1, rotationPeriodHours: 85.23, orbitalPeriodDays: 3.551,
            distanceFromParentLabel: "671,100 km from Jupiter",
            atmosphereSummary: "Trace oxygen exosphere",
            atmosphereColor: SIMD3(0.75, 0.85, 0.98), atmosphereIntensity: 0.12,
            accentTint: SIMD3(0.82, 0.78, 0.72),
            hasRings: false, ringInnerRadius: 0, ringOuterRadius: 0, ringTint: .zero,
            surfaceShaderStyle: .proceduralEuropa,
            dayTextureName: nil, nightTextureName: nil, terrainTextureName: nil,
            capabilities: [.spaceMissions, .dayNight],
            overview: "Beneath its smooth, fractured water-ice shell lies a global salty subsurface ocean holding roughly twice the liquid water of all Earth's oceans combined — a prime target for astrobiology.",
            funFacts: ["Target of NASA's Europa Clipper spacecraft.", "Reddish-brown lineae cracks trace tidal stress across the ice."],
            visualOrbitRadius: 1.82, visualOrbitInclinationDeg: 0.9, visualOrbitSpeed: 0.27, visualInitialPhaseRad: 1.7, visualScaleRelativeToParent: 0.062
        ),

        PlanetaryBody(
            id: "ganymede", kind: .moon, parentID: "jupiter",
            name: "Ganymede", subtitle: "Largest Moon in Solar System",
            meanRadiusKm: 2_634.1, gravityMS2: 1.428, meanTempC: -163,
            axialTiltDeg: 0.2, rotationPeriodHours: 171.7, orbitalPeriodDays: 7.155,
            distanceFromParentLabel: "1.07M km from Jupiter",
            atmosphereSummary: "Ultra-thin oxygen exosphere",
            atmosphereColor: SIMD3(0.66, 0.70, 0.78), atmosphereIntensity: 0.08,
            accentTint: SIMD3(0.68, 0.64, 0.58),
            hasRings: false, ringInnerRadius: 0, ringOuterRadius: 0, ringTint: .zero,
            surfaceShaderStyle: .proceduralGanymede,
            dayTextureName: nil, nightTextureName: nil, terrainTextureName: nil,
            capabilities: [.dayNight],
            overview: "Larger than planet Mercury, Ganymede is the only moon known to generate its own intrinsic magnetic field, producing shimmering auroral belts inside Jupiter's magnetosphere.",
            funFacts: ["Measures 5,268 km in diameter — 8% wider than Mercury.", "May harbor layered oceans sandwiched between high-pressure ice."],
            visualOrbitRadius: 2.20, visualOrbitInclinationDeg: 1.4, visualOrbitSpeed: 0.19, visualInitialPhaseRad: 3.4, visualScaleRelativeToParent: 0.082
        ),

        PlanetaryBody(
            id: "callisto", kind: .moon, parentID: "jupiter",
            name: "Callisto", subtitle: "Ancient Cratered Galilean Moon",
            meanRadiusKm: 2_410.3, gravityMS2: 1.235, meanTempC: -139,
            axialTiltDeg: 0.2, rotationPeriodHours: 400.5, orbitalPeriodDays: 16.69,
            distanceFromParentLabel: "1.88M km from Jupiter",
            atmosphereSummary: "Trace CO₂ and O₂ exosphere",
            atmosphereColor: .zero, atmosphereIntensity: 0,
            accentTint: SIMD3(0.50, 0.48, 0.44),
            hasRings: false, ringInnerRadius: 0, ringOuterRadius: 0, ringTint: .zero,
            surfaceShaderStyle: .proceduralCallisto,
            dayTextureName: nil, nightTextureName: nil, terrainTextureName: nil,
            capabilities: [.dayNight],
            overview: "The outermost Galilean moon bears the oldest, most heavily cratered surface in the Solar System. Its low radiation environment makes it a compelling site for future human bases.",
            funFacts: ["Valhalla multi-ring impact basin spans nearly 3,800 km.", "Orbits safely outside Jupiter's fiercest radiation belts."],
            visualOrbitRadius: 2.62, visualOrbitInclinationDeg: 1.9, visualOrbitSpeed: 0.12, visualInitialPhaseRad: 5.0, visualScaleRelativeToParent: 0.074
        ),

        PlanetaryBody(
            id: "titan", kind: .moon, parentID: "saturn",
            name: "Titan", subtitle: "Hazy Methane-Lake World",
            meanRadiusKm: 2_574.7, gravityMS2: 1.352, meanTempC: -179,
            axialTiltDeg: 0.3, rotationPeriodHours: 382.7, orbitalPeriodDays: 15.95,
            distanceFromParentLabel: "1.22M km from Saturn",
            atmosphereSummary: "94% N₂, 5% CH₄ dense orange haze (1.45 bar)",
            atmosphereColor: SIMD3(0.95, 0.66, 0.26), atmosphereIntensity: 0.92,
            accentTint: SIMD3(0.90, 0.66, 0.30),
            hasRings: false, ringInnerRadius: 0, ringOuterRadius: 0, ringTint: .zero,
            surfaceShaderStyle: .proceduralTitan,
            dayTextureName: nil, nightTextureName: nil, terrainTextureName: nil,
            capabilities: [.spaceMissions, .dayNight],
            overview: "The only moon with a dense atmosphere thicker than Earth's and the only world besides Earth with stable surface rivers, rain, and seas — filled with liquid methane and ethane.",
            funFacts: ["ESA's Huygens probe landed on Titan in 2005.", "NASA's Dragonfly rotorcraft is designed to fly across its dunes."],
            visualOrbitRadius: 2.75, visualOrbitInclinationDeg: 1.2, visualOrbitSpeed: 0.14, visualInitialPhaseRad: 1.1, visualScaleRelativeToParent: 0.084
        ),

        PlanetaryBody(
            id: "enceladus", kind: .moon, parentID: "saturn",
            name: "Enceladus", subtitle: "Geyser-Jetting Ice Moon",
            meanRadiusKm: 252.1, gravityMS2: 0.113, meanTempC: -198,
            axialTiltDeg: 0, rotationPeriodHours: 32.9, orbitalPeriodDays: 1.37,
            distanceFromParentLabel: "238,000 km from Saturn",
            atmosphereSummary: "Water-vapor plumes from south polar fractures",
            atmosphereColor: SIMD3(0.75, 0.90, 1.0), atmosphereIntensity: 0.26,
            accentTint: SIMD3(0.90, 0.94, 0.98),
            hasRings: false, ringInnerRadius: 0, ringOuterRadius: 0, ringTint: .zero,
            surfaceShaderStyle: .proceduralEnceladus,
            dayTextureName: nil, nightTextureName: nil, terrainTextureName: nil,
            capabilities: [.dayNight],
            overview: "One of the brightest objects in the Solar System, coated in fresh snow-white water ice. Towering cryovolcanic plumes blast water, salts, and organic molecules out of its 'tiger stripe' fractures.",
            funFacts: ["Plume spray feeds Saturn's diffuse outer E-ring.", "Cassini flew straight through its geysers to sample its ocean."],
            visualOrbitRadius: 2.48, visualOrbitInclinationDeg: 0.6, visualOrbitSpeed: 0.29, visualInitialPhaseRad: 3.1, visualScaleRelativeToParent: 0.048
        ),

        PlanetaryBody(
            id: "mimas", kind: .moon, parentID: "saturn",
            name: "Mimas", subtitle: "Inner Icy Moon of Saturn",
            meanRadiusKm: 198.2, gravityMS2: 0.064, meanTempC: -209,
            axialTiltDeg: 0, rotationPeriodHours: 22.6, orbitalPeriodDays: 0.942,
            distanceFromParentLabel: "185,540 km from Saturn",
            atmosphereSummary: "None (airless)",
            atmosphereColor: .zero, atmosphereIntensity: 0,
            accentTint: SIMD3(0.76, 0.76, 0.78),
            hasRings: false, ringInnerRadius: 0, ringOuterRadius: 0, ringTint: .zero,
            surfaceShaderStyle: .proceduralRocky,
            dayTextureName: nil, nightTextureName: nil, terrainTextureName: nil,
            capabilities: [.dayNight],
            overview: "Dominated by the 130 km Herschel Crater, giving Mimas an uncanny resemblance to a sci-fi space station. Gravity from Mimas carves the sharp Cassini Division gap in Saturn's rings.",
            funFacts: ["Smallest known astronomical body rounded by self-gravity.", "Recent orbital wobble data hints at a young subsurface ocean."],
            visualOrbitRadius: 2.98, visualOrbitInclinationDeg: 2.1, visualOrbitSpeed: 0.35, visualInitialPhaseRad: 4.9, visualScaleRelativeToParent: 0.040
        ),

        PlanetaryBody(
            id: "rhea", kind: .moon, parentID: "saturn",
            name: "Rhea", subtitle: "Second-Largest Saturnian Moon",
            meanRadiusKm: 763.8, gravityMS2: 0.264, meanTempC: -174,
            axialTiltDeg: 0, rotationPeriodHours: 108.4, orbitalPeriodDays: 4.518,
            distanceFromParentLabel: "527,108 km from Saturn",
            atmosphereSummary: "Extremely tenuous O₂ and CO₂ exosphere",
            atmosphereColor: .zero, atmosphereIntensity: 0,
            accentTint: SIMD3(0.80, 0.80, 0.82),
            hasRings: false, ringInnerRadius: 0, ringOuterRadius: 0, ringTint: .zero,
            surfaceShaderStyle: .proceduralRocky,
            dayTextureName: nil, nightTextureName: nil, terrainTextureName: nil,
            capabilities: [.dayNight],
            overview: "A bright, heavily cratered ball of roughly three-quarters water ice and one-quarter rock streaked by towering bright icy cliffs called wispy terrain.",
            funFacts: ["Bright ray craters mark relatively recent icy impacts.", "Orbits within Saturn's outer magnetosphere."],
            visualOrbitRadius: 3.16, visualOrbitInclinationDeg: 1.5, visualOrbitSpeed: 0.18, visualInitialPhaseRad: 2.1, visualScaleRelativeToParent: 0.056
        ),

        PlanetaryBody(
            id: "titania", kind: .moon, parentID: "uranus",
            name: "Titania", subtitle: "Largest Moon of Uranus",
            meanRadiusKm: 788.4, gravityMS2: 0.379, meanTempC: -203,
            axialTiltDeg: 0, rotationPeriodHours: 208.9, orbitalPeriodDays: 8.706,
            distanceFromParentLabel: "435,910 km from Uranus",
            atmosphereSummary: "Trace CO₂ exosphere",
            atmosphereColor: .zero, atmosphereIntensity: 0,
            accentTint: SIMD3(0.76, 0.74, 0.72),
            hasRings: false, ringInnerRadius: 0, ringOuterRadius: 0, ringTint: .zero,
            surfaceShaderStyle: .proceduralRocky,
            dayTextureName: nil, nightTextureName: nil, terrainTextureName: nil,
            capabilities: [.dayNight],
            overview: "Uranus's largest satellite is scarred by Messina Chasma, a 1,500 km canyon system formed when its interior froze and expanded early in Solar System history.",
            funFacts: ["Discovered by William Herschel in 1787.", "Named after the fairy queen in Shakespeare's A Midsummer Night's Dream."],
            visualOrbitRadius: 2.18, visualOrbitInclinationDeg: 4.0, visualOrbitSpeed: 0.18, visualInitialPhaseRad: 0.6, visualScaleRelativeToParent: 0.064
        ),

        PlanetaryBody(
            id: "miranda", kind: .moon, parentID: "uranus",
            name: "Miranda", subtitle: "Patchwork Ice Moon of Uranus",
            meanRadiusKm: 235.8, gravityMS2: 0.079, meanTempC: -213,
            axialTiltDeg: 0, rotationPeriodHours: 33.9, orbitalPeriodDays: 1.413,
            distanceFromParentLabel: "129,390 km from Uranus",
            atmosphereSummary: "None (airless)",
            atmosphereColor: .zero, atmosphereIntensity: 0,
            accentTint: SIMD3(0.74, 0.76, 0.78),
            hasRings: false, ringInnerRadius: 0, ringOuterRadius: 0, ringTint: .zero,
            surfaceShaderStyle: .proceduralRocky,
            dayTextureName: nil, nightTextureName: nil, terrainTextureName: nil,
            capabilities: [.dayNight],
            overview: "Hosts Verona Rupes — the tallest known cliff in the Solar System at ~20 km high. Its scrambled chevron terrain suggests dramatic tectonic resurfacing or ancient breakup and re-accretion.",
            funFacts: ["A pebble dropped from Verona Rupes would fall for ~12 minutes."],
            visualOrbitRadius: 2.52, visualOrbitInclinationDeg: 4.3, visualOrbitSpeed: 0.30, visualInitialPhaseRad: 3.7, visualScaleRelativeToParent: 0.044
        ),

        PlanetaryBody(
            id: "triton", kind: .moon, parentID: "neptune",
            name: "Triton", subtitle: "Retrograde Kuiper-Belt Moon",
            meanRadiusKm: 1_353.4, gravityMS2: 0.779, meanTempC: -235,
            axialTiltDeg: 0, rotationPeriodHours: -141.0, orbitalPeriodDays: -5.877,
            distanceFromParentLabel: "354,759 km from Neptune",
            atmosphereSummary: "Tenuous nitrogen & methane atmosphere",
            atmosphereColor: SIMD3(0.72, 0.80, 0.94), atmosphereIntensity: 0.22,
            accentTint: SIMD3(0.84, 0.78, 0.76),
            hasRings: false, ringInnerRadius: 0, ringOuterRadius: 0, ringTint: .zero,
            surfaceShaderStyle: .proceduralRocky,
            dayTextureName: nil, nightTextureName: nil, terrainTextureName: nil,
            capabilities: [.dayNight],
            overview: "Neptune's largest moon orbits backward — proof that it is a captured Kuiper Belt object akin to Pluto. Voyager 2 caught active nitrogen geysers erupting 8 km above its cantaloupe-textured icy crust.",
            funFacts: ["One of the coldest measured worlds at -235°C.", "Slowly spiraling inward over billions of years."],
            visualOrbitRadius: 2.02, visualOrbitInclinationDeg: 22.0, visualOrbitSpeed: -0.22, visualInitialPhaseRad: 1.4, visualScaleRelativeToParent: 0.072
        )
    ]

    public static let byID: [String: PlanetaryBody] = Dictionary(uniqueKeysWithValues: allBodies.map { ($0.id, $0) })

    public static var earth: PlanetaryBody { byID["earth"]! }
    public static var mars: PlanetaryBody { byID["mars"]! }
    public static var sun: PlanetaryBody { byID["sun"]! }
    public static var moon: PlanetaryBody { byID["moon"]! }

    public static var primaryBodies: [PlanetaryBody] {
        allBodies.filter { $0.kind == .star || $0.kind == .planet }
    }

    public static func moons(of parentID: String) -> [PlanetaryBody] {
        allBodies.filter { $0.kind == .moon && $0.parentID == parentID }
    }

    public static func body(id: String) -> PlanetaryBody {
        byID[id] ?? earth
    }
}
