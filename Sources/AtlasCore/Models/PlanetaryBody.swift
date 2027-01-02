import Foundation
import simd

public enum BodyKind: String, Sendable, CaseIterable {
    case star
    case planet
    case dwarfPlanet
    case moon
}

public struct BodyCapabilities: OptionSet, Sendable, Hashable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let countries      = BodyCapabilities(rawValue: 1 << 0)
    public static let borders        = BodyCapabilities(rawValue: 1 << 1)
    public static let terrain        = BodyCapabilities(rawValue: 1 << 2)
    public static let weather        = BodyCapabilities(rawValue: 1 << 3)
    public static let timeZones      = BodyCapabilities(rawValue: 1 << 4)
    public static let landmarks      = BodyCapabilities(rawValue: 1 << 5)
    public static let moons          = BodyCapabilities(rawValue: 1 << 6)
    public static let dayNight       = BodyCapabilities(rawValue: 1 << 7)
}

public enum SurfaceShaderStyle: String, Sendable {
    case textured          // Standard day (+ optional night/terrain) equirectangular texture
    case solarPlasma       // Self-lit animated granulation & corona for the Sun
    case proceduralIo      // Volcanic sulfur & silicate calderas
    case proceduralEuropa  // Pale water-ice shell with reddish-brown lineae cracks
    case proceduralGanymede // Grooved icy/dark cratered terrain
    case proceduralCallisto // Dark heavily cratered ice-rock crust
    case proceduralTitan   // Dense amber nitrogen-methane haze
    case proceduralEnceladus // Bright white ice with blue tiger-stripe plumes
    case proceduralRocky   // Cratered rocky grey/dusty moon surface (Phobos, Deimos, Mimas, Titania, Miranda, Rhea, Triton, Charon)
    case proceduralPluto   // Nitrogen/methane ice plains with dark Cthulhu band & bright Tombaugh Regio heart
}

public struct PlanetaryLayer: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let innerRadiusFraction: Float
    public let outerRadiusFraction: Float
    public let color: SIMD3<Float>
    public let emissive: Float
    public let depthLabel: String
    public let tempLabel: String
    public let stateLabel: String
    public let composition: String

    public init(
        id: String,
        name: String,
        innerRadiusFraction: Float,
        outerRadiusFraction: Float,
        color: SIMD3<Float>,
        emissive: Float = 0.0,
        depthLabel: String,
        tempLabel: String,
        stateLabel: String,
        composition: String
    ) {
        self.id = id
        self.name = name
        self.innerRadiusFraction = innerRadiusFraction
        self.outerRadiusFraction = outerRadiusFraction
        self.color = color
        self.emissive = emissive
        self.depthLabel = depthLabel
        self.tempLabel = tempLabel
        self.stateLabel = stateLabel
        self.composition = composition
    }
}

public struct SurfaceExperience: Hashable, Sendable {
    public let survivalTime: String
    public let feelTag: String
    public let summary: String

    public init(survivalTime: String, feelTag: String, summary: String) {
        self.survivalTime = survivalTime
        self.feelTag = feelTag
        self.summary = summary
    }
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
    public let signatureRecord: String
    public let funFacts: [String]
    public let surfaceExperience: SurfaceExperience
    public let reclassificationNote: String?
    // Visual orbital parameters when rendered as a moon around its parent planet
    public let visualOrbitRadius: Float
    public let visualOrbitInclinationDeg: Float
    public let visualOrbitSpeed: Float
    public let visualInitialPhaseRad: Float
    public let visualScaleRelativeToParent: Float

    public var interiorLayers: [PlanetaryLayer] {
        PlanetaryInteriorCatalog.layers(for: id)
    }

    public init(
        id: String, kind: BodyKind, parentID: String?,
        name: String, subtitle: String,
        meanRadiusKm: Double, gravityMS2: Double, meanTempC: Double,
        axialTiltDeg: Double, rotationPeriodHours: Double, orbitalPeriodDays: Double,
        distanceFromParentLabel: String, atmosphereSummary: String,
        atmosphereColor: SIMD3<Float>, atmosphereIntensity: Float, accentTint: SIMD3<Float>,
        hasRings: Bool, ringInnerRadius: Float, ringOuterRadius: Float, ringTint: SIMD3<Float>,
        surfaceShaderStyle: SurfaceShaderStyle, dayTextureName: String?, nightTextureName: String?, terrainTextureName: String?,
        capabilities: BodyCapabilities, overview: String,
        signatureRecord: String, funFacts: [String],
        surfaceExperience: SurfaceExperience,
        reclassificationNote: String? = nil,
        visualOrbitRadius: Float, visualOrbitInclinationDeg: Float, visualOrbitSpeed: Float,
        visualInitialPhaseRad: Float, visualScaleRelativeToParent: Float
    ) {
        self.id = id; self.kind = kind; self.parentID = parentID
        self.name = name; self.subtitle = subtitle
        self.meanRadiusKm = meanRadiusKm; self.gravityMS2 = gravityMS2; self.meanTempC = meanTempC
        self.axialTiltDeg = axialTiltDeg; self.rotationPeriodHours = rotationPeriodHours; self.orbitalPeriodDays = orbitalPeriodDays
        self.distanceFromParentLabel = distanceFromParentLabel; self.atmosphereSummary = atmosphereSummary
        self.atmosphereColor = atmosphereColor; self.atmosphereIntensity = atmosphereIntensity; self.accentTint = accentTint
        self.hasRings = hasRings; self.ringInnerRadius = ringInnerRadius; self.ringOuterRadius = ringOuterRadius; self.ringTint = ringTint
        self.surfaceShaderStyle = surfaceShaderStyle; self.dayTextureName = dayTextureName; self.nightTextureName = nightTextureName; self.terrainTextureName = terrainTextureName
        self.capabilities = capabilities; self.overview = overview
        self.signatureRecord = signatureRecord; self.funFacts = funFacts
        self.surfaceExperience = surfaceExperience
        self.reclassificationNote = reclassificationNote
        self.visualOrbitRadius = visualOrbitRadius; self.visualOrbitInclinationDeg = visualOrbitInclinationDeg
        self.visualOrbitSpeed = visualOrbitSpeed; self.visualInitialPhaseRad = visualInitialPhaseRad
        self.visualScaleRelativeToParent = visualScaleRelativeToParent
    }

    public var isStar: Bool { kind == .star }
    public var isEarth: Bool { id == "earth" }
    public var supportsFlatProjections: Bool { kind != .star }
    public var diameterKm: Double { meanRadiusKm * 2.0 }

    /// Gentle visual axial spin rate (deg/sec) for single-body 3D view; negative for retrograde worlds.
    public var visualAutoSpinDegPerSec: Float {
        let sign: Float = rotationPeriodHours < 0 ? -1.0 : 1.0
        let period = abs(rotationPeriodHours)
        let magnitude: Float
        if period <= 12.0 {
            magnitude = 3.2
        } else if period <= 20.0 {
            magnitude = 2.6
        } else if period <= 36.0 {
            magnitude = 2.1
        } else {
            magnitude = 1.5
        }
        return sign * magnitude
    }
}

public struct SolarSystemOrbitSpec: Hashable, Sendable {
    public let bodyID: String
    public let orbitRadius: Float
    public let visualRadius: Float
    public let angularSpeed: Float
    public let inclinationDeg: Float
    public let initialPhaseRad: Float
    public let spinSpeedDegPerSec: Float

