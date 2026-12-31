import Foundation
import simd

public enum MissionOrbitKind: String, Sendable {
    case leoRing        // Inclined circular low-Earth/planet orbit rendered around globe
    case ellipticalHEO  // High-eccentricity orbit (Chandra)
    case sunEarthL2     // Anti-solar L2 point vector (JWST)
    case solarDirection // Toward the Sun (Parker Solar Probe)
    case deepSpaceVector // Interstellar vector marker (Voyager 1/2)
    case surfaceSite    // Surface rover/lander anchored at lat/lon
    case planetaryOrbiter // Orbiting another planet or moon
}

public struct SpaceMission: Identifiable, Hashable, Sendable {
    public let id: String
    public let bodyID: String
    public let name: String
    public let agency: String
    public let shortLabel: String
    public let launched: String
    public let status: String
    public let orbitKind: MissionOrbitKind
    public let altitudeLabel: String
    public let speedLabel: String
    public let keyInstruments: String
    public let summary: String
    public let accentColor: SIMD3<Float>
    // Spatial placement parameters
    public let inclinationDeg: Double
    public let orbitAltitudeRatio: Float  // Relative to body radius = 1.0
    public let vectorRADeg: Double        // For deep-space / vector missions
    public let vectorDecDeg: Double
    public let surfaceLat: Double
    public let surfaceLon: Double
}

