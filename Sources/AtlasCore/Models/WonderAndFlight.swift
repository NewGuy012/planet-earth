import Foundation
import simd

public enum WonderEra: String, Codable, Sendable, CaseIterable {
    case ancient = "Ancient Wonder"
    case modern = "New 7 Wonder"
    case planetary = "Planetary Landmark"
}

public enum WonderStatus: String, Codable, Sendable {
    case standing = "Standing"
    case ruins = "Ruins"
    case lost = "Lost to History"
    case activeSite = "Active Exploration"
    case historicSite = "Historic Site"
    case naturalFeature = "Geological Feature"
}

public struct PlanetaryLandmark: Identifiable, Hashable, Sendable {
    public let id: String
    public let bodyID: String
    public let name: String
    public let era: WonderEra
    public let status: WonderStatus
    public let locationName: String
    public let lat: Double
    public let lon: Double
    public let elevationMeters: Double
    public let yearBuilt: String
    public let dimensions: String
    public let summary: String
    public let highlightFact: String
}

public enum LandmarkCatalog {
    public static let allLandmarks: [PlanetaryLandmark] = [
        // 7 Wonders of the Ancient World
        PlanetaryLandmark(
            id: "giza", bodyID: "earth", name: "Great Pyramid of Giza",
            era: .ancient, status: .standing, locationName: "Giza, Egypt",
            lat: 29.9792, lon: 31.1342, elevationMeters: 62,
            yearBuilt: "c. 2560 BCE", dimensions: "146.6 m original height",
            summary: "The oldest and only surviving member of the original Seven Wonders of the Ancient World, built as a tomb for Pharaoh Khufu from ~2.3 million limestone and granite blocks.",
            highlightFact: "Held the title of tallest human-made structure for over 3,800 years."
        ),
        PlanetaryLandmark(
            id: "babylon", bodyID: "earth", name: "Hanging Gardens of Babylon",
            era: .ancient, status: .lost, locationName: "Near Hillah, Iraq",
            lat: 32.5364, lon: 44.4208, elevationMeters: 34,
            yearBuilt: "c. 600 BCE", dimensions: "Tiered irrigated terraces (est. 20–30 m)",
            summary: "Fabled lush terraced gardens ascending like an emerald mountain in ancient Mesopotamia, traditionally attributed to King Nebuchadnezzar II.",
            highlightFact: "Its exact location remains one of archaeology's greatest unsolved mysteries."
        ),
        PlanetaryLandmark(
            id: "artemis", bodyID: "earth", name: "Temple of Artemis",
            era: .ancient, status: .ruins, locationName: "Ephesus, Turkey",
            lat: 37.9497, lon: 27.3639, elevationMeters: 15,
            yearBuilt: "c. 550 BCE", dimensions: "115 m × 55 m · 127 marble columns",
            summary: "A monumental Greek marble sanctuary dedicated to Artemis, rebuilt three times before its final destruction in late antiquity.",
            highlightFact: "Only a single reconstructed column remains standing in the wetlands of Selçuk."
        ),
        PlanetaryLandmark(
            id: "zeus", bodyID: "earth", name: "Statue of Zeus at Olympia",
            era: .ancient, status: .lost, locationName: "Olympia, Greece",
            lat: 37.6386, lon: 21.6300, elevationMeters: 42,
            yearBuilt: "c. 435 BCE", dimensions: "12.4 m seated figure",
            summary: "Sculpted by Phidias from ivory plates and gold sheets draped over a cedar frame, filling the sanctuary of Olympia for eight centuries.",
            highlightFact: "Destroyed in the 5th century CE; archaeologists later uncovered Phidias's workshop."
        ),
        PlanetaryLandmark(
            id: "mausoleum", bodyID: "earth", name: "Mausoleum at Halicarnassus",
            era: .ancient, status: .ruins, locationName: "Bodrum, Turkey",
            lat: 37.0379, lon: 27.4241, elevationMeters: 18,
            yearBuilt: "c. 351 BCE", dimensions: "45 m marble tomb",
            summary: "Built for Mausolus, ruler of Caria, uniting Greek, Lycian, and Egyptian architecture beneath a crowning four-horse marble chariot.",
            highlightFact: "Gave the English language the word 'mausoleum'."
        ),
        PlanetaryLandmark(
            id: "colossus", bodyID: "earth", name: "Colossus of Rhodes",
            era: .ancient, status: .lost, locationName: "Rhodes, Greece",
            lat: 36.4511, lon: 28.2278, elevationMeters: 8,
            yearBuilt: "280 BCE", dimensions: "33 m bronze statue",
            summary: "A towering bronze monument to the sun god Helios celebrating Rhodes's defense against siege, roughly matching the height of the Statue of Liberty without its pedestal.",
            highlightFact: "Toppled by an earthquake in 226 BCE after standing for only 54 years."
        ),
        PlanetaryLandmark(
            id: "lighthouse", bodyID: "earth", name: "Lighthouse of Alexandria",
            era: .ancient, status: .ruins, locationName: "Pharos Island, Egypt",
            lat: 31.2140, lon: 29.8856, elevationMeters: 5,
            yearBuilt: "c. 280 BCE", dimensions: "100–137 m tall",
            summary: "Built by the Ptolemaic Kingdom on Pharos Island, its mirror-reflected beacon guided Mediterranean mariners safely into Alexandria for more than 1,500 years.",
            highlightFact: "Submerged limestone blocks were rediscovered beneath Alexandria's harbor in 1994."
        ),

        // New 7 Wonders of the Modern World
        PlanetaryLandmark(
            id: "great-wall", bodyID: "earth", name: "Great Wall of China",
            era: .modern, status: .standing, locationName: "Northern China",
            lat: 40.4319, lon: 116.5704, elevationMeters: 740,
            yearBuilt: "7th c. BCE – 1644 CE", dimensions: "21,196 km total length",
            summary: "A vast network of stone walls, watchtowers, and fortified passes snaking across ridges and deserts to guard China's northern frontiers.",
            highlightFact: "Contrary to myth, it is generally too narrow to spot unaided from low Earth orbit."
        ),
        PlanetaryLandmark(
            id: "petra", bodyID: "earth", name: "Petra",
            era: .modern, status: .standing, locationName: "Ma'an Governorate, Jordan",
            lat: 30.3285, lon: 35.4444, elevationMeters: 810,
            yearBuilt: "c. 312 BCE", dimensions: "264 km² archaeological park",
            summary: "The 'Rose City' of the Nabataeans, carved directly into glowing rose-red sandstone cliffs and engineered with sophisticated desert cisterns and flash-flood dams.",
            highlightFact: "Its Treasury (Al-Khazneh) is revealed dramatically at the exit of the narrow Siq gorge."
        ),
        PlanetaryLandmark(
            id: "christ", bodyID: "earth", name: "Christ the Redeemer",
            era: .modern, status: .standing, locationName: "Rio de Janeiro, Brazil",
            lat: -22.9519, lon: -43.2105, elevationMeters: 710,
            yearBuilt: "1931", dimensions: "30 m tall · 28 m arm span",
            summary: "An iconic Art Deco reinforced-concrete and soapstone statue crowning Mount Corcovado above Guanabara Bay, Sugarloaf Mountain, and Rio.",
            highlightFact: "Struck by lightning an average of three to six times per year."
        ),
        PlanetaryLandmark(
            id: "machu-picchu", bodyID: "earth", name: "Machu Picchu",
            era: .modern, status: .standing, locationName: "Cusco Region, Peru",
            lat: -13.1631, lon: -72.5450, elevationMeters: 2_430,
            yearBuilt: "c. 1450 CE", dimensions: "32,592 ha sanctuary",
            summary: "An Inca mountain citadel perched between sheer Andean peaks using precision dry-stone masonry resilient to seismic tremors.",
            highlightFact: "Its stones fit so tightly together that no mortar was needed."
        ),
        PlanetaryLandmark(
            id: "chichen-itza", bodyID: "earth", name: "Chichén Itzá",
            era: .modern, status: .standing, locationName: "Yucatán, Mexico",
            lat: 20.6843, lon: -88.5678, elevationMeters: 30,
            yearBuilt: "c. 600–1200 CE", dimensions: "El Castillo: 30 m step pyramid",
            summary: "A major Maya astronomical and ceremonial city anchored by the Temple of Kukulcán, encoding calendar cycles directly into its architecture.",
            highlightFact: "During equinoxes, sunset shadows form a serpent descending the northern balustrade."
        ),
        PlanetaryLandmark(
            id: "colosseum", bodyID: "earth", name: "Colosseum",
            era: .modern, status: .standing, locationName: "Rome, Italy",
            lat: 41.8902, lon: 12.4922, elevationMeters: 26,
            yearBuilt: "70–80 CE", dimensions: "189 m × 156 m · 50,000–80,000 seats",
            summary: "The largest ancient amphitheater ever built, showcasing Roman travertine arches, retractable sun awnings, and a subterranean hypogeum elevator maze.",
            highlightFact: "All spectators could reportedly exit through its 80 vaulted entrances in minutes."
        ),
        PlanetaryLandmark(
            id: "taj-mahal", bodyID: "earth", name: "Taj Mahal",
            era: .modern, status: .standing, locationName: "Agra, India",
            lat: 27.1751, lon: 78.0421, elevationMeters: 171,
            yearBuilt: "1632–1653", dimensions: "73 m ivory-white marble dome",
            summary: "Commissioned by Mughal Emperor Shah Jahan along the Yamuna River, harmonizing Persian, Islamic, and Indian artistry with intricate semi-precious stone inlay.",
            highlightFact: "Its four outer minarets tilt slightly outward to protect the tomb in an earthquake."
        ),

        // Mars Landmarks & Landing Sites
        PlanetaryLandmark(
            id: "olympus-mons", bodyID: "mars", name: "Olympus Mons",
            era: .planetary, status: .naturalFeature, locationName: "Tharsis Region, Mars",
            lat: 18.65, lon: -133.8, elevationMeters: 21_900,
            yearBuilt: "Ancient shield volcano", dimensions: "600 km wide · 21.9 km tall",
            summary: "The largest volcano in the Solar System — roughly the footprint of France and almost 2.5 times taller than Mount Everest.",
            highlightFact: "Its gentle slope means an observer standing on its flank wouldn't notice it's a mountain."
        ),
        PlanetaryLandmark(
            id: "valles-marineris", bodyID: "mars", name: "Valles Marineris",
            era: .planetary, status: .naturalFeature, locationName: "Equatorial Mars",
            lat: -13.9, lon: -59.2, elevationMeters: -7_000,
            yearBuilt: "Tectonic rift system", dimensions: "4,000 km long · up to 7 km deep",
            summary: "A colossal canyon system spanning one-fifth of Mars's circumference, dwarfing Earth's Grand Canyon in length, width, and depth.",
            highlightFact: "Discovered by NASA's Mariner 9 orbiter in 1971."
        ),
        PlanetaryLandmark(
            id: "jezero-crater", bodyID: "mars", name: "Jezero Crater (Perseverance)",
            era: .planetary, status: .activeSite, locationName: "Isidis Planitia, Mars",
            lat: 18.38, lon: 77.58, elevationMeters: -2_500,
            yearBuilt: "Landed Feb 18, 2021", dimensions: "45 km ancient lake delta",
            summary: "An ancient river-delta lakebed explored by NASA's Perseverance rover and the Ingenuity Mars Helicopter (72 historic powered flights).",
            highlightFact: "Perseverance is sealing core samples for future Mars Sample Return."
        ),
        PlanetaryLandmark(
            id: "gale-crater", bodyID: "mars", name: "Gale Crater (Curiosity)",
            era: .planetary, status: .activeSite, locationName: "Aeolis Mons, Mars",
            lat: -4.59, lon: 137.44, elevationMeters: -4_500,
            yearBuilt: "Landed Aug 6, 2012", dimensions: "154 km crater · 5.5 km Mount Sharp",
            summary: "Home to NASA's nuclear-powered Curiosity rover, climbing layered sedimentary rock strata that preserve evidence of ancient habitable lakes.",
            highlightFact: "Has driven over 30 km on Martian bedrock."
        ),
        PlanetaryLandmark(
            id: "arcadia-planitia", bodyID: "mars", name: "Arcadia Planitia (SpaceX Target)",
            era: .planetary, status: .historicSite, locationName: "Northern Lowlands, Mars",
            lat: 47.0, lon: -172.0, elevationMeters: -4_000,
            yearBuilt: "Proposed Starship Base", dimensions: "Flat mid-latitude plains",
            summary: "A smooth, low-elevation volcanic plain rich in shallow buried water ice — ideal for in-situ propellant production (methalox Sabatier synthesis) and Starship landing safety.",
            highlightFact: "Click the SpaceX Easter Egg (⌥⇧X) to view the Mars Landing Plan!"
        ),

        // Moon Landmarks
        PlanetaryLandmark(
            id: "apollo-11", bodyID: "moon", name: "Sea of Tranquility (Apollo 11)",
            era: .planetary, status: .historicSite, locationName: "Mare Tranquillitatis, Moon",
            lat: 0.674, lon: 23.473, elevationMeters: -1_900,
            yearBuilt: "July 20, 1969", dimensions: "Tranquility Base",
            summary: "The historic basaltic plain where Neil Armstrong and Buzz Aldrin made humanity's first footsteps on another celestial body.",
            highlightFact: "Their footprints remain preserved in the airless lunar regolith."
        ),
        PlanetaryLandmark(
            id: "apollo-17", bodyID: "moon", name: "Taurus-Littrow (Apollo 17)",
            era: .planetary, status: .historicSite, locationName: "Mare Serenitatis Edge, Moon",
            lat: 20.191, lon: 30.772, elevationMeters: -2_500,
            yearBuilt: "December 11, 1972", dimensions: "Deep highland valley",
            summary: "Site of the final Apollo Moon landing, returning 110.5 kg of lunar rocks including ancient orange volcanic glass beads.",
            highlightFact: "Eugene Cernan remains the most recent human to walk on the Moon."
        ),
        PlanetaryLandmark(
            id: "shackleton", bodyID: "moon", name: "Shackleton Crater (Artemis)",
            era: .planetary, status: .activeSite, locationName: "Lunar South Pole",
            lat: -89.9, lon: 0.0, elevationMeters: 4_200,
            yearBuilt: "Artemis III Region", dimensions: "21 km wide · 4.2 km deep",
            summary: "A south-polar crater whose sunlit rim provides near-continuous solar power right beside a permanently shadowed floor trapping water ice.",
            highlightFact: "Temperatures inside the shadowed floor plunge below -180°C."
        ),

        // Mercury & Jupiter Highlights
        PlanetaryLandmark(
            id: "caloris-basin", bodyID: "mercury", name: "Caloris Basin",
            era: .planetary, status: .naturalFeature, locationName: "Northern Mercury",
            lat: 30.5, lon: -170.2, elevationMeters: -1_000,
            yearBuilt: "~3.9B years ago", dimensions: "1,550 km diameter",
            summary: "One of the largest known impact basins in the Solar System, ringed by mountains rising 2 km high and filled with smooth ancient volcanic plains.",
            highlightFact: "Shockwaves from the impact created chaotic terrain on the exact opposite side of Mercury."
        ),
        PlanetaryLandmark(
            id: "great-red-spot", bodyID: "jupiter", name: "Great Red Spot",
            era: .planetary, status: .naturalFeature, locationName: "Southern Tropical Belt, Jupiter",
            lat: -22.0, lon: -45.0, elevationMeters: 0,
            yearBuilt: "Observed since 1665+", dimensions: "~16,000 km wide",
            summary: "A colossal persistent anticyclonic storm spinning counterclockwise roughly every six Earth days with outer wind gusts exceeding 430 km/h.",
            highlightFact: "Wide enough to swallow Earth whole."
        )
    ]

