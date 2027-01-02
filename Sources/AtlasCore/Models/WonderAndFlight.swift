import Foundation

public enum WonderEra: String, Codable, Sendable, CaseIterable {
    case ancient = "Ancient Wonder"
    case modern = "New 7 Wonder"
    case natural = "Natural Wonder"
    case landmark = "Major Landmark"
    case building = "Iconic Building"
    case planetary = "Planetary Landmark"
}

public enum WonderStatus: String, Codable, Sendable {
    case standing = "Standing"
    case ruins = "Ruins"
    case lost = "Lost to History"
    case activeSite = "Active Exploration"
    case historicSite = "Historic Site"
    case naturalFeature = "Natural Feature"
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
    public let signatureRecord: String
    public let funFacts: [String]
    public let imageCredit: String
    public let imageLicense: String
    public let imageSourceURL: String

    /// Lead fun fact, also used as Clue #3 in Wonder Quiz's 5-clue deduction mode.
    public var highlightFact: String { funFacts.first ?? "" }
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
            signatureRecord: "Tallest structure for 3,800 years",
            funFacts: [
                "Held the title of tallest human-made structure for over 3,800 years.",
                "Originally sheathed in gleaming white Tura limestone that reflected sunlight across the desert like a polished beacon.",
                "Its base aligns with true north to within 3/60ths of a degree — tighter than the Royal Observatory in Greenwich.",
                "Each of its four sides is subtly indented at the center, making the pyramid faintly eight-sided from directly above."
            ],
            imageCredit: "Douwe C. van der Zee", imageLicense: "CC BY-SA 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Great_Pyramid_of_Giza_-_Pyramid_of_Khufu.jpg"
        ),
        PlanetaryLandmark(
            id: "babylon", bodyID: "earth", name: "Hanging Gardens of Babylon",
            era: .ancient, status: .lost, locationName: "Near Hillah, Iraq",
            lat: 32.5364, lon: 44.4208, elevationMeters: 34,
            yearBuilt: "c. 600 BCE", dimensions: "Tiered irrigated terraces (est. 20–30 m)",
            summary: "Fabled lush terraced gardens ascending like an emerald mountain in ancient Mesopotamia, traditionally attributed to King Nebuchadnezzar II.",
            signatureRecord: "Mythic tiered desert oasis",
            funFacts: [
                "Its exact location remains one of archaeology's greatest unsolved mysteries.",
                "Ancient writers claimed screw-like pumps lifted Euphrates River water continuously to keep rooftop trees lush.",
                "Some scholars argue the gardens actually stood ~480 km north in Nineveh, built by Assyrian king Sennacherib.",
                "No contemporary Babylonian cuneiform text mentions them — every surviving account was written centuries later by Greeks and Romans."
            ],
            imageCredit: "Unknown author", imageLicense: "Public Domain",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Hanging_Gardens_of_Babylon.jpg"
        ),
        PlanetaryLandmark(
            id: "artemis", bodyID: "earth", name: "Temple of Artemis",
            era: .ancient, status: .ruins, locationName: "Ephesus, Turkey",
            lat: 37.9497, lon: 27.3639, elevationMeters: 15,
            yearBuilt: "c. 550 BCE", dimensions: "115 m × 55 m · 127 marble columns",
            summary: "A monumental Greek marble sanctuary dedicated to Artemis, rebuilt three times before its final destruction in late antiquity.",
            signatureRecord: "First grand marble Greek temple",
            funFacts: [
                "Only a single reconstructed column remains standing in the wetlands of Selçuk.",
                "In 356 BCE, Herostratus burned the temple solely to become famous — inspiring the English term \"herostratic fame.\"",
                "Alexander the Great was reportedly born the very night it burned and later offered to fund its reconstruction.",
                "Pilgrims bought silver souvenir shrines here, turning ancient Ephesus into a bustling Mediterranean pilgrimage center."
            ],
            imageCredit: "FDV", imageLicense: "CC BY-SA 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Templo-Artemisa-Efeso-2017.jpg"
        ),
        PlanetaryLandmark(
            id: "zeus", bodyID: "earth", name: "Statue of Zeus at Olympia",
            era: .ancient, status: .lost, locationName: "Olympia, Greece",
            lat: 37.6386, lon: 21.6300, elevationMeters: 42,
            yearBuilt: "c. 435 BCE", dimensions: "12.4 m seated figure",
            summary: "Sculpted by Phidias from ivory plates and gold sheets draped over a cedar frame, filling the sanctuary of Olympia for eight centuries.",
            signatureRecord: "12-meter gold-and-ivory icon",
            funFacts: [
                "Destroyed in the 5th century CE; archaeologists later uncovered Phidias's workshop.",
                "Its proportions were so colossal that Zeus's head nearly scraped the ceiling — if he stood up, he'd smash the roof.",
                "Priests rubbed olive oil across its ivory plates continually to prevent cracking in Olympia's humid summer air.",
                "A shallow black-limestone reflecting pool in front magnified the golden glow while keeping the air gently moist."
            ],
            imageCredit: "Quatremère de Quincy", imageLicense: "Public Domain",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Le_Jupiter_Olympien_ou_l%27art_de_la_sculpture_antique.jpg"
        ),
        PlanetaryLandmark(
            id: "mausoleum", bodyID: "earth", name: "Mausoleum at Halicarnassus",
            era: .ancient, status: .ruins, locationName: "Bodrum, Turkey",
            lat: 37.0379, lon: 27.4241, elevationMeters: 18,
            yearBuilt: "c. 351 BCE", dimensions: "45 m marble tomb",
            summary: "Built for Mausolus, ruler of Caria, uniting Greek, Lycian, and Egyptian architecture beneath a crowning four-horse marble chariot.",
            signatureRecord: "Inspiration for the word \"mausoleum\"",
            funFacts: [
                "Gave the English language the word 'mausoleum'.",
                "It stood intact for roughly 1,700 years before medieval earthquakes finally brought down its marble colonnade.",
                "Knights of St. John later quarried its fallen marble blocks to reinforce nearby Bodrum Castle.",
                "Its soaring pyramid roof was crowned by four galloping marble horses sculpted in larger-than-life scale."
            ],
            imageCredit: "Jona Lendering", imageLicense: "CC0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Mausoleum_at_Halicarnassus_at_the_Bodrum_Museum_of_Underwater_Archaeology.jpg"
        ),
        PlanetaryLandmark(
            id: "colossus", bodyID: "earth", name: "Colossus of Rhodes",
            era: .ancient, status: .lost, locationName: "Rhodes, Greece",
            lat: 36.4511, lon: 28.2278, elevationMeters: 8,
            yearBuilt: "280 BCE", dimensions: "33 m bronze statue",
            summary: "A towering bronze monument to the sun god Helios celebrating Rhodes's defense against siege, roughly matching the height of the Statue of Liberty without its pedestal.",
            signatureRecord: "Ancient world's tallest bronze statue",
            funFacts: [
                "Toppled by an earthquake in 226 BCE after standing for only 54 years.",
                "Despite famous Renaissance paintings, historians agree it never straddled the harbor entrance — its legs would have blocked ships.",
                "Builders cast the hollow bronze skin around iron struts weighted with heavy stone blocks, recycling melted siege engines.",
                "Its snapped remnants lay beside the harbor for nearly 800 years, drawing awestruck travelers like Pliny the Elder."
            ],
            imageCredit: "Sidney Barclay", imageLicense: "Public Domain",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Colosse_de_Rhodes_(Barclay).jpg"
        ),
        PlanetaryLandmark(
            id: "lighthouse", bodyID: "earth", name: "Lighthouse of Alexandria",
            era: .ancient, status: .ruins, locationName: "Pharos Island, Egypt",
            lat: 31.2140, lon: 29.8856, elevationMeters: 5,
            yearBuilt: "c. 280 BCE", dimensions: "100–137 m tall",
            summary: "Built by the Ptolemaic Kingdom on Pharos Island, its mirror-reflected beacon guided Mediterranean mariners safely into Alexandria for more than 1,500 years.",
            signatureRecord: "Tallest ancient skyscraper beacon",
            funFacts: [
                "Submerged limestone blocks were rediscovered beneath Alexandria's harbor in 1994.",
                "Its name comes from Pharos Island — spawning the word for \"lighthouse\" in French (phare), Spanish (faro), and Italian (faro).",
                "Legend claims its curved bronze mirror could burn enemy ships or spot incoming sails over 50 km away.",
                "After guiding mariners for over 1,500 years, its fallen stones were reused to build the 15th-century Citadel of Qaitbay."
            ],
            imageCredit: "Prof. Hermann Thiersch (1874–1939)", imageLicense: "Public Domain",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Lighthouse_-_Thiersch.png"
        ),

        // New 7 Wonders of the Modern World
        PlanetaryLandmark(
            id: "great-wall", bodyID: "earth", name: "Great Wall of China",
            era: .modern, status: .standing, locationName: "Northern China",
            lat: 40.4319, lon: 116.5704, elevationMeters: 740,
            yearBuilt: "7th c. BCE – 1644 CE", dimensions: "21,196 km total length",
            summary: "A vast network of stone walls, watchtowers, and fortified passes snaking across ridges and deserts to guard China's northern frontiers.",
            signatureRecord: "Longest structure ever built",
            funFacts: [
                "Contrary to myth, it is generally too narrow to spot unaided from low Earth orbit.",
                "Ming-era mortar blended sticky rice flour with slaked lime, locking bricks so tightly that weeds still struggle to grow between them.",
                "Rather than one unbroken ribbon, it links overlapping walls, trenches, and ridges built over more than 2,000 years.",
                "Beacon towers relayed approaching threats in hours using wolf-dung smoke by day and blazing fires by night."
            ],
            imageCredit: "Severin.stalder", imageLicense: "CC BY-SA 3.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:The_Great_Wall_of_China_at_Jinshanling-edit.jpg"
        ),
        PlanetaryLandmark(
            id: "petra", bodyID: "earth", name: "Petra",
            era: .modern, status: .standing, locationName: "Ma'an Governorate, Jordan",
            lat: 30.3285, lon: 35.4444, elevationMeters: 810,
            yearBuilt: "c. 312 BCE", dimensions: "264 km² archaeological park",
            summary: "The 'Rose City' of the Nabataeans, carved directly into glowing rose-red sandstone cliffs and engineered with sophisticated desert cisterns and flash-flood dams.",
            signatureRecord: "Rose-red city carved into cliffs",
            funFacts: [
                "Its Treasury (Al-Khazneh) is revealed dramatically at the exit of the narrow Siq gorge.",
                "Terracotta pipes hidden along canyon walls fed gardens, fountains, and pools for ~30,000 desert residents.",
                "Roughly 85% of the ancient city — including markets, temples, and homes — still lies buried beneath desert sand.",
                "Al-Khazneh was carved from the top down as a royal tomb, not a treasury stuffed with a pharaoh's gold."
            ],
            imageCredit: "Azurfrog", imageLicense: "CC BY-SA 3.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Al_Deir_Petra.JPG"
        ),
        PlanetaryLandmark(
            id: "christ", bodyID: "earth", name: "Christ the Redeemer",
            era: .modern, status: .standing, locationName: "Rio de Janeiro, Brazil",
            lat: -22.9519, lon: -43.2105, elevationMeters: 710,
            yearBuilt: "1931", dimensions: "30 m tall · 28 m arm span",
            summary: "An iconic Art Deco reinforced-concrete and soapstone statue crowning Mount Corcovado above Guanabara Bay, Sugarloaf Mountain, and Rio.",
            signatureRecord: "World's largest Art Deco statue",
            funFacts: [
                "Struck by lightning an average of three to six times per year.",
                "Its shimmering outer skin consists of thousands of tiny triangular soapstone tiles glued on by volunteers.",
                "Engineered in France and shipped in pieces to Brazil, it rode up Corcovado Mountain on an electric cog railway.",
                "Lightning chipped the tip of its right thumb in 2014, prompting repairs and upgraded lightning rods along the arms."
            ],
            imageCredit: "PLBechly", imageLicense: "CC BY-SA 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Christ_the_Redeemer_3.jpg"
        ),
        PlanetaryLandmark(
            id: "machu-picchu", bodyID: "earth", name: "Machu Picchu",
            era: .modern, status: .standing, locationName: "Cusco Region, Peru",
            lat: -13.1631, lon: -72.5450, elevationMeters: 2_430,
            yearBuilt: "c. 1450 CE", dimensions: "32,592 ha sanctuary",
            summary: "An Inca mountain citadel perched between sheer Andean peaks using precision dry-stone masonry resilient to seismic tremors.",
            signatureRecord: "Seismic-proof Inca cloud citadel",
            funFacts: [
                "Its stones fit so tightly together that no mortar was needed.",
                "Roughly 60% of the building effort went underground into deep stone foundations and layered storm-drainage channels.",
                "During earthquakes, its interlocking blocks gently \"dance\" in place and resettle without collapsing.",
                "Perched high above the Urubamba River, it receives nearly 2 meters of rain yearly yet rarely floods."
            ],
            imageCredit: "Draceane", imageLicense: "CC BY-SA 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Machu_Picchu,_2023_(012).jpg"
        ),
        PlanetaryLandmark(
            id: "chichen-itza", bodyID: "earth", name: "Chichén Itzá",
            era: .modern, status: .standing, locationName: "Yucatán, Mexico",
            lat: 20.6843, lon: -88.5678, elevationMeters: 30,
            yearBuilt: "c. 600–1200 CE", dimensions: "El Castillo: 30 m step pyramid",
            summary: "A major Maya astronomical and ceremonial city anchored by the Temple of Kukulcán, encoding calendar cycles directly into its architecture.",
            signatureRecord: "Stone pyramid built as a calendar",
            funFacts: [
                "During equinoxes, sunset shadows form a serpent descending the northern balustrade.",
                "Each of its four staircases holds 91 steps — adding the top platform brings the total to exactly 365 days of the solar year.",
                "Clapping your hands at the foot of El Castillo triggers an eerie chirp-like echo resembling the sacred quetzal bird.",
                "A hidden older pyramid — complete with a red jaguar throne inlaid with jade — sits sealed right inside it."
            ],
            imageCredit: "Daniel Schwen", imageLicense: "CC BY-SA 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Chichen_Itza_3.jpg"
        ),
        PlanetaryLandmark(
            id: "colosseum", bodyID: "earth", name: "Colosseum",
            era: .modern, status: .standing, locationName: "Rome, Italy",
            lat: 41.8902, lon: 12.4922, elevationMeters: 26,
            yearBuilt: "70–80 CE", dimensions: "189 m × 156 m · 50,000–80,000 seats",
            summary: "The largest ancient amphitheater ever built, showcasing Roman travertine arches, retractable sun awnings, and a subterranean hypogeum elevator maze.",
            signatureRecord: "Largest ancient amphitheater",
            funFacts: [
                "All spectators could reportedly exit through its 80 vaulted entrances in minutes.",
                "Its nickname comes from a 30-meter bronze Colossus statue of Emperor Nero that once stood nearby, not its size.",
                "Underground trapdoors powered by wooden pulleys launched lions, scenery, and gladiators straight onto the sand floor.",
                "Early emperors reportedly flooded the arena for mock naval battles before the hypogeum tunnels were built beneath it."
            ],
            imageCredit: "FeaturedPics", imageLicense: "CC BY-SA 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Colosseo_2020.jpg"
        ),
        PlanetaryLandmark(
            id: "taj-mahal", bodyID: "earth", name: "Taj Mahal",
            era: .modern, status: .standing, locationName: "Agra, India",
            lat: 27.1751, lon: 78.0421, elevationMeters: 171,
            yearBuilt: "1632–1653", dimensions: "73 m ivory-white marble dome",
            summary: "Commissioned by Mughal Emperor Shah Jahan along the Yamuna River, harmonizing Persian, Islamic, and Indian artistry with intricate semi-precious stone inlay.",
            signatureRecord: "Jewel-inlaid marble mausoleum",
            funFacts: [
                "Its four outer minarets tilt slightly outward to protect the tomb in an earthquake.",
                "Over 28 types of semi-precious stones — lapis, jasper, jade, and turquoise — sit inlaid flush into white marble.",
                "Roughly 20,000 artisans and 1,000 elephants labored over two decades to haul and carve materials from across Asia.",
                "Its translucent stone shifts mood all day, glowing soft pink at dawn, ivory at noon, and silvery blue under a full moon."
            ],
            imageCredit: "Yann / Jim Carter", imageLicense: "CC BY-SA 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Taj_Mahal_(Edited).jpeg"
        ),

        // Natural Wonders of Earth
        PlanetaryLandmark(
            id: "mount-everest", bodyID: "earth", name: "Mount Everest",
            era: .natural, status: .naturalFeature, locationName: "Nepal / Tibet, China",
            lat: 27.9881, lon: 86.9250, elevationMeters: 8_849,
            yearBuilt: "~50M years ago", dimensions: "8,849 m above sea level",
            summary: "Earth's highest peak above sea level, pushed skyward along the Himalayan collision zone between the Indian and Eurasian tectonic plates.",
            signatureRecord: "Highest peak above sea level",
            funFacts: [
                "Continues to rise a few millimeters each year and still holds marine fossils near its summit.",
                "Its Tibetan name, Chomolungma, translates as \"Goddess Mother of the World,\" while Nepal calls it Sagarmatha.",
                "Because of Earth's equatorial bulge, Ecuador's Mount Chimborazo actually juts farther from Earth's center than Everest.",
                "At 8,849 m, air pressure drops to one-third of sea level — making water boil at roughly 68 °C."
            ],
            imageCredit: "Rdevany", imageLicense: "CC BY-SA 3.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Mt._Everest_from_Gokyo_Ri_November_5,_2012.jpg"
        ),
        PlanetaryLandmark(
            id: "grand-canyon", bodyID: "earth", name: "Grand Canyon",
            era: .natural, status: .naturalFeature, locationName: "Arizona, United States",
            lat: 36.1069, lon: -112.1129, elevationMeters: 2_134,
            yearBuilt: "5–6M years ago", dimensions: "446 km long · 1.8 km deep",
            summary: "A steep-sided gorge carved by the Colorado River through nearly two billion years of exposed Proterozoic and Paleozoic rock strata.",
            signatureRecord: "Exposes ~2 billion years of rock",
            funFacts: [
                "Its rim-to-floor drop spans five distinct ecological life zones.",
                "Temperatures routinely differ by over 15 °C between the snowy North Rim pines and the desert floor below.",
                "The bottom Vishnu Schist predates complex life — the Colorado River slices rock far older than the canyon itself.",
                "Despite its staggering scale, the canyon is actually younger than both the Himalayas and the Sierra Nevada."
            ],
            imageCredit: "Lennart Sikkema", imageLicense: "CC BY 3.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Canyon_River_Tree_(165872763).jpeg"
        ),
        PlanetaryLandmark(
            id: "great-barrier-reef", bodyID: "earth", name: "Great Barrier Reef",
            era: .natural, status: .naturalFeature, locationName: "Queensland, Australia",
            lat: -18.2871, lon: 147.6992, elevationMeters: 0,
            yearBuilt: "~20,000 years (modern reef)", dimensions: "2,300+ km · ~344,400 km²",
            summary: "The world's largest coral reef system, made of roughly 3,000 individual reefs and 900 islands supporting immense marine biodiversity.",
            signatureRecord: "World's largest living structure",
            funFacts: [
                "One of the few living structures clearly visible from low Earth orbit.",
                "Constructed by trillions of microscopic coral polyps, it covers an area roughly the size of Italy, Germany, or Japan.",
                "Once a year after a full moon, countless coral colonies synchronize a massive underwater spawning blizzard.",
                "It shelters over 1,500 fish species, 400 coral species, and six of the world's seven sea turtle species."
            ],
            imageCredit: "NASA/Kjell Lindgren", imageLicense: "Public Domain",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:ISS-45_StoryOfWater,_Great_Barrier_Reef,_Australia.jpg"
        ),
        PlanetaryLandmark(
            id: "victoria-falls", bodyID: "earth", name: "Victoria Falls",
            era: .natural, status: .naturalFeature, locationName: "Zambia / Zimbabwe",
            lat: -17.9243, lon: 25.8572, elevationMeters: 885,
            yearBuilt: "Pleistocene era", dimensions: "1,708 m wide · 108 m drop",
            summary: "Known locally as Mosi-oa-Tunya ('The Smoke That Thunders'), where the Zambezi River plunges into a narrow basalt chasm.",
            signatureRecord: "Largest single curtain of water",
            funFacts: [
                "Forms the largest single sheet of falling water on Earth.",
                "Its roaring spray column shoots up to 400 meters high and can be spotted from over 40 km away.",
                "During full moons, moonlight refracting through the mist paints rare, vivid nighttime \"moonbows.\"",
                "David Livingstone named it for Queen Victoria in 1855, though the Kololo people already knew it as Mosi-oa-Tunya."
            ],
            imageCredit: "lumoplank", imageLicense: "CC0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Victoria_Falls_-_VicFalls3464.jpg"
        ),
        PlanetaryLandmark(
            id: "mount-kilimanjaro", bodyID: "earth", name: "Mount Kilimanjaro",
            era: .natural, status: .naturalFeature, locationName: "Tanzania",
            lat: -3.0674, lon: 37.3556, elevationMeters: 5_895,
            yearBuilt: "~2.5M years ago", dimensions: "5,895 m · 3 volcanic cones",
            summary: "Africa's highest mountain and the world's tallest freestanding peak, rising dramatically above equatorial savanna to glacial summit fields.",
            signatureRecord: "Tallest freestanding mountain",
            funFacts: [
                "Hikers pass from tropical farmland to arctic desert in under a week.",
                "Unlike Himalayan or Andean peaks, it rises straight from flat savanna without belonging to a mountain chain.",
                "Sitting just 3° south of the equator, its summit glaciers are among the most famous tropical ice fields left on Earth.",
                "Two of its three volcanic cones — Mawenzi and Shira — are extinct, while Kibo sleeps as a dormant giant."
            ],
            imageCredit: "Sergey Pesterev", imageLicense: "CC BY-SA 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Kilimanjaro_from_Amboseli.jpg"
        ),
        PlanetaryLandmark(
            id: "table-mountain", bodyID: "earth", name: "Table Mountain",
            era: .natural, status: .naturalFeature, locationName: "Cape Town, South Africa",
            lat: -33.9628, lon: 18.4098, elevationMeters: 1_085,
            yearBuilt: "~260M years ago", dimensions: "~3 km flat sandstone plateau",
            summary: "A sheer, flat-topped massif overlooking Cape Town and the Atlantic Ocean, home to the exceptionally diverse Cape Floristic Kingdom.",
            signatureRecord: "Flat-topped biodiversity hotspot",
            funFacts: [
                "Southeasterly winds routinely drape an orographic 'tablecloth' cloud over its summit.",
                "The park packs over 2,200 plant species onto one massif — more than grow across the entire United Kingdom.",
                "Its sandstone strata are roughly six times older than the Himalayas, originally laid down on an ancient seabed.",
                "It is the only terrestrial landmark on Earth to lend its name to a star constellation — Mensa (\"The Table\")."
            ],
            imageCredit: "Danie van der Merwe", imageLicense: "CC BY 2.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Table_Mountain_DanieVDM.jpg"
        ),
        PlanetaryLandmark(
            id: "iguazu-falls", bodyID: "earth", name: "Iguazú Falls",
            era: .natural, status: .naturalFeature, locationName: "Argentina / Brazil",
            lat: -25.6953, lon: -54.4367, elevationMeters: 195,
            yearBuilt: "~130M years (basalt flows)", dimensions: "2.7 km wide · ~275 cascades",
            summary: "The world's largest waterfall system, spanning the Iguazú River in subtropical rainforest anchored by the roaring Devil's Throat chasm.",
            signatureRecord: "World's largest waterfall system",
            funFacts: [
                "During peak rainy seasons, flow surges past 12 million liters per second.",
                "In Guaraní, Iguazú means \"Big Water\" — fitting for a horseshoe chain more than twice as wide as Niagara Falls.",
                "Its cascades tumble into the Paraná Basin across stepping shelves of hardened prehistoric flood basalt.",
                "Eleanor Roosevelt reportedly exclaimed \"Poor Niagara!\" on her very first glimpse of Iguazú."
            ],
            imageCredit: "Dongmin03", imageLicense: "CC BY-SA 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Iguazu_Falls_aerial_view_December_25_2026.jpg"
        ),
        PlanetaryLandmark(
            id: "salar-de-uyuni", bodyID: "earth", name: "Salar de Uyuni",
            era: .natural, status: .naturalFeature, locationName: "Potosí, Bolivia",
            lat: -20.1338, lon: -67.4891, elevationMeters: 3_656,
            yearBuilt: "~40,000 years ago", dimensions: "10,582 km² salt crust",
            summary: "Earth's largest salt flat, left behind by prehistoric Andean lakes and underlain by vast lithium-rich brine reservoirs.",
            signatureRecord: "Earth's largest natural mirror",
            funFacts: [
                "A thin film of seasonal rain transforms it into a seamless sky mirror used to calibrate satellites.",
                "Elevation across its entire 10,582 km² expanse varies by barely one meter — flatter than almost any city block.",
                "Beneath its polygonal salt crust hides one of the largest lithium brine reserves on the planet.",
                "Flamingos flock here seasonally to feed on hardy red algae thriving in icy, ultra-salty Andean lagoons."
            ],
            imageCredit: "Anouchka Unel", imageLicense: "FAL",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Salar_Uyuni_au01.jpg"
        ),
        PlanetaryLandmark(
            id: "mount-fuji", bodyID: "earth", name: "Mount Fuji",
            era: .natural, status: .naturalFeature, locationName: "Honshu, Japan",
            lat: 35.3606, lon: 138.7274, elevationMeters: 3_776,
            yearBuilt: "Active stratovolcano", dimensions: "3,776 m symmetrical cone",
            summary: "Japan's highest peak and cultural symbol, formed by overlapping basaltic eruptions above the Pacific Ring of Fire.",
            signatureRecord: "Japan's tallest sacred volcano",
            funFacts: [
                "Last erupted in 1707, blanketing Edo (modern Tokyo) in volcanic ash.",
                "Hidden beneath its graceful cone actually lie three stacked volcanoes: Komitake, Kofuji, and modern Fuji.",
                "Its 1707 Hōei eruption blasted open a giant crater on its flank without releasing a single stream of lava.",
                "On crisp winter mornings, its snowcap stands clearly visible from central Tokyo roughly 100 km away."
            ],
            imageCredit: "Suicasmo", imageLicense: "CC BY-SA 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:View_of_Mount_Fuji_from_%C5%8Cwakudani_20211202.jpg"
        ),
        PlanetaryLandmark(
            id: "ha-long-bay", bodyID: "earth", name: "Hạ Long Bay",
            era: .natural, status: .naturalFeature, locationName: "Quảng Ninh, Vietnam",
            lat: 20.9101, lon: 107.1839, elevationMeters: 0,
            yearBuilt: "~500M years (karst formation)", dimensions: "~1,600+ limestone islands",
            summary: "An emerald bay studded with towering jungle-crowned limestone karst pillars, sea caves, and floating fishing communities.",
            signatureRecord: "1,600+ sea-carved limestone pillars",
            funFacts: [
                "Its name translates as 'Descending Dragon Bay' from Vietnamese folklore.",
                "Half a billion years of tropical rain dissolved ancient seabed limestone into hollow arches, grottoes, and sea towers.",
                "Several limestone islands conceal tranquil saltwater lakes entirely sealed off except through flooded caves.",
                "Over 200 fish and 450 mollusk species thrive around its sheltered emerald channels."
            ],
            imageCredit: "Taewangkorea", imageLicense: "CC BY-SA 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Ha_Long_Bay_in_2019.jpg"
        ),
        PlanetaryLandmark(
            id: "uluru", bodyID: "earth", name: "Uluru",
            era: .natural, status: .naturalFeature, locationName: "Northern Territory, Australia",
            lat: -25.3444, lon: 131.0369, elevationMeters: 863,
            yearBuilt: "~550M years ago", dimensions: "348 m high · 9.4 km perimeter",
            summary: "An immense arkose sandstone monolith rising from Australia's Red Centre, deeply sacred to the local Aṉangu people.",
            signatureRecord: "Massive single sandstone monolith",
            funFacts: [
                "Iron oxidation shifts its surface from ochre to glowing crimson at sunrise and sunset.",
                "Most of the rock formation plunges underground — geologists estimate it extends kilometers beneath the desert sand.",
                "Rare outback downpours turn its sheer channels into dozens of temporary silver waterfalls feeding pools below.",
                "Its sister formation Kata Tjuta (\"Many Heads\") sits ~32 km west and rises even higher above the plain."
            ],
            imageCredit: "Ek2030372672", imageLicense: "CC BY-SA 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:ULURU.jpg"
        ),
        PlanetaryLandmark(
            id: "mariana-trench", bodyID: "earth", name: "Mariana Trench",
            era: .natural, status: .naturalFeature, locationName: "Western Pacific Ocean",
            lat: 11.3493, lon: 142.1996, elevationMeters: -10_984,
            yearBuilt: "Subduction trench", dimensions: "2,550 km long · 10.98 km deep",
            summary: "Earth's deepest oceanic trench, formed where the Pacific Plate dives beneath the Mariana Plate at Challenger Deep.",
            signatureRecord: "Deepest known point on Earth",
            funFacts: [
                "Water pressure at the bottom exceeds 1,000 times standard atmospheric pressure.",
                "If Mount Everest were dropped into Challenger Deep, its summit would still sit more than 2 km underwater.",
                "Only a few dozen humans have ever reached the bottom — far fewer than have flown into space.",
                "Despite pitch darkness and crushing pressure, pale snailfish and giant single-celled xenophyophores thrive here."
            ],
            imageCredit: "wallace", imageLicense: "CC BY 2.5",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Marianatrenchmap.png"
        ),
        PlanetaryLandmark(
            id: "galapagos", bodyID: "earth", name: "Galápagos Islands",
            era: .natural, status: .naturalFeature, locationName: "Ecuador",
            lat: -0.9538, lon: -90.9656, elevationMeters: 1_707,
            yearBuilt: "0.5–4M years (hotspot)", dimensions: "13 major volcanic islands",
            summary: "An isolated Pacific archipelago where converging ocean currents sustain endemic giant tortoises, marine iguanas, and penguins on the equator.",
            signatureRecord: "Living lab of island evolution",
            funFacts: [
                "Charles Darwin's observations here helped shape the theory of evolution by natural selection.",
                "Cold Humboldt upwelling lets Galápagos penguins live right on the equator — the only wild penguins touching the northern hemisphere.",
                "Marine iguanas here are the only sea-going lizards on Earth, diving into chilly surf to graze on algae.",
                "Galápagos giant tortoises can survive over a year without food or water and regularly live past 100 years."
            ],
            imageCredit: "Diego Delso", imageLicense: "CC BY-SA 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Lobo_marino_(Zalophus_californianus_wollebaeki),_Punta_Pitt,_isla_de_San_Crist%C3%B3bal,_islas_Gal%C3%A1pagos,_Ecuador,_2015-07-24,_DD_11.JPG"
        ),
        PlanetaryLandmark(
            id: "vatnajokull", bodyID: "earth", name: "Vatnajökull Glacier",
            era: .natural, status: .naturalFeature, locationName: "Southeastern Iceland",
            lat: 64.4000, lon: -16.8000, elevationMeters: 2_110,
            yearBuilt: "Holocene ice cap", dimensions: "~7,900 km² · up to 950 m thick",
            summary: "Europe's largest glacier by volume, blanketing active subglacial volcanoes and feeding dramatic glacial lagoons along Iceland's coast.",
            signatureRecord: "Europe's largest glacier by volume",
            funFacts: [
                "Volcanic eruptions beneath the ice trigger massive meltwater floods called jökulhlaups.",
                "It swallows roughly 8% of Iceland's entire land area, hiding seven active volcanoes beneath nearly a kilometer of ice.",
                "Warm subglacial rivers carve gleaming blue crystal ice caves that reshape themselves every winter.",
                "Calving blocks drift out of Jökulsárlón lagoon onto black volcanic sand nicknamed Diamond Beach."
            ],
            imageCredit: "Wikimedia Commons", imageLicense: "Public Domain",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Vatnaj%C3%B6kull.jpeg"
        ),
        PlanetaryLandmark(
            id: "mount-erebus", bodyID: "earth", name: "Mount Erebus",
            era: .natural, status: .naturalFeature, locationName: "Ross Island, Antarctica",
            lat: -77.5283, lon: 167.1533, elevationMeters: 3_794,
            yearBuilt: "~1.3M years ago", dimensions: "3,794 m active volcano",
            summary: "The southernmost active volcano on Earth, crowned by ice fumarole towers and one of the planet's few persistent phonolite lava lakes.",
            signatureRecord: "Southernmost active volcano on Earth",
            funFacts: [
                "Named in 1841 after HMS Erebus during James Clark Ross's Antarctic expedition.",
                "Volcanic steam freezing instantly in polar air sculpts hollow ice chimneys up to 20 meters tall around summit vents.",
                "Its persistent lava lake puffs tiny flecks of metallic gold dust daily — worth mere dollars, scattered far by wind.",
                "Its rare phonolite magma stays fluid and churning at ~1,000 °C inside the summit crater decade after decade."
            ],
            imageCredit: "Richard Waitt, U.S. Geological Survey", imageLicense: "Public Domain",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Mt_erebus.jpg"
        ),
        PlanetaryLandmark(
            id: "angel-falls", bodyID: "earth", name: "Angel Falls",
            era: .natural, status: .naturalFeature, locationName: "Canaima, Venezuela",
            lat: 5.9701, lon: -62.5362, elevationMeters: 1283,
            yearBuilt: "Ancient tepui cliff", dimensions: "979 m total drop · 807 m uninterrupted",
            summary: "The world's tallest uninterrupted waterfall, plunging off the sheer sandstone plateau of Auyán-tepui deep inside Venezuela's Canaima rainforest.",
            signatureRecord: "World's tallest uninterrupted fall",
            funFacts: [
                "Much of its falling water atomizes into mist before reaching the basin below.",
                "It plunges 15× farther than Niagara Falls straight off a sheer ancient sandstone plateau (tepui).",
                "Known locally as Kerepakupai Merú in Pemón, it sits inside roadless jungle reachable only by river or air.",
                "Its cloud-shrouded plateau inspired Arthur Conan Doyle's 1912 dinosaur novel The Lost World."
            ],
            imageCredit: "Nanygmardo1012", imageLicense: "CC BY-SA 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Lacascadamasbelladelmunto.jpg"
        ),
        PlanetaryLandmark(
            id: "perito-moreno", bodyID: "earth", name: "Perito Moreno Glacier",
            era: .natural, status: .naturalFeature, locationName: "Patagonia, Argentina",
            lat: -50.4957, lon: -73.1376, elevationMeters: 178,
            yearBuilt: "Ice age glacier", dimensions: "250 km² · 70 m ice wall above lake",
            summary: "One of Patagonia's most dynamic glaciers, surging into turquoise Lago Argentino where towering ice faces calve thunderously into the water.",
            signatureRecord: "Rare advancing Patagonian glacier",
            funFacts: [
                "Unlike most glaciers worldwide, it has remained largely in balance through cycles of advance and natural dam ruptures.",
                "Every few years, its ice front dams an arm of Lago Argentino until rising water pressure blasts open a colossal collapsing arch.",
                "Its front wall runs ~5 km wide — towering ~70 m above the water and plunging ~170 m below.",
                "Dense compressed ice absorbs longer red wavelengths, making its jagged spires glow electric sapphire blue."
            ],
            imageCredit: "Fernando", imageLicense: "CC BY-SA 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Perito_Moreno_Glacier_2023.jpg"
        ),
        PlanetaryLandmark(
            id: "banff-moraine-lake", bodyID: "earth", name: "Moraine Lake & Banff",
            era: .natural, status: .naturalFeature, locationName: "Alberta, Canada",
            lat: 51.3217, lon: -116.186, elevationMeters: 1884,
            yearBuilt: "Post-glacial lake", dimensions: "0.5 km² · Valley of the Ten Peaks",
            summary: "A glacially fed alpine lake in Banff National Park framed by the jagged quartzite spires of the Valley of the Ten Peaks.",
            signatureRecord: "Glacial rock-flour turquoise mirror",
            funFacts: [
                "Suspended glacial rock flour refracts sunlight to create its vivid milky-turquoise color.",
                "The lake sits frozen or nearly dry in winter, hitting peak vivid color only as summer meltwater swells in June.",
                "Its classic shoreline view once graced the back of Canada's $20 bill — earning the nickname \"Twenty Dollar View.\"",
                "It sits naturally impounded behind rock avalanche debris fallen from the surrounding Ten Peaks."
            ],
            imageCredit: "Gorgo", imageLicense: "Public Domain",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Moraine_Lake_17092005.jpg"
        ),
        PlanetaryLandmark(
            id: "yellowstone-prismatic", bodyID: "earth", name: "Grand Prismatic Spring",
            era: .natural, status: .naturalFeature, locationName: "Wyoming, United States",
            lat: 44.525, lon: -110.8382, elevationMeters: 2216,
            yearBuilt: "Active hydrothermal vent", dimensions: "110 m wide · 50 m deep",
            summary: "The largest hot spring in the United States, heated by Yellowstone's vast volcanic caldera beneath rainbow concentric mats of heat-loving microbes.",
            signatureRecord: "Largest hot spring in the U.S.",
            funFacts: [
                "Its shifting blue, green, yellow, and orange rings mirror the spring's temperature gradient from 70°C at the center outward.",
                "At 110 meters across, the entire spring spans wider than a football field and drops deeper than a 15-story building.",
                "Heat-loving microbes tint the outer rings vivid orange with carotenoid pigments to shield against UV light.",
                "Its blazing azure center comes from scattered light in sterile, ultra-clear mineral water too hot for algae."
            ],
            imageCredit: "Carsten Steger", imageLicense: "CC BY-SA 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Aerial_image_of_Grand_Prismatic_Spring_(view_from_the_south).jpg"
        ),
        PlanetaryLandmark(
            id: "giants-causeway", bodyID: "earth", name: "Giant's Causeway",
            era: .natural, status: .naturalFeature, locationName: "County Antrim, Northern Ireland",
            lat: 55.2408, lon: -6.5116, elevationMeters: 12,
            yearBuilt: "50–60M years ago", dimensions: "~40,000 interlocking basalt columns",
            summary: "A coastal pavement of tightly packed hexagonal volcanic columns formed when thick Paleogene lava flows cooled and fractured rapidly.",
            signatureRecord: "40,000 natural hexagonal columns",
            funFacts: [
                "According to Irish legend, the giant Finn MacCool built the stepping stones to reach Scotland.",
                "Most columns have six sides, though four-, five-, seven-, and even eight-sided pillars lock tightly into the pavement.",
                "Those same cooling lava flows continue across the sea to Fingal's Cave on Scotland's Isle of Staffa.",
                "Contracting lava naturally cracks into hexagons because 120° joints release thermal tension with the least energy."
            ],
            imageCredit: "code poet", imageLicense: "CC BY-SA 2.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Causeway-code_poet-4.jpg"
        ),
        PlanetaryLandmark(
            id: "pamukkale", bodyID: "earth", name: "Pamukkale Travertines",
            era: .natural, status: .naturalFeature, locationName: "Denizli, Turkey",
            lat: 37.9204, lon: 29.1208, elevationMeters: 360,
            yearBuilt: "Active thermal springs", dimensions: "2.7 km limestone terrace cliff",
            summary: "Dazzling white calcite terraces cascaded over by mineral-rich thermal pools, crowned by the ancient Greco-Roman spa city of Hierapolis.",
            signatureRecord: "Dazzling white calcite terraces",
            funFacts: [
                "Its Turkish name literally means 'Cotton Castle' after the bright carbonate formations.",
                "Dissolved calcium bicarbonate forms a soft mineral gel in open air before hardening into crisp white stone.",
                "Roman vacationers bathed beside its pools 2,000 years ago, and toppled marble columns still rest inside the Antique Pool.",
                "Its thermal springs run between ~35 °C and 100 °C year-round, keeping terraces flowing even during winter frost."
            ],
            imageCredit: "Biologg", imageLicense: "CC BY-SA 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Pamukkale,_Denizli_2026_68.jpg"
        ),
        PlanetaryLandmark(
            id: "richat-structure", bodyID: "earth", name: "Richat Structure (Eye of the Sahara)",
            era: .natural, status: .naturalFeature, locationName: "Adrar, Mauritania",
            lat: 21.1244, lon: -11.4017, elevationMeters: 485,
            yearBuilt: "~100M years (eroded dome)", dimensions: "40 km diameter rings",
            summary: "An enormous concentric bullseye of eroded sedimentary and igneous rock rings rising out of the Mauritanian Sahara Desert.",
            signatureRecord: "40 km Sahara bullseye seen from space",
            funFacts: [
                "Originally mistaken for an impact crater, it became an iconic landmark spotted by astronauts from orbit.",
                "Early Gemini astronauts used its unmistakable concentric rings as a visual checkpoint while circling Earth.",
                "Geologists think rising magma domed the strata upward, and wind later sliced the top flat like a cut onion.",
                "Hard quartzite ridges resist desert winds far better than softer rock between them, sharpening the rings over millennia."
            ],
            imageCredit: "NASA", imageLicense: "Public Domain",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Richat_Structure_ISS030-E-12516.jpg"
        ),
        PlanetaryLandmark(
            id: "zhangjiajie", bodyID: "earth", name: "Zhangjiajie Sandstone Pillars",
            era: .natural, status: .naturalFeature, locationName: "Hunan, China",
            lat: 29.3255, lon: 110.4343, elevationMeters: 1080,
            yearBuilt: "~380M years (quartzite)", dimensions: "3,000+ pillars up to 200 m tall",
            summary: "A misty labyrinth of towering quartz-sandstone spires sculpted by millennia of freeze-thaw erosion and subtropical rainfall.",
            signatureRecord: "3,000+ towering quartzite spires",
            funFacts: [
                "Its floating-peak scenery inspired the Hallelujah Mountains in the film Avatar.",
                "One 150-meter spire formerly called the Southern Sky Column was nicknamed \"Avatar Hallelujah Mountain\" in 2010.",
                "The Bailong glass elevator bolts straight up a sheer cliff for 326 meters — the world's tallest outdoor lift.",
                "Frequent warm valley mist wraps only the lower bases of the spires, making rocky summits appear to float."
            ],
            imageCredit: "chensiyuan", imageLicense: "CC BY-SA 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:1_tianzishan_wulingyuan_zhangjiajie_2012.jpg"
        ),
        PlanetaryLandmark(
            id: "milford-sound", bodyID: "earth", name: "Milford Sound (Piopiotahi)",
            era: .natural, status: .naturalFeature, locationName: "Fiordland, New Zealand",
            lat: -44.6716, lon: 167.9256, elevationMeters: 0,
            yearBuilt: "Pleistocene glacial fiord", dimensions: "15 km inland · Mitre Peak 1,692 m",
            summary: "A dramatic ice-carved fiord along New Zealand's South Island where sheer rainforest cliffs and temporary waterfalls drop straight into dark Tasman waters.",
            signatureRecord: "Wettest inhabited corner on Earth",
            funFacts: [
                "Receiving roughly 6.8 meters of rain yearly, it is one of the wettest inhabited places on Earth.",
                "A dark top layer of tannin-rich rainwater blocks sunlight, letting deep-water black coral grow barely 10 meters down.",
                "It isn't technically a sound — glaciers carved a true fiord, later misnamed by early European sealers.",
                "After heavy rain, hundreds of temporary waterfalls sprout along its sheer walls and vanish within days."
            ],
            imageCredit: "Maros Mraz", imageLicense: "CC BY-SA 3.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Milford_Sound_(New_Zealand).JPG"
        ),

        // Major Human-Made Landmarks
        PlanetaryLandmark(
            id: "eiffel-tower", bodyID: "earth", name: "Eiffel Tower",
            era: .landmark, status: .standing, locationName: "Paris, France",
            lat: 48.8584, lon: 2.2945, elevationMeters: 35,
            yearBuilt: "1887–1889", dimensions: "330 m tall (incl. antennas)",
            summary: "Built by Gustave Eiffel's firm as the centerpiece of the 1889 World's Fair, turning exposed wrought-iron engineering into a global icon.",
            signatureRecord: "Grows ~15 cm taller in summer",
            funFacts: [
                "Thermal expansion makes the tower grow up to ~15 cm taller in summer heat.",
                "Gustave Eiffel kept a private apartment near the very top where he once hosted Thomas Edison.",
                "Originally slated for demolition after 20 years, it was saved by proving indispensable as a radio telegraph antenna.",
                "Every seven years, painters brush roughly 60 metric tons of paint across its iron lattice to halt rust."
            ],
            imageCredit: "Benh LIEU SONG", imageLicense: "Public Domain",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Tour_Eiffel_Wikimedia_Commons_(cropped).jpg"
        ),
        PlanetaryLandmark(
            id: "statue-of-liberty", bodyID: "earth", name: "Statue of Liberty",
            era: .landmark, status: .standing, locationName: "New York Harbor, USA",
            lat: 40.6892, lon: -74.0445, elevationMeters: 10,
            yearBuilt: "1886", dimensions: "93 m tall (incl. pedestal)",
            summary: "A colossal neoclassical copper sculpture gifted by France to the United States, engineered internally with a steel-and-iron pylon frame.",
            signatureRecord: "Copper skin just 2.4 mm thick",
            funFacts: [
                "Its blue-green patina is a protective oxidized copper layer barely thicker than a coin.",
                "Before turning sea-green around 1906, the statue gleamed shiny penny-brown for nearly two decades.",
                "Her internal iron-and-steel skeleton was engineered by Gustave Eiffel — three years before his famous Parisian tower.",
                "In 45 km/h harbor winds, the figure sways gently by ~8 cm, while her raised torch moves nearly 13 cm."
            ],
            imageCredit: "AskALotl", imageLicense: "CC0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Front_view_of_Statue_of_Liberty_(cropped).jpg"
        ),
        PlanetaryLandmark(
            id: "golden-gate-bridge", bodyID: "earth", name: "Golden Gate Bridge",
            era: .landmark, status: .standing, locationName: "San Francisco, USA",
            lat: 37.8199, lon: -122.4783, elevationMeters: 67,
            yearBuilt: "1933–1937", dimensions: "2,737 m total · 227 m towers",
            summary: "An Art Deco suspension bridge spanning the Golden Gate strait, painted in 'International Orange' for coastal visibility and fog contrast.",
            signatureRecord: "Iconic International Orange span",
            funFacts: [
                "Held the world record for longest suspension bridge main span (1,280 m) until 1964.",
                "The U.S. Navy favored black-and-yellow stripes; architect Irving Morrow championed International Orange instead.",
                "Together, its two main cables pack ~129,000 km of steel wire — enough to circle Earth's equator over three times.",
                "A pioneering safety net beneath the construction deck saved 19 workers, who formed the \"Half-Way-to-Hell Club.\""
            ],
            imageCredit: "Frank Schulenburg", imageLicense: "CC BY-SA 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Golden_Gate_Bridge_as_seen_from_Battery_East.jpg"
        ),
        PlanetaryLandmark(
            id: "stonehenge", bodyID: "earth", name: "Stonehenge",
            era: .landmark, status: .ruins, locationName: "Wiltshire, United Kingdom",
            lat: 51.1789, lon: -1.8262, elevationMeters: 100,
            yearBuilt: "c. 3000–2000 BCE", dimensions: "Outer ring ~33 m diameter",
            summary: "A prehistoric ring of standing sarsen and bluestone megaliths aligned precisely with the summer solstice sunrise and winter solstice sunset.",
            signatureRecord: "Solstice-aligned 5,000-year circle",
            funFacts: [
                "Smaller bluestones were hauled over 200 km from the Preseli Hills in Wales.",
                "Each towering upright sarsen stone weighs roughly 25 tons — rivaling a fully loaded city bus.",
                "Horizontal lintels lock onto uprights with woodworking-style mortise-and-tenon joints carved straight into rock.",
                "Built in phases over ~1,500 years, its earliest earthwork circle is older than the Great Pyramid of Giza."
            ],
            imageCredit: "garethwiscombe", imageLicense: "CC BY 2.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Stonehenge2007_07_30.jpg"
        ),
        PlanetaryLandmark(
            id: "st-basils", bodyID: "earth", name: "St. Basil's Cathedral",
            era: .landmark, status: .standing, locationName: "Moscow, Russia",
            lat: 55.7525, lon: 37.6231, elevationMeters: 156,
            yearBuilt: "1555–1561", dimensions: "47.5 m tall · 9 chapels",
            summary: "A vivid Red Square landmark composed of clustered brick chapels crowned by brightly patterned onion domes rising around a central tent spire.",
            signatureRecord: "Cluster of nine vibrant chapels",
            funFacts: [
                "Its iconic multicolor paint scheme was added in stages beginning in the late 17th century.",
                "Commissioned by Ivan the Terrible to celebrate capturing Kazan, it originally shone white with golden domes.",
                "Legend claims Ivan blinded its builders — yet records show architect Postnik Yakovlev kept working afterward.",
                "Its fiery onion domes were shaped partly to shed heavy Moscow snow and echo flickering candle flames."
            ],
            imageCredit: "Tsy1980", imageLicense: "CC BY-SA 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Saint_Basil%27s_Cathedral_in_Moscow.jpg"
        ),
        PlanetaryLandmark(
            id: "angkor-wat", bodyID: "earth", name: "Angkor Wat",
            era: .landmark, status: .standing, locationName: "Siem Reap, Cambodia",
            lat: 13.4125, lon: 103.8670, elevationMeters: 65,
            yearBuilt: "Early 12th c. CE", dimensions: "162.6 ha · 65 m central tower",
            summary: "The largest religious monument on Earth, built by Khmer King Suryavarman II inside a vast rectangular moat with intricate sandstone bas-reliefs.",
            signatureRecord: "World's largest religious monument",
            funFacts: [
                "Unusually oriented toward the west, echoing Hindu temple symbolism of Vishnu and sunset.",
                "Carved to represent Mount Meru — the sacred center of the cosmos — ringed by a moat echoing the cosmic ocean.",
                "Builders hauled an estimated 5 million tons of sandstone from Phnom Kulen quarries tens of kilometers away.",
                "Its silhouette has graced Cambodia's national flag continuously since 1863 — one of the rarest architectural emblems."
            ],
            imageCredit: "Bjørn Christian Tørrissen", imageLicense: "CC BY-SA 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Angkor_Wat.jpg"
        ),
        PlanetaryLandmark(
            id: "borobudur", bodyID: "earth", name: "Borobudur",
            era: .landmark, status: .standing, locationName: "Central Java, Indonesia",
            lat: -7.6079, lon: 110.2038, elevationMeters: 265,
            yearBuilt: "c. 800 CE", dimensions: "123 m × 123 m · 9 platforms",
            summary: "The world's largest Buddhist temple, stacked as a giant stone mandala of 2,672 relief panels and 504 Buddha statues overlooking volcanic plains.",
            signatureRecord: "World's largest Buddhist temple",
            funFacts: [
                "Constructed from interlocking volcanic stone blocks without mortar.",
                "Walking all nine terraces clockwise takes pilgrims roughly 5 km past narrative carvings ascending toward enlightenment.",
                "Hidden beneath jungle growth and volcanic ash for centuries, it returned to world attention after 1814 surveys.",
                "Its 72 latticed bell-shaped stupas crown the upper decks, each enclosing a serene seated Buddha silhouette."
            ],
            imageCredit: "Heri nugroho", imageLicense: "CC BY-SA 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Pradaksina.jpg"
        ),
        PlanetaryLandmark(
            id: "sydney-opera-house", bodyID: "earth", name: "Sydney Opera House",
            era: .building, status: .standing, locationName: "Sydney, Australia",
            lat: -33.8568, lon: 151.2153, elevationMeters: 5,
            yearBuilt: "1959–1973", dimensions: "183 m × 120 m · 65 m roof peak",
            summary: "Jørn Utzon's modernist performing-arts centerpiece on Bennelong Point, clad in over one million self-cleaning matte and glossy ceramic tiles.",
            signatureRecord: "Sails sculpted from a single sphere",
            funFacts: [
                "Every sail shell is derived geometrically from sections of a single sphere.",
                "Over one million matte and glossy Swedish ceramic tiles coat the shells, designed to self-clean in the rain.",
                "Originally budgeted at A$7 million and four years, it took 14 years and A$102 million — yet became Australia's icon.",
                "Its Concert Hall organ packs over 10,000 pipes — once the largest mechanical tracker-action organ on Earth."
            ],
            imageCredit: "Matthew Field", imageLicense: "CC BY-SA 3.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Sydney_opera_house_side_view.jpg"
        ),
        PlanetaryLandmark(
            id: "easter-island-moai", bodyID: "earth", name: "Moai of Easter Island",
            era: .landmark, status: .standing, locationName: "Rapa Nui, Chile",
            lat: -27.1127, lon: -109.3497, elevationMeters: 160,
            yearBuilt: "c. 1250–1500 CE", dimensions: "~900 statues · up to ~10 m tall",
            summary: "Monolithic volcanic-tuff human figures carved by the Rapa Nui people across one of Earth's most isolated inhabited islands to honor ancestors.",
            signatureRecord: "~900 monolithic volcanic statues",
            funFacts: [
                "Many statues were transported miles from the Rano Raraku quarry using rhythmic rope-rocking.",
                "Contrary to pop culture, moai aren't floating heads — most have full torsos buried deep beneath centuries of soil.",
                "Finished statues once wore white coral eyes with dark obsidian pupils, gazing inland to watch over villages.",
                "The largest unfinished moai still attached to the quarry stretches ~21 meters long and weighs over 150 tons."
            ],
            imageCredit: "Ian Sewell", imageLicense: "CC BY 2.5",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:AhuTongariki.JPG"
        ),
        PlanetaryLandmark(
            id: "burj-khalifa", bodyID: "earth", name: "Burj Khalifa",
            era: .building, status: .standing, locationName: "Dubai, UAE",
            lat: 25.1972, lon: 55.2744, elevationMeters: 14,
            yearBuilt: "2004–2010", dimensions: "828 m tall · 163 floors",
            summary: "The world's tallest building, using a Y-shaped setback footprint inspired by the desert spider lily to confuse wind vortices.",
            signatureRecord: "World's tallest building · 828 m",
            funFacts: [
                "The spire's tip can be seen from roughly 95 km away across clear desert air.",
                "On a clear evening you can watch the sun set twice — once from ground level, then again after riding the elevator up.",
                "Its upper observation deck runs several degrees cooler than the humid street far below in Dubai.",
                "Its cooling system condenses roughly 15 million gallons of water from desert air annually to irrigate surrounding gardens."
            ],
            imageCredit: "imran shahabuddin", imageLicense: "CC BY 2.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Burj_Khalifa_(worlds_tallest_building)_and_the_Dubai_skyline_(25781049892).jpg"
        ),
        PlanetaryLandmark(
            id: "panama-canal", bodyID: "earth", name: "Panama Canal",
            era: .landmark, status: .standing, locationName: "Panama",
            lat: 9.0800, lon: -79.6800, elevationMeters: 26,
            yearBuilt: "1904–1914", dimensions: "82 km interoceanic waterway",
            summary: "A transformative lock-based engineering corridor cutting across the Isthmus of Panama to connect the Atlantic and Pacific oceans.",
            signatureRecord: "Links two oceans via water locks",
            funFacts: [
                "Saves ships roughly 13,000 km compared with sailing around Cape Horn.",
                "Because of Panama's twisting S-curve, ships traveling from the Atlantic to the Pacific actually sail eastbound.",
                "No ocean pumps fill the locks — pure gravity drains fresh water down from Gatún Lake 26 meters above sea level.",
                "Expanded Neopanamax locks opened in 2016, letting container ships hauling over 13,000 containers squeeze through."
            ],
            imageCredit: "Stan Shebs", imageLicense: "CC BY-SA 3.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Panama_Canal_Miraflores_Locks.jpg"
        ),
        PlanetaryLandmark(
            id: "acropolis-athens", bodyID: "earth", name: "Acropolis & Parthenon",
            era: .landmark, status: .ruins, locationName: "Athens, Greece",
            lat: 37.9715, lon: 23.7257, elevationMeters: 156,
            yearBuilt: "447–432 BCE", dimensions: "69.5 m × 30.9 m marble temple",
            summary: "The fortified limestone citadel towering over Athens, crowned by the Doric Parthenon dedicated to the goddess Athena.",
            signatureRecord: "Optical-illusion marble temple",
            funFacts: [
                "Subtle optical refinements give its marble columns and steps a slight curve so the building appears perfectly straight.",
                "Nearly 2,500 years ago, the Parthenon shone in vivid reds, blues, and gold — not stark white marble.",
                "Over centuries it served as a Greek treasury, Christian church, Ottoman mosque, and tragically a gunpowder storehouse.",
                "A 1687 Venetian cannonball ignited stored gunpowder inside, blowing off the roof and leaving the ruins seen today."
            ],
            imageCredit: "Giles Laurent", imageLicense: "CC BY-SA 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:1029_Acropolis_of_Athens_in_Greece_at_night_Photo_by_Giles_Laurent.jpg"
        ),
        PlanetaryLandmark(
            id: "hagia-sophia", bodyID: "earth", name: "Hagia Sophia",
            era: .landmark, status: .standing, locationName: "Istanbul, Turkey",
            lat: 41.0086, lon: 28.9802, elevationMeters: 34,
            yearBuilt: "532–537 CE", dimensions: "55.6 m high · 31.8 m dome span",
            summary: "A monumental masterpiece overlooking the Bosphorus that transformed Byzantine engineering by suspending a colossal masonry dome on four pendentives.",
            signatureRecord: "Largest interior for 900+ years",
            funFacts: [
                "Stood as the world's largest enclosed interior space for nearly a thousand years.",
                "Forty arched windows ring the dome's base, creating the illusion that it floats weightlessly on a halo of light.",
                "Built in an astonishingly swift five years, its crushed-brick mortar flexes gently during Istanbul earthquakes.",
                "A medieval Viking guard even carved faint runes — \"Halfdan was here\" — into a marble balcony parapet."
            ],
            imageCredit: "Adli Wahid", imageLicense: "CC BY-SA 3.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Hagia_Sophia_(228968325).jpeg"
        ),
        PlanetaryLandmark(
            id: "alhambra", bodyID: "earth", name: "The Alhambra",
            era: .landmark, status: .standing, locationName: "Granada, Spain",
            lat: 37.1761, lon: -3.5881, elevationMeters: 730,
            yearBuilt: "1238–1358 CE", dimensions: "142,000 m² palace complex",
            summary: "A fortified Nasrid palace and garden citadel set against the Sierra Nevada, celebrated for delicate carved stucco, geometric tilework, and reflecting courtyards.",
            signatureRecord: "Masterpiece of geometric stucco art",
            funFacts: [
                "Its name derives from Arabic al-qaṣr al-ḥamrāʾ ('the red fortress') for its sun-baked clay walls.",
                "Its intricate ceramic mosaics mirror mathematical symmetry groups explored centuries later by Dutch artist M. C. Escher.",
                "Engineers tapped Sierra Nevada snowmelt via a 6 km aqueduct, powering silent fountains that naturally cooled summer halls.",
                "Its iconic marble Lion Fountain channels water neatly outward through the mouths of twelve carved stone lions."
            ],
            imageCredit: "Diego Delso", imageLicense: "CC BY-SA 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Granada_-_View_from_Mirador_de_San_Nicol%C3%A1s_-_02.jpg"
        ),
        PlanetaryLandmark(
            id: "mont-saint-michel", bodyID: "earth", name: "Mont-Saint-Michel",
            era: .landmark, status: .standing, locationName: "Normandy, France",
            lat: 48.6361, lon: -1.5115, elevationMeters: 92,
            yearBuilt: "8th–16th c. CE", dimensions: "157 m spire above tidal bay",
            summary: "A medieval Benedictine abbey and walled village crowning a rocky tidal islet surrounded by vast shifting sandbanks.",
            signatureRecord: "Tidal island abbey of Normandy",
            funFacts: [
                "Europe's dramatic spring tides turn the landmass back into a true island in hours.",
                "Spring tides here surge up to ~14 meters between low and high water — rushing inward swiftly across flat bay sands.",
                "Its golden statue of Archangel Michael crowns the spire roughly 157 m above sea level, doubling as a lightning rod.",
                "From the French Revolution until 1863, the soaring hilltop abbey operated as a notorious island prison."
            ],
            imageCredit: "Amaustan", imageLicense: "CC BY-SA 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Mont-Saint-Michel_vu_du_ciel.jpg"
        ),
        PlanetaryLandmark(
            id: "forbidden-city", bodyID: "earth", name: "Forbidden City",
            era: .landmark, status: .standing, locationName: "Beijing, China",
            lat: 39.9163, lon: 116.3972, elevationMeters: 46,
            yearBuilt: "1406–1420 CE", dimensions: "72 ha · ~980 surviving buildings",
            summary: "The imperial palace complex of 24 Ming and Qing emperors, enclosed within a crimson wall and broad defensive moat at the heart of Beijing.",
            signatureRecord: "World's largest imperial palace",
            funFacts: [
                "Built on a strict north–south cosmological axis representing the center of the heavenly realm.",
                "Legend claims it holds 9,999 rooms — stopping just one short of the mythical 10,000-room Palace of Heaven.",
                "Its inner courtyards lack planted trees, keeping clear sightlines against assassins and limiting fuel for fires.",
                "A single 200-ton marble slab was hauled ~70 km into the palace along an artificial ice road sprayed across winter ground."
            ],
            imageCredit: "Pixelflake", imageLicense: "CC BY-SA 3.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:The_Forbidden_City_-_View_from_Coal_Hill.jpg"
        ),
        PlanetaryLandmark(
            id: "great-mosque-djenne", bodyID: "earth", name: "Great Mosque of Djenné",
            era: .landmark, status: .standing, locationName: "Djenné, Mali",
            lat: 13.9051, lon: -4.5554, elevationMeters: 275,
            yearBuilt: "1907 (on 13th c. site)", dimensions: "75 m × 75 m · 16 m towers",
            summary: "The world's largest mud-brick building and the pinnacle of Sudano-Sahelian earthen architecture along the Bani River floodplain.",
            signatureRecord: "Largest mud-brick building on Earth",
            funFacts: [
                "Every spring, the entire community replasters its sun-baked walls during the Crepissage festival.",
                "Bristling palm-wood beams (toron) act both as permanent scaffolding for plasterers and structural anchors against cracks.",
                "Thick earthen walls absorb fierce daytime heat and release warmth at night, naturally cooling the prayer hall.",
                "Ostrich eggs crown the three minaret spires as traditional Malian emblems of fertility and purity."
            ],
            imageCredit: "Ruud Zwart", imageLicense: "CC BY-SA 3.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Djenne_great_mud_mosque.jpg"
        ),
        PlanetaryLandmark(
            id: "lalibela", bodyID: "earth", name: "Rock-Hewn Churches of Lalibela",
            era: .landmark, status: .standing, locationName: "Lalibela, Ethiopia",
            lat: 12.0319, lon: 39.0412, elevationMeters: 2480,
            yearBuilt: "12th–13th c. CE", dimensions: "11 monolithic carved churches",
            summary: "Eleven medieval Ethiopian Orthodox churches chiseled downward directly out of solid red volcanic tuff, connected by subterranean trenches and tunnels.",
            signatureRecord: "11 churches carved top-down in rock",
            funFacts: [
                "Bete Giyorgis (Church of Saint George) is sculpted into a seamless 15-meter-tall stone cross.",
                "Builders didn't stack a single brick — they quarried downward into volcanic bedrock to shape roofs, pillars, and windows.",
                "Legend says King Lalibela built them in the 12th century as a \"New Jerusalem\" accessible without crossing war zones.",
                "Drainage channels cut into surrounding rock keep the sunken pits dry even during Ethiopia's heavy summer rains."
            ],
            imageCredit: "Sailko", imageLicense: "CC BY 3.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Lalibela,_san_giorgio,_esterno_24.jpg"
        ),
        PlanetaryLandmark(
            id: "great-zimbabwe", bodyID: "earth", name: "Great Zimbabwe",
            era: .landmark, status: .ruins, locationName: "Masvingo, Zimbabwe",
            lat: -20.2674, lon: 30.9338, elevationMeters: 1140,
            yearBuilt: "11th–15th c. CE", dimensions: "722 ha · 11 m mortarless walls",
            summary: "The monumental dry-stone capital of a medieval southern African trading kingdom, featuring sweeping curved granite enclosures and its iconic Conical Tower.",
            signatureRecord: "Largest ancient sub-Saharan ruins",
            funFacts: [
                "Its soaring granite walls stand without a single drop of mortar after nearly a millennium.",
                "Builders heated boulders with fire and splashed water to split flat granite blocks cleanly along natural grain.",
                "Excavations uncovered Chinese porcelain, Persian pottery, and glass beads — proof of vast Indian Ocean trade ties.",
                "The carved soapstone Zimbabwe Birds found here inspired the national emblem on Zimbabwe's flag today."
            ],
            imageCredit: "Andrew Moore", imageLicense: "CC BY-SA 2.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Conical_Tower_-_Great_Enclosure_III_(33736918448).jpg"
        ),
        PlanetaryLandmark(
            id: "teotihuacan", bodyID: "earth", name: "Teotihuacán",
            era: .landmark, status: .ruins, locationName: "State of Mexico, Mexico",
            lat: 19.6925, lon: -98.8438, elevationMeters: 2280,
            yearBuilt: "c. 100 BCE – 550 CE", dimensions: "Pyramid of the Sun: 65 m high",
            summary: "An ancient Mesoamerican metropolis aligned along the Avenue of the Dead, anchored by the massive Pyramids of the Sun and Moon.",
            signatureRecord: "Mysterious 100,000-person metropolis",
            funFacts: [
                "At its peak around 450 CE, it housed over 100,000 residents—one of the largest cities in the world.",
                "Its builders' true name for the city is lost — \"Teotihuacán\" was coined centuries later by Aztecs (\"Birthplace of the Gods\").",
                "A hidden tunnel beneath the Temple of the Feathered Serpent held pools of liquid mercury and sparkling pyrite \"stars.\"",
                "Its grid twists ~15.5° east of true north, likely aligned with solar horizon markers and ceremonial peaks."
            ],
            imageCredit: "Hdlrosa", imageLicense: "CC BY-SA 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:ZA77_Teotihuac%C3%A1n_edo_de_mex_Herberto_de_la_rosa.jpg"
        ),

        // Iconic Buildings & Modern Architecture
        PlanetaryLandmark(
            id: "empire-state-building", bodyID: "earth", name: "Empire State Building",
            era: .building, status: .standing, locationName: "New York City, USA",
            lat: 40.7484, lon: -73.9857, elevationMeters: 15,
            yearBuilt: "1930–1931", dimensions: "443 m tall · 102 floors",
            summary: "A limestone Art Deco skyscraper in Midtown Manhattan erected in a startling 410 days during the Great Depression.",
            signatureRecord: "Erected in just 410 days",
            funFacts: [
                "Remained the world's tallest building for nearly 40 years until 1970.",
                "Crews raised steel frames at a blistering average of four-and-a-half stories every week during peak construction.",
                "Its spire was originally pitched as a mooring mast for transatlantic zeppelins — abandoned after fierce wind gusts.",
                "Lightning strikes the tower roughly 25 times each year, making it Midtown Manhattan's favorite grounding rod."
            ],
            imageCredit: "Dllu", imageLicense: "CC BY-SA 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:View_of_Empire_State_Building_from_Rockefeller_Center_New_York_City_dllu.jpg"
        ),
        PlanetaryLandmark(
            id: "fallingwater", bodyID: "earth", name: "Fallingwater",
            era: .building, status: .standing, locationName: "Mill Run, Pennsylvania, USA",
            lat: 39.9061, lon: -79.4681, elevationMeters: 415,
            yearBuilt: "1936–1939", dimensions: "Cantilevered concrete terraces",
            summary: "Frank Lloyd Wright's organic modernist house cantilevered directly over a live mountain waterfall along Bear Run.",
            signatureRecord: "Cantilevered over a live waterfall",
            funFacts: [
                "The residents listened to the waterfall beneath their living room floor rather than merely looking at it.",
                "Wright reportedly drew the entire house design in just two hours while client Edgar Kaufmann drove over for a meeting.",
                "An interior stair hatch lets swimmers step straight down from the living room into the cool mountain stream below.",
                "Its dramatic concrete decks began sagging slightly over decades until hidden steel tension cables reinforced them in 2002."
            ],
            imageCredit: "lachrimae72", imageLicense: "CC0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Fallingwater3.jpg"
        ),
        PlanetaryLandmark(
            id: "palace-of-westminster", bodyID: "earth", name: "Big Ben & Palace of Westminster",
            era: .building, status: .standing, locationName: "London, United Kingdom",
            lat: 51.4995, lon: -0.1248, elevationMeters: 8,
            yearBuilt: "1840–1870", dimensions: "Elizabeth Tower: 96 m tall",
            summary: "The Gothic Revival seat of the UK Parliament lining the River Thames, anchored by the iconic four-faced Great Clock tower.",
            signatureRecord: "Iconic Gothic Revival clock tower",
            funFacts: [
                "'Big Ben' strictly names the 13.7-tonne Great Bell hanging inside Elizabeth Tower.",
                "Engineers famously fine-tune the giant pendulum by adding or removing old pre-decimal British pennies.",
                "Each of its four illuminated clock dials spans 7 meters wide, with minute hands longer than a London double-decker bus.",
                "A faint crack developed in the Great Bell in 1859, giving Big Ben its unmistakable slightly buzzing chime."
            ],
            imageCredit: "ThatsTheBoss", imageLicense: "CC0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Palace_of_Westminster_as_seen_from_Westminster_Bridge.jpg"
        ),
        PlanetaryLandmark(
            id: "sagrada-familia", bodyID: "earth", name: "Sagrada Família",
            era: .building, status: .standing, locationName: "Barcelona, Spain",
            lat: 41.4036, lon: 2.1744, elevationMeters: 38,
            yearBuilt: "1882–present", dimensions: "172.5 m planned central tower",
            summary: "Antoni Gaudí's soaring basilica fusing Gothic structure with organic geometry, forest-like branching columns, and stained-glass light.",
            signatureRecord: "140+ years in continuous build",
            funFacts: [
                "Has been under continuous construction for more than 140 years—longer than the Great Pyramid took to build.",
                "Gaudí modeled its soaring arches using upside-down hanging strings weighted with tiny bags of lead shot.",
                "Its central Tower of Jesus Christ stops at 172.5 m — just shy of Barcelona's 177 m Montjuïc hill — to honor nature.",
                "Cool blues and greens flood its eastern windows at sunrise, shifting to fiery oranges and reds by sunset."
            ],
            imageCredit: "Matti Blume", imageLicense: "CC BY-SA 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Sagrada_Familia,_Barcelona_(P1170702-RR).jpg"
        ),
        PlanetaryLandmark(
            id: "florence-duomo", bodyID: "earth", name: "Florence Cathedral (Duomo)",
            era: .building, status: .standing, locationName: "Florence, Italy",
            lat: 43.7731, lon: 11.256, elevationMeters: 50,
            yearBuilt: "1296–1436", dimensions: "45.5 m wide · 114.5 m high",
            summary: "Santa Maria del Fiore dominates the Florentine skyline with Filippo Brunelleschi's groundbreaking octagonal double-shell brick dome.",
            signatureRecord: "Largest masonry dome ever built",
            funFacts: [
                "Over four million herringbone bricks hold the dome aloft with no interior timber scaffolding.",
                "Brunelleschi invented a reversible ox-powered hoist so beasts never had to turn around while hauling massive blocks up.",
                "He kept his construction blueprints mostly in his head to stop rivals from stealing the design.",
                "A larger protective outer shell wraps the inner dome, hiding narrow stairways that wind between both brick walls."
            ],
            imageCredit: "Gary Campbell-Hall", imageLicense: "CC BY 2.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Cattedrale_di_Santa_Maria_del_Fiore_%E2%80%93_Il_Duomo_di_Firenze.jpg"
        ),
        PlanetaryLandmark(
            id: "neuschwanstein", bodyID: "earth", name: "Neuschwanstein Castle",
            era: .building, status: .standing, locationName: "Bavaria, Germany",
            lat: 47.5576, lon: 10.7498, elevationMeters: 965,
            yearBuilt: "1869–1886", dimensions: "65 m keep on Alpine crag",
            summary: "A Romanesque Revival hillside palace built by King Ludwig II of Bavaria overlooking the dramatic Alps and Alpsee Lake.",
            signatureRecord: "Model for Disney's fairy-tale castle",
            funFacts: [
                "Served as the architectural inspiration for Disneyland's Sleeping Beauty Castle.",
                "Despite its medieval silhouette, it featured 1880s luxuries including central heating, flush toilets, and telephone lines.",
                "Eccentric King Ludwig II slept inside his dream palace for only 11 nights before his mysterious death in 1886.",
                "Nearly two-thirds of the planned interior rooms remain unfinished; it opened to visitors just seven weeks after Ludwig died."
            ],
            imageCredit: "AuHaidhausen", imageLicense: "CC BY 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Schloss_Neuschwanstein_(45_mm).jpg"
        ),
        PlanetaryLandmark(
            id: "petronas-towers", bodyID: "earth", name: "Petronas Towers",
            era: .building, status: .standing, locationName: "Kuala Lumpur, Malaysia",
            lat: 3.1579, lon: 101.7116, elevationMeters: 48,
            yearBuilt: "1993–1998", dimensions: "451.9 m tall · 88 floors",
            summary: "The world's tallest twin skyscrapers, patterned on an eight-pointed Islamic Rub el Hizb star and linked by a double-decker skybridge.",
            signatureRecord: "World's tallest twin skyscrapers",
            funFacts: [
                "The 58-meter skybridge on floors 41–42 slides freely to accommodate wind sway in each tower.",
                "Because bedrock sloped sharply beneath one footprint, workers shifted the entire pair ~61 meters onto solid rock.",
                "Rival construction teams raced simultaneously — a Japanese consortium built Tower 1 while South Korea's raised Tower 2.",
                "Its steel-and-glass skin packs roughly 33,000 stainless-steel panels designed to glint gently in tropical sun."
            ],
            imageCredit: "Someformofhuman", imageLicense: "CC BY-SA 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Petronas_Panorama_II_(4to3).jpg"
        ),
        PlanetaryLandmark(
            id: "marina-bay-sands", bodyID: "earth", name: "Marina Bay Sands",
            era: .building, status: .standing, locationName: "Singapore",
            lat: 1.2834, lon: 103.8607, elevationMeters: 4,
            yearBuilt: "2006–2010", dimensions: "340 m SkyPark · 57 floors",
            summary: "Three curving hotel towers crowned by a ship-shaped cantilevered SkyPark terrace overlooking Singapore's harbor skyline.",
            signatureRecord: "World's highest 146 m infinity pool",
            funFacts: [
                "Its rooftop infinity pool spans 146 meters, the world's highest at that length.",
                "Its curved SkyPark deck hangs longer than the Eiffel Tower is tall — cantilevering ~66.5 meters into open air.",
                "Its sloping legs tilt as steeply as 26°, braced by hidden steel cables to keep all three towers rock-steady.",
                "Expansion joints beneath the rooftop pool let the deck flex softly in coastal gusts without cracking the basin."
            ],
            imageCredit: "Supanut Arunoprayote", imageLicense: "CC BY 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Marina_Bay_Sands_(I).jpg"
        ),
        PlanetaryLandmark(
            id: "taipei-101", bodyID: "earth", name: "Taipei 101",
            era: .building, status: .standing, locationName: "Taipei, Taiwan",
            lat: 25.0339, lon: 121.5645, elevationMeters: 16,
            yearBuilt: "1999–2004", dimensions: "508 m tall · 101 floors",
            summary: "A bamboo-segmented supertall tower engineered to withstand fierce Pacific typhoons and earthquakes.",
            signatureRecord: "Visible 660-tonne damper sphere",
            funFacts: [
                "A 660-metric-tonne golden steel pendulum hangs visibly inside floors 87–92 to damp sway.",
                "During 2015's Typhoon Soudelor, the giant sphere swung a record ~100 cm to steady the skyscraper against fierce gusts.",
                "Its eight outward-flaring stacked modules celebrate the number eight — a traditional emblem of prosperity and renewal.",
                "Double-deck pressurized elevators whisk riders from floor 5 to 89 in under 40 seconds while easing ear-popping shifts."
            ],
            imageCredit: "Sinsyuan", imageLicense: "CC BY-SA 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Taipei_101_from_Xiangshan_20260927_(cropped).jpg"
        ),
        PlanetaryLandmark(
            id: "shanghai-tower", bodyID: "earth", name: "Shanghai Tower",
            era: .building, status: .standing, locationName: "Shanghai, China",
            lat: 31.2335, lon: 121.5056, elevationMeters: 4,
            yearBuilt: "2008–2015", dimensions: "632 m tall · 128 floors",
            summary: "A twisting double-skin glass megatall skyscraper spiraling 120 degrees skyward over Pudong's Lujiazui district.",
            signatureRecord: "China's tallest twisting megatower",
            funFacts: [
                "Its aerodynamic twist cuts wind loads by roughly 24 percent, saving tens of thousands of tonnes of steel.",
                "Its double-skin facade acts like a giant thermos, wrapping nine indoor sky-garden atriums to save heating and cooling energy.",
                "Its high-speed elevators shoot riders upward at up to 20.5 meters per second — roughly 74 km/h straight up.",
                "Its rising spiral balances Pudong's neighboring skyline towers while softening fierce typhoon crosswinds."
            ],
            imageCredit: "Daniel Lu", imageLicense: "CC BY-SA 4.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Lujiazui_skyline_across_the_Huangpu_River_at_night_Shanghai_dllu.jpg"
        ),

        // Mars Landmarks & Landing Sites
        PlanetaryLandmark(
            id: "olympus-mons", bodyID: "mars", name: "Olympus Mons",
            era: .planetary, status: .naturalFeature, locationName: "Tharsis Region, Mars",
            lat: 18.65, lon: -133.8, elevationMeters: 21_900,
            yearBuilt: "Ancient shield volcano", dimensions: "600 km wide · 21.9 km tall",
            summary: "The largest volcano in the Solar System — roughly the footprint of France and almost 2.5 times taller than Mount Everest.",
            signatureRecord: "Largest volcano in the Solar System",
            funFacts: [
                "Its gentle slope means an observer standing on its flank wouldn't notice it's a mountain.",
                "Rising 21.9 km high, its base spans ~600 km — roughly the footprint of France or Arizona.",
                "Without shifting tectonic plates on Mars, one magma plume piled lava in the same spot for billions of years.",
                "A sheer cliff scarp up to 8 km tall rings its outer edge — nearly matching Mount Everest's height on its own."
            ],
            imageCredit: "ESA/DLR/FUBerlin/AndreaLuck", imageLicense: "CC BY 2.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Olympus_Mons_-_ESA_Mars_Express_-_Flickr_-_Andrea_Luck.png"
        ),
        PlanetaryLandmark(
            id: "valles-marineris", bodyID: "mars", name: "Valles Marineris",
            era: .planetary, status: .naturalFeature, locationName: "Equatorial Mars",
            lat: -13.9, lon: -59.2, elevationMeters: -7_000,
            yearBuilt: "Tectonic rift system", dimensions: "4,000 km long · up to 7 km deep",
            summary: "A colossal canyon system spanning one-fifth of Mars's circumference, dwarfing Earth's Grand Canyon in length, width, and depth.",
            signatureRecord: "Longest canyon in the Solar System",
            funFacts: [
                "Discovered by NASA's Mariner 9 orbiter in 1971.",
                "Stretched across the United States, it would run virtually coast to coast from New York to Los Angeles.",
                "Unlike the river-carved Grand Canyon, this rift tore open when Mars's crust cracked under the weight of the Tharsis volcanoes.",
                "Its deepest troughs hold slightly thicker air, letting thin morning clouds pool along the canyon floor."
            ],
            imageCredit: "NASA/USGS", imageLicense: "Public Domain",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:PlanetMars-VallesMarineris-VikingOrbiter-1980.jpg"
        ),
        PlanetaryLandmark(
            id: "jezero-crater", bodyID: "mars", name: "Jezero Crater (Perseverance)",
            era: .planetary, status: .activeSite, locationName: "Isidis Planitia, Mars",
            lat: 18.38, lon: 77.58, elevationMeters: -2_500,
            yearBuilt: "Landed Feb 18, 2021", dimensions: "45 km ancient lake delta",
            summary: "An ancient river-delta lakebed explored by NASA's Perseverance rover and the Ingenuity Mars Helicopter (72 historic powered flights).",
            signatureRecord: "First site of powered alien flight",
            funFacts: [
                "Perseverance is sealing core samples for future Mars Sample Return.",
                "Its name means \"lake\" in several Slavic languages — fitting a bowl fed by ancient Martian rivers over 3.5 billion years ago.",
                "NASA's tiny Ingenuity helicopter completed 72 flights here — topping its original five-flight goal by over 14×.",
                "Fan-shaped clay delta deposits preserve ideal mineral traps where microscopic fossils could endure for billions of years."
            ],
            imageCredit: "NASA/JPL-Caltech", imageLicense: "Public Domain",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Perseverance%27s_First_Full-Color_Look_at_Mars.png"
        ),
        PlanetaryLandmark(
            id: "gale-crater", bodyID: "mars", name: "Gale Crater (Curiosity)",
            era: .planetary, status: .activeSite, locationName: "Aeolis Mons, Mars",
            lat: -4.59, lon: 137.44, elevationMeters: -4_500,
            yearBuilt: "Landed Aug 6, 2012", dimensions: "154 km crater · 5.5 km Mount Sharp",
            summary: "Home to NASA's nuclear-powered Curiosity rover, climbing layered sedimentary rock strata that preserve evidence of ancient habitable lakes.",
            signatureRecord: "10+ year climb up Mount Sharp",
            funFacts: [
                "Has driven over 30 km on Martian bedrock.",
                "Mount Sharp towers ~5.5 km from Gale's floor — taller than Mount Rainier rises above its surrounding lowlands.",
                "Curiosity's wheels intentionally stamp Morse code for \"JPL\" into Martian sand so orbiters can track wheel slip.",
                "It landed inside a former lakebed whose clay minerals point to fresh, habitable water billions of years ago."
            ],
            imageCredit: "NASA/JPL-Caltech", imageLicense: "Public Domain",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Curiosity_-_Robot_Geologist_and_Chemist_in_One!.jpg"
        ),
        PlanetaryLandmark(
            id: "arcadia-planitia", bodyID: "mars", name: "Arcadia Planitia (SpaceX Target)",
            era: .planetary, status: .historicSite, locationName: "Northern Lowlands, Mars",
            lat: 47.0, lon: -172.0, elevationMeters: -4_000,
            yearBuilt: "Proposed Starship Base", dimensions: "Flat mid-latitude plains",
            summary: "A smooth, low-elevation volcanic plain rich in shallow buried water ice — ideal for in-situ propellant production (methalox Sabatier synthesis) and Starship landing safety.",
            signatureRecord: "Shallow buried water-ice plain",
            funFacts: [
                "Click the SpaceX Easter Egg (⌥⇧X) to view the Mars Landing Plan!",
                "Radar maps reveal broad sheets of clean water ice hiding just centimeters to a few meters beneath smooth dusty plains.",
                "Sitting ~4 km below Martian datum gives thicker air overhead — helping incoming spacecraft brake harder before touchdown.",
                "Its flat volcanic terrain minimizes boulders, making it one of the smoothest mid-latitude landing zones mapped on Mars."
            ],
            imageCredit: "Chmee2", imageLicense: "CC BY-SA 3.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Arcadia_Planitia_-_topography_map.jpg"
        ),

        // Moon Landmarks
        PlanetaryLandmark(
            id: "apollo-11", bodyID: "moon", name: "Sea of Tranquility (Apollo 11)",
            era: .planetary, status: .historicSite, locationName: "Mare Tranquillitatis, Moon",
            lat: 0.674, lon: 23.473, elevationMeters: -1_900,
            yearBuilt: "July 20, 1969", dimensions: "Tranquility Base",
            summary: "The historic basaltic plain where Neil Armstrong and Buzz Aldrin made humanity's first footsteps on another celestial body.",
            signatureRecord: "First human footsteps off Earth",
            funFacts: [
                "Their footprints remain preserved in the airless lunar regolith.",
                "Eagle landed with fewer than 30 seconds of hover propellant left after Armstrong steered past a boulder-strewn crater.",
                "Armstrong's first bootprint sank barely a few millimeters into dusty regolith that behaved like damp charcoal powder.",
                "Nearly 650 million people — roughly a fifth of humanity in 1969 — watched the live broadcast flicker down from the Moon."
            ],
            imageCredit: "Neil A. Armstrong", imageLicense: "Public Domain",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:A_Man_on_the_Moon,_AS11-40-5903_(cropped).jpg"
        ),
        PlanetaryLandmark(
            id: "apollo-17", bodyID: "moon", name: "Taurus-Littrow (Apollo 17)",
            era: .planetary, status: .historicSite, locationName: "Mare Serenitatis Edge, Moon",
            lat: 20.191, lon: 30.772, elevationMeters: -2_500,
            yearBuilt: "December 11, 1972", dimensions: "Deep highland valley",
            summary: "Site of the final Apollo Moon landing, returning 110.5 kg of lunar rocks including ancient orange volcanic glass beads.",
            signatureRecord: "Heaviest Apollo rock haul · 110.5 kg",
            funFacts: [
                "Eugene Cernan remains the most recent human to walk on the Moon.",
                "Harrison Schmitt became the first — and so far only — professional geologist to swing a hammer on another world.",
                "Its electric Lunar Roving Vehicle logged ~35.9 km across the valley, the longest human drive on another body.",
                "Schmitt spotted vivid orange volcanic glass beads ~3.6 billion years old, forged by fiery lava fountains."
            ],
            imageCredit: "Harrison Schmitt / Apollo 17", imageLicense: "Public Domain",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Eugene_Cernan_at_the_LM,_Apollo_17,_AS17-134-20378.jpg"
        ),
        PlanetaryLandmark(
            id: "shackleton", bodyID: "moon", name: "Shackleton Crater (Artemis)",
            era: .planetary, status: .activeSite, locationName: "Lunar South Pole",
            lat: -89.9, lon: 0.0, elevationMeters: -2_900,
            yearBuilt: "Artemis III Region", dimensions: "21 km wide · 4.2 km deep",
            summary: "A south-polar crater whose sunlit rim provides near-continuous solar power right beside a permanently shadowed floor trapping water ice.",
            signatureRecord: "Sunlit rim above eternal ice trap",
            funFacts: [
                "Temperatures inside the shadowed floor plunge below -180°C.",
                "Parts of its jagged rim catch sunlight over 80–90% of the lunar year — prime real estate for solar-powered Artemis bases.",
                "Its pitch-black interior hasn't seen a single ray of direct sunlight for over two billion years.",
                "Named after Antarctic explorer Ernest Shackleton, whose polar expeditions echo Artemis's south-polar quest."
            ],
            imageCredit: "NASA / Goddard Space Flight Center", imageLicense: "Public Domain",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:LRO_Shackleton_Center.jpg"
        ),

        // Mercury & Jupiter Highlights
        PlanetaryLandmark(
            id: "caloris-basin", bodyID: "mercury", name: "Caloris Basin",
            era: .planetary, status: .naturalFeature, locationName: "Northern Mercury",
            lat: 30.5, lon: -170.2, elevationMeters: -1_000,
            yearBuilt: "~3.9B years ago", dimensions: "1,550 km diameter",
            summary: "One of the largest known impact basins in the Solar System, ringed by mountains rising 2 km high and filled with smooth ancient volcanic plains.",
            signatureRecord: "1,550 km ancient mega-impact basin",
            funFacts: [
                "Shockwaves from the impact created chaotic terrain on the exact opposite side of Mercury.",
                "Its Latin name means \"Heat\" because it faces directly under the Sun every other time Mercury passes closest to it.",
                "An asteroid likely >100 km wide carved this basin — roughly wide enough to fit the state of Texas twice over.",
                "Later lava flows flooded its floor, smoothing it bright enough to stand out starkly across global color maps."
            ],
            imageCredit: "NASA", imageLicense: "Public Domain",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:The_Mighty_Caloris_(PIA19213).png"
        ),
        PlanetaryLandmark(
            id: "great-red-spot", bodyID: "jupiter", name: "Great Red Spot",
            era: .planetary, status: .naturalFeature, locationName: "Southern Tropical Belt, Jupiter",
            lat: -22.0, lon: -45.0, elevationMeters: 0,
            yearBuilt: "Observed since 1665+", dimensions: "~16,000 km wide",
            summary: "A colossal persistent anticyclonic storm spinning counterclockwise roughly every six Earth days with outer wind gusts exceeding 430 km/h.",
            signatureRecord: "Solar System's largest known storm",
            funFacts: [
                "Wide enough to swallow Earth whole.",
                "Since the late 1800s, the storm has shrunk dramatically from ~40,000 km wide to nearly half that length today.",
                "Its brick-red hue likely comes from sunlight breaking apart ammonia and sulfur compounds high above the cloud tops.",
                "Juno's microwave instruments showed the vortex plunges ~300–500 km deep — dozens of times deeper than Earth's hurricanes."
            ],
            imageCredit: "Kevin Gill", imageLicense: "CC BY 2.0",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Jupiter_-_Great_Red_Spot_-_PJ7-60_61_62_-_Balanced_(49803032983).png"
        ),
        PlanetaryLandmark(
            id: "tombaugh-regio", bodyID: "pluto", name: "Tombaugh Regio (Sputnik Planitia)",
            era: .planetary, status: .naturalFeature, locationName: "Equatorial Pluto",
            lat: 18.0, lon: 15.0, elevationMeters: -3_000,
            yearBuilt: "Mapped Jul 14, 2015", dimensions: "~1,590 km wide nitrogen-ice heart",
            summary: "A dazzling heart-shaped basin whose western lobe, Sputnik Planitia, is a churning glacier of solid nitrogen, methane, and carbon-monoxide ice constantly erasing craters via slow convection.",
            signatureRecord: "Convecting 1,000 km nitrogen glacier",
            funFacts: [
                "Discovered in New Horizons' iconic 2015 flyby portrait, named after Clyde Tombaugh.",
                "Sputnik Planitia spans ~1,000 km across — large enough to stretch over the heart of Texas.",
                "Its polygonal cells churn gently like slow boiling soup, pulling fresh bright nitrogen ice upward every few million years.",
                "That heavy ice heart literally tipped Pluto on its axis, locking itself opposite Charon forever."
            ],
            imageCredit: "NASA / JHUAPL / SwRI", imageLicense: "Public Domain",
            imageSourceURL: "https://commons.wikimedia.org/wiki/File:Pluto_in_True_Color_-_High-Res.jpg"
        )
    ]

    private static let landmarksByBody: [String: [PlanetaryLandmark]] = Dictionary(grouping: allLandmarks, by: \.bodyID)

    public static func landmarks(for bodyID: String) -> [PlanetaryLandmark] {
        landmarksByBody[bodyID] ?? []
    }

    public static let earthWonders: [PlanetaryLandmark] = landmarksByBody["earth"] ?? []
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
        self.lat = lat.isFinite ? max(-90, min(90, lat)) : 0
        var l = lon.isFinite ? lon.truncatingRemainder(dividingBy: 360) : 0
        if l > 180 { l -= 360 }
        if l < -180 { l += 360 }
        self.lon = l
    }
}

