import Foundation

public struct MissionInstrument: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let category: String
    public let role: String
    public let discovery: String
}

public enum MissionOrbitSpec: Hashable, Sendable {
    case surface(GeoPoint)
    case orbiting(radius: Float, inclinationDeg: Float, speed: Float, initialPhaseRad: Float, eccentricity: Float = 0.0)
    case lagrangeL2(radius: Float)
    case escaping(azimuthDeg: Float, inclinationDeg: Float, orreryRadius: Float)
}

public struct SpaceMission: Identifiable, Hashable, Sendable {
    public let id: String
    public let bodyID: String
    public let secondaryBodyIDs: [String]
    public let name: String
    public let agency: String
    public let shortLabel: String
    public let launched: String
    public let status: String
    public let altitudeLabel: String
    public let speedLabel: String
    public let lightTimeLabel: String
    public let instruments: [MissionInstrument]
    public let summary: String
    public let orbitSpec: MissionOrbitSpec
    public let showInOrrery: Bool

    public var surfaceCoord: GeoPoint? {
        if case .surface(let pt) = orbitSpec { return pt }
        return nil
    }
}

public enum SpaceMissionCatalog {
    public static let allMissions: [SpaceMission] = [
        // MARK: - Earth & Heliocentric Flagships
        SpaceMission(
            id: "jwst", bodyID: "earth", secondaryBodyIDs: [],
            name: "James Webb Space Telescope", agency: "NASA · ESA · CSA", shortLabel: "JWST (L2)",
            launched: "Dec 25, 2021", status: "Active · Sun-Earth L2",
            altitudeLabel: "1.5M km (anti-solar L2)", speedLabel: "~1 km/s halo orbit", lightTimeLabel: "5.0 sec one-way",
            instruments: [
                MissionInstrument(id: "jwst-nircam", name: "NIRCam", category: "Near-IR Imager", role: "Primary 0.6–5 µm camera & wavefront sensor aligned across 18 gold-beryllium mirrors.", discovery: "Captured the deepest infrared images of galaxies forming <300M years after the Big Bang."),
                MissionInstrument(id: "jwst-nirspec", name: "NIRSpec", category: "Spectrograph", role: "250,000 microshutters capture spectra of 100 galaxies simultaneously.", discovery: "Confirmed redshifts of the oldest known galaxies and detected CO₂ on exoplanets."),
                MissionInstrument(id: "jwst-miri", name: "MIRI", category: "Mid-IR Suite", role: "Cryo-cooled to 6.7 K to pierce cosmic dust clouds across 5–28 µm.", discovery: "Mapped crystalline silicate clouds and icy protostellar chemistry in nurseries like Pillars of Creation.")
            ],
            summary: "Humanity's premier infrared observatory, shielded from Earth and solar heat at the Sun-Earth L2 point to image the first galaxies and dissect exoplanet atmospheres.",
            orbitSpec: .lagrangeL2(radius: 2.38),
            showInOrrery: true
        ),
        SpaceMission(
            id: "iss", bodyID: "earth", secondaryBodyIDs: [],
            name: "International Space Station", agency: "NASA · Roscosmos · ESA · JAXA · CSA", shortLabel: "ISS",
            launched: "Nov 20, 1998", status: "Active · Crewed Continuously",
            altitudeLabel: "408 km LEO", speedLabel: "27,600 km/h (16 orbits/day)", lightTimeLabel: "0.002 sec one-way",
            instruments: [
                MissionInstrument(id: "iss-ams", name: "AMS-02", category: "Particle Physics", role: "Superconducting-magnet detector counting cosmic rays above Earth's atmosphere.", discovery: "Measured an unexpected positron excess hinting at pulsars or dark-matter annihilation."),
                MissionInstrument(id: "iss-arm", name: "Canadarm2", category: "Robotics", role: "17-meter robotic arm grappling visiting spacecraft and positioning astronauts.", discovery: "Assembled the 420-ton modular station and routinely catches cargo vehicles."),
                MissionInstrument(id: "iss-cupola", name: "Cupola & Earth Labs", category: "Observation", role: "7-window observatory & hyperspectral Earth-climate monitors like EMIT.", discovery: "Tracked global mineral dust plumes, methane super-emitters, and 25+ years of crewed life science.")
            ],
            summary: "A football-field-sized modular laboratory orbiting Earth every 92 minutes at a 51.6° inclination, continuously inhabited since November 2000.",
            orbitSpec: .orbiting(radius: 1.18, inclinationDeg: 51.6, speed: 0.42, initialPhaseRad: 0.4),
            showInOrrery: false
        ),
        SpaceMission(
            id: "hubble", bodyID: "earth", secondaryBodyIDs: [],
            name: "Hubble Space Telescope", agency: "NASA · ESA", shortLabel: "Hubble",
            launched: "Apr 24, 1990", status: "Active · 36+ Years",
            altitudeLabel: "535 km LEO", speedLabel: "27,300 km/h", lightTimeLabel: "0.002 sec one-way",
            instruments: [
                MissionInstrument(id: "hst-wfc3", name: "WFC3", category: "UV/Optical/NIR", role: "Workhorse camera capturing crisp star-forming nebulae, planets & galaxies.", discovery: "Helped refine the expansion rate of the universe and imaged plumes on Europa."),
                MissionInstrument(id: "hst-acs", name: "ACS", category: "Wide-Field Camera", role: "High-sensitivity optical imager for deep cosmological surveys.", discovery: "Produced the Ultra Deep Field revealing ~10,000 galaxies in a tiny patch of dark sky."),
                MissionInstrument(id: "hst-cos", name: "COS", category: "UV Spectrograph", role: "Sensitive ultraviolet spectrograph probing the cosmic web & exoplanet atmospheres.", discovery: "Mapped hydrogen/oxygen escaping evaporating exoplanets and intergalactic gas filaments.")
            ],
            summary: "Above Earth's distorting atmosphere for over three decades, Hubble pinned down the universe's expansion rate and captured the iconic Deep Field images.",
            orbitSpec: .orbiting(radius: 1.25, inclinationDeg: 28.5, speed: 0.34, initialPhaseRad: 2.3),
            showInOrrery: false
        ),
        SpaceMission(
            id: "chandra", bodyID: "earth", secondaryBodyIDs: [],
            name: "Chandra X-ray Observatory", agency: "NASA", shortLabel: "Chandra",
            launched: "Jul 23, 1999", status: "Active · Elliptical HEO",
            altitudeLabel: "16,000 – 133,000 km", speedLabel: "64-hour orbit", lightTimeLabel: "0.4 sec one-way",
            instruments: [
                MissionInstrument(id: "cha-acis", name: "ACIS", category: "X-Ray Spectrometer", role: "CCD imaging spectrometer measuring both position and energy of X-ray photons.", discovery: "Imaged glowing shockwaves from supernova remnants and black-hole jets."),
                MissionInstrument(id: "cha-hrc", name: "HRC", category: "Microchannel Imager", role: "Sub-arcsecond sharp X-ray camera matching Hubble's visual clarity.", discovery: "Pinpointed X-ray flares erupting from Sagittarius A*, our Milky Way's central black hole."),
                MissionInstrument(id: "cha-mir", name: "Grazing Mirrors", category: "Optics", role: "4 nested iridium-coated hyperboloid mirrors polished to atomic smoothness.", discovery: "Captured the Bullet Cluster, providing direct visual proof of dark matter.")
            ],
            summary: "Detects high-energy X-rays from black hole accretion disks, supernova remnants, and colliding galaxy clusters well above Earth's radiation belts.",
            orbitSpec: .orbiting(radius: 1.56, inclinationDeg: 35.0, speed: 0.16, initialPhaseRad: 4.4, eccentricity: 0.26),
            showInOrrery: false
        ),
        SpaceMission(
            id: "voyager1", bodyID: "earth", secondaryBodyIDs: ["jupiter", "saturn"],
            name: "Voyager 1", agency: "NASA / JPL", shortLabel: "Voyager 1",
            launched: "Sep 5, 1977", status: "Interstellar Space",
            altitudeLabel: "> 24.5B km (164+ AU)", speedLabel: "61,200 km/h", lightTimeLabel: "22h 45m one-way",
            instruments: [
                MissionInstrument(id: "v1-gold", name: "Golden Record", category: "Cultural Capsule", role: "Gold-plated copper LP carrying Earth sounds, greetings, music & pulsar map.", discovery: "Message-in-a-bottle meant to survive billions of years drifting through the Milky Way."),
                MissionInstrument(id: "v1-pws", name: "Plasma Wave (PWS)", category: "Field Sensor", role: "Twin 10-meter dipole antennas listening to electron plasma density oscillations.", discovery: "Confirmed Voyager 1 crossed into true interstellar space in August 2012."),
                MissionInstrument(id: "v1-crs", name: "Cosmic Ray Subsys", category: "Particle Detector", role: "Telescopes distinguishing solar particles from galactic cosmic rays.", discovery: "Also captured the iconic 1990 'Pale Blue Dot' portrait from 6 billion km away.")
            ],
            summary: "The farthest human-made object from Earth, having crossed the heliopause into interstellar space in 2012. Radio signals take nearly 23 hours each way.",
            orbitSpec: .escaping(azimuthDeg: 38, inclinationDeg: 35, orreryRadius: 21.8),
            showInOrrery: true
        ),
        SpaceMission(
            id: "voyager2", bodyID: "earth", secondaryBodyIDs: ["jupiter", "saturn", "uranus", "neptune"],
            name: "Voyager 2", agency: "NASA / JPL", shortLabel: "Voyager 2",
            launched: "Aug 20, 1977", status: "Interstellar Space",
            altitudeLabel: "> 20.6B km (138+ AU)", speedLabel: "55,300 km/h", lightTimeLabel: "19h 05m one-way",
            instruments: [
                MissionInstrument(id: "v2-gold", name: "Golden Record", category: "Cultural Capsule", role: "Twin gold-plated analog record with hydrogen-clock decoding instructions.", discovery: "Carries Earth's story southward below the ecliptic plane forever."),
                MissionInstrument(id: "v2-iss", name: "Imaging Science", category: "Optical Cameras", role: "Narrow & wide-angle vidicon cameras on a scan platform.", discovery: "Discovered Miranda's 20 km cliffs, Uranus's tilted rings & Triton's nitrogen geysers."),
                MissionInstrument(id: "v2-pls", name: "Plasma Science", category: "Particle Sensor", role: "Working plasma cup detector that measured the heliopause shock directly.", discovery: "Completed the only Grand Tour of all four giant outer planets before exiting in 2018.")
            ],
            summary: "The only spacecraft ever to visit all four giant outer planets — Jupiter, Saturn, Uranus, and Neptune — before exiting the Sun's magnetic bubble.",
            orbitSpec: .escaping(azimuthDeg: 218, inclinationDeg: -26, orreryRadius: 20.2),
            showInOrrery: true
        ),
        SpaceMission(
            id: "parker", bodyID: "sun", secondaryBodyIDs: ["venus", "mercury"],
            name: "Parker Solar Probe", agency: "NASA", shortLabel: "Parker Probe",
            launched: "Aug 12, 2018", status: "Active · Solar Corona",
            altitudeLabel: "6.1M km from Sun", speedLabel: "692,000 km/h (Fastest Built)", lightTimeLabel: "8.0 min one-way",
            instruments: [
                MissionInstrument(id: "psp-tps", name: "Carbon Heat Shield", category: "Thermal Protection", role: "11.4 cm carbon-foam sandwich enduring 1,400 °C while keeping instruments at 30 °C.", discovery: "Enabled humanity's first direct touch of a star's outer atmosphere."),
                MissionInstrument(id: "psp-fields", name: "FIELDS", category: "EM Sensors", role: "Four protruding whip antennas & magnetometers mapping coronal plasma.", discovery: "Unveiled magnetic 'switchbacks' that help whip solar wind to supersonic speeds."),
                MissionInstrument(id: "psp-wispr", name: "WISPR", category: "Imager", role: "Wide-field telescope peering sideways at coronal mass ejections & dust.", discovery: "Spotted Venus's surface glowing red-hot right through its night-side clouds.")
            ],
            summary: "Skims directly through the Sun's fiery outer corona to unravel why the corona burns hundreds of times hotter than the solar surface and how solar wind accelerates.",
            orbitSpec: .orbiting(radius: 1.56, inclinationDeg: 14.0, speed: 0.72, initialPhaseRad: 1.1, eccentricity: 0.25),
            showInOrrery: true
        ),

        // MARK: - Inner Planets & Moon
        SpaceMission(
            id: "messenger", bodyID: "mercury", secondaryBodyIDs: [],
            name: "MESSENGER & BepiColombo", agency: "NASA · ESA · JAXA", shortLabel: "MESSENGER",
            launched: "2004 / 2018", status: "Mapped · En Route",
            altitudeLabel: "200 km periapsis", speedLabel: "Sunshield Protected", lightTimeLabel: "5–12 min one-way",
            instruments: [
                MissionInstrument(id: "msg-mdis", name: "MDIS Imager", category: "Dual Cameras", role: "Wide/narrow-angle imagers constructing the global Mercury mosaic.", discovery: "Revealed bright 'hollows' and global tectonic scarps as Mercury's core cooled & shrank."),
                MissionInstrument(id: "msg-mla", name: "Laser Altimeter", category: "Topography", role: "Fired infrared laser pulses to chart elevation across northern plains.", discovery: "Confirmed smooth volcanic floodplains inside the 1,550 km Caloris Basin."),
                MissionInstrument(id: "msg-grns", name: "Neutron Spectrom.", category: "Composition", role: "Counted cosmic-ray-induced neutrons to detect hydrogen near poles.", discovery: "Proved permanently shadowed polar craters harbor thick deposits of water ice.")
            ],
            summary: "First spacecraft to orbit Mercury, revealing polar crater water ice and global tectonic shrinkage — followed by the joint ESA/JAXA BepiColombo mission.",
            orbitSpec: .orbiting(radius: 1.28, inclinationDeg: 82.0, speed: 0.36, initialPhaseRad: 0.9, eccentricity: 0.22),
            showInOrrery: false
        ),
        SpaceMission(
            id: "magellan-davinci", bodyID: "venus", secondaryBodyIDs: [],
            name: "Magellan & DAVINCI", agency: "NASA / JPL", shortLabel: "Magellan / DAVINCI",
            launched: "1989 / ~2030s", status: "Mapped · Planned Probe",
            altitudeLabel: "Global radar + Descent", speedLabel: "SAR Cloud-Piercing", lightTimeLabel: "2.3–14 min one-way",
            instruments: [
                MissionInstrument(id: "ven-sar", name: "Magellan SAR", category: "Synthetic Radar", role: "Radio waves punched straight through sulfuric acid cloud decks.", discovery: "Mapped 98% of Venus's volcanic plains, coronae, and Maxwell Montes."),
                MissionInstrument(id: "ven-nms", name: "DAVINCI Mass Spec", category: "Gas Analyzer", role: "Titanium descent sphere sampling noble gases down to 92-bar surface.", discovery: "Will test whether Venus once possessed shallow liquid oceans."),
                MissionInstrument(id: "ven-vendi", name: "VenDI Camera", category: "Infrared Imager", role: "Captures high-contrast views of tessera highlands below the clouds.", discovery: "Will produce the first crisp color-graded descent portraits of Alpha Regio.")
            ],
            summary: "Magellan peeled back Venus's opaque clouds with radar in the 1990s; NASA's upcoming DAVINCI probe will plunge through the furnace atmosphere to measure its ancient ocean history.",
            orbitSpec: .orbiting(radius: 1.28, inclinationDeg: 85.0, speed: 0.28, initialPhaseRad: 1.8),
            showInOrrery: false
        ),
        SpaceMission(
            id: "lro", bodyID: "moon", secondaryBodyIDs: [],
            name: "Lunar Reconnaissance Orbiter", agency: "NASA", shortLabel: "LRO",
            launched: "Jun 18, 2009", status: "Active · Polar Orbit",
            altitudeLabel: "50 km lunar orbit", speedLabel: "5,800 km/h", lightTimeLabel: "1.3 sec one-way",
            instruments: [
                MissionInstrument(id: "lro-lroc", name: "LROC Cameras", category: "Hi-Res Imager", role: "Twin narrow-angle telescopes resolving 0.5 m per pixel from 50 km altitude.", discovery: "Photographed Apollo descent stages, rover tracks & astronaut footprints directly."),
                MissionInstrument(id: "lro-lola", name: "LOLA Altimeter", category: "Laser Mapping", role: "5-beam laser building a 3D topographic model of every crater and rim.", discovery: "Located sunlit peaks beside permanently shadowed ice traps at Shackleton Crater."),
                MissionInstrument(id: "lro-diviner", name: "Diviner", category: "Thermal Mapper", role: "Infrared radiometer scanning daytime peaks and shadowed floors.", discovery: "Recorded -248 °C polar craters — among the coldest places in the Solar System.")
            ],
            summary: "Created the ultra-crisp global lunar mosaic powering this very atlas and scouts shadowed polar landing zones for Artemis astronauts.",
            orbitSpec: .orbiting(radius: 1.26, inclinationDeg: 89.0, speed: 0.34, initialPhaseRad: 0.5),
            showInOrrery: false
        ),

        // MARK: - Mars
        SpaceMission(
            id: "perseverance", bodyID: "mars", secondaryBodyIDs: [],
            name: "Perseverance & Ingenuity", agency: "NASA / JPL", shortLabel: "Perseverance",
            launched: "Jul 30, 2020", status: "Active · Jezero Crater",
            altitudeLabel: "Surface Rover", speedLabel: "0.15 km/h max", lightTimeLabel: "3–22 min one-way",
            instruments: [
                MissionInstrument(id: "p20-moxie", name: "MOXIE", category: "ISRU Tech Demo", role: "Solid-oxide electrolyzer splitting Martian CO₂ into breathable oxygen.", discovery: "Generated 122 g of pure O₂ — proving astronauts can make propellant on Mars."),
                MissionInstrument(id: "p20-supercam", name: "SuperCam", category: "Laser Spectrom.", role: "Vaporizes rocks from 7 m away to analyze mineralogy and organics.", discovery: "Recorded the first audio of Martian wind & rotor blades buzzing in thin CO₂."),
                MissionInstrument(id: "p20-sherloc", name: "SHERLOC & PIXL", category: "Biosignature Lab", role: "Robotic-arm UV Raman & X-ray sensors hunting microscopic ancient life clues.", discovery: "Identified leopard-spot iron-phosphate minerals inside Jezero's ancient lake mudstones.")
            ],
            summary: "Searches for ancient biosignatures in Jezero Crater's river delta, generated breathable oxygen from Martian CO₂, and deployed the first aircraft on another planet.",
            orbitSpec: .surface(GeoPoint(lat: 18.38, lon: 77.58)),
            showInOrrery: false
        ),
        SpaceMission(
            id: "curiosity", bodyID: "mars", secondaryBodyIDs: [],
            name: "Curiosity Rover", agency: "NASA / JPL", shortLabel: "Curiosity",
            launched: "Nov 26, 2011", status: "Active · Gale Crater",
            altitudeLabel: "Surface Rover", speedLabel: "MMRTG Nuclear", lightTimeLabel: "3–22 min one-way",
            instruments: [
                MissionInstrument(id: "msl-sam", name: "SAM Organic Lab", category: "Mass Spectrom.", role: "Miniature oven, gas chromatograph & laser spectrometer inside the belly.", discovery: "Detected ancient organic carbon molecules and seasonal atmospheric methane spikes."),
                MissionInstrument(id: "msl-chemcam", name: "ChemCam", category: "Laser Analyzer", role: "Fires rapid infrared pulses to identify chemical makeup from a distance.", discovery: "Found mineral-veined gypsum fractures proving groundwater flowed through bedrock."),
                MissionInstrument(id: "msl-mastcam", name: "Mastcam", category: "Color Stereo", role: "Twin telephoto cameras capturing Mount Sharp's towering rock strata.", discovery: "Documented rounded river pebbles and delta layers built by lakes lasting millions of years.")
            ],
            summary: "Climbing Mount Sharp inside Gale Crater for over a decade, confirming Mars once supported persistent liquid-water lakes and chemical building blocks of life.",
            orbitSpec: .surface(GeoPoint(lat: -4.59, lon: 137.44)),
            showInOrrery: false
        ),

        // MARK: - Outer Giants & Moons
        SpaceMission(
            id: "juno", bodyID: "jupiter", secondaryBodyIDs: ["io", "europa", "ganymede"],
            name: "Juno Orbiter", agency: "NASA", shortLabel: "Juno",
            launched: "Aug 5, 2011", status: "Active · Polar Orbit",
            altitudeLabel: "4,200 km perijove", speedLabel: "208,000 km/h", lightTimeLabel: "33–54 min one-way",
            instruments: [
                MissionInstrument(id: "jun-mwr", name: "Microwave Radiom.", category: "Deep Sounder", role: "Scans 6 radio bands peering hundreds of km beneath opaque cloud tops.", discovery: "Showed the Great Red Spot's roots plunge ~300–500 km deep into the atmosphere."),
                MissionInstrument(id: "jun-mag", name: "Magnetometer", category: "Field Mapper", role: "Ultra-sensitive fluxgate sensors tracing Jupiter's giant magnetic dynamo.", discovery: "Revealed a surprisingly lopsided magnetic field and a fuzzy diluted core."),
                MissionInstrument(id: "jun-cam", name: "JunoCam", category: "Public Imager", role: "Citizen-science camera riding Jupiter's spinning solar-powered frame.", discovery: "Unveiled geometric clusters of 8 cyclones circling the north pole and Io lava lakes.")
            ],
            summary: "Swoops over Jupiter's poles to map its hidden deep interior, gravity field, polar cyclone clusters, and towering auroras.",
            orbitSpec: .orbiting(radius: 1.38, inclinationDeg: 88.0, speed: 0.24, initialPhaseRad: 1.5, eccentricity: 0.22),
            showInOrrery: false
        ),
        SpaceMission(
            id: "europa-clipper", bodyID: "europa", secondaryBodyIDs: ["jupiter"],
            name: "Europa Clipper", agency: "NASA / JPL", shortLabel: "Clipper",
            launched: "Oct 14, 2024", status: "En Route (Arr. 2030)",
            altitudeLabel: "25 km closest flyby", speedLabel: "Multiple ice flybys", lightTimeLabel: "33–54 min one-way",
            instruments: [
                MissionInstrument(id: "ec-reason", name: "REASON Radar", category: "Ice Penetrating", role: "Dual-frequency VHF/HF radar sounding 30 km straight down through ice.", discovery: "Will pinpoint subsurface water pockets and locate the ocean-ice interface."),
                MissionInstrument(id: "ec-maspex", name: "MASPEX", category: "Mass Spectrom.", role: "Sniffs ultra-faint gases and plume droplets lifted above fractures.", discovery: "Can detect amino acids and chemical fingerprints without landing on the surface."),
                MissionInstrument(id: "ec-ethemis", name: "E-THEMIS", category: "Thermal Imager", role: "Maps subtle warm spots across the -171 °C cracked ice crust.", discovery: "Will hunt fresh eruption zones where salty ocean water wells close to the surface.")
            ],
            summary: "Conducting nearly 50 close flybys of Europa to measure ice-shell thickness and confirm whether its global hidden ocean can support habitability.",
            orbitSpec: .orbiting(radius: 1.36, inclinationDeg: 32.0, speed: 0.30, initialPhaseRad: 2.8, eccentricity: 0.16),
            showInOrrery: false
        ),
        SpaceMission(
            id: "cassini", bodyID: "saturn", secondaryBodyIDs: ["titan", "enceladus", "mimas", "rhea"],
            name: "Cassini–Huygens", agency: "NASA · ESA · ASI", shortLabel: "Cassini",
            launched: "Oct 15, 1997", status: "Historic (1997–2017)",
            altitudeLabel: "Grand Finale ring dives", speedLabel: "113,000 km/h", lightTimeLabel: "1h 10m – 1h 32m",
            instruments: [
                MissionInstrument(id: "cas-radar", name: "Titan SAR Radar", category: "Cloud-Piercing", role: "Mapped coastlines and measured lake depths beneath thick orange haze.", discovery: "Discovered Kraken Mare — a liquid methane/ethane sea larger than the Caspian Sea."),
                MissionInstrument(id: "cas-inms", name: "INMS", category: "Plume Sniffer", role: "Flew directly through Enceladus's supersonic south-polar water geysers.", discovery: "Detected molecular hydrogen & organics — prime energy food for deep-sea microbes."),
                MissionInstrument(id: "cas-huygens", name: "Huygens Probe", category: "Titan Lander", role: "ESA parachute lander completing the farthest landing in human history (2005).", discovery: "Photographed rounded water-ice river pebbles drenched in liquid hydrocarbons.")
            ],
            summary: "Spent 13 transformative years unveiling Saturn's rings, Titan's methane seas, and Enceladus's geysers before ending in a deliberate atmospheric plunge.",
            orbitSpec: .orbiting(radius: 1.62, inclinationDeg: 58.0, speed: 0.22, initialPhaseRad: 3.9, eccentricity: 0.20),
            showInOrrery: false
        ),
        SpaceMission(
            id: "dragonfly", bodyID: "titan", secondaryBodyIDs: ["saturn"],
            name: "Dragonfly Rotorcraft", agency: "NASA / APL", shortLabel: "Dragonfly",
            launched: "Planned 2028", status: "In Development (Arr. 2034)",
            altitudeLabel: "Titan Surface & Skies", speedLabel: "36 km/h octocopter", lightTimeLabel: "1h 20m one-way",
            instruments: [
                MissionInstrument(id: "df-drams", name: "DraMS", category: "Mass Spectrom.", role: "Drills surface dunes & icy crater floors to search for prebiotic chemistry.", discovery: "Targets Selk Crater where liquid water and organics once mixed for millennia."),
                MissionInstrument(id: "df-drago", name: "DraGNS", category: "Gamma/Neutron", role: "Identifies bulk elemental makeup right beneath the landing skids.", discovery: "Classifies whether each stop is water-ice bedrock or organic dune sand."),
                MissionInstrument(id: "df-met", name: "DraGMet", category: "Weather & Seismic", role: "Monitors slow methane rain, pressure gusts & Titanquakes.", discovery: "Exploits Titan's thick 1.45-bar air & 0.14g gravity to hop tens of km per flight.")
            ],
            summary: "A nuclear-powered, car-sized eight-rotor drone designed to fly across Titan's orange dunes and ancient crater ice in search of life's prebiotic building blocks.",
            orbitSpec: .surface(GeoPoint(lat: 7.0, lon: 161.0)),
            showInOrrery: false
        ),

        // MARK: - Easter Egg Missions (Gated until Pluto / Halley Unlocked)
        SpaceMission(
            id: "new-horizons", bodyID: "pluto", secondaryBodyIDs: ["charon"],
            name: "New Horizons", agency: "NASA / APL", shortLabel: "New Horizons",
            launched: "Jan 19, 2006", status: "Active · Kuiper Belt",
            altitudeLabel: "12,500 km Pluto flyby", speedLabel: "58,500 km/h (Launch Record)", lightTimeLabel: "4h 25m – 7h 50m",
            instruments: [
                MissionInstrument(id: "nh-lorri", name: "LORRI", category: "Telephoto Camera", role: "20.8 cm aperture Ritchey–Chrétien telescope resolving ~70 m surface detail.", discovery: "Revealed the dazzling heart-shaped nitrogen glacier Tombaugh Regio & 3.5 km ice mountains."),
                MissionInstrument(id: "nh-ralph", name: "Ralph (MVIC/LEISA)", category: "Color & IR Mapper", role: "Color stereo camera paired with infrared compositional spectrometer.", discovery: "Mapped red tholin caps on Charon and methane-ice peaks across Pluto."),
                MissionInstrument(id: "nh-rex", name: "REX Radio Science", category: "Occultation", role: "Measured radio beams bending through Pluto's sunlit atmosphere at departure.", discovery: "Confirmed blue haze layers extending >150 km up into frigid space.")
            ],
            summary: "The fastest spacecraft ever launched from Earth, unveiling Pluto's heart-shaped nitrogen glacier and Charon in July 2015 before imaging the contact binary Arrokoth in 2019.",
            orbitSpec: .orbiting(radius: 1.55, inclinationDeg: 18.0, speed: 0.30, initialPhaseRad: 0.6, eccentricity: 0.30),
            showInOrrery: true
        ),
        SpaceMission(
            id: "giotto", bodyID: "halley", secondaryBodyIDs: [],
            name: "Giotto Probe", agency: "ESA", shortLabel: "Giotto",
            launched: "Jul 2, 1985", status: "Historic Flyby (1986)",
            altitudeLabel: "596 km nucleus pass", speedLabel: "245,000 km/h relative", lightTimeLabel: "8.0 min at flyby",
            instruments: [
                MissionInstrument(id: "gio-hmc", name: "Halley Multicolour Cam", category: "Protected Camera", role: "Periscope imager shielded behind a twin-layer Kevlar/aluminum bumper.", discovery: "Captured the first close-up portrait of a comet nucleus — dark as coal, jetting steam."),
                MissionInstrument(id: "gio-did", name: "DID Dust Sensor", category: "Impact Detector", role: "Measured hypervelocity dust grains slamming into the probe at 68 km/s.", discovery: "Survived a dust hit that temporarily knocked its antenna off Earth-lock."),
                MissionInstrument(id: "gio-nms", name: "Neutral Mass Spec", category: "Gas Analyzer", role: "Sampled fresh water, CO, methane & ammonia outgassing from the coma.", discovery: "Confirmed comets carry rich primordial water and organic chemistry.")
            ],
            summary: "Europe's daring armored spacecraft plunged straight through Halley's dust coma at 68 km/s in March 1986, revealing the potato-shaped 15 km icy nucleus behind the glow.",
            orbitSpec: .orbiting(radius: 1.5, inclinationDeg: 162.3, speed: 0.3, initialPhaseRad: 0.0),
            showInOrrery: true
        )
    ]