    public static func landmarks(for bodyID: String) -> [PlanetaryLandmark] {
        allLandmarks.filter { $0.bodyID == bodyID }
    }

    public static var earthWonders: [PlanetaryLandmark] {
        allLandmarks.filter { $0.bodyID == "earth" }
    }
}

// MARK: - Map Projections

public enum MapProjection: String, CaseIterable, Identifiable, Sendable {
    case globe3D = "globe"
    case mercator = "mercator"
    case robinson = "robinson"
    case mollweide = "mollweide"
    case equirectangular = "equirect"
    case azimuthalEquidistant = "azimuthal"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .globe3D: "3D Globe"
        case .mercator: "Mercator"
        case .robinson: "Robinson"
        case .mollweide: "Mollweide"
        case .equirectangular: "Equirectangular"
        case .azimuthalEquidistant: "Azimuthal"
        }
    }

    public var badge: String {
        switch self {
        case .globe3D: "True Sphere"
        case .mercator: "Rhumb Lines Straight"
        case .robinson: "Balanced Atlas"
        case .mollweide: "Equal-Area"
        case .equirectangular: "Lat/Lon Grid"
        case .azimuthalEquidistant: "True Distance from Origin"
        }
    }

    public var shaderIndex: Int32 {
        switch self {
        case .globe3D: 0
        case .mercator: 1
        case .robinson: 2
        case .mollweide: 3
        case .equirectangular: 4
        case .azimuthalEquidistant: 5
        }
    }
}