    public init(
        bodyID: String,
        orbitRadius: Float,
        visualRadius: Float,
        angularSpeed: Float,
        inclinationDeg: Float,
        initialPhaseRad: Float,
        spinSpeedDegPerSec: Float
    ) {
        self.bodyID = bodyID
        self.orbitRadius = orbitRadius
        self.visualRadius = visualRadius
        self.angularSpeed = angularSpeed
        self.inclinationDeg = inclinationDeg
        self.initialPhaseRad = initialPhaseRad
        self.spinSpeedDegPerSec = spinSpeedDegPerSec
    }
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
            capabilities: [],
            overview: "Contains 99.86% of the entire Solar System's mass. Nuclear fusion in its 15-million-°C core converts 600 million tons of hydrogen into helium every second, driving space weather and sustaining life on Earth.",
            signatureRecord: "99.86% of the Solar System's mass",
            funFacts: [
                "Sunlight takes ~8 minutes 20 seconds to reach Earth — yet photons spend ~100,000 years bouncing out of the dense solar interior first.",
                "About 1.3 million Earths could fit inside the Sun's volume.",
                "Because it is plasma rather than solid rock, the equator spins faster (~25 days) than the poles (~35 days).",
                "Every ~11 years, the Sun's magnetic north and south poles completely flip."
            ],
            surfaceExperience: SurfaceExperience(
                survivalTime: "Instant plasma",
                feelTag: "28× weight · No solid floor",
                summary: "No ground to stand on — just a blinding 5,500 °C ocean of boiling magnetic plasma roaring louder than a million jet engines. You'd vaporize into glowing atoms thousands of kilometers before getting close."
            ),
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
            capabilities: [.landmarks, .dayNight],
            overview: "The smallest and fastest planet in the Solar System, orbiting the Sun every 88 days. Its ancient, cratered crust conceals an oversized iron core spanning roughly 85% of the planet's radius.",
            signatureRecord: "Fastest orbiting planet · 47 km/s",
            funFacts: [
                "A full solar day (sunrise to sunrise) lasts 176 Earth days — twice as long as a single 88-day Mercurian year.",
                "Mercury is slowly shrinking as its cooling core pulls the crust inward, buckling giant cliffs hundreds of kilometers long.",
                "Despite roasting near the Sun, permanently shadowed polar craters harbor thick deposits of frozen water ice.",
                "Named for the fleet-footed Roman messenger god because it darts across Earth's sky faster than any other planet."
            ],
            surfaceExperience: SurfaceExperience(
                survivalTime: "~2 sec",
                feelTag: "0.38× weight · 1.3 m jump",
                summary: "In a pitch-black sky, the Sun looms 3× wider and 7× brighter than on Earth — and even pauses and drifts backward briefly at noon. Step into a crater shadow and the floor plunges from pizza-oven +430 °C to -180 °C."
            ),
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
            capabilities: [.dayNight],
            overview: "Often called Earth's twin in size and density, Venus hides beneath crushing sulfuric-acid cloud decks that trap heat in a runaway greenhouse effect — making it hotter than Mercury.",
            signatureRecord: "Hottest planet · Day longer than year",
            funFacts: [
                "One full rotation takes 243 Earth days — longer than its 225-day orbit around the Sun.",
                "High-altitude cloud decks whip around the entire globe in just 4 days — roughly 60× faster than the ground below.",
                "Venus hosts more mapped volcanoes than any other planet, with tens of thousands dotting its basaltic plains.",
                "Named after the Roman goddess of love, it is the only planet named for a female deity."
            ],
            surfaceExperience: SurfaceExperience(
                survivalTime: "< 1 sec",
                feelTag: "0.90× weight · 92× air pressure",
                summary: "Soupy air presses down like being 900 m underwater while 464 °C heat melts lead on the volcanic rocks. Sulfuric-acid rain falls from dim amber skies only to evaporate mid-air, and the Sun rises lazily in the west."
            ),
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
            capabilities: [.countries, .borders, .terrain, .weather, .timeZones, .landmarks, .moons, .dayNight],
            overview: "The largest terrestrial planet and the only known world harboring life, liquid surface oceans (71%), active plate tectonics, a protective dipolar magnetosphere, and 195 sovereign nations.",
            signatureRecord: "Only known living world",
            funFacts: [
                "Named from Old English ertha (\"ground\") — the only planet not named after a Greco-Roman god.",
                "Earth's inner iron core shifts and spins at a slightly different rate than the crust and mantle above it.",
                "Over 70% of Earth's seafloor remains unmapped at high resolution — we know Mars and the Moon in finer detail.",
                "Tidal friction slows Earth's day by ~1.7 ms per century as the Moon drifts away by ~3.8 cm every year."
            ],
            surfaceExperience: SurfaceExperience(
                survivalTime: "Thrive indefinitely",
                feelTag: "1.0× weight · Breathable air",
                summary: "Crisp blue skies, liquid rain, ocean breezes, and a cozy 1-bar atmosphere that lets you step outside without a spacesuit. The only spot in the Solar System where you can grab a coffee and enjoy the view."
            ),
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
            capabilities: [.terrain, .landmarks, .moons, .dayNight],
            overview: "A cold iron-oxide desert world sculpted by ancient rivers, colossal shield volcanoes, and canyon systems. Active NASA rovers explore Jezero and Gale Craters while SpaceX targets Arcadia Planitia for future Starship landings.",
            signatureRecord: "Solar System's tallest volcano",
            funFacts: [
                "Named for the Roman god of war because its rusty iron-oxide dust glows distinctly red to the naked eye.",
                "A Martian solar day (called a sol) runs 24 hours 39 minutes — uncannily close to a day on Earth.",
                "Mars has a starkly lopsided crust: flat, low northern plains contrast with ancient cratered southern highlands.",
                "Seasonal dust storms can swell until they engulf the entire planet, dimming skies for months at a time."
            ],
            surfaceExperience: SurfaceExperience(
                survivalTime: "~2 min (no suit)",
                feelTag: "0.38× weight · 1.3 m jump",
                summary: "Butterscotch daytime skies shift into eerie pale-blue sunsets while rusty dust drifts through whisper-quiet winds. You could easily dunk on a 3-meter hoop, though the thin CO₂ air demands a pressurized suit."
            ),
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
            capabilities: [.landmarks, .moons, .dayNight],
            overview: "More than twice as massive as all other planets combined. Rapid 10-hour rotation whips its atmosphere into jet-stream bands and giant anticyclones like the centuries-old Great Red Spot.",
            signatureRecord: "Most massive · 9.9-hour shortest day",
            funFacts: [
                "Over 1,300 Earths could fit inside Jupiter's volume, yet a single day zips past in under 10 hours.",
                "Rapid spin flattens its poles noticeably, making Jupiter's equator roughly 7% wider than its pole-to-pole height.",
                "Juno revealed geometric clusters of cyclones framing both poles — eight swirling around a central storm in the north.",
                "Jupiter also wears faint, dusty rings discovered by Voyager 1 in 1979, fed by micrometeoroid impacts on small inner moons."
            ],
            surfaceExperience: SurfaceExperience(
                survivalTime: "< 1 sec",
                feelTag: "2.5× weight · No solid floor",
                summary: "You'd plunge endlessly through swirling ammonia clouds lit by superbolts of lightning 1,000× stronger than Earth's, feeling 2.5× heavier all the way down. Deeper still, pressure squeezes hydrogen into an ocean of liquid metal."
            ),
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
            capabilities: [.moons, .dayNight],
            overview: "Adorned by the Solar System's brightest and broadest ring system — billions of water-ice particles spanning 282,000 km across yet averaging only tens of meters thick.",
            signatureRecord: "Only planet less dense than water",
            funFacts: [
                "With a mean density of 0.687 g/cm³, Saturn would float if you somehow found a cosmic ocean big enough.",
                "A bizarre six-sided jet stream nearly 30,000 km wide has swirled around its north pole for decades.",
                "Saturn's bright icy rings are surprisingly young — likely under 400 million years old and slowly raining onto the planet.",
                "Rapid 10.7-hour spin bulges its equator nearly 12,000 km wider than its pole-to-pole diameter."
            ],
            surfaceExperience: SurfaceExperience(
                survivalTime: "< 1 sec",
                feelTag: "1.06× weight · No solid floor",
                summary: "Surprisingly Earth-like gravity — until you realize there's nowhere to stand and 1,800 km/h winds are shredding the pale gold clouds. Look up while falling and luminous icy rings arch across the entire sky."
            ),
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
            signatureRecord: "Extreme 97.8° sideways tilt",
            funFacts: [
                "Discoverer William Herschel originally tried to name it Georgium Sidus (\"George's Star\") after King George III.",
                "Uranus's named moons honor characters from William Shakespeare and Alexander Pope rather than classical gods.",
                "It was the first planet discovered with a telescope (1781), doubling the known span of the Solar System overnight.",
                "Radiating almost no excess internal heat, its upper cloud tops reach -224 °C — the coldest planetary atmosphere recorded."
            ],
            surfaceExperience: SurfaceExperience(
                survivalTime: "< 1 sec",
                feelTag: "0.89× weight · No solid floor",
                summary: "You'd actually feel slightly lighter than on Earth while plummeting through freezing cyan clouds that smell like rotten eggs (hydrogen sulfide). Thousands of kilometers deeper, crushing pressure squeezes methane into glittering diamond rain."
            ),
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
            capabilities: [.moons, .dayNight],
            overview: "The first planet discovered by mathematical prediction rather than direct observation. Supersonic winds roar past 2,100 km/h across its cobalt-blue methane cloud tops.",
            signatureRecord: "Fastest planetary winds · 2,100 km/h",
            funFacts: [
                "Neptune completed its very first full orbit since its 1846 discovery on July 12, 2011 — 165 Earth years later.",
                "It radiates more than twice as much heat energy as it receives from the distant Sun.",
                "Its faint dark rings carry bright, clumpy arcs kept unexpectedly bunched together by nearby moon Galatea.",
                "Galileo actually sketched Neptune in 1612–1613 while watching Jupiter, mistaking the slow blue speck for a star."
            ],
            surfaceExperience: SurfaceExperience(
                survivalTime: "< 1 sec",
                feelTag: "1.14× weight · 2,100 km/h winds",
                summary: "Supersonic winds faster than a fighter jet scream through deep cobalt methane clouds under a Sun no brighter than a distant streetlight. Sink into its slushy, superheated mantle and it literally hails diamonds."
            ),
            visualOrbitRadius: 0, visualOrbitInclinationDeg: 0, visualOrbitSpeed: 0, visualInitialPhaseRad: 0, visualScaleRelativeToParent: 1
        ),

        // MARK: - Moons / Natural Satellites (15 Major Moons)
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
            capabilities: [.landmarks, .dayNight],
            overview: "Tidally locked to Earth, the Moon formed ~4.5 billion years ago from debris ejected by a giant Mars-sized impact. Its ancient highlands and dark basaltic maria preserve early Solar System history.",
            signatureRecord: "Steadies Earth's tilt & drives tides",
            funFacts: [
                "The Moon drifts away from Earth by ~3.8 cm every year — roughly the pace your fingernails grow.",
                "Moonquakes can ring through its dry, rigid crust for 10 minutes or longer, far outlasting typical earthquakes.",
                "Retroreflectors left by Apollo crews still bounce laser pulses from Earth to track our distance to millimeter precision.",
                "Its dark lava plains were named maria (Latin for \"seas\") by early astronomers who mistook basalt for water."
            ],
            surfaceExperience: SurfaceExperience(
                survivalTime: "~15 sec (vacuum)",
                feelTag: "0.17× weight · 3.0 m jump",
                summary: "Dead-silent charcoal dust crunches underfoot — smelling faintly like spent gunpowder once you're back in the airlock. Every stride becomes a slow-motion bunny hop beneath a brilliant blue Earth hanging frozen in a black sky."
            ),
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
            signatureRecord: "Orbits closer than any other moon",
            funFacts: [
                "Named after the Greek god of fear, one of the twin sons who accompanied Ares (Mars) into battle.",
                "Phobos spirals ~1.8 meters closer to Mars each century; in ~50 million years it will shatter into a ring or crash.",
                "Long parallel grooves crossing its crust are likely stretch fractures carved as Mars's tidal pull tears it apart.",
                "Its density is under 2 g/cm³, hinting at a porous rubble pile held together loosely rather than solid rock."
            ],
            surfaceExperience: SurfaceExperience(
                survivalTime: "~15 sec (vacuum)",
                feelTag: "0.0006× g · Jump into space!",
                summary: "You'd weigh less than a deck of cards — a casual hop sends you drifting hundreds of meters up for minutes, and a hard throw puts a baseball into orbit. Overhead, Mars fills nearly a quarter of the sky like a rusty wall."
            ),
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
            signatureRecord: "Tiny escape velocity · ~20 km/h",
            funFacts: [
                "Named for the Greek spirit of dread, brother to Phobos and son of the war god Ares.",
                "Astronomer Asaph Hall discovered both Martian moons in 1877 — barely a week apart, after nearly giving up.",
                "From Mars's surface, Deimos looks too small to cause a total solar eclipse, crossing the Sun like a tiny dark dot.",
                "Its ~20 km/h escape velocity is slow enough to match a brisk bicycle sprint."
            ],
            surfaceExperience: SurfaceExperience(
                survivalTime: "~15 sec (vacuum)",
                feelTag: "0.0003× g · Escape leap!",
                summary: "Barely any gravity at all — push off briskly with your toes and you could launch yourself right off the moon into Martian orbit. Mars hangs calmly overhead as a bright orange disk 20× wider than our full Moon."
            ),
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
            signatureRecord: "Most volcanically active world",
            funFacts: [
                "Jupiter's immense gravity flexes Io's solid rock crust up and down by up to 100 meters — five times Earth's highest ocean tides.",
                "Volcanic gases stripped from Io feed a glowing donut of plasma wrapping all the way around Jupiter.",
                "Constant eruptions resurface the moon so fast that not a single impact crater survives long enough to see.",
                "Some silicate lava lakes burn hotter than 1,600 °C — far hotter than any modern volcano on Earth."
            ],
            surfaceExperience: SurfaceExperience(
                survivalTime: "< 1 sec (radiation)",
                feelTag: "0.18× weight · 2.7 m jump",
                summary: "Sulfur snow drifts gently down from 400 km volcanic umbrella plumes while molten lava lakes glow across a pizza-colored plain. Jupiter fills a colossal slice of the sky and bathes the ground in lethal radiation."
            ),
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
            capabilities: [.dayNight],
            overview: "Beneath its smooth, fractured water-ice shell lies a global salty subsurface ocean holding roughly twice the liquid water of all Earth's oceans combined — a prime target for astrobiology.",
            signatureRecord: "Twice Earth's water under ice",
            funFacts: [
                "Discovered by Galileo in 1610 alongside Io, Ganymede, and Callisto — the first moons ever found orbiting another planet.",
                "Europa's icy shell is geologically newborn at ~40–90 million years old, leaving it remarkably free of large craters.",
                "Fierce radiation from Jupiter splits surface water ice into oxygen and hydrogen, potentially feeding ocean chemistry below.",
                "Hubble and Galileo spotted tantalizing hints of temporary water-vapor plumes erupting dozens of kilometers skyward."
            ],
            surfaceExperience: SurfaceExperience(
                survivalTime: "~15 sec (vacuum)",
                feelTag: "0.13× weight · 3.7 m jump",
                summary: "You'd skate across jagged -171 °C ice ridges criss-crossed with rusty salt cracks while Jupiter looms 24× wider than our full Moon. Just 15–25 km beneath your boots sloshes a pitch-black ocean deeper than all Earth's seas."
            ),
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
            signatureRecord: "Largest moon · Bigger than Mercury",
            funFacts: [
                "Measuring ~77% the width of Mars, Ganymede would easily qualify as a planet if it orbited the Sun directly.",
                "Its swaying auroral belts helped reveal a hidden salty ocean conducting electricity beneath the icy crust.",
                "Locked in a 1:2:4 orbital resonance with Europa and Io, the trio tug each other like cosmic clockwork every week.",
                "NASA's Juno probe captured eerie radio waves near Ganymede and converted them into haunting sci-fi audio."
            ],
            surfaceExperience: SurfaceExperience(
                survivalTime: "~15 sec (vacuum)",
                feelTag: "0.15× weight · 3.4 m jump",
                summary: "Pale grooved ice fields stretch to the horizon beneath shimmering ribbons of auroras sparked by Ganymede's own magnetic field. You'd bounce three meters high per leap with striped Jupiter glowing softly overhead."
            ),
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
            signatureRecord: "Oldest, most cratered surface",
            funFacts: [
                "Valhalla, its largest multi-ring impact basin, ripples concentric shockwave ridges nearly 3,800 km wide.",
                "Escaping strong tidal heating from Jupiter left Callisto's rock-and-ice interior only partially separated.",
                "Surface radiation is roughly 10,000× weaker than on Io, making Callisto the prime Galilean site for crewed outposts.",
                "Bright starbursts around younger craters expose clean water ice dug out from beneath billions of years of dark dust."
            ],
            surfaceExperience: SurfaceExperience(
                survivalTime: "~15 sec (vacuum)",
                feelTag: "0.13× weight · 4.0 m jump",
                summary: "Ancient dust-coated ice pocked with bright sparkling impact craters stretches to the horizon, safely outside Jupiter's fiercest radiation belts. A single springy hop clears a one-story house in eerie, airless stillness."
            ),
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
            capabilities: [.dayNight],
            overview: "The only moon with a dense atmosphere thicker than Earth's and the only world besides Earth with stable surface rivers, rain, and seas — filled with liquid methane and ethane.",
            signatureRecord: "Only moon with a thick atmosphere",
            funFacts: [
                "Titan's surface pressure is 1.45× Earth's, so you'd need an oxygen mask and heated parka rather than a stiff pressure suit.",
                "Water ice freezes as hard as granite at -179 °C, forming the bedrock, mountains, and river pebbles around its methane seas.",
                "Because gravity is 1/7th Earth's and the air is dense, rain droplets fall as slowly as snowflakes.",
                "Kraken Mare alone holds more liquid hydrocarbons than all of Earth's known oil and natural gas reserves combined."
            ],
            surfaceExperience: SurfaceExperience(
                survivalTime: "Needs heat & O₂",
                feelTag: "0.14× g · Flap wings & fly!",
                summary: "No bulky pressure suit needed — just an oxygen mask and heated parka against -179 °C air and slow, giant raindrops of liquid methane. Under glowing orange twilight, thick air plus low gravity let you fly by flapping strapped-on wings!"
            ),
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
            signatureRecord: "Most reflective world · ~99% albedo",
            funFacts: [
                "Fresh snow falling from its geysers pushes Enceladus's albedo near 0.99 — bouncing back almost all sunlight that hits it.",
                "Those south-polar water-ice plumes continuously feed and replenish Saturn's vast, misty outer E ring.",
                "Cassini tasted molecular hydrogen, salts, and silica nanoparticles — strong hints of warm seafloor hydrothermal vents.",
                "All four \"tiger stripe\" vents — Alexandria, Cairo, Baghdad, and Damascus — are named after cities in One Thousand and One Nights."
            ],
            surfaceExperience: SurfaceExperience(
                survivalTime: "~15 sec (vacuum)",
                feelTag: "0.01× g · 40 m leap!",
                summary: "Blindingly bright powder snow — the most reflective world in the Solar System — squeaks underfoot while supersonic ice geysers shoot straight into space. Saturn's glowing rings slice edge-on across a starry black sky."
            ),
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
            signatureRecord: "Smallest world rounded by gravity",
            funFacts: [
                "Its 130 km Herschel Crater spans nearly a third of the moon's width — a slightly harder hit might have shattered Mimas.",
                "Infrared maps revealed a surprising \"Pac-Man\" heat pattern created by electrons baking and hardening its leading icy face.",
                "Tiny wobbles in Mimas's orbit point to a surprisingly young global ocean hidden 20–30 km beneath an ancient-looking crust.",
                "Named after a Greek mythological giant when William Herschel discovered it in 1789."
            ],
            surfaceExperience: SurfaceExperience(
                survivalTime: "~15 sec (vacuum)",
                feelTag: "0.007× g · 75 m leap!",
                summary: "Standing inside gargantuan Herschel Crater feels like exploring the dish of a frozen sci-fi battle station. One playful jump lofts you higher than a 20-story building while Saturn fills nearly a third of the sky."
            ),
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
            signatureRecord: "Saturn's second-largest moon",
            funFacts: [
                "Nearly every square kilometer is packed with overlapping craters preserved across billions of years.",
                "Two colossal basins — Tirawa and Mamaldi — span roughly 360 km and 480 km across a moon just 1,528 km wide.",
                "Early Cassini readings briefly sparked talk of faint rings around Rhea, though follow-up surveys ruled them out.",
                "Its ultra-thin O₂ and CO₂ exosphere is continually knocked free by charged particles in Saturn's magnetic field."
            ],
            surfaceExperience: SurfaceExperience(
                survivalTime: "~15 sec (vacuum)",
                feelTag: "0.03× g · 18 m leap",
                summary: "Towering bright fractures of pure water ice gleam like frozen waterfalls across a rugged, cratered snowball. Every stride sends you sailing in dreamlike slow motion under Saturn's golden disk and crisp ring shadows."
            ),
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
            signatureRecord: "Largest moon of Uranus",
            funFacts: [
                "Named after the Queen of the Fairies in Shakespeare's A Midsummer Night's Dream after William Herschel's 1787 discovery.",
                "Messina Chasma runs over 1,500 km long — roughly the distance from London to Rome.",
                "Over Uranus's 84-year orbit, seasonal sunlight shifts frost of carbon dioxide back and forth between hemispheres.",
                "Its blend of roughly half rock and half ice makes Titania almost twice as dense as Saturn's fluffier icy moons."
            ],
            surfaceExperience: SurfaceExperience(
                survivalTime: "~15 sec (vacuum)",
                feelTag: "0.04× g · 13 m leap",
                summary: "A hushed -203 °C frostscape split by canyons wider than the Grand Canyon, where pale cyan Uranus hovers tilted on its side with faint vertical rings. Sunlight is 370× dimmer than on Earth — about as bright as late twilight."
            ),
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
            signatureRecord: "Tallest known cliff · 20 km drop",
            funFacts: [
                "Named for the heroine of Shakespeare's The Tempest, matching Uranus's literary moon-naming tradition.",
                "Its mismatched patchwork of canyons, ridges, and chevrons earned it the nickname \"Frankenstein Moon.\"",
                "Voyager 2 snapped all our close-up photos in a single 1986 flyby, leaving Miranda's entire northern hemisphere still unmapped.",
                "At just 472 km across, Miranda is the smallest and innermost of Uranus's five major round moons."
            ],
            surfaceExperience: SurfaceExperience(
                survivalTime: "~15 sec (vacuum)",
                feelTag: "0.008× g · 12-min cliff fall",
                summary: "Peer over Verona Rupes — a sheer 20 km ice cliff — and drop a pebble: it falls in eerie slow motion for 12 whole minutes before touching down. Overhead, turquoise Uranus glows serenely in perpetual near-twilight."
            ),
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
            signatureRecord: "Largest moon orbiting backward",
            funFacts: [
                "Tidal drag is slowly pulling Triton inward; in ~3.6 billion years it will likely shatter into rings rivaling Saturn's.",
                "Dark soot swept by thin winds from erupting nitrogen geysers paints fan-shaped streaks across the polar frost.",
                "At -235 °C, Triton ranks among the coldest worlds ever photographed up close by a spacecraft.",
                "Its dimpled \"cantaloupe terrain\" is unique in the Solar System, probably churned by slow convection in the icy crust."
            ],
            surfaceExperience: SurfaceExperience(
                survivalTime: "~15 sec (vacuum)",
                feelTag: "0.08× g · 6.3 m jump",
                summary: "Frozen pink nitrogen snow and cantaloupe-textured ice crunch at -235 °C while dark geysers hiss 8 km into a whisper-thin haze. Cobalt Neptune hangs gigantic in the sky as the Sun shrinks to a dazzling star 900× fainter than at home."
            ),
            visualOrbitRadius: 2.02, visualOrbitInclinationDeg: 22.0, visualOrbitSpeed: -0.22, visualInitialPhaseRad: 1.4, visualScaleRelativeToParent: 0.072
        ),

        // MARK: - Hidden Easter Egg: Dwarf Planet Pluto & Binary Companion Charon
        PlanetaryBody(
            id: "pluto", kind: .dwarfPlanet, parentID: "sun",
            name: "Pluto", subtitle: "Kuiper Belt Dwarf Planet",
            meanRadiusKm: 1_188.3, gravityMS2: 0.62, meanTempC: -229,
            axialTiltDeg: 122.53, rotationPeriodHours: -153.29, orbitalPeriodDays: 90_560,
            distanceFromParentLabel: "5.91B km (39.5 AU avg)",
            atmosphereSummary: "Ultra-thin N₂, CH₄ & CO blue haze (10 µbar)",
            atmosphereColor: SIMD3(0.54, 0.74, 0.98), atmosphereIntensity: 0.34,
            accentTint: SIMD3(0.84, 0.72, 0.62),
            hasRings: false, ringInnerRadius: 0, ringOuterRadius: 0, ringTint: .zero,
            surfaceShaderStyle: .proceduralPluto,
            dayTextureName: nil, nightTextureName: nil, terrainTextureName: nil,
            capabilities: [.landmarks, .moons, .dayNight],
            overview: "The largest known Kuiper Belt world by volume, sculpted by towering water-ice mountains, dark reddish tholins, and the bright heart-shaped nitrogen glacier Tombaugh Regio. Its eccentric 17° tilted orbit briefly brings it closer to the Sun than Neptune.",
            signatureRecord: "Heart-shaped nitrogen-ice glacier",
            funFacts: [
                "Eleven-year-old Venetia Burney proposed the name \"Pluto\" in 1930 — echoing both the Roman god and Percival Lowell's initials.",
                "From its 1930 discovery to its 2006 reclassification, Pluto completed less than one-third of a single 248-year orbit.",
                "Sputnik Planitia's nitrogen ice slowly convects like a giant lava lamp, erasing impact craters in just a few million years.",
                "Pluto's total surface area (~17.7M km²) is slightly larger than Russia, Earth's largest nation."
            ],
            surfaceExperience: SurfaceExperience(
                survivalTime: "~15 sec (vacuum)",
                feelTag: "0.06× g · 8 m leap",
                summary: "Blue twilight hazes drift above pink nitrogen plains and jagged water-ice peaks while the Sun burns like an extraordinarily bright star 1,000× dimmer than on Earth. Charon hangs motionless in the black sky, locked face-to-face forever."
            ),
            reclassificationNote: "In 2006, the IAU defined a planet as needing to (1) orbit the Sun, (2) be round via self-gravity, and (3) clear its orbital neighborhood. Sharing the Kuiper Belt with thousands of icy cousins placed Pluto in the dwarf-planet class — though its active geology rivals any world.",
            visualOrbitRadius: 0, visualOrbitInclinationDeg: 0, visualOrbitSpeed: 0, visualInitialPhaseRad: 0, visualScaleRelativeToParent: 1
        ),

        PlanetaryBody(
            id: "charon", kind: .moon, parentID: "pluto",
            name: "Charon", subtitle: "Binary Companion of Pluto",
            meanRadiusKm: 606.0, gravityMS2: 0.288, meanTempC: -220,
            axialTiltDeg: 0, rotationPeriodHours: 153.29, orbitalPeriodDays: 6.387,
            distanceFromParentLabel: "19,591 km from Pluto",
            atmosphereSummary: "None (airless frozen crust)",
            atmosphereColor: .zero, atmosphereIntensity: 0,
            accentTint: SIMD3(0.68, 0.65, 0.63),
            hasRings: false, ringInnerRadius: 0, ringOuterRadius: 0, ringTint: .zero,
            surfaceShaderStyle: .proceduralRocky,
            dayTextureName: nil, nightTextureName: nil, terrainTextureName: nil,
            capabilities: [.dayNight],
            overview: "So large relative to Pluto (over half its diameter) that the pair orbit a shared barycenter in space outside Pluto's surface — making them a true double-world system capped by a rust-red north pole (Mordor Macula).",
            signatureRecord: "True binary partner to Pluto",
            funFacts: [
                "Pluto and Charon are mutually tidally locked — the exact same hemisphere of each world stares forever at the other.",
                "Charon's rusty north pole (Mordor Macula) is stained by methane drifting from Pluto and freezing onto Charon's cold cap.",
                "A tectonic canyon belt stretching over 1,600 km wraps its equator — four times longer than the Grand Canyon.",
                "Discoverer James Christy chose the name in 1978 to honor both the mythic ferryman Charon and his wife, Charlene."
            ],
            surfaceExperience: SurfaceExperience(
                survivalTime: "~15 sec (vacuum)",
                feelTag: "0.03× g · 17 m leap",
                summary: "Brittle water-ice canyons slice across a silent gray world bathed in twilight. Directly overhead, heart-marked Pluto never rises or sets — hovering huge and steady across a sky sprinkled with Kuiper Belt stars."
            ),
            visualOrbitRadius: 2.15, visualOrbitInclinationDeg: 3.0, visualOrbitSpeed: 0.22, visualInitialPhaseRad: 1.0, visualScaleRelativeToParent: 0.51
        )
    ]

    public static let byID: [String: PlanetaryBody] = Dictionary(uniqueKeysWithValues: allBodies.map { ($0.id, $0) })

    public static let sun: PlanetaryBody = byID["sun"]!
    public static let earth: PlanetaryBody = byID["earth"]!
    public static let mars: PlanetaryBody = byID["mars"]!
    public static let pluto: PlanetaryBody = byID["pluto"]!

    public static let primaryBodies: [PlanetaryBody] = allBodies.filter { $0.kind == .star || $0.kind == .planet }
    public static let dwarfPlanets: [PlanetaryBody] = allBodies.filter { $0.kind == .dwarfPlanet }

    private static let moonsByParent: [String: [PlanetaryBody]] = Dictionary(
        grouping: allBodies.filter { $0.kind == .moon },
        by: { $0.parentID ?? "" }
    )

    public static func moons(of parentID: String) -> [PlanetaryBody] {
        moonsByParent[parentID] ?? []
    }

    public static func body(id: String) -> PlanetaryBody {
        byID[id] ?? earth
    }

    /// Compressed, non-overlapping 3D orrery parameters for the full Solar System overview.
    public static let orrerySpecs: [SolarSystemOrbitSpec] = [
        SolarSystemOrbitSpec(bodyID: "sun",     orbitRadius: 0.00,  visualRadius: 1.40, angularSpeed: 0.000, inclinationDeg: 0.0, initialPhaseRad: 0.0, spinSpeedDegPerSec: 4.0),
        SolarSystemOrbitSpec(bodyID: "mercury", orbitRadius: 2.45,  visualRadius: 0.19, angularSpeed: 0.440, inclinationDeg: 3.4, initialPhaseRad: 0.5, spinSpeedDegPerSec: 6.0),
        SolarSystemOrbitSpec(bodyID: "venus",   orbitRadius: 3.35,  visualRadius: 0.27, angularSpeed: 0.320, inclinationDeg: 1.8, initialPhaseRad: 2.2, spinSpeedDegPerSec: -4.0),
        SolarSystemOrbitSpec(bodyID: "earth",   orbitRadius: 4.40,  visualRadius: 0.31, angularSpeed: 0.240, inclinationDeg: 0.0, initialPhaseRad: 4.0, spinSpeedDegPerSec: 20.0),
        SolarSystemOrbitSpec(bodyID: "mars",    orbitRadius: 5.45,  visualRadius: 0.24, angularSpeed: 0.185, inclinationDeg: 1.5, initialPhaseRad: 5.4, spinSpeedDegPerSec: 18.0),
        SolarSystemOrbitSpec(bodyID: "jupiter", orbitRadius: 7.65,  visualRadius: 0.72, angularSpeed: 0.115, inclinationDeg: 1.0, initialPhaseRad: 1.1, spinSpeedDegPerSec: 32.0),
        SolarSystemOrbitSpec(bodyID: "saturn",  orbitRadius: 10.35, visualRadius: 0.62, angularSpeed: 0.082, inclinationDeg: 2.0, initialPhaseRad: 3.3, spinSpeedDegPerSec: 28.0),
        SolarSystemOrbitSpec(bodyID: "uranus",  orbitRadius: 12.85, visualRadius: 0.44, angularSpeed: 0.058, inclinationDeg: 0.8, initialPhaseRad: 5.1, spinSpeedDegPerSec: -18.0),
        SolarSystemOrbitSpec(bodyID: "neptune", orbitRadius: 14.90, visualRadius: 0.43, angularSpeed: 0.044, inclinationDeg: 1.4, initialPhaseRad: 2.6, spinSpeedDegPerSec: 20.0)
    ]

    public static let orrerySpecByID: [String: SolarSystemOrbitSpec] = Dictionary(uniqueKeysWithValues: orrerySpecs.map { ($0.bodyID, $0) })
}