public enum SpaceMissionCatalog {
    public static let allMissions: [SpaceMission] = [
        SpaceMission(
            id: "jwst", bodyID: "earth",
            name: "James Webb Space Telescope", agency: "NASA · ESA · CSA", shortLabel: "JWST (L2)",
            launched: "Dec 25, 2021", status: "Active · Sun-Earth L2",
            orbitKind: .sunEarthL2, altitudeLabel: "1.5M km (anti-solar L2)", speedLabel: "~1 km/s halo orbit",
            keyInstruments: "6.5m Gold-Coated Beryllium Mirror · 5-Layer Sunshield · NIRCam · NIRSpec · MIRI",
            summary: "Humanity's premier infrared observatory, shielded from Earth and solar heat at the Sun-Earth L2 point to image the first galaxies and dissect exoplanet atmospheres.",
            accentColor: SIMD3(0.98, 0.80, 0.28),
            inclinationDeg: 0, orbitAltitudeRatio: 1.92, vectorRADeg: 0, vectorDecDeg: 0, surfaceLat: 0, surfaceLon: 0
        ),
        SpaceMission(
            id: "iss", bodyID: "earth",
            name: "International Space Station", agency: "NASA · Roscosmos · ESA · JAXA · CSA", shortLabel: "ISS",
            launched: "Nov 20, 1998", status: "Active · Crewed Continuously",
            orbitKind: .leoRing, altitudeLabel: "408 km LEO", speedLabel: "27,600 km/h (16 orbits/day)",
            keyInstruments: "Microgravity Labs · Canadarm2 · Cupola · Alpha Magnetic Spectrometer",
            summary: "A football-field-sized modular laboratory orbiting Earth every 92 minutes at a 51.6° inclination, continuously inhabited since November 2000.",
            accentColor: SIMD3(0.42, 0.84, 1.0),
            inclinationDeg: 51.6, orbitAltitudeRatio: 1.09, vectorRADeg: 0, vectorDecDeg: 0, surfaceLat: 0, surfaceLon: 0
        ),
        SpaceMission(
            id: "hubble", bodyID: "earth",
            name: "Hubble Space Telescope", agency: "NASA · ESA", shortLabel: "Hubble",
            launched: "Apr 24, 1990", status: "Active · 36+ Years",
            orbitKind: .leoRing, altitudeLabel: "535 km LEO", speedLabel: "27,300 km/h",
            keyInstruments: "2.4m Mirror · WFC3 · ACS · COS · STIS (UV / Optical / NIR)",
            summary: "Above Earth's distorting atmosphere for over three decades, Hubble pinned down the universe's expansion rate and captured the iconic Deep Field images.",
            accentColor: SIMD3(0.76, 0.86, 1.0),
            inclinationDeg: 28.5, orbitAltitudeRatio: 1.15, vectorRADeg: 0, vectorDecDeg: 0, surfaceLat: 0, surfaceLon: 0
        ),
        SpaceMission(
            id: "chandra", bodyID: "earth",
            name: "Chandra X-ray Observatory", agency: "NASA", shortLabel: "Chandra",
            launched: "Jul 23, 1999", status: "Active · Elliptical HEO",
            orbitKind: .ellipticalHEO, altitudeLabel: "16,000 – 133,000 km", speedLabel: "64-hour orbit",
            keyInstruments: "4 Nested Iridium Grazing Mirrors · ACIS · HRC",
            summary: "Detects high-energy X-rays from black hole accretion disks, supernova remnants, and colliding galaxy clusters well above Earth's radiation belts.",
            accentColor: SIMD3(0.72, 0.56, 1.0),
            inclinationDeg: 36.0, orbitAltitudeRatio: 1.56, vectorRADeg: 0, vectorDecDeg: 0, surfaceLat: 0, surfaceLon: 0
        ),
        SpaceMission(
            id: "voyager1", bodyID: "earth",
            name: "Voyager 1", agency: "NASA / JPL", shortLabel: "Voyager 1",
            launched: "Sep 5, 1977", status: "Interstellar Space",
            orbitKind: .deepSpaceVector, altitudeLabel: "> 24.5B km (164+ AU)", speedLabel: "61,200 km/h",
            keyInstruments: "Golden Record · Cosmic Ray & Plasma Wave Sensors · Magnetometer",
            summary: "The farthest human-made object from Earth, having crossed the heliopause into interstellar space in 2012. Radio signals take nearly 23 hours each way.",
            accentColor: SIMD3(0.95, 0.68, 0.42),
            inclinationDeg: 0, orbitAltitudeRatio: 2.35, vectorRADeg: 258.0, vectorDecDeg: 12.0, surfaceLat: 0, surfaceLon: 0
        ),
        SpaceMission(
            id: "voyager2", bodyID: "earth",
            name: "Voyager 2", agency: "NASA / JPL", shortLabel: "Voyager 2",
            launched: "Aug 20, 1977", status: "Interstellar Space",
            orbitKind: .deepSpaceVector, altitudeLabel: "> 20.6B km (138+ AU)", speedLabel: "55,300 km/h",
            keyInstruments: "Golden Record · Plasma Science · Low-Energy Charged Particles",
            summary: "The only spacecraft ever to visit all four giant outer planets — Jupiter, Saturn, Uranus, and Neptune — before exiting the Sun's magnetic bubble.",
            accentColor: SIMD3(0.92, 0.56, 0.36),
            inclinationDeg: 0, orbitAltitudeRatio: 2.25, vectorRADeg: 300.0, vectorDecDeg: -58.0, surfaceLat: 0, surfaceLon: 0
        ),
        SpaceMission(
            id: "parker", bodyID: "sun",
            name: "Parker Solar Probe", agency: "NASA", shortLabel: "Parker Probe",
            launched: "Aug 12, 2018", status: "Active · Solar Corona",
            orbitKind: .solarDirection, altitudeLabel: "6.1M km from Sun", speedLabel: "692,000 km/h (Fastest Built)",
            keyInstruments: "11.4 cm Carbon-Composite Heat Shield · WISPR · FIELDS · SWEAP",
            summary: "Skims directly through the Sun's fiery outer corona to unravel why the corona burns hundreds of times hotter than the solar surface and how solar wind accelerates.",
            accentColor: SIMD3(1.0, 0.58, 0.22),
            inclinationDeg: 12.0, orbitAltitudeRatio: 1.48, vectorRADeg: 0, vectorDecDeg: 0, surfaceLat: 0, surfaceLon: 0
        ),
        SpaceMission(
            id: "parker-earth-ref", bodyID: "earth",
            name: "Parker Solar Probe (Solar Vector)", agency: "NASA", shortLabel: "Parker → Sun",
            launched: "Aug 12, 2018", status: "Active · Inner Solar System",
            orbitKind: .solarDirection, altitudeLabel: "6.1M km perihelion", speedLabel: "692,000 km/h",
            keyInstruments: "Carbon Heat Shield · Solar Wind & Magnetic Field Suite",
            summary: "Positioned along the sunward vector inside Mercury's orbit — switch to the Sun body view to orbit directly alongside its scorching corona pass!",
            accentColor: SIMD3(1.0, 0.56, 0.24),
            inclinationDeg: 0, orbitAltitudeRatio: 1.85, vectorRADeg: 0, vectorDecDeg: 0, surfaceLat: 0, surfaceLon: 0
        ),
        SpaceMission(
            id: "perseverance", bodyID: "mars",
            name: "Perseverance & Ingenuity", agency: "NASA / JPL", shortLabel: "Perseverance",
            launched: "Jul 30, 2020", status: "Active · Jezero Crater",
            orbitKind: .surfaceSite, altitudeLabel: "Surface Rover", speedLabel: "0.15 km/h max",
            keyInstruments: "SuperCam · SHERLOC · PIXL · MOXIE (O₂ Generator)",
            summary: "Searches for ancient biosignatures in Jezero Crater's river delta, generated breathable oxygen from Martian CO₂, and deployed the first aircraft on another planet.",
            accentColor: SIMD3(0.42, 0.90, 0.72),
            inclinationDeg: 0, orbitAltitudeRatio: 1.0, vectorRADeg: 0, vectorDecDeg: 0, surfaceLat: 18.38, surfaceLon: 77.58
        ),
        SpaceMission(
            id: "curiosity", bodyID: "mars",
            name: "Curiosity Rover", agency: "NASA / JPL", shortLabel: "Curiosity",
            launched: "Nov 26, 2011", status: "Active · Gale Crater",
            orbitKind: .surfaceSite, altitudeLabel: "Surface Rover", speedLabel: "MMRTG Nuclear",
            keyInstruments: "ChemCam · SAM Organic Lab · Mastcam · MAHLI",
            summary: "Climbing Mount Sharp inside Gale Crater for over a decade, confirming Mars once supported persistent liquid-water lakes and chemical building blocks of life.",
            accentColor: SIMD3(0.95, 0.74, 0.36),
            inclinationDeg: 0, orbitAltitudeRatio: 1.0, vectorRADeg: 0, vectorDecDeg: 0, surfaceLat: -4.59, surfaceLon: 137.44
        ),
        SpaceMission(
            id: "juno", bodyID: "jupiter",
            name: "Juno Orbiter", agency: "NASA", shortLabel: "Juno",
            launched: "Aug 5, 2011", status: "Active · Polar Orbit",
            orbitKind: .planetaryOrbiter, altitudeLabel: "4,200 km perijove", speedLabel: "208,000 km/h",
            keyInstruments: "Microwave Radiometer · Magnetometer · JunoCam",
            summary: "Swoops over Jupiter's poles to map its hidden deep interior, gravity field, polar cyclone clusters, and towering auroras.",
            accentColor: SIMD3(0.56, 0.80, 1.0),
            inclinationDeg: 89.0, orbitAltitudeRatio: 1.24, vectorRADeg: 0, vectorDecDeg: 0, surfaceLat: 0, surfaceLon: 0
        ),
        SpaceMission(
            id: "europa-clipper", bodyID: "europa",
            name: "Europa Clipper", agency: "NASA / JPL", shortLabel: "Clipper",
            launched: "Oct 14, 2024", status: "En Route (Arr. 2030)",
            orbitKind: .planetaryOrbiter, altitudeLabel: "25 km closest flyby", speedLabel: "Multiple ice flybys",
            keyInstruments: "REASON Ice Radar · Mass Spectrometer · Thermal Imager",
            summary: "Conducting nearly 50 close flybys of Europa to measure ice-shell thickness and confirm whether its global hidden ocean can support habitability.",
            accentColor: SIMD3(0.62, 0.88, 1.0),
            inclinationDeg: 35.0, orbitAltitudeRatio: 1.28, vectorRADeg: 0, vectorDecDeg: 0, surfaceLat: 0, surfaceLon: 0
        ),
        SpaceMission(
            id: "cassini", bodyID: "saturn",
            name: "Cassini–Huygens", agency: "NASA · ESA · ASI", shortLabel: "Cassini",
            launched: "Oct 15, 1997", status: "Historic (1997–2017)",
            orbitKind: .planetaryOrbiter, altitudeLabel: "Grand Finale ring dives", speedLabel: "113,000 km/h",
            keyInstruments: "SAR Titan Radar · Ion/Neutral Mass Spectrometer · Huygens Probe",
            summary: "Spent 13 transformative years unveiling Saturn's rings, Titan's methane seas, and Enceladus's geysers before ending in a deliberate atmospheric plunge.",
            accentColor: SIMD3(0.95, 0.82, 0.45),
            inclinationDeg: 62.0, orbitAltitudeRatio: 1.38, vectorRADeg: 0, vectorDecDeg: 0, surfaceLat: 0, surfaceLon: 0
        ),
        SpaceMission(
            id: "messenger", bodyID: "mercury",
            name: "MESSENGER & BepiColombo", agency: "NASA · ESA · JAXA", shortLabel: "MESSENGER",
            launched: "2004 / 2018", status: "Mapped · En Route",
            orbitKind: .planetaryOrbiter, altitudeLabel: "200 km periapsis", speedLabel: "Sunshield Protected",
            keyInstruments: "MDIS Imager · Laser Altimeter · Gamma-Ray Spectrometer",
            summary: "First spacecraft to orbit Mercury, revealing polar crater water ice and global tectonic shrinkage — followed by the joint ESA/JAXA BepiColombo mission.",
            accentColor: SIMD3(0.84, 0.80, 0.68),
            inclinationDeg: 82.0, orbitAltitudeRatio: 1.25, vectorRADeg: 0, vectorDecDeg: 0, surfaceLat: 0, surfaceLon: 0
        ),
        SpaceMission(
            id: "lro", bodyID: "moon",
            name: "Lunar Reconnaissance Orbiter", agency: "NASA", shortLabel: "LRO",
            launched: "Jun 18, 2009", status: "Active · Polar Orbit",
            orbitKind: .planetaryOrbiter, altitudeLabel: "50 km lunar orbit", speedLabel: "5,800 km/h",
            keyInstruments: "LROC Narrow-Angle Camera · LOLA Laser Altimeter",
            summary: "Created the ultra-crisp global lunar mosaic powering this very atlas and scouts shadowed polar landing zones for Artemis astronauts.",
            accentColor: SIMD3(0.75, 0.84, 0.96),
            inclinationDeg: 89.0, orbitAltitudeRatio: 1.18, vectorRADeg: 0, vectorDecDeg: 0, surfaceLat: 0, surfaceLon: 0
        )
    ]

    public static func missions(for bodyID: String) -> [SpaceMission] {
        allMissions.filter { $0.bodyID == bodyID }
    }
}