// MARK: - Measurement & Flight Comparison

public enum MeasurementTool: String, CaseIterable, Identifiable, Sendable {
    case distanceFlight = "distance"
    case area = "area"
    case elevation = "elevation"

    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .distanceFlight: "Distance & Flights"
        case .area: "Area"
        case .elevation: "Elevation"
        }
    }
    public var systemImage: String {
        switch self {
        case .distanceFlight: "airplane"
        case .area: "polygon.fill"
        case .elevation: "mountain.2"
        }
    }
}

public struct GeoPoint: Hashable, Sendable {
    public let lat: Double
    public let lon: Double
    public init(lat: Double, lon: Double) {
        self.lat = max(-90, min(90, lat))
        var l = lon.truncatingRemainder(dividingBy: 360)
        if l > 180 { l -= 360 }
        if l < -180 { l += 360 }
        self.lon = l
    }
}

public struct ElevationSample: Sendable, Hashable {
    public let distanceKm: Double
    public let elevationMeters: Double
    public init(distanceKm: Double, elevationMeters: Double) {
        self.distanceKm = distanceKm
        self.elevationMeters = elevationMeters
    }
}

public struct RouteComparison: Sendable {
    public let start: GeoPoint
    public let end: GeoPoint
    public let greatCircleKm: Double
    public let rhumbLineKm: Double
    public let initialBearingDeg: Double
    public let rhumbBearingDeg: Double
    public let commercialMinutes: Int
    public let supersonicMinutes: Int
    public let starshipMinutes: Int
    public let isEastbound: Bool
    public let windNote: String
    public let departureUTCOffsetHours: Double
    public let arrivalUTCOffsetHours: Double
    public let geodesicPoints: [GeoPoint]
    public let rhumbPoints: [GeoPoint]