// MARK: - Planetary Interior Layers (All 25 Worlds)

public enum PlanetaryInteriorCatalog {
    public static let byBodyID: [String: [PlanetaryLayer]] = [
        "sun": [
            PlanetaryLayer(id: "sun-core", name: "Fusion Core", innerRadiusFraction: 0.0, outerRadiusFraction: 0.25, color: SIMD3(1.0, 0.96, 0.80), emissive: 1.4, depthLabel: "522,000–696,000 km", tempLabel: "15M °C", stateLabel: "Dense Plasma", composition: "H → He nuclear fusion reactor generating 99% of solar energy"),
            PlanetaryLayer(id: "sun-rad", name: "Radiative Zone", innerRadiusFraction: 0.25, outerRadiusFraction: 0.70, color: SIMD3(1.0, 0.64, 0.18), emissive: 0.9, depthLabel: "209,000–522,000 km", tempLabel: "2M–7M °C", stateLabel: "Ionized Plasma", composition: "Photons scatter for ~100,000 years outward through dense plasma"),
            PlanetaryLayer(id: "sun-conv", name: "Convective Zone", innerRadiusFraction: 0.70, outerRadiusFraction: 0.96, color: SIMD3(0.94, 0.36, 0.08), emissive: 0.65, depthLabel: "500–209,000 km", tempLabel: "5,500–2M °C", stateLabel: "Boiling Plasma", composition: "Giant overturning plasma cells driving magnetic fields & sunspots"),
            PlanetaryLayer(id: "sun-photo", name: "Photosphere", innerRadiusFraction: 0.96, outerRadiusFraction: 1.0, color: SIMD3(1.0, 0.78, 0.32), emissive: 1.0, depthLabel: "0–500 km", tempLabel: "5,500 °C", stateLabel: "Glowing Gas", composition: "Visible boiling surface emitting nearly all sunlight")
        ],
        "mercury": [
            PlanetaryLayer(id: "mer-inner", name: "Solid Inner Core", innerRadiusFraction: 0.0, outerRadiusFraction: 0.40, color: SIMD3(0.92, 0.84, 0.62), emissive: 0.25, depthLabel: "1,460–2,440 km", tempLabel: "~1,700 °C", stateLabel: "Solid Metal", composition: "Crystallized iron-nickel alloy under high core pressure"),
            PlanetaryLayer(id: "mer-outer", name: "Molten Iron Core", innerRadiusFraction: 0.40, outerRadiusFraction: 0.83, color: SIMD3(0.88, 0.46, 0.16), emissive: 0.45, depthLabel: "415–1,460 km", tempLabel: "~1,500 °C", stateLabel: "Liquid Metal", composition: "Oversized core spanning ~85% of Mercury's radius"),
            PlanetaryLayer(id: "mer-mantle", name: "Silicate Mantle", innerRadiusFraction: 0.83, outerRadiusFraction: 0.96, color: SIMD3(0.46, 0.34, 0.28), emissive: 0.0, depthLabel: "35–415 km", tempLabel: "400–1,200 °C", stateLabel: "Solid Rock", composition: "Thin rocky shell rich in magnesium silicates"),
            PlanetaryLayer(id: "mer-crust", name: "Cratered Crust", innerRadiusFraction: 0.96, outerRadiusFraction: 1.0, color: SIMD3(0.62, 0.60, 0.58), emissive: 0.0, depthLabel: "0–35 km", tempLabel: "-180 to +430 °C", stateLabel: "Solid Rock", composition: "Ancient basaltic rock laced with graphite & impact craters")
        ],
        "venus": [
            PlanetaryLayer(id: "ven-inner", name: "Iron-Nickel Core", innerRadiusFraction: 0.0, outerRadiusFraction: 0.25, color: SIMD3(0.96, 0.86, 0.64), emissive: 0.3, depthLabel: "4,500–6,052 km", tempLabel: "~5,000 °C", stateLabel: "Solid/Dense Metal", composition: "Iron-nickel alloy likely lacking strong inner convection"),
            PlanetaryLayer(id: "ven-outer", name: "Liquid Outer Core", innerRadiusFraction: 0.25, outerRadiusFraction: 0.52, color: SIMD3(0.92, 0.50, 0.18), emissive: 0.45, depthLabel: "2,900–4,500 km", tempLabel: "~4,000 °C", stateLabel: "Liquid Metal", composition: "Molten iron-nickel; slow spin prevents a strong dipole field"),
            PlanetaryLayer(id: "ven-mantle", name: "Rocky Mantle", innerRadiusFraction: 0.52, outerRadiusFraction: 0.95, color: SIMD3(0.68, 0.28, 0.14), emissive: 0.1, depthLabel: "30–2,900 km", tempLabel: "1,000–3,500 °C", stateLabel: "Hot Silicate", composition: "Convecting silicate rock fueling widespread volcanism"),
            PlanetaryLayer(id: "ven-crust", name: "Basaltic Crust", innerRadiusFraction: 0.95, outerRadiusFraction: 1.0, color: SIMD3(0.76, 0.62, 0.42), emissive: 0.0, depthLabel: "0–30 km", tempLabel: "464 °C", stateLabel: "Solid Rock", composition: "Thick volcanic plains baked under 92-bar CO₂ skies")
        ],
        "earth": [
            PlanetaryLayer(id: "ear-inner", name: "Inner Core", innerRadiusFraction: 0.0, outerRadiusFraction: 0.19, color: SIMD3(1.0, 0.94, 0.72), emissive: 0.55, depthLabel: "5,150–6,371 km", tempLabel: "5,400 °C", stateLabel: "Solid Metal", composition: "Dense crystalline iron-nickel sphere roughly 70% the Moon's width"),
            PlanetaryLayer(id: "ear-outer", name: "Outer Core", innerRadiusFraction: 0.19, outerRadiusFraction: 0.55, color: SIMD3(0.96, 0.52, 0.14), emissive: 0.5, depthLabel: "2,890–5,150 km", tempLabel: "4,400 °C", stateLabel: "Liquid Metal", composition: "Churning liquid iron-nickel generating Earth's magnetic shield"),
            PlanetaryLayer(id: "ear-lower", name: "Lower Mantle", innerRadiusFraction: 0.55, outerRadiusFraction: 0.89, color: SIMD3(0.74, 0.25, 0.12), emissive: 0.15, depthLabel: "660–2,890 km", tempLabel: "2,000–3,700 °C", stateLabel: "Solid Silicate", composition: "High-pressure bridgmanite & ferropericlase minerals"),
            PlanetaryLayer(id: "ear-upper", name: "Upper Mantle", innerRadiusFraction: 0.89, outerRadiusFraction: 0.985, color: SIMD3(0.86, 0.42, 0.18), emissive: 0.08, depthLabel: "35–660 km", tempLabel: "500–2,000 °C", stateLabel: "Ductile Rock", composition: "Convecting peridotite driving plate tectonics & volcanoes"),
            PlanetaryLayer(id: "ear-crust", name: "Crust & Oceans", innerRadiusFraction: 0.985, outerRadiusFraction: 1.0, color: SIMD3(0.28, 0.56, 0.78), emissive: 0.0, depthLabel: "0–35 km", tempLabel: "15 °C avg", stateLabel: "Solid & Liquid", composition: "Thin granite/basalt tectonic plates draped in liquid oceans")
        ],
        "mars": [
            PlanetaryLayer(id: "mar-core", name: "Liquid Iron-Alloy Core", innerRadiusFraction: 0.0, outerRadiusFraction: 0.54, color: SIMD3(0.94, 0.48, 0.18), emissive: 0.4, depthLabel: "1,560–3,390 km", tempLabel: "~2,000 °C", stateLabel: "Liquid Metal", composition: "Iron, nickel & lighter sulfur/oxygen mapped by NASA InSight"),
            PlanetaryLayer(id: "mar-mantle", name: "Silicate Mantle", innerRadiusFraction: 0.54, outerRadiusFraction: 0.96, color: SIMD3(0.62, 0.26, 0.16), emissive: 0.08, depthLabel: "50–1,560 km", tempLabel: "800–1,800 °C", stateLabel: "Solid Rock", composition: "Iron-rich silicates that once fed colossal shield volcanoes"),
            PlanetaryLayer(id: "mar-crust", name: "Iron-Oxide Crust", innerRadiusFraction: 0.96, outerRadiusFraction: 1.0, color: SIMD3(0.74, 0.36, 0.22), emissive: 0.0, depthLabel: "0–50 km", tempLabel: "-65 °C avg", stateLabel: "Solid Rock", composition: "Thick rigid basaltic crust dusted in rusty iron oxides")
        ],
        "jupiter": [
            PlanetaryLayer(id: "jup-core", name: "Fuzzy Dilute Core", innerRadiusFraction: 0.0, outerRadiusFraction: 0.22, color: SIMD3(0.62, 0.58, 0.72), emissive: 0.22, depthLabel: "54,000–69,911 km", tempLabel: "~20,000 °C", stateLabel: "Super-Dense Rock/Ice", composition: "Partially dissolved rock & ice core mapped by Juno gravity data"),
            PlanetaryLayer(id: "jup-met", name: "Metallic Hydrogen", innerRadiusFraction: 0.22, outerRadiusFraction: 0.78, color: SIMD3(0.46, 0.58, 0.78), emissive: 0.15, depthLabel: "15,000–54,000 km", tempLabel: "10,000 °C", stateLabel: "Liquid Metal", composition: "Electrically conductive hydrogen powering a colossal magnetosphere"),
            PlanetaryLayer(id: "jup-mol", name: "Molecular Hydrogen", innerRadiusFraction: 0.78, outerRadiusFraction: 0.96, color: SIMD3(0.78, 0.66, 0.52), emissive: 0.0, depthLabel: "1,000–15,000 km", tempLabel: "500–8,000 °C", stateLabel: "Supercritical Fluid", composition: "Seamless transition from swirling gas to dense liquid H₂/He"),
            PlanetaryLayer(id: "jup-cld", name: "Cloud Decks", innerRadiusFraction: 0.96, outerRadiusFraction: 1.0, color: SIMD3(0.88, 0.74, 0.54), emissive: 0.0, depthLabel: "0–1,000 km", tempLabel: "-110 °C", stateLabel: "Gas & Ice Clouds", composition: "Ammonia & water storm bands whipped by 540 km/h jets")
        ],
        "saturn": [
            PlanetaryLayer(id: "sat-core", name: "Diffuse Rock-Ice Core", innerRadiusFraction: 0.0, outerRadiusFraction: 0.26, color: SIMD3(0.66, 0.60, 0.54), emissive: 0.18, depthLabel: "43,000–58,232 km", tempLabel: "~11,700 °C", stateLabel: "Dense Fluid/Rock", composition: "Fuzzy rock, iron & ice zone up to ~17 Earth masses"),
            PlanetaryLayer(id: "sat-met", name: "Metallic Hydrogen", innerRadiusFraction: 0.26, outerRadiusFraction: 0.60, color: SIMD3(0.56, 0.62, 0.74), emissive: 0.12, depthLabel: "23,000–43,000 km", tempLabel: "6,000 °C", stateLabel: "Liquid Metal", composition: "Conductive H₂/He layer experiencing helium rain droplets"),
            PlanetaryLayer(id: "sat-mol", name: "Liquid H₂ / He", innerRadiusFraction: 0.60, outerRadiusFraction: 0.96, color: SIMD3(0.82, 0.74, 0.54), emissive: 0.0, depthLabel: "1,000–23,000 km", tempLabel: "200–5,000 °C", stateLabel: "Supercritical Fluid", composition: "Low-density hydrogen making Saturn less dense than water"),
            PlanetaryLayer(id: "sat-cld", name: "Ammonia Haze", innerRadiusFraction: 0.96, outerRadiusFraction: 1.0, color: SIMD3(0.92, 0.84, 0.62), emissive: 0.0, depthLabel: "0–1,000 km", tempLabel: "-140 °C", stateLabel: "Gas & Clouds", composition: "Pale gold ammonia & ammonium hydrosulfide cloud bands")
        ],
        "uranus": [
            PlanetaryLayer(id: "ura-core", name: "Silicate-Iron Core", innerRadiusFraction: 0.0, outerRadiusFraction: 0.22, color: SIMD3(0.46, 0.44, 0.42), emissive: 0.08, depthLabel: "19,800–25,362 km", tempLabel: "~5,000 °C", stateLabel: "Dense Rock", composition: "Compact rocky core roughly half an Earth mass"),
            PlanetaryLayer(id: "ura-mantle", name: "Water-Ammonia Mantle", innerRadiusFraction: 0.22, outerRadiusFraction: 0.80, color: SIMD3(0.18, 0.50, 0.72), emissive: 0.06, depthLabel: "5,000–19,800 km", tempLabel: "1,500–4,500 °C", stateLabel: "Superionic Fluid", composition: "Hot pressurized ocean of water, ammonia & methane — diamond rain"),
            PlanetaryLayer(id: "ura-atmo", name: "H₂ / He / Methane", innerRadiusFraction: 0.80, outerRadiusFraction: 1.0, color: SIMD3(0.54, 0.86, 0.92), emissive: 0.0, depthLabel: "0–5,000 km", tempLabel: "-195 °C", stateLabel: "Gas & Haze", composition: "Methane absorbs red light, giving Uranus its pale cyan glow")
        ],
        "neptune": [
            PlanetaryLayer(id: "nep-core", name: "Rocky Core", innerRadiusFraction: 0.0, outerRadiusFraction: 0.24, color: SIMD3(0.44, 0.42, 0.44), emissive: 0.12, depthLabel: "18,700–24,622 km", tempLabel: "~5,100 °C", stateLabel: "Dense Rock", composition: "Earth-sized iron, nickel & silicate core"),
            PlanetaryLayer(id: "nep-mantle", name: "Superionic Ice Mantle", innerRadiusFraction: 0.24, outerRadiusFraction: 0.80, color: SIMD3(0.14, 0.34, 0.76), emissive: 0.08, depthLabel: "4,900–18,700 km", tempLabel: "2,000–4,800 °C", stateLabel: "Superionic Fluid", composition: "Electrically conductive water-ammonia-methane slush & diamond hail"),
            PlanetaryLayer(id: "nep-atmo", name: "Methane Atmosphere", innerRadiusFraction: 0.80, outerRadiusFraction: 1.0, color: SIMD3(0.28, 0.52, 0.98), emissive: 0.0, depthLabel: "0–4,900 km", tempLabel: "-200 °C", stateLabel: "Gas & Ice Clouds", composition: "Cobalt blue H₂/He/CH₄ driven by internal heat & 2,100 km/h winds")
        ],
        "moon": [
            PlanetaryLayer(id: "moo-inner", name: "Solid Iron Core", innerRadiusFraction: 0.0, outerRadiusFraction: 0.14, color: SIMD3(0.86, 0.74, 0.54), emissive: 0.15, depthLabel: "1,500–1,737 km", tempLabel: "~1,400 °C", stateLabel: "Solid Metal", composition: "Tiny dense iron core spanning ~240 km radius"),
            PlanetaryLayer(id: "moo-outer", name: "Molten Outer Core", innerRadiusFraction: 0.14, outerRadiusFraction: 0.24, color: SIMD3(0.86, 0.46, 0.20), emissive: 0.25, depthLabel: "1,320–1,500 km", tempLabel: "~1,300 °C", stateLabel: "Liquid/Partial Melt", composition: "Thin molten metallic & silicate boundary shell"),
            PlanetaryLayer(id: "moo-mantle", name: "Silicate Mantle", innerRadiusFraction: 0.24, outerRadiusFraction: 0.96, color: SIMD3(0.48, 0.44, 0.40), emissive: 0.0, depthLabel: "60–1,320 km", tempLabel: "500–1,200 °C", stateLabel: "Solid Rock", composition: "Olivine & pyroxene cooled from an ancient global magma ocean"),
            PlanetaryLayer(id: "moo-crust", name: "Anorthosite Crust", innerRadiusFraction: 0.96, outerRadiusFraction: 1.0, color: SIMD3(0.76, 0.76, 0.74), emissive: 0.0, depthLabel: "0–60 km", tempLabel: "-20 °C avg", stateLabel: "Solid Rock", composition: "Bright highlands, dark basalt maria & fine regolith dust")
        ],
        "pluto": [
            PlanetaryLayer(id: "plu-core", name: "Rocky Core", innerRadiusFraction: 0.0, outerRadiusFraction: 0.70, color: SIMD3(0.50, 0.42, 0.36), emissive: 0.05, depthLabel: "350–1,188 km", tempLabel: "~1,000 °C?", stateLabel: "Hydrated Rock", composition: "Radiogenic-heated silicates making up ~70% of Pluto's diameter"),
            PlanetaryLayer(id: "plu-ocean", name: "Subsurface Ocean", innerRadiusFraction: 0.70, outerRadiusFraction: 0.84, color: SIMD3(0.20, 0.56, 0.86), emissive: 0.05, depthLabel: "190–350 km", tempLabel: "~-20 °C", stateLabel: "Liquid Brine", composition: "Slushy water-ammonia ocean insulated beneath thick ice"),
            PlanetaryLayer(id: "plu-ice", name: "Water-Ice Shell", innerRadiusFraction: 0.84, outerRadiusFraction: 0.97, color: SIMD3(0.72, 0.82, 0.92), emissive: 0.0, depthLabel: "35–190 km", tempLabel: "-220 to -60 °C", stateLabel: "Solid Water Ice", composition: "Rigid bedrock-hard H₂O ice supporting mountain ranges"),
            PlanetaryLayer(id: "plu-crust", name: "N₂ / CH₄ Glaciers", innerRadiusFraction: 0.97, outerRadiusFraction: 1.0, color: SIMD3(0.88, 0.78, 0.70), emissive: 0.0, depthLabel: "0–35 km", tempLabel: "-229 °C", stateLabel: "Volatile Ices", composition: "Nitrogen, methane & CO ice plains tinted by reddish tholins")
        ],
        "io": [
            PlanetaryLayer(id: "io-core", name: "Iron-Sulfide Core", innerRadiusFraction: 0.0, outerRadiusFraction: 0.50, color: SIMD3(0.92, 0.54, 0.16), emissive: 0.35, depthLabel: "910–1,822 km", tempLabel: "~1,600 °C", stateLabel: "Molten/Solid Metal", composition: "Dense iron-rich core flexed continuously by Jupiter's tides"),
            PlanetaryLayer(id: "io-mantle", name: "Magma-Rich Mantle", innerRadiusFraction: 0.50, outerRadiusFraction: 0.95, color: SIMD3(0.78, 0.28, 0.10), emissive: 0.28, depthLabel: "90–910 km", tempLabel: "1,200–1,500 °C", stateLabel: "Partial Melt", composition: "Silicate magma ocean fueling >400 active volcanoes"),
            PlanetaryLayer(id: "io-crust", name: "Sulfur & Basalt Crust", innerRadiusFraction: 0.95, outerRadiusFraction: 1.0, color: SIMD3(0.92, 0.80, 0.28), emissive: 0.0, depthLabel: "0–90 km", tempLabel: "-143 °C", stateLabel: "Solid Crust", composition: "Constantly resurfaced by yellow sulfur frost & lava lakes")
        ],
        "europa": [
            PlanetaryLayer(id: "eur-core", name: "Metallic Core", innerRadiusFraction: 0.0, outerRadiusFraction: 0.35, color: SIMD3(0.84, 0.56, 0.30), emissive: 0.15, depthLabel: "1,015–1,561 km", tempLabel: "~1,100 °C", stateLabel: "Iron-Nickel", composition: "Compact metallic core driving slight internal warmth"),
            PlanetaryLayer(id: "eur-mantle", name: "Silicate Mantle", innerRadiusFraction: 0.35, outerRadiusFraction: 0.91, color: SIMD3(0.46, 0.38, 0.32), emissive: 0.0, depthLabel: "140–1,015 km", tempLabel: "0–900 °C", stateLabel: "Solid Rock", composition: "Rocky seafloor potentially hosting hydrothermal vents"),
            PlanetaryLayer(id: "eur-ocean", name: "Global Saltwater Ocean", innerRadiusFraction: 0.91, outerRadiusFraction: 0.98, color: SIMD3(0.14, 0.54, 0.88), emissive: 0.06, depthLabel: "25–140 km", tempLabel: "~0 °C", stateLabel: "Liquid Water", composition: "Twice the volume of all Earth's oceans combined"),
            PlanetaryLayer(id: "eur-ice", name: "Fractured Ice Shell", innerRadiusFraction: 0.98, outerRadiusFraction: 1.0, color: SIMD3(0.88, 0.86, 0.82), emissive: 0.0, depthLabel: "0–25 km", tempLabel: "-171 °C", stateLabel: "Solid Water Ice", composition: "Young water-ice crust scarred by rusty hydrated salt ridges")
        ],
        "ganymede": [
            PlanetaryLayer(id: "gan-core", name: "Molten Iron Core", innerRadiusFraction: 0.0, outerRadiusFraction: 0.30, color: SIMD3(0.92, 0.54, 0.22), emissive: 0.30, depthLabel: "1,840–2,634 km", tempLabel: "~1,500 °C", stateLabel: "Liquid Metal", composition: "Only moon generating an intrinsic dipolar magnetic field"),
            PlanetaryLayer(id: "gan-rock", name: "Silicate Mantle", innerRadiusFraction: 0.30, outerRadiusFraction: 0.68, color: SIMD3(0.46, 0.40, 0.36), emissive: 0.0, depthLabel: "840–1,840 km", tempLabel: "200–1,200 °C", stateLabel: "Solid Rock", composition: "Thick rocky shell surrounding the metallic core"),
            PlanetaryLayer(id: "gan-ocean", name: "Layered Ice & Ocean", innerRadiusFraction: 0.68, outerRadiusFraction: 0.94, color: SIMD3(0.18, 0.52, 0.82), emissive: 0.05, depthLabel: "160–840 km", tempLabel: "~-10 °C", stateLabel: "Liquid & High-P Ice", composition: "Sandwiched salty ocean layers between high-pressure ice phases"),
            PlanetaryLayer(id: "gan-crust", name: "Grooved Ice Crust", innerRadiusFraction: 0.94, outerRadiusFraction: 1.0, color: SIMD3(0.70, 0.68, 0.64), emissive: 0.0, depthLabel: "0–160 km", tempLabel: "-163 °C", stateLabel: "Solid Ice", composition: "Ancient dark cratered terrain & younger grooved icy bands")
        ],
        "callisto": [
            PlanetaryLayer(id: "cal-core", name: "Mixed Rock-Ice Core", innerRadiusFraction: 0.0, outerRadiusFraction: 0.72, color: SIMD3(0.42, 0.38, 0.34), emissive: 0.0, depthLabel: "675–2,410 km", tempLabel: "~50–500 °C", stateLabel: "Rock & Ice", composition: "Partially differentiated blend of silicates & compressed ice"),
            PlanetaryLayer(id: "cal-ocean", name: "Possible Salt Ocean", innerRadiusFraction: 0.72, outerRadiusFraction: 0.88, color: SIMD3(0.16, 0.46, 0.72), emissive: 0.04, depthLabel: "290–675 km", tempLabel: "~-20 °C", stateLabel: "Liquid Brine", composition: "Suspected thin ammonia-water ocean detected magnetically"),
            PlanetaryLayer(id: "cal-crust", name: "Ancient Ice-Rock Crust", innerRadiusFraction: 0.88, outerRadiusFraction: 1.0, color: SIMD3(0.48, 0.45, 0.42), emissive: 0.0, depthLabel: "0–290 km", tempLabel: "-139 °C", stateLabel: "Solid Ice/Rock", composition: "Oldest, most heavily cratered crust in the Solar System")
        ],
        "titan": [
            PlanetaryLayer(id: "tit-core", name: "Hydrated Silicate Core", innerRadiusFraction: 0.0, outerRadiusFraction: 0.70, color: SIMD3(0.50, 0.44, 0.38), emissive: 0.04, depthLabel: "770–2,575 km", tempLabel: "~300 °C", stateLabel: "Solid Rock", composition: "Dense core of rock & bound hydrated minerals"),
            PlanetaryLayer(id: "tit-ocean", name: "Ammonia-Water Ocean", innerRadiusFraction: 0.70, outerRadiusFraction: 0.94, color: SIMD3(0.18, 0.50, 0.80), emissive: 0.04, depthLabel: "150–770 km", tempLabel: "~-15 °C", stateLabel: "Liquid Brine", composition: "Global subsurface liquid water ocean rich in ammonia"),
            PlanetaryLayer(id: "tit-crust", name: "Ice Shell & Methane Seas", innerRadiusFraction: 0.94, outerRadiusFraction: 1.0, color: SIMD3(0.86, 0.62, 0.28), emissive: 0.0, depthLabel: "0–150 km", tempLabel: "-179 °C", stateLabel: "Ice & Hydrocarbons", composition: "Water-ice bedrock carved by liquid methane/ethane rivers & seas")
        ],
        "enceladus": [
            PlanetaryLayer(id: "enc-core", name: "Porous Rocky Core", innerRadiusFraction: 0.0, outerRadiusFraction: 0.72, color: SIMD3(0.52, 0.46, 0.42), emissive: 0.08, depthLabel: "70–252 km", tempLabel: "~90 °C (vents)", stateLabel: "Porous Rock", composition: "Tidal-heated silicate core hosting active hydrothermal chemistry"),
            PlanetaryLayer(id: "enc-ocean", name: "Global Liquid Ocean", innerRadiusFraction: 0.72, outerRadiusFraction: 0.92, color: SIMD3(0.18, 0.62, 0.94), emissive: 0.08, depthLabel: "20–70 km", tempLabel: "~0 °C", stateLabel: "Liquid Saltwater", composition: "Alkaline ocean feeding supersonic south-polar geyser plumes"),
            PlanetaryLayer(id: "enc-ice", name: "Snow-White Ice Shell", innerRadiusFraction: 0.92, outerRadiusFraction: 1.0, color: SIMD3(0.92, 0.96, 1.0), emissive: 0.0, depthLabel: "0–20 km", tempLabel: "-198 °C", stateLabel: "Solid Water Ice", composition: "Fresh reflective ice cracked by warm blue tiger-stripe vents")
        ]
    ]