public struct RouteComparison: Sendable {
    public let start: GeoPoint
    public let end: GeoPoint
    public let greatCircleKm: Double
    public let rhumbLineKm: Double
    public let commercialMinutes: Int
    public let supersonicMinutes: Int
    public let starshipMinutes: Int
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

// MARK: - SpaceX Easter Egg Models (Flight Profiles + Interactive 3D Rocket Fleet)

public struct SpaceXComponentMetric: Hashable, Sendable {
    public let label: String
    public let value: String
}

public struct SpaceXStageHotspot: Identifiable, Hashable, Sendable {
    public let id: String
    public let section: String
    public let label: String
    public let subtitle: String
    public let specs: String
    public let inFlight: String
    public let metrics: [SpaceXComponentMetric]
}

public enum SpaceXRocketID: String, Identifiable, Sendable {
    case falcon1
    case falcon9
    case falconHeavy
    case dragon2
    case starship
    case starshipMars

    public var id: String { rawValue }
}

public struct SpaceXEngineeringNotes: Hashable, Sendable {
    public let summary: String
    public let firstPrinciples: String
    public let verticalIntegration: String
    public let rapidIteration: String
}

public struct SpaceXRocket: Identifiable, Hashable, Sendable {
    public let id: SpaceXRocketID
    public let name: String
    public let shortName: String
    public let era: String
    public let heightMeters: Double
    public let diameterMeters: Double
    public let thrustKN: String
    public let payloadLEO: String
    public let propellant: String
    public let reusability: String
    public let linkedMissionID: String
    public let engineering: SpaceXEngineeringNotes
    public let hotspots: [SpaceXStageHotspot]