    public var distanceSavedKm: Double { max(0, rhumbLineKm - greatCircleKm) }
    public var tzDeltaHours: Double { arrivalUTCOffsetHours - departureUTCOffsetHours }
}

public struct FlightPreset: Identifiable, Sendable {
    public let id: String
    public let label: String
    public let start: GeoPoint
    public let end: GeoPoint

    public static let presets: [FlightPreset] = [
        FlightPreset(id: "nyc-tyo", label: "NYC → Tokyo", start: GeoPoint(lat: 40.6413, lon: -73.7781), end: GeoPoint(lat: 35.5494, lon: 139.7798)),
        FlightPreset(id: "lon-syd", label: "London → Sydney", start: GeoPoint(lat: 51.4700, lon: -0.4543), end: GeoPoint(lat: -33.9399, lon: 151.1753)),
        FlightPreset(id: "sfo-cdg", label: "SF → Paris", start: GeoPoint(lat: 37.6213, lon: -122.3790), end: GeoPoint(lat: 49.0097, lon: 2.5479)),
        FlightPreset(id: "lax-sin", label: "LA → Singapore", start: GeoPoint(lat: 33.9416, lon: -118.4085), end: GeoPoint(lat: 1.3644, lon: 103.9915))
    ]
}

// MARK: - SpaceX Easter Egg Models (Flight Profiles + Interactive Rocket Fleet)