    private static let genericRocky: [PlanetaryLayer] = [
        PlanetaryLayer(id: "rk-core", name: "Dense Core", innerRadiusFraction: 0.0, outerRadiusFraction: 0.42, color: SIMD3(0.46, 0.42, 0.40), emissive: 0.0, depthLabel: "Deep Interior", tempLabel: "Cold/Frozen", stateLabel: "Solid Rock/Ice", composition: "Compact silicate-metal interior with little ongoing heat"),
        PlanetaryLayer(id: "rk-mantle", name: "Ice-Rock Mantle", innerRadiusFraction: 0.42, outerRadiusFraction: 0.88, color: SIMD3(0.58, 0.60, 0.64), emissive: 0.0, depthLabel: "Mid Shell", tempLabel: "Sub-zero", stateLabel: "Water Ice & Rock", composition: "Rigid mix of water ice and rocky mineral fragments"),
        PlanetaryLayer(id: "rk-crust", name: "Cratered Regolith", innerRadiusFraction: 0.88, outerRadiusFraction: 1.0, color: SIMD3(0.74, 0.74, 0.76), emissive: 0.0, depthLabel: "Surface Layer", tempLabel: "Airless Cold", stateLabel: "Solid Crust", composition: "Ancient airless crust battered by billions of years of impacts")
    ]

    public static func layers(for bodyID: String) -> [PlanetaryLayer] {
        byBodyID[bodyID] ?? genericRocky
    }
}