    public var widthLabel: String {
        id == .falconHeavy ? "WIDTH" : "DIAMETER"
    }
}

public struct SpaceXMission: Identifiable, Hashable, Sendable {
    public let id: String
    public let bodyID: String
    public let title: String
    public let launchCoord: GeoPoint
    public let boosterLandCoord: GeoPoint
    public let orbitalTargetCoord: GeoPoint
    public let isMarsEDL: Bool
    public let linkedRocketID: SpaceXRocketID
}

public enum SpaceXCatalog {
    public static let rockets: [SpaceXRocket] = [
        SpaceXRocket(
            id: .falcon1, name: "Falcon 1", shortName: "Falcon 1", era: "2006 – 2009 · Retired",
            heightMeters: 21.3, diameterMeters: 1.7, thrustKN: "349 kN",
            payloadLEO: "470 kg", propellant: "RP-1 / LOX", reusability: "Expendable",
            linkedMissionID: "earth-launch",
            engineering: SpaceXEngineeringNotes(
                summary: "SpaceX's lean orbital pathfinder: built from raw aerospace alloys on a tight budget to prove a clean-sheet rocket could reach orbit.",
                firstPrinciples: "Stripped an orbital launcher to bare essentials — a single common-bulkhead aluminum tank, one sea-level gas-generator engine, and a pump-less pressure-fed second stage to cut moving parts and cost.",
                verticalIntegration: "Facing high quotes from legacy suppliers, SpaceX began designing engines, avionics, friction-stir-welded tanks, and ground gear in-house at El Segundo/Hawthorne, testing at McGregor before shipping to Omelek Island.",
                rapidIteration: "Three launch failures (2006–2008) exposed a corroded fitting, slosh coupling, and residual thrust bump; each fix flew within months, culminating in Flight 4's orbit on Sep 28, 2008 — the first privately developed liquid rocket in orbit."
            ),
            hotspots: [
                SpaceXStageHotspot(
                    id: "f1-fairing", section: "PAYLOAD", label: "Payload fairing", subtitle: "1.5 m Clamshell Shroud",
                    specs: "Lightweight aluminum-composite two-piece nosecone protecting small orbital payloads through transonic max-Q, sized directly for early rideshare and defense microsats.",
                    inFlight: "Separates via pneumatic latches once above the dense atmosphere during Stage 2 burn, trimming dead mass early in orbital insertion.",
                    metrics: [SpaceXComponentMetric(label: "Diameter", value: "1.5 m"), SpaceXComponentMetric(label: "Construction", value: "Al / Composite")]
                ),
                SpaceXStageHotspot(
                    id: "f1-s2", section: "UPPER STAGE", label: "Stage 2 & Kestrel", subtitle: "Pressure-Fed Upper Stage",
                    specs: "2014 aluminum-copper propellant tank feeding a single restartable Kestrel vacuum engine with an ablative chamber and niobium nozzle extension — zero turbopump to fail.",
                    inFlight: "Ignites after stage separation, executes orbital insertion and circularization burns using helium pressurization warmed through a titanium heat exchanger.",
                    metrics: [SpaceXComponentMetric(label: "Thrust", value: "31 kN"), SpaceXComponentMetric(label: "Vac Isp", value: "317 s")]
                ),
                SpaceXStageHotspot(
                    id: "f1-s1", section: "FIRST STAGE", label: "Stage 1 tank", subtitle: "Friction-Stir Welded Al 2219",
                    specs: "Monocoque 2219 aluminum common-bulkhead tank holding RP-1 kerosene and liquid oxygen; sharing one dome between tanks saved structural length and mass.",
                    inFlight: "Burns for ~169 seconds to lift the vehicle out of the lower atmosphere before main engine cutoff (MECO); baffles were added after Flight 2 slosh oscillations.",
                    metrics: [SpaceXComponentMetric(label: "Alloy", value: "Al 2219"), SpaceXComponentMetric(label: "Burn Time", value: "169 s")]
                ),
                SpaceXStageHotspot(
                    id: "f1-eng", section: "PROPULSION", label: "Merlin 1C", subtitle: "Gas-Generator Sea-Level Engine",
                    specs: "Single regeneratively cooled RP-1/LOX engine with Apollo-heritage pintle injector and roll-control turbopump exhaust nozzle — replacing Merlin 1A's ablative chamber.",
                    inFlight: "Gimbals hydraulically for pitch and yaw control throughout liftoff and gravity-turn ascent; became the direct stepping stone to Falcon 9's 9-engine cluster.",
                    metrics: [SpaceXComponentMetric(label: "Thrust", value: "349 kN SL"), SpaceXComponentMetric(label: "Cycle", value: "Gas-generator")]
                )
            ]
        ),
        SpaceXRocket(
            id: .falcon9, name: "Falcon 9 Block 5", shortName: "Falcon 9", era: "2010 – Present · Block 5 Active",
            heightMeters: 70.0, diameterMeters: 3.7, thrustKN: "7,607 kN",
            payloadLEO: "22,800 kg (Exp.)", propellant: "Subcooled RP-1 / LOX", reusability: "Booster + Fairings",
            linkedMissionID: "earth-launch",
            engineering: SpaceXEngineeringNotes(
                summary: "The world's first orbital-class reusable rocket — turning a throwaway booster cost center into a rapidly reflown fleet asset.",
                firstPrinciples: "Propellant is <1% of a launch's cost, so throwing away the first stage makes spaceflight absurdly expensive. Subcooling LOX (−207 °C) and RP-1 (−7 °C) boosts density ~8% without enlarging the highway-transportable 3.7 m tank, while 9 identical engines provide engine-out safety.",
                verticalIntegration: "SpaceX builds the engines, Al-Li tanks, carbon fairings, cold-gas thrusters, droneship recovery hardware, and triple-redundant COTS Linux flight computers in-house in Hawthorne — collapsing avionics cost and shipping stages directly from factory to pad.",
                rapidIteration: "Flown Block 1 → v1.1 → Full Thrust → Block 5 upgrades on live customer missions: moving from aluminum to forged titanium grid fins, replacing ablative shields, and hardening heat barriers pushed boosters beyond 20–30 flights each."
            ),
            hotspots: [
                SpaceXStageHotspot(
                    id: "f9-fair", section: "PAYLOAD", label: "Payload fairing", subtitle: "5.2 m Clamshell Shroud",
                    specs: "Two carbon-fiber aluminum-honeycomb shells housing satellites, equipped with cold-gas nitrogen thrusters and steerable parafoils for recovery — saving millions per relaunch.",
                    inFlight: "Splits cleanly ~3 minutes after liftoff at >110 km altitude; both halves descend under autonomous parafoils for ocean vessel recovery and rapid reuse.",
                    metrics: [SpaceXComponentMetric(label: "Dimensions", value: "13.1 × 5.2 m"), SpaceXComponentMetric(label: "Recovery", value: "Parafoil + Ship")]
                ),
                SpaceXStageHotspot(
                    id: "f9-s2", section: "UPPER STAGE", label: "Upper stage & MVac", subtitle: "Merlin Vacuum Stage 2",
                    specs: "Short aluminum-lithium RP-1/LOX tank paired with a high-expansion radiatively cooled niobium Merlin Vacuum nozzle sharing the common Merlin 1D powerhead.",
                    inFlight: "Ignites seconds after stage separation and can restart multiple times to reach LEO, GTO, or interplanetary escape orbits such as Europa Clipper.",
                    metrics: [SpaceXComponentMetric(label: "Thrust", value: "981 kN"), SpaceXComponentMetric(label: "Vac Isp", value: "348 s")]
                ),
                SpaceXStageHotspot(
                    id: "f9-fins", section: "INTERSTAGE", label: "Interstage & grid fins", subtitle: "Carbon Composite + Titanium Fins",
                    specs: "Composite interstage housing the pneumatic pusher separation system (avoiding pyrotechnic bolts for reliable reuse), ringed by four uncooled forged titanium hypersonic grid fins.",
                    inFlight: "Early aluminum fins melted and ablated on entry; monolithic forged titanium fins survive Mach 6+ reentry uncooled and steer the booster to meter-level pad accuracy.",
                    metrics: [SpaceXComponentMetric(label: "Grid Fins", value: "4× Forged Ti"), SpaceXComponentMetric(label: "Interstage", value: "Carbon-Al Core")]
                ),
                SpaceXStageHotspot(
                    id: "f9-s1", section: "FIRST STAGE", label: "Booster tanks", subtitle: "30+ Flight Al-Li Core",
                    specs: "Friction-stir welded aluminum-lithium LOX and RP-1 tanks with a highway-sized 3.7 m diameter and exterior avionics raceway, proven across 30+ flights per booster.",
                    inFlight: "Carries over 410 metric tons of densified subcooled propellant and survives repeated hypersonic deceleration, thermal cycling, and high-G hover-slam loads.",
                    metrics: [SpaceXComponentMetric(label: "Propellant", value: "411 t RP-1/LOX"), SpaceXComponentMetric(label: "Fleet Reuse", value: "30+ flights")]
                ),
                SpaceXStageHotspot(
                    id: "f9-legs", section: "RECOVERY", label: "Landing legs", subtitle: "Carbon-Fiber Honeycomb Legs",
                    specs: "Four stowed aerodynamic legs with telescoping pneumatic pistons and crushable aluminum-honeycomb shock absorbers. Block 5 made legs rapidly retractable instead of single-use.",
                    inFlight: "Remain flush against the booster during ascent and reentry, then swing down via high-pressure helium and lock seconds before touchdown.",
                    metrics: [SpaceXComponentMetric(label: "Span", value: "18 m deployed"), SpaceXComponentMetric(label: "Actuation", value: "High-P Helium")]
                ),
                SpaceXStageHotspot(
                    id: "f9-eng", section: "PROPULSION", label: "9× Merlin 1D", subtitle: "Octaweb Engine Cluster",
                    specs: "Eight perimeter Merlin 1D engines surrounding one central gimballing engine inside a bolted, shielded metallic octaweb thrust structure engineered for fast refurbishment.",
                    inFlight: "All 9 ignite at liftoff; 3 reignite for boostback and entry burns, tapering to 1–3 engines for the final propulsive hover-slam touchdown.",
                    metrics: [SpaceXComponentMetric(label: "Liftoff Thrust", value: "7,607 kN"), SpaceXComponentMetric(label: "Layout", value: "8 + 1 Octaweb")]
                )
            ]
        ),
        SpaceXRocket(
            id: .falconHeavy, name: "Falcon Heavy", shortName: "Falcon Heavy", era: "2018 – Present · Active",
            heightMeters: 70.0, diameterMeters: 12.2, thrustKN: "22,819 kN",
            payloadLEO: "63,800 kg (Exp.)", propellant: "Subcooled RP-1 / LOX", reusability: "Side Cores + Fairings",
            linkedMissionID: "earth-launch",
            engineering: SpaceXEngineeringNotes(
                summary: "Three Falcon 9 cores strapped in parallel to unlock super-heavy lift without funding a clean-sheet engine or upper stage.",
                firstPrinciples: "Reusing Falcon 9's diameter, octaweb, Merlin 1D, and second stage multiplied liftoff thrust 3× via parallel staging while avoiding years of separate propulsion development — though aero/structural loads forced deep center-core redesign.",
                verticalIntegration: "Shares Hawthorne assembly lines, McGregor test stands, LC-39A ground infrastructure, and flight-proven side boosters (many flown previously as Falcon 9 cores) across both programs.",
                rapidIteration: "Strapping three cores looked simple on paper but tripled structural, acoustic, and throttling complexity; rapid software and structural iteration delivered the 2018 dual LZ-1/LZ-2 synchronized landing and high-energy NASA science missions."
            ),
            hotspots: [
                SpaceXStageHotspot(
                    id: "fh-fair", section: "PAYLOAD", label: "Payload fairing", subtitle: "5.2 m Heavy-Lift Shroud",
                    specs: "Two carbon-composite clamshell halves housing high-energy interplanetary spacecraft (Europa Clipper, Psyche) and massive GEO satellites, shared directly with Falcon 9.",
                    inFlight: "Jettisons cleanly in upper vacuum flight once aerodynamic heating drops below mission thresholds; halves remain recoverable on most profiles.",
                    metrics: [SpaceXComponentMetric(label: "Width", value: "5.2 m"), SpaceXComponentMetric(label: "Height", value: "13.1 m")]
                ),
                SpaceXStageHotspot(
                    id: "fh-s2", section: "UPPER STAGE", label: "Upper stage & MVac", subtitle: "High-Energy Injection Stage",
                    specs: "Falcon upper stage with dark gray thermal coast-band coating that absorbs solar warmth to prevent RP-1 freezing during multi-hour coasts to direct GEO or heliocentric orbits.",
                    inFlight: "Fires multiple times after center-core MECO to deliver payloads directly to high-energy deep-space trajectories without needing kick stages.",
                    metrics: [SpaceXComponentMetric(label: "Engine", value: "1× Merlin Vac"), SpaceXComponentMetric(label: "Thrust", value: "981 kN")]
                ),
                SpaceXStageHotspot(
                    id: "fh-side", section: "BOOSTERS", label: "Side boosters", subtitle: "Dual Synchronized Cores",
                    specs: "Two modified Falcon 9 first stages capped with aerodynamic nosecones and linked to the center core via quick-release structural hold-down struts.",
                    inFlight: "Throttle full through liftoff, separate simultaneously at ~T+02:30, flip in tandem, and land seconds apart at Cape Canaveral pads or droneships.",
                    metrics: [SpaceXComponentMetric(label: "Cores", value: "2× F9 Boosters"), SpaceXComponentMetric(label: "Engines", value: "18× Merlin 1D")]
                ),
                SpaceXStageHotspot(
                    id: "fh-center", section: "CORE STAGE", label: "Center core", subtitle: "Reinforced Structural Core",
                    specs: "Structurally strengthened Falcon core absorbing the full asymmetric thrust of both side boosters through reinforced thrust domes, octet rings, and forward attach frames.",
                    inFlight: "Throttles down shortly after liftoff to conserve propellant, then surges to 100% after side-booster separation for a longer downrange burn.",
                    metrics: [SpaceXComponentMetric(label: "Diameter", value: "3.7 m"), SpaceXComponentMetric(label: "Engines", value: "9× Merlin 1D")]
                ),
                SpaceXStageHotspot(
                    id: "fh-recovery", section: "RECOVERY", label: "Fins & landing legs", subtitle: "Multi-Core Recovery Suite",
                    specs: "Up to twelve forged titanium grid fins and twelve stowed carbon-honeycomb landing legs (four each per recoverable core; omitted when flown expendable for maximum delta-v).",
                    inFlight: "Steer each returning booster independently during hypersonic descent and deploy legs moments prior to synchronized vertical touchdown.",
                    metrics: [SpaceXComponentMetric(label: "Grid Fins", value: "Up to 12× Ti"), SpaceXComponentMetric(label: "Legs", value: "Up to 12× Carbon")]
                ),
                SpaceXStageHotspot(
                    id: "fh-eng", section: "PROPULSION", label: "27× Merlin 1D", subtitle: "Triple Octaweb Propulsion",
                    specs: "Three independent 9-engine octaweb clusters delivering over 5.1 million lbf of combined liftoff thrust — roughly equal to eighteen 747 airliners at full takeoff power.",
                    inFlight: "Staggered ignition sequence verifies chamber pressure across all 27 engines before launch clamp release, cutting vibration spikes.",
                    metrics: [SpaceXComponentMetric(label: "Total Thrust", value: "22,819 kN"), SpaceXComponentMetric(label: "Cluster", value: "3 × 9 Merlin")]
                )
            ]
        ),
        SpaceXRocket(
            id: .dragon2, name: "Dragon 2", shortName: "Dragon 2", era: "2019 – Present · Crew & Cargo",
            heightMeters: 8.1, diameterMeters: 4.0, thrustKN: "568 kN (8× Abort)",
            payloadLEO: "6,000 kg / 7 Crew", propellant: "Hypergolic MMH / NTO", reusability: "Capsule Reusable",
            linkedMissionID: "earth-launch",
            engineering: SpaceXEngineeringNotes(
                summary: "America's first private orbital crew spacecraft — pairing modern touchscreen autonomy with a reusable integrated launch-abort system.",
                firstPrinciples: "Traditional capsules threw away an escape tower on every flight. Integrating eight 3D-printed SuperDraco pods directly into Dragon's hull keeps abort capability armed all the way to orbit while enabling rapid capsule turnaround.",
                verticalIntegration: "SpaceX built its own PICA-X ablative heat shield (adapted from NASA's PICA for lower cost and higher reusability), DMLS Inconel abort engines, docking mechanism, flight software, and custom astronaut pressure suits.",
                rapidIteration: "Evolved from cargo Dragon 1 (berthing via Canadarm) through autonomous docking, Demo-1/2, the Jan 2020 In-Flight Abort test, and fleet-leading multi-flight capsule refurbishment across dozens of ISS and private missions."
            ),
            hotspots: [
                SpaceXStageHotspot(
                    id: "d2-nose", section: "DOCKING", label: "Nosecone & docking ring", subtitle: "Hinged Aerodynamic Cap",
                    specs: "Reusable hinged nosecone protecting the International Docking System Standard (IDSS) mechanism, forward Draco thrusters, and optical rendezvous sensors.",
                    inFlight: "Swings open in orbit for autonomous soft-capture ISS docking to the IDA, then closes and latches tight prior to atmospheric reentry.",
                    metrics: [SpaceXComponentMetric(label: "Standard", value: "IDSS / IDA"), SpaceXComponentMetric(label: "Guidance", value: "LiDAR + Thermal")]
                ),
                SpaceXStageHotspot(
                    id: "d2-cap", section: "CAPSULE", label: "Pressurized cabin", subtitle: "Crew & PICA-X Heat Shield",
                    specs: "9.3 m³ pressurized cabin accommodating up to 7 astronauts (4 on NASA ISS missions) with glass touchscreen consoles and manual backups, shielded by SpaceX's PICA-X heat shield.",
                    inFlight: "Sustains crew in orbit for up to 210 days docked, endures >1,900 °C reentry plasma, and splashes down gently under four main parachutes.",
                    metrics: [SpaceXComponentMetric(label: "Volume", value: "9.3 m³"), SpaceXComponentMetric(label: "Heat Shield", value: "PICA-X 3.0")]
                ),
                SpaceXStageHotspot(
                    id: "d2-sd", section: "ABORT SYSTEM", label: "SuperDraco pods", subtitle: "Integrated Launch Escape",
                    specs: "Crew Dragon's four outer thruster nacelles housing eight 3D-printed Inconel hypergolic SuperDraco engines capable of pulling the capsule clear from pad to orbit.",
                    inFlight: "Armed continuously during ascent; if an anomaly occurs, they fire within 100 ms to accelerate Dragon from 0 to 160 km/h in 1.2 seconds.",
                    metrics: [SpaceXComponentMetric(label: "Engines", value: "8× SuperDraco"), SpaceXComponentMetric(label: "Thrust", value: "71 kN each")]
                ),
                SpaceXStageHotspot(
                    id: "d2-trunk", section: "SERVICE BAY", label: "Trunk & solar arrays", subtitle: "Unpressurized Cargo & Power",
                    specs: "Cylindrical composite service section wrapped with bonded photovoltaic solar arrays on one side, white thermal radiators opposite, and four aero stabilization fins.",
                    inFlight: "Supplies electrical power and cooling throughout orbital flight, carries unpressurized external cargo, and is jettisoned after the deorbit burn for targeted ocean breakup.",
                    metrics: [SpaceXComponentMetric(label: "Cargo Bay", value: "37 m³"), SpaceXComponentMetric(label: "Stabilizers", value: "4× Aero Fins")]
                )
            ]
        ),
        SpaceXRocket(
            id: .starship, name: "Starship & Super Heavy", shortName: "Starship", era: "2023 – Present · Flight Test",
            heightMeters: 124.0, diameterMeters: 9.0, thrustKN: "80,800 kN",
            payloadLEO: "100+ t (Reus.)", propellant: "Subcooled Methane / LOX", reusability: "100% Rapid Reuse",
            linkedMissionID: "earth-launch",
            engineering: SpaceXEngineeringNotes(
                summary: "The tallest and most powerful rocket ever built — engineered from raw stainless steel for full, rapid reuse via launch-tower catch.",
                firstPrinciples: "After two years on ~$135/kg carbon fiber, SpaceX pivoted to ~$3/kg 304L stainless steel: it nearly doubles in yield strength at cryogenic LOX/CH₄ temperatures, tolerates ~800 °C uncooled heat, and welds outdoors. Catching both stages with Mechazilla deletes heavy landing legs from the rocket itself.",
                verticalIntegration: "Starbase in Boca Chica, Texas treats the factory as the product — unwinding raw steel coils into stacked rings, fabricating ~18,000 silica tiles, casting Raptor 3 engines, and operating twin Stage 0 catch towers on one integrated campus.",
                rapidIteration: "Built and tested dozens of prototypes from Starhopper and SN15 through integrated orbital tests — trading slow paper reviews for flight-rich telemetry: adding hot-staging (+~10% payload), upgrading to shieldless Raptor 3, and proving mid-air Super Heavy catches."
            ),
            hotspots: [
                SpaceXStageHotspot(
                    id: "ss-nose", section: "STARSHIP", label: "Nose & payload", subtitle: "9 m Stainless Ogive Fairing",
                    specs: "304L stainless-steel ogive nosecone housing a ~1,000 m³ payload bay, integrated PEZ-style satellite dispenser slot, and insulated forward LOX/CH₄ header tanks.",
                    inFlight: "Protects deep-space or Starlink payloads during ascent; forward header tanks shift center of mass nose-ward to balance hypersonic belly-flop reentry.",
                    metrics: [SpaceXComponentMetric(label: "Bay Volume", value: "~1,000 m³"), SpaceXComponentMetric(label: "Hull Alloy", value: "304L Steel")]
                ),
                SpaceXStageHotspot(
                    id: "ss-flaps", section: "STARSHIP", label: "Body flaps", subtitle: "Forward & Aft Aero Surfaces",
                    specs: "Two forward and two larger aft stainless-steel control flaps with windward ceramic thermal shielding and high-torque electric hinge actuators — lighter than hydraulics.",
                    inFlight: "Act independently like a skydiver's arms and legs to control pitch, roll, and yaw during horizontal hypersonic reentry before tucking to trigger the landing flip.",
                    metrics: [SpaceXComponentMetric(label: "Surfaces", value: "2 Fwd + 2 Aft"), SpaceXComponentMetric(label: "Actuation", value: "Electric Motors")]
                ),
                SpaceXStageHotspot(
                    id: "ss-tps", section: "STARSHIP", label: "Heat shield", subtitle: "Hexagonal Ceramic TPS",
                    specs: "Roughly 18,000 uniform black hexagonal silica-ceramic tiles mechanically pinned over a secondary ablative backing blanket across the entire windward stainless belly.",
                    inFlight: "Radiates away >1,400 °C hypersonic orbital reentry plasma without post-flight overhaul; stainless steel underneath handles local tile loss without melting.",
                    metrics: [SpaceXComponentMetric(label: "Tiles", value: "~18,000 Hex"), SpaceXComponentMetric(label: "Peak Temp", value: ">1,400 °C")]
                ),
                SpaceXStageHotspot(
                    id: "ss-shiptanks", section: "STARSHIP", label: "Ship tanks", subtitle: "Cryogenic Methalox Barrels",
                    specs: "Ring-welded ~4 mm 304L stainless-steel main LOX and CH₄ tanks separated by a common elliptical bulkhead — exploiting steel's cryogenic strength gain.",
                    inFlight: "Stores 1,200–1,600 metric tons of subcooled methalox; autogenous tank pressurization uses warm propellant gas instead of separate helium bottles.",
                    metrics: [SpaceXComponentMetric(label: "Propellant", value: "1,200–1,600 t"), SpaceXComponentMetric(label: "Diameter", value: "9.0 m")]
                ),
                SpaceXStageHotspot(
                    id: "ss-shipeng", section: "STARSHIP", label: "Ship engines", subtitle: "3× Raptor + 3× Raptor Vac",
                    specs: "Six full-flow methalox engines: three outer wide-bell Raptor Vacuum nozzles for orbital efficiency and three center gimballing sea-level Raptors sharing the same powerhead.",
                    inFlight: "All six ignite during hot-staging to accelerate Starship to orbital velocity; the three inner SL Raptors later fire the landing flip, stepping 3 → 2 → 1 to catch.",
                    metrics: [SpaceXComponentMetric(label: "Engines", value: "3 SL + 3 RVac"), SpaceXComponentMetric(label: "Vac Isp", value: "380 s")]
                ),
                SpaceXStageHotspot(
                    id: "ss-hotstage", section: "INTERSTAGE", label: "Hot-stage ring", subtitle: "Vented Steel Truss Ring",
                    specs: "Vented stainless-steel interstage ring/truss with an armored blast dome shielding Super Heavy's forward tank from Ship's firing Raptors.",
                    inFlight: "Allows Starship to ignite its engines while still pushed by Super Heavy, eliminating zero-G ullage coast losses and boosting payload capacity by ~10%.",
                    metrics: [SpaceXComponentMetric(label: "Diameter", value: "9.0 m"), SpaceXComponentMetric(label: "Design", value: "Vented Truss")]
                ),
                SpaceXStageHotspot(
                    id: "ss-fins", section: "SUPER HEAVY", label: "Grid fins", subtitle: "Waffle Fins & Catch Pins",
                    specs: "Four massive welded-steel waffle-lattice grid fins paired with reinforced load-bearing catch pins just beneath the forward skirt, shifting recovery mass to the tower.",
                    inFlight: "Never folded — they generate immense aerodynamic authority during transonic descent to steer Super Heavy cleanly between Mechazilla's chopstick arms.",
                    metrics: [SpaceXComponentMetric(label: "Count", value: "4× Steel Fins"), SpaceXComponentMetric(label: "Mass", value: "~3 t each")]
                ),
                SpaceXStageHotspot(
                    id: "ss-boostertanks", section: "SUPER HEAVY", label: "Booster tanks", subtitle: "72 m Super Heavy Hull",
                    specs: "Towering stacked 304L stainless-steel rings with exterior aerodynamic chines protecting propellant transfer lines, COPVs, and hot-gas thrusters.",
                    inFlight: "Holds ~3,400–3,650 metric tons of subcooled CH₄ and LOX, feeding 33 engines at over 20 tons of propellant per second at liftoff.",
                    metrics: [SpaceXComponentMetric(label: "Propellant", value: "~3,400–3,650 t"), SpaceXComponentMetric(label: "Height", value: "72.0 m")]
                ),
                SpaceXStageHotspot(
                    id: "ss-boostereng", section: "SUPER HEAVY", label: "Booster engines", subtitle: "33× Raptor Concentric Cluster",
                    specs: "A cluster of 33 full-flow staged-combustion Raptor engines powering the stack: 20 fixed outer-ring boosters, 10 mid-ring gimballing, and 3 center engines.",
                    inFlight: "All 33 ignite at liftoff; 30 shut down at MECO for hot-staging. Thirteen boost back, coast engine-off, and fire a 13 → 3 landing burn until cutoff on Mechazilla catch.",
                    metrics: [SpaceXComponentMetric(label: "Engines", value: "33× Raptor"), SpaceXComponentMetric(label: "Thrust", value: "80,800 kN")]
                )
            ]
        ),
        SpaceXRocket(
            id: .starshipMars, name: "Starship Mars Architecture", shortName: "Starship Mars", era: "Planned Interplanetary Fleet",
            heightMeters: 52.0, diameterMeters: 9.0, thrustKN: "15,800 kN (6 Engines)",
            payloadLEO: "100+ t to Mars", propellant: "CH₄ / LOX (ISRU on Mars)", reusability: "Earth-Mars Refuel Loop",
            linkedMissionID: "starship-mars",
            engineering: SpaceXEngineeringNotes(
                summary: "Interplanetary Starship built around orbital refueling and making return propellant directly from Martian air and subsurface water ice.",
                firstPrinciples: "Sending return propellant from Earth fails the rocket equation. Methane (CH₄) and LOX can be synthesized on Mars via the Sabatier reaction (CO₂ + 2H₂O → CH₄ + 2O₂), while LEO tanker refueling resets delta-v at the top of Earth's gravity well — letting Mars carry 100+ t.",
                verticalIntegration: "Uses the same 9 m stainless hull, silica heat shield, Raptor 3 / RVac engines, and Starbase mass-production line as Earth Starship, avoiding a bespoke low-rate Mars lander program.",
                rapidIteration: "Every Earth orbital reentry, belly-flop, flap-trim adjustment, and tower-catch landing retires risk for Mars entry, descent, and landing (EDL) before the first uncrewed Arcadia Planitia flights depart."
            ),
            hotspots: [
                SpaceXStageHotspot(
                    id: "sm-cab", section: "CREW SECTION", label: "Habitation deck", subtitle: "Multi-Month Transit Cabin",
                    specs: "Multi-deck pressurized living and cargo volume (~1,000 m³) featuring panoramic forward observation ports, solar-storm shelter surrounded by water/supplies, and closed-loop ECLSS.",
                    inFlight: "Protects crew and >100 t of surface infrastructure across the 6-month Earth-to-Mars transit and serves as an immediate surface habitat on landing.",
                    metrics: [SpaceXComponentMetric(label: "Volume", value: "~1,000 m³"), SpaceXComponentMetric(label: "Payload", value: "100+ t Mars")]
                ),
                SpaceXStageHotspot(
                    id: "sm-flaps", section: "AERO CONTROL", label: "Body flaps", subtitle: "Hypersonic Belly-Flop Flaps",
                    specs: "Forward and aft articulated aerodynamic flaps tuned for Mars's thin CO₂ atmosphere (~1% of Earth sea-level density), driven by high-torque redundant electric actuators.",
                    inFlight: "Maintain an inverted lift vector during high-speed entry so Starship stays deep in the Martian atmosphere long enough to bleed velocity before flipping.",
                    metrics: [SpaceXComponentMetric(label: "Surfaces", value: "2 Fwd + 2 Aft"), SpaceXComponentMetric(label: "Entry Speed", value: "7.5 km/s")]
                ),
                SpaceXStageHotspot(
                    id: "sm-tps", section: "THERMAL", label: "Heat shield", subtitle: "Windward Ceramic Tiles",
                    specs: "Full windward mosaic of hexagonal silica-ceramic thermal protection tiles over an ablative backing blanket, rated for interplanetary hyperbolic entry heating.",
                    inFlight: "Dissipates 99% of Starship's kinetic energy aerodynamically at temperatures exceeding 1,400 °C before terminal propulsion engages.",
                    metrics: [SpaceXComponentMetric(label: "Aerobraking", value: "99% Energy"), SpaceXComponentMetric(label: "Peak Heat", value: ">1,400 °C")]
                ),
                SpaceXStageHotspot(
                    id: "sm-isru", section: "PROPELLANT", label: "Methalox tanks", subtitle: "Orbital & Sabatier ISRU Ready",
                    specs: "Cryogenic stainless CH₄/LOX main tanks plus insulated header tanks and quick-disconnect orbital tanker & Martian ISRU refill manifolds.",
                    inFlight: "Refueled in low Earth orbit by Tanker Starships prior to Trans-Mars Injection, then refilled on Mars via Sabatier synthesis (CO₂ + 2H₂O → CH₄ + 2O₂).",
                    metrics: [SpaceXComponentMetric(label: "Propellant", value: "CH₄ / LOX"), SpaceXComponentMetric(label: "Return Fuel", value: "Mars ISRU")]
                ),
                SpaceXStageHotspot(
                    id: "sm-leg", section: "LANDING", label: "Mars landing legs", subtitle: "Self-Leveling Regolith Legs",
                    specs: "Six deployable high-clearance crush-core legs stowed inside shielded lower-skirt pods, engineered for sloped, rocky Martian regolith plains with no launch tower.",
                    inFlight: "Remain stowed flush inside the aft skirt throughout hypersonic entry, then telescope down and swing outward during terminal descent to level the 52 m ship.",
                    metrics: [SpaceXComponentMetric(label: "Count", value: "6× Crush-Core"), SpaceXComponentMetric(label: "Target", value: "Arcadia Planitia")]
                ),
                SpaceXStageHotspot(
                    id: "sm-eng", section: "PROPULSION", label: "Raptor + RVac", subtitle: "Trans-Mars & Flip Propulsion",
                    specs: "Three Raptor Vacuum engines for high-Isp interplanetary injection paired with three gimballing sea-level Raptors for supersonic flip and terminal touchdown.",
                    inFlight: "Executes Trans-Mars Injection from LEO, mid-course corrections, and the supersonic flip stepping 3 → 2 → 1 Raptors down to Arcadia Planitia touchdown.",
                    metrics: [SpaceXComponentMetric(label: "Engines", value: "3 SL + 3 RVac"), SpaceXComponentMetric(label: "Thrust", value: "15,800 kN")]
                )
            ]
        )
    ]