public struct SpaceXStageHotspot: Identifiable, Hashable, Sendable {
    public let id: String
    public let label: String
    public let subtitle: String
    public let specs: String
    /// Normalized anchor inside schematic view (x: 0...1, y: 0 top...1 bottom)
    public let anchorX: Double
    public let anchorY: Double
}

public enum SpaceXRocketID: String, CaseIterable, Identifiable, Sendable {
    case falcon1
    case falcon9
    case falconHeavy
    case dragon2
    case starship
    case starshipMars

    public var id: String { rawValue }
}

public struct SpaceXRocket: Identifiable, Hashable, Sendable {
    public let id: SpaceXRocketID
    public let name: String
    public let era: String
    public let heightMeters: Double
    public let diameterMeters: Double
    public let thrustKN: String
    public let payloadLEO: String
    public let propellant: String
    public let reusability: String
    public let summary: String
    public let linkedMissionID: String
    public let hotspots: [SpaceXStageHotspot]
}

public struct SpaceXMission: Identifiable, Hashable, Sendable {
    public let id: String
    public let bodyID: String
    public let title: String
    public let shortLabel: String
    public let launchSite: String
    public let landingSite: String
    public let launchCoord: GeoPoint
    public let boosterLandCoord: GeoPoint
    public let orbitalTargetCoord: GeoPoint
    public let isMarsEDL: Bool
    public let isMechazillaCatch: Bool
    public let isTripleCore: Bool
    public let durationSeconds: Int
    public let peakAltitudeKm: Int
    public let peakVelocityKmh: Int
    public let summary: String
    public let linkedRocketID: SpaceXRocketID
}