    private static let byID: [String: SpaceMission] = Dictionary(uniqueKeysWithValues: allMissions.map { ($0.id, $0) })
    private static let primaryByBody: [String: [SpaceMission]] = Dictionary(grouping: allMissions, by: \.bodyID)
    private static let allByBody: [String: [SpaceMission]] = {
        var map = primaryByBody
        for m in allMissions {
            for sec in m.secondaryBodyIDs {
                map[sec, default: []].append(m)
            }
        }
        return map
    }()
    private static let localByBody: [String: [SpaceMission]] = {
        var map: [String: [SpaceMission]] = [:]
        for m in allMissions {
            if case .escaping = m.orbitSpec { continue }
            map[m.bodyID, default: []].append(m)
        }
        return map
    }()
    private static let visibleNeither: [SpaceMission] = filterVisible(plutoUnlocked: false, halleyUnlocked: false)
    private static let visiblePluto: [SpaceMission] = filterVisible(plutoUnlocked: true, halleyUnlocked: false)
    private static let visibleHalley: [SpaceMission] = filterVisible(plutoUnlocked: false, halleyUnlocked: true)

    private static func filterVisible(plutoUnlocked: Bool, halleyUnlocked: Bool) -> [SpaceMission] {
        allMissions.filter { m in
            if m.bodyID == "pluto" && !plutoUnlocked { return false }
            if m.bodyID == "halley" && !halleyUnlocked { return false }
            return true
        }
    }

    public static func mission(id: String) -> SpaceMission? {
        byID[id]
    }

    public static func missions(for bodyID: String, includeSecondary: Bool = true) -> [SpaceMission] {
        (includeSecondary ? allByBody[bodyID] : primaryByBody[bodyID]) ?? []
    }

    public static func hasPrimaryMissions(for bodyID: String) -> Bool {
        !(primaryByBody[bodyID]?.isEmpty ?? true)
    }

    public static func localMissions(for bodyID: String, plutoUnlocked: Bool, halleyUnlocked: Bool) -> [SpaceMission] {
        if bodyID == "pluto" && !plutoUnlocked { return [] }
        if bodyID == "halley" && !halleyUnlocked { return [] }
        return localByBody[bodyID] ?? []
    }

    public static func visibleMissions(plutoUnlocked: Bool, halleyUnlocked: Bool) -> [SpaceMission] {
        switch (plutoUnlocked, halleyUnlocked) {
        case (true, true): allMissions
        case (true, false): visiblePluto
        case (false, true): visibleHalley
        case (false, false): visibleNeither
        }
    }
}