    /// Collapsed to the two genuinely distinct flight architectures:
    /// 1) Reusable Earth Orbital Launch & Booster Return (shared across Falcon 9, Falcon Heavy & Starship)
    /// 2) Interplanetary Mars Entry, Descent & Landing (EDL)
    public static let missions: [SpaceXMission] = [
        SpaceXMission(
            id: "earth-launch", bodyID: "earth",
            title: "Orbital Launch & Booster Return",
            launchCoord: GeoPoint(lat: 28.6084, lon: -80.6043),
            boosterLandCoord: GeoPoint(lat: 28.4858, lon: -80.5444),
            orbitalTargetCoord: GeoPoint(lat: 36.5, lon: -58.0),
            isMarsEDL: false,
            linkedRocketID: .starship
        ),
        SpaceXMission(
            id: "starship-mars", bodyID: "mars",
            title: "Starship · Mars Landing Plan",
            launchCoord: GeoPoint(lat: 18.0, lon: -115.0),
            boosterLandCoord: GeoPoint(lat: 47.0, lon: -172.0),
            orbitalTargetCoord: GeoPoint(lat: 47.0, lon: -172.0),
            isMarsEDL: true,
            linkedRocketID: .starshipMars
        )
    ]

    private static let rocketByID: [SpaceXRocketID: SpaceXRocket] = Dictionary(uniqueKeysWithValues: rockets.map { ($0.id, $0) })
    private static let missionByID: [String: SpaceXMission] = Dictionary(uniqueKeysWithValues: missions.map { ($0.id, $0) })

    public static func rocket(id: SpaceXRocketID) -> SpaceXRocket {
        rocketByID[id] ?? rocketByID[.starship]!
    }

    public static func mission(id: String) -> SpaceXMission {
        missionByID[id] ?? missions[0]
    }

    /// Subtle hidden launch/landing pad markers shown when zoomed in or Easter Egg is active.
    public static let hiddenPads: [(name: String, bodyID: String, point: GeoPoint, missionID: String)] = [
        ("Starbase TX", "earth", GeoPoint(lat: 25.9972, lon: -97.1561), "earth-launch"),
        ("KSC LC-39A", "earth", GeoPoint(lat: 28.6084, lon: -80.6043), "earth-launch"),
        ("Vandenberg SLC-4E", "earth", GeoPoint(lat: 34.6321, lon: -120.6106), "earth-launch"),
        ("Arcadia Planitia", "mars", GeoPoint(lat: 47.0, lon: -172.0), "starship-mars")
    ]
}