public enum SpaceXCatalog {
    public static let rockets: [SpaceXRocket] = [
        SpaceXRocket(
            id: .falcon1, name: "Falcon 1", era: "2006 – 2009 · Retired",
            heightMeters: 21.3, diameterMeters: 1.7, thrustKN: "454 kN",
            payloadLEO: "670 kg", propellant: "RP-1 / LOX", reusability: "Expendable",
            summary: "The first privately developed liquid-fueled rocket to reach Earth orbit (Flight 4, September 2008), launching from Omelek Island.",
            linkedMissionID: "f9-rtls",
            hotspots: [
                SpaceXStageHotspot(id: "f1-fairing", label: "FAIRING", subtitle: "Payload Shroud", specs: "1.5 m diameter · lightweight aluminum/composite nosecone", anchorX: 0.5, anchorY: 0.14),
                SpaceXStageHotspot(id: "f1-s2", label: "STAGE 2", subtitle: "Kestrel Upper Stage", specs: "Single pressure-fed Kestrel engine · restartable · 31 kN thrust", anchorX: 0.5, anchorY: 0.34),
                SpaceXStageHotspot(id: "f1-s1", label: "STAGE 1", subtitle: "Aluminum-Lithium Tank", specs: "Common-bulkhead RP-1/LOX monocoque tank structure", anchorX: 0.5, anchorY: 0.65),
                SpaceXStageHotspot(id: "f1-eng", label: "MERLIN 1C", subtitle: "Single Gas-Generator Engine", specs: "454 kN sea-level thrust · regeneratively cooled nozzle", anchorX: 0.5, anchorY: 0.90)
            ]
        ),
        SpaceXRocket(
            id: .falcon9, name: "Falcon 9 Block 5", era: "2010 – Present · Active",
            heightMeters: 70.0, diameterMeters: 3.7, thrustKN: "7,607 kN",
            payloadLEO: "22,800 kg", propellant: "Subcooled RP-1 / LOX", reusability: "Booster + Fairings",
            summary: "The world's first orbital-class reusable rocket. Its first stage performs autonomous flip, boostback, entry, and propulsive vertical landings on land or at sea.",
            linkedMissionID: "f9-rtls",
            hotspots: [
                SpaceXStageHotspot(id: "f9-fair", label: "FAIRING", subtitle: "5.2 m Clamshell Fairing", specs: "Carbon-composite halves recovered by parafoil & recovery vessels", anchorX: 0.5, anchorY: 0.11),
                SpaceXStageHotspot(id: "f9-s2", label: "STAGE 2", subtitle: "MVac Upper Stage", specs: "Single Merlin Vacuum engine · 981 kN · 348s Isp · restartable", anchorX: 0.5, anchorY: 0.25),
                SpaceXStageHotspot(id: "f9-fins", label: "GRID FINS", subtitle: "Titanium Hypersonic Fins", specs: "4 forged uncooled titanium grid fins steering reentry glide", anchorX: 0.5, anchorY: 0.38),
                SpaceXStageHotspot(id: "f9-s1", label: "BOOSTER CORE", subtitle: "Reusable First Stage", specs: "20+ flight certified · Al-Li friction-stir welded tanks", anchorX: 0.5, anchorY: 0.64),
                SpaceXStageHotspot(id: "f9-legs", label: "LANDING LEGS", subtitle: "Carbon-Fiber Honeycomb", specs: "4 stowed legs deploy seconds before vertical touchdown", anchorX: 0.5, anchorY: 0.85),
                SpaceXStageHotspot(id: "f9-eng", label: "9× MERLIN 1D", subtitle: "Octaweb Engine Cluster", specs: "7,607 kN total thrust · engine-out redundancy", anchorX: 0.5, anchorY: 0.94)
            ]
        ),
        SpaceXRocket(
            id: .falconHeavy, name: "Falcon Heavy", era: "2018 – Present · Active",
            heightMeters: 70.0, diameterMeters: 12.2, thrustKN: "22,819 kN",
            payloadLEO: "63,800 kg", propellant: "Subcooled RP-1 / LOX", reusability: "Triple Core + Fairings",
            summary: "Three Falcon 9 first-stage cores strapped together with 27 Merlin engines, enabling dramatic synchronized dual side-booster RTLS landings.",
            linkedMissionID: "fh-triple",
            hotspots: [
                SpaceXStageHotspot(id: "fh-fair", label: "PAYLOAD FAIRING", subtitle: "5.2 m Heavy-Lift Shroud", specs: "Carries Europa Clipper, geostationary & deep-space payloads", anchorX: 0.5, anchorY: 0.11),
                SpaceXStageHotspot(id: "fh-s2", label: "UPPER STAGE", subtitle: "Merlin Vacuum", specs: "High-energy injection for GTO, lunar & heliocentric orbits", anchorX: 0.5, anchorY: 0.25),
                SpaceXStageHotspot(id: "fh-side", label: "SIDE BOOSTERS", subtitle: "Dual Synchronized RTLS", specs: "9× Merlin each · land side-by-side at LZ-1 & LZ-2", anchorX: 0.26, anchorY: 0.64),
                SpaceXStageHotspot(id: "fh-center", label: "CENTER CORE", subtitle: "Reinforced Core Stage", specs: "Throttles down post-liftoff for longer downrange droneship burn", anchorX: 0.5, anchorY: 0.68),
                SpaceXStageHotspot(id: "fh-eng", label: "27× MERLIN 1D", subtitle: "Over 5 Million lbf Thrust", specs: "22,819 kN combined liftoff thrust across three cores", anchorX: 0.5, anchorY: 0.94)
            ]
        ),
        SpaceXRocket(
            id: .dragon2, name: "Dragon 2", era: "2019 – Present · Crew & Cargo",
            heightMeters: 8.1, diameterMeters: 4.0, thrustKN: "72 kN (SuperDraco)",
            payloadLEO: "6,000 kg / 7 Crew", propellant: "Hypergolic MMH / NTO", reusability: "Capsule Reusable",
            summary: "SpaceX's autonomous orbital spacecraft transporting astronauts and science payloads to the ISS and free-flying orbital research missions.",
            linkedMissionID: "f9-droneship",
            hotspots: [
                SpaceXStageHotspot(id: "d2-nose", label: "DOCKING RING", subtitle: "Hinged Nosecone", specs: "Protects International Docking System Adapter (IDSA)", anchorX: 0.5, anchorY: 0.17),
                SpaceXStageHotspot(id: "d2-cap", label: "PRESSURIZED CABIN", subtitle: "Crew / Cargo Module", specs: "9.3 m³ cabin volume · touchscreens · 4× parachute splashdown", anchorX: 0.5, anchorY: 0.42),
                SpaceXStageHotspot(id: "d2-sd", label: "SUPERDRACO PODS", subtitle: "Launch Escape Thrusters", specs: "8× 3D-printed Inconel abort engines (0–100 mph in 1.2s)", anchorX: 0.32, anchorY: 0.52),
                SpaceXStageHotspot(id: "d2-trunk", label: "TRUNK & SOLAR", subtitle: "Unpressurized Service Bay", specs: "Wrapped solar arrays, thermal radiators & aerodynamic fins", anchorX: 0.5, anchorY: 0.78)
            ]
        ),
        SpaceXRocket(
            id: .starship, name: "Starship & Super Heavy", era: "2023 – Present · Flight Test",
            heightMeters: 123.0, diameterMeters: 9.0, thrustKN: "74,400 kN",
            payloadLEO: "150,000+ kg", propellant: "Subcooled Methane / LOX", reusability: "100% Rapid Reuse",
            summary: "The tallest and most powerful launch system ever built. Stainless-steel full-flow staged-combustion Raptor architecture designed for Mechazilla tower catches.",
            linkedMissionID: "starship-catch",
            hotspots: [
                SpaceXStageHotspot(id: "ss-flaps", label: "FORWARD FLAPS", subtitle: "Aerodynamic Belly-Flop Control", specs: "Active roll/pitch control during hypersonic horizontal reentry", anchorX: 0.5, anchorY: 0.14),
                SpaceXStageHotspot(id: "ss-ship", label: "STARSHIP", subtitle: "Upper Stage & Heat Shield", specs: "~18,000 hexagonal ceramic tiles · 3× Raptor + 3× RVac", anchorX: 0.5, anchorY: 0.29),
                SpaceXStageHotspot(id: "ss-hs", label: "HOT-STAGE RING", subtitle: "Vented Interstage", specs: "Ship ignites Raptors prior to separation while booster throttles", anchorX: 0.5, anchorY: 0.43),
                SpaceXStageHotspot(id: "ss-fins", label: "CHOPSTICK FINS", subtitle: "Grid Fins & Catch Pins", specs: "4 massive steel grid fins steer Super Heavy into tower arms", anchorX: 0.5, anchorY: 0.51),
                SpaceXStageHotspot(id: "ss-sh", label: "SUPER HEAVY", subtitle: "304L Stainless Booster", specs: "71 m tall · >3,400 metric tons subcooled methalox propellant", anchorX: 0.5, anchorY: 0.74),
                SpaceXStageHotspot(id: "ss-eng", label: "33× RAPTOR", subtitle: "Full-Flow Staged Combustion", specs: "74,400 kN thrust · 2× Saturn V liftoff power", anchorX: 0.5, anchorY: 0.94)
            ]
        ),
        SpaceXRocket(
            id: .starshipMars, name: "Starship Mars Architecture", era: "Planned Interplanetary Fleet",
            heightMeters: 52.0, diameterMeters: 9.0, thrustKN: "14,700 kN (6–9 Engines)",
            payloadLEO: "100+ t to Mars", propellant: "CH₄ / LOX (ISRU on Mars)", reusability: "Earth-Mars Refuel Loop",
            summary: "Orbital-refueled upper-stage spacecraft engineered to enter Mars's thin CO₂ atmosphere at 7.5 km/s, shed 99% of energy aerodynamically, flip, and land vertically on Arcadia Planitia.",
            linkedMissionID: "starship-mars",
            hotspots: [
                SpaceXStageHotspot(id: "sm-cab", label: "HABITATION DECK", subtitle: "Multi-Month Transit Cabin", specs: "Pressurized volume ~1,000 m³ · solar-storm shelter & life support", anchorX: 0.5, anchorY: 0.22),
                SpaceXStageHotspot(id: "sm-tps", label: "HEAT SHIELD", subtitle: "Windward Ceramic Tiles", specs: "Peak heating >1,400°C during 7.5 km/s Mars entry", anchorX: 0.36, anchorY: 0.45),
                SpaceXStageHotspot(id: "sm-isru", label: "METHALOX TANKS", subtitle: "Sabatier Refuel Ready", specs: "Produces CH₄ + O₂ from Martian subsurface ice & CO₂", anchorX: 0.5, anchorY: 0.64),
                SpaceXStageHotspot(id: "sm-leg", label: "MARS LANDING LEGS", subtitle: "Unprepared Regolith Legs", specs: "Self-leveling crush-core legs for dusty Martian plains", anchorX: 0.5, anchorY: 0.84),
                SpaceXStageHotspot(id: "sm-eng", label: "RAPTOR + RVAC", subtitle: "Flip & Landing Burn", specs: "Deep-throttling methalox engines execute terminal vertical touchdown", anchorX: 0.5, anchorY: 0.94)
            ]
        )
    ]

    public static let missions: [SpaceXMission] = [
        SpaceXMission(
            id: "f9-rtls", bodyID: "earth",
            title: "Falcon 9 · RTLS Profile", shortLabel: "F9 RTLS",
            launchSite: "Kennedy Space Center LC-39A", landingSite: "Landing Zone 1 (Cape Canaveral)",
            launchCoord: GeoPoint(lat: 28.6084, lon: -80.6043),
            boosterLandCoord: GeoPoint(lat: 28.4858, lon: -80.5444),
            orbitalTargetCoord: GeoPoint(lat: 36.5, lon: -58.0),
            isMarsEDL: false, isMechazillaCatch: false, isTripleCore: false,
            durationSeconds: 510, peakAltitudeKm: 210, peakVelocityKmh: 27_400,
            summary: "Full Return-To-Launch-Site booster mission: liftoff, stage separation, flip maneuver, boostback burn, fairing deploy, atmospheric entry burn, aerodynamic guidance, and vertical landing.",
            linkedRocketID: .falcon9
        ),
        SpaceXMission(
            id: "f9-droneship", bodyID: "earth",
            title: "Falcon 9 · Droneship ASDS", shortLabel: "F9 ASDS",
            launchSite: "Kennedy Space Center LC-39A", landingSite: "ASOG Droneship (Atlantic)",
            launchCoord: GeoPoint(lat: 28.6084, lon: -80.6043),
            boosterLandCoord: GeoPoint(lat: 31.1, lon: -74.0),
            orbitalTargetCoord: GeoPoint(lat: 41.2, lon: -42.0),
            isMarsEDL: false, isMechazillaCatch: false, isTripleCore: false,
            durationSeconds: 540, peakAltitudeKm: 245, peakVelocityKmh: 27_600,
            summary: "Downrange trajectory conserving propellant for heavier Crew Dragon or GTO payloads; booster touches down autonomously on an Atlantic recovery platform ~630 km offshore.",
            linkedRocketID: .dragon2
        ),
        SpaceXMission(
            id: "fh-triple", bodyID: "earth",
            title: "Falcon Heavy · Triple Core", shortLabel: "Falcon Heavy",
            launchSite: "Kennedy Space Center LC-39A", landingSite: "LZ-1 & LZ-2 Dual Return",
            launchCoord: GeoPoint(lat: 28.6084, lon: -80.6043),
            boosterLandCoord: GeoPoint(lat: 28.4858, lon: -80.5444),
            orbitalTargetCoord: GeoPoint(lat: 32.0, lon: -48.0),
            isMarsEDL: false, isMechazillaCatch: false, isTripleCore: true,
            durationSeconds: 520, peakAltitudeKm: 280, peakVelocityKmh: 29_500,
            summary: "Dual side-boosters separate simultaneously and execute mirrored sonic-boom RTLS landings seconds apart while the center core continues downrange.",
            linkedRocketID: .falconHeavy
        ),
        SpaceXMission(
            id: "starship-catch", bodyID: "earth",
            title: "Starship · Mechazilla Catch", shortLabel: "Starship Catch",
            launchSite: "Starbase, Boca Chica TX", landingSite: "Orbital Launch Mount A Tower",
            launchCoord: GeoPoint(lat: 25.9972, lon: -97.1561),
            boosterLandCoord: GeoPoint(lat: 25.9972, lon: -97.1561),
            orbitalTargetCoord: GeoPoint(lat: 16.0, lon: -60.0),
            isMarsEDL: false, isMechazillaCatch: true, isTripleCore: false,
            durationSeconds: 430, peakAltitudeKm: 215, peakVelocityKmh: 27_200,
            summary: "Super Heavy hot-stages Starship toward orbit, executes a boostback return over the Gulf, and settles gently between Mechazilla's mechanical catch arms.",
            linkedRocketID: .starship
        ),
        SpaceXMission(
            id: "starship-e2e", bodyID: "earth",
            title: "Starship · Earth-to-Earth", shortLabel: "NYC → Tokyo",
            launchSite: "New York Floating Platform", landingSite: "Tokyo Bay Platform",
            launchCoord: GeoPoint(lat: 40.5, lon: -73.8),
            boosterLandCoord: GeoPoint(lat: 40.5, lon: -73.8),
            orbitalTargetCoord: GeoPoint(lat: 35.5, lon: 139.8),
            isMarsEDL: false, isMechazillaCatch: true, isTripleCore: false,
            durationSeconds: 2_340, peakAltitudeKm: 290, peakVelocityKmh: 27_000,
            summary: "Suborbital point-to-point concept linking New York and Tokyo in ~39 minutes — roughly 14× faster than a conventional commercial airliner.",
            linkedRocketID: .starship
        ),
        SpaceXMission(
            id: "starship-mars", bodyID: "mars",
            title: "Starship · Mars Landing Plan", shortLabel: "Mars EDL",
            launchSite: "Earth Orbit Refuel → TMI", landingSite: "Arcadia Planitia, Mars",
            launchCoord: GeoPoint(lat: 18.0, lon: -115.0),
            boosterLandCoord: GeoPoint(lat: 47.0, lon: -172.0),
            orbitalTargetCoord: GeoPoint(lat: 47.0, lon: -172.0),
            isMarsEDL: true, isMechazillaCatch: false, isTripleCore: false,
            durationSeconds: 420, peakAltitudeKm: 125, peakVelocityKmh: 27_000,
            summary: "Hyperbolic 7.5 km/s entry into Mars's thin CO₂ atmosphere: ceramic heat-shield plasma braking, belly-flop glide, supersonic flip maneuver, and Raptor vertical touchdown on ice-rich Arcadia Planitia.",
            linkedRocketID: .starshipMars
        )
    ]

    public static func rocket(id: SpaceXRocketID) -> SpaceXRocket {
        rockets.first { $0.id == id } ?? rockets[1]
    }

    public static func mission(id: String) -> SpaceXMission {
        missions.first { $0.id == id } ?? missions[0]
    }

    /// Subtle hidden launch/landing pad markers shown when zoomed in or Easter Egg is active.
    public static let hiddenPads: [(name: String, bodyID: String, point: GeoPoint, missionID: String)] = [
        ("Starbase TX", "earth", GeoPoint(lat: 25.9972, lon: -97.1561), "starship-catch"),
        ("KSC LC-39A", "earth", GeoPoint(lat: 28.6084, lon: -80.6043), "f9-rtls"),
        ("Vandenberg SLC-4E", "earth", GeoPoint(lat: 34.6321, lon: -120.6106), "f9-droneship"),
        ("Arcadia Planitia", "mars", GeoPoint(lat: 47.0, lon: -172.0), "starship-mars")
    ]
}
