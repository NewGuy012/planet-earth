import Foundation

public enum SpaceXEngineID: String, Identifiable, Sendable {
    case raptor3
    case raptorVac
    case merlin1D
    case merlinVac
    case kestrel
    case superDraco
    case draco
    case methoxRCS

    public var id: String { rawValue }
}

public enum SpaceXEngineCompareMode: String, CaseIterable, Identifiable, Sendable {
    case raptorEvolution = "Raptor 1–3"
    case fleetScale = "All Engines"

    public var id: String { rawValue }
}

public struct SpaceXEngineEvolutionRow: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let thrust: String
    public let pressure: String
    public let mass: String
    public let note: String
}

public struct SpaceXEngine: Identifiable, Hashable, Sendable {
    public let id: SpaceXEngineID
    public let name: String
    public let shortName: String
    public let family: String
    public let era: String
    public let cycle: String
    public let propellants: String
    public let vehicles: String
    public let thrust: String
    public let specificImpulse: String
    public let chamberPressure: String
    public let dryMass: String
    public let heightMeters: Double
    public let linkedRocketID: SpaceXRocketID
    public let engineering: SpaceXEngineeringNotes
    public let evolution: [SpaceXEngineEvolutionRow]
    public let hotspots: [SpaceXStageHotspot]
}

public enum SpaceXEngineCatalog {
    private static let raptorEvolutionRows: [SpaceXEngineEvolutionRow] = [
        SpaceXEngineEvolutionRow(
            id: "r1",
            name: "Raptor 1",
            thrust: "185 tf",
            pressure: "250 bar",
            mass: "2,080 kg (3,630 inst.)",
            note: "Early Starship flights; dense external plumbing and separate engine heat shield."
        ),
        SpaceXEngineEvolutionRow(
            id: "r2",
            name: "Raptor 2",
            thrust: "230 tf",
            pressure: "300 bar",
            mass: "1,630 kg (2,875 inst.)",
            note: "Streamlined powerhead, higher thrust, still required booster-side shielding."
        ),
        SpaceXEngineEvolutionRow(
            id: "r3",
            name: "Raptor 3",
            thrust: "250–280 tf",
            pressure: "350 bar",
            mass: "1,525 kg (1,720 inst.)",
            note: "Flight 12 debut (May 2026); internalized regen cooling eliminates external shielding."
        )
    ]

    public static let engines: [SpaceXEngine] = [
        SpaceXEngine(
            id: .raptor3,
            name: "Raptor 3",
            shortName: "Raptor 3",
            family: "Raptor · Methalox FFSC",
            era: "2026 – Present · Starship V3 Standard",
            cycle: "Full-Flow Staged Combustion",
            propellants: "Subcooled CH₄ / LOX",
            vehicles: "Super Heavy (33× · 8,240 tf) · Starship (3× SL)",
            thrust: "250 tf (2,452 kN)",
            specificImpulse: "350 s",
            chamberPressure: "350 bar",
            dryMass: "1,525 kg",
            heightMeters: 3.1,
            linkedRocketID: .starship,
            engineering: SpaceXEngineeringNotes(
                summary: "The first flown full-flow staged-combustion engine — simplified until even its external heat shield was engineered out of existence.",
                firstPrinciples: "FFSC vaporizes 100% of both LOX and CH₄ into dual turbines running cooler at 350 bar with zero soot coking. On Raptor 3, SpaceX deleted external heat shielding by moving vulnerable plumbing inside and cooling exposed surfaces regeneratively.",
                verticalIntegration: "Cast, laser-powder-bed-printed, welded, and assembled across Hawthorne and McGregor with proprietary superalloys, eliminating bolted flanges and external vendor bottlenecks.",
                rapidIteration: "Collapsed installed mass from 3,630 kg (Raptor 1) → 2,875 kg (Raptor 2) → 1,720 kg (Raptor 3) while jumping thrust from 185 tf to 250–280 tf in just a few years of relentless test-stand firing."
            ),
            evolution: raptorEvolutionRows,
            hotspots: [
                SpaceXStageHotspot(
                    id: "r3-gimbal",
                    section: "MOUNT & INLETS",
                    label: "Gimbal & inlets",
                    subtitle: "Coaxial LOX / CH₄ Thrust Mount",
                    specs: "Compact top thrust yoke transferring 250+ tf directly into the thrust puck while feeding subcooled liquid oxygen axially and liquid methane through integrated vehicle-side quick-disconnect ports.",
                    inFlight: "Inner 13 Super Heavy boosters and 3 Starship sea-level engines gimbal electrically for ascent steering, boostback, and precision Mechazilla tower catch; outer 20 booster engines sit fixed.",
                    metrics: [
                        SpaceXComponentMetric(label: "Installed Mass", value: "1,720 kg"),
                        SpaceXComponentMetric(label: "Cluster (SH)", value: "33× · 8,240 tf")
                    ]
                ),
                SpaceXStageHotspot(
                    id: "r3-preburn",
                    section: "STAGED COMBUSTION",
                    label: "Dual preburners",
                    subtitle: "Ox-Rich & Fuel-Rich Preburners",
                    specs: "Two separate preburners vaporize 100% of both propellants into hot gas — oxygen-rich gas driving the LOX turbine and methane-rich gas driving the CH₄ turbine — with zero wasted gas-generator exhaust.",
                    inFlight: "Running both turbines cooler and lower-stress than single-shaft cycles unlocks rapid airline-like reuse and extreme 350-bar chamber pressures without coking.",
                    metrics: [
                        SpaceXComponentMetric(label: "Cycle", value: "Full-Flow SC"),
                        SpaceXComponentMetric(label: "Propellant Use", value: "100% Combusted")
                    ]
                ),
                SpaceXStageHotspot(
                    id: "r3-pumps",
                    section: "TURBOMACHINERY",
                    label: "Dual turbopumps",
                    subtitle: "350-Bar Integrated Pumps & Downcomer",
                    specs: "Additively manufactured superalloy turbopumps with welded joints replacing heavy bolted flanges and internalized secondary flow lines — cutting installed mass by >1,150 kg versus Raptor 2.",
                    inFlight: "Spins up rapidly from autogenous tank pressure during hot-staging and deep-throttles cleanly down to hover-catch thrust on 3 center engines.",
                    metrics: [
                        SpaceXComponentMetric(label: "Dry Mass", value: "1,525 kg"),
                        SpaceXComponentMetric(label: "TWR", value: "~164–184")
                    ]
                ),
                SpaceXStageHotspot(
                    id: "r3-chamber",
                    section: "COMBUSTION",
                    label: "Main chamber",
                    subtitle: "350-Bar Gas-Gas Combustion Chamber",
                    specs: "Gas-gas injection mixes hot oxygen-rich and methane-rich preburner flows at 350 bar (5,076 psi) inside an integrally cooled copper-alloy/Inconel jacket engineered to withstand reentry heating naked.",
                    inFlight: "Debuted in flight on Starship Flight Test 12 (May 2026) rated at 250 tf (550,000 lbf) operational sea-level thrust with design headroom toward 280 tf.",
                    metrics: [
                        SpaceXComponentMetric(label: "Pressure", value: "350 bar"),
                        SpaceXComponentMetric(label: "Flight Debut", value: "IFT-12 · May 2026")
                    ]
                ),
                SpaceXStageHotspot(
                    id: "r3-nozzle",
                    section: "EXPANSION",
                    label: "Shieldless regen bell",
                    subtitle: "Internalized Regenerative Cooling Nozzle",
                    specs: "Thin-walled stainless/superalloy parabolic bell actively cooled by liquid methane flowing through internal laser-welded wall channels — eliminating the heavy external engine heat shield required on Raptor 1 and 2.",
                    inFlight: "Survives hypersonic booster reentry plasma directly exposed to airflow while maintaining 350 s specific impulse and instant turnaround readiness.",
                    metrics: [
                        SpaceXComponentMetric(label: "Exit Diameter", value: "1.3 m"),
                        SpaceXComponentMetric(label: "Heat Shield", value: "None Required")
                    ]
                )
            ]
        ),
        SpaceXEngine(
            id: .raptorVac,
            name: "Raptor Vacuum (RVac)",
            shortName: "RVac",
            family: "Raptor · Vacuum FFSC",
            era: "2023 – Present · Starship Upper Stage",
            cycle: "Full-Flow Staged Combustion",
            propellants: "Subcooled CH₄ / LOX",
            vehicles: "Starship Upper Stage (3× Fixed)",
            thrust: "275 tf (2,697 kN)",
            specificImpulse: "~380 s (Vac)",
            chamberPressure: "350 bar",
            dryMass: "~1,800 kg",
            heightMeters: 4.3,
            linkedRocketID: .starship,
            engineering: SpaceXEngineeringNotes(
                summary: "A 2.3-meter actively cooled methane vacuum bell delivering ~380 s specific impulse for orbit, Moon, and Mars.",
                firstPrinciples: "Instead of a fragile radiatively cooled niobium skirt that cannot survive sea-level static fires or heavy reentry buffeting, RVac runs cryogenic methane through its full 2.3 m bell — saving launch-pad testing complexity and surviving reentry intact.",
                verticalIntegration: "Shares the exact 350-bar FFSC powerhead, preburners, and turbopumps with sea-level Raptor 3, letting one Hawthorne production line supply both booster and orbital upper-stage fleets.",
                rapidIteration: "Upgraded from bolted Raptor 2 RVac units to welded, shieldless Raptor 3 powerheads while stiffening external hoops across repeated Starship orbital reentries and belly-flop tests."
            ),
            evolution: [],
            hotspots: [
                SpaceXStageHotspot(
                    id: "rv-mount",
                    section: "FIXED MOUNT",
                    label: "Fixed thrust mount",
                    subtitle: "Non-Gimballing Upper-Stage Mount",
                    specs: "Rigidly bolted perimeter thrust mount eliminating heavy hydraulic/electric gimbal actuators; attitude steering during vacuum flight is provided by Starship's three inner gimballing sea-level Raptors.",
                    inFlight: "Saves structural mass inside Starship's crowded 9-meter aft skirt while rigidly anchoring the towering 2.3-meter expansion bell through max-Q and belly-flop reentry loads.",
                    metrics: [
                        SpaceXComponentMetric(label: "Layout", value: "3× Perimeter"),
                        SpaceXComponentMetric(label: "Gimbal", value: "Fixed (0°)")
                    ]
                ),
                SpaceXStageHotspot(
                    id: "rv-powerhead",
                    section: "POWERHEAD",
                    label: "Raptor 3 powerhead",
                    subtitle: "Common FFSC Preburners & Turbopumps",
                    specs: "Shares the identical 350-bar full-flow staged-combustion turbomachinery and internalized secondary routing of sea-level Raptor 3, dramatically simplifying mass production at SpaceX's McGregor and Hawthorne factories.",
                    inFlight: "Ignites alongside the three sea-level Raptors during hot-staging and can relight in orbit for orbital insertion, trans-Mars injection, or deorbit burns.",
                    metrics: [
                        SpaceXComponentMetric(label: "Pressure", value: "350 bar"),
                        SpaceXComponentMetric(label: "Commonality", value: "Shared Core")
                    ]
                ),
                SpaceXStageHotspot(
                    id: "rv-chamber",
                    section: "COMBUSTION",
                    label: "High-pressure throat",
                    subtitle: "350-Bar Methalox Throat & Chamber",
                    specs: "High-flux copper-liner combustion chamber feeding supersonic exhaust into the large-area-ratio vacuum expansion nozzle, delivering ~275 tf (610,000 lbf) of vacuum thrust on Raptor 3 RVac.",
                    inFlight: "Generates the majority of Starship's delta-v to reach orbital velocity (~26,500 km/h) and interplanetary escape trajectories.",
                    metrics: [
                        SpaceXComponentMetric(label: "Vac Thrust", value: "275 tf (610 klbf)"),
                        SpaceXComponentMetric(label: "Vac Isp", value: "~380 s")
                    ]
                ),
                SpaceXStageHotspot(
                    id: "rv-bell",
                    section: "VACUUM NOZZLE",
                    label: "Regen vacuum bell",
                    subtitle: "2.3 m Actively Cooled Expansion Bell",
                    specs: "Unlike radiatively cooled niobium skirts, RVac actively cools its massive ~2.3 m stainless-steel bell with circulating cryogenic methane — enabling sea-level static firing and surviving atmospheric reentry.",
                    inFlight: "High expansion ratio extracts maximum momentum in vacuum (~380 s Isp), while structural stiffening hoops resist aerodynamic buffeting during Starship's belly-flop descent.",
                    metrics: [
                        SpaceXComponentMetric(label: "Exit Diameter", value: "2.3 m"),
                        SpaceXComponentMetric(label: "Cooling", value: "Active CH₄ Regen")
                    ]
                )
            ]
        ),
        SpaceXEngine(
            id: .merlin1D,
            name: "Merlin 1D",
            shortName: "Merlin 1D",
            family: "Merlin · Kerolox Gas-Generator",
            era: "2013 – Present · Block 5 Active",
            cycle: "Gas-Generator",
            propellants: "Subcooled RP-1 / LOX",
            vehicles: "Falcon 9 (9×) · Falcon Heavy (27×)",
            thrust: "845 kN SL / 981 kN Vac",
            specificImpulse: "282 s SL / 311 s Vac",
            chamberPressure: "97–108 bar",
            dryMass: "470 kg",
            heightMeters: 2.9,
            linkedRocketID: .falcon9,
            engineering: SpaceXEngineeringNotes(
                summary: "The most flight-proven orbital booster engine in modern history — built for >180:1 thrust-to-weight and dozens of reuses.",
                firstPrinciples: "Choosing a simple gas-generator cycle with an Apollo-heritage coaxial pintle injector traded a few seconds of Isp for rock-solid combustion stability, deep throttling, and RP-1-powered hydraulic TVC with zero separate hydraulic fluid system.",
                verticalIntegration: "Machined, welded, instrumented, and hot-fired at SpaceX's Hawthorne and McGregor facilities — turning out hundreds of engines per year and servicing Block 5 cores back into flight readiness rapidly.",
                rapidIteration: "Doubled thrust and halved mass from Merlin 1A (340 kN, 760 kg, ablative) → 1C (regen cooled) → 1D Block 5 (845 kN SL, 470 kg), proving 30+ flights per booster."
            ),
            evolution: [
                SpaceXEngineEvolutionRow(id: "m1a", name: "Merlin 1A", thrust: "340 kN", pressure: "55 bar", mass: "760 kg", note: "2006 Falcon 1 debut; ablatively cooled chamber."),
                SpaceXEngineEvolutionRow(id: "m1c", name: "Merlin 1C", thrust: "420 kN", pressure: "67 bar", mass: "630 kg", note: "2008; first regeneratively cooled Merlin, powered early Falcon 9."),
                SpaceXEngineEvolutionRow(id: "m1d", name: "Merlin 1D", thrust: "845 kN SL", pressure: "97–108 bar", mass: "470 kg", note: "Block 5 reusable workhorse; >180:1 TWR, 30+ flights per booster.")
            ],
            hotspots: [
                SpaceXStageHotspot(
                    id: "m1d-tvc",
                    section: "GIMBAL & TVC",
                    label: "Gimbal & TVC actuators",
                    subtitle: "RP-1 Hydraulic Thrust Vector Control",
                    specs: "Dual hydraulic actuators powered directly by high-pressure RP-1 kerosene tapped from the main turbopump — eliminating separate hydraulic power units and fluid reservoirs.",
                    inFlight: "Steers all 9 Falcon 9 Octaweb engines through ascent and provides crisp roll/pitch control on 1–3 engines during propulsive hover-slam booster landings.",
                    metrics: [
                        SpaceXComponentMetric(label: "Actuation", value: "RP-1 Hydraulic"),
                        SpaceXComponentMetric(label: "Reusability", value: "30+ Flights")
                    ]
                ),
                SpaceXStageHotspot(
                    id: "m1d-gg",
                    section: "POWERHEAD",
                    label: "Turbopump & gas generator",
                    subtitle: "Single-Shaft Dual-Impeller Pump",
                    specs: "Fuel-rich RP-1/LOX gas generator spins a single-shaft turbopump at ~36,000 RPM, delivering 7.5 MW of shaft power to pressurize both subcooled propellants into the chamber.",
                    inFlight: "Deep-throttles down to ~40% thrust for smooth hover-slam touchdowns while TEA-TEB pyrophoric igniters support multiple supersonic in-flight restarts.",
                    metrics: [
                        SpaceXComponentMetric(label: "Dry Mass", value: "470 kg"),
                        SpaceXComponentMetric(label: "TWR", value: ">180:1")
                    ]
                ),
                SpaceXStageHotspot(
                    id: "m1d-chamber",
                    section: "COMBUSTION",
                    label: "Pintle chamber",
                    subtitle: "Apollo-Heritage Coaxial Pintle Injector",
                    specs: "Single central pintle injector sprays an annular sheet of RP-1 into an axial curtain of LOX — inherently immune to destructive combustion instability across deep throttle swings.",
                    inFlight: "Operates at 9.7–10.8 MPa (1,410–1,565 psi) with subcooled propellants, making Merlin 1D the most flight-proven orbital booster engine in modern history.",
                    metrics: [
                        SpaceXComponentMetric(label: "Pressure", value: "97–108 bar"),
                        SpaceXComponentMetric(label: "Injector", value: "Coaxial Pintle")
                    ]
                ),
                SpaceXStageHotspot(
                    id: "m1d-nozzle",
                    section: "EXPANSION",
                    label: "Regen bell & GG stub",
                    subtitle: "Regeneratively Cooled Bell + Turbine Exhaust",
                    specs: "Milled copper-alloy cooling jacket reinforced by structural external stiffening bands, paired with the iconic side gas-generator exhaust stub pipe venting soot-rich turbine gas.",
                    inFlight: "Delivers 845 kN (190,000 lbf) at sea level and 981 kN in vacuum; withstands Mach 6+ reentry back-flow during booster entry burns.",
                    metrics: [
                        SpaceXComponentMetric(label: "SL Thrust", value: "845 kN"),
                        SpaceXComponentMetric(label: "SL / Vac Isp", value: "282 / 311 s")
                    ]
                )
            ]
        ),
        SpaceXEngine(
            id: .merlinVac,
            name: "Merlin Vacuum (MVac)",
            shortName: "MVac",
            family: "Merlin · Vacuum Gas-Generator",
            era: "2010 – Present · Falcon Upper Stage",
            cycle: "Gas-Generator",
            propellants: "Subcooled RP-1 / LOX",
            vehicles: "Falcon 9 & Falcon Heavy Stage 2 (1×)",
            thrust: "981 kN (220,500 lbf)",
            specificImpulse: "348 s (Vac)",
            chamberPressure: "97–108 bar",
            dryMass: "~550 kg",
            heightMeters: 3.6,
            linkedRocketID: .falcon9,
            engineering: SpaceXEngineeringNotes(
                summary: "A cherry-orange glowing 165:1 niobium vacuum extension turning Falcon's workhorse powerhead into a 348 s orbital engine.",
                firstPrinciples: "In vacuum, gas-generator exhaust isn't just waste — routing cool fuel-rich turbine gas through a toroidal manifold film-cools the ultra-thin C-103 niobium skirt, allowing radiative heat rejection at ~1,300 °C without heavy liquid-cooling channels.",
                verticalIntegration: "Reuses the sea-level Merlin 1D turbopump, gas generator, and pintle chamber nearly unchanged, focusing unique tooling solely on the thin radiative vacuum skirt and dual TEA-TEB restart igniters.",
                rapidIteration: "Grew steadily across Falcon 9 Full Thrust and Block 5 upgrades to 981 kN vacuum thrust while proving hundreds of orbital insertions, multi-hour coasts, and deep-space injection burns."
            ),
            evolution: [],
            hotspots: [
                SpaceXStageHotspot(
                    id: "mv-mount",
                    section: "UPPER STAGE",
                    label: "Gimbal & TVC mount",
                    subtitle: "Dual-Axis Upper-Stage Gimbal",
                    specs: "Compact upper-stage thrust frame carrying pitch and yaw actuators while cold-gas nitrogen thrusters on Stage 2 handle roll control during burns and multi-hour coast phases.",
                    inFlight: "Precision gimbaling guides payloads into LEO, GTO, lunar transfer, or direct interplanetary escape orbits such as Europa Clipper and Psyche.",
                    metrics: [
                        SpaceXComponentMetric(label: "Stage", value: "Falcon Stage 2"),
                        SpaceXComponentMetric(label: "Restarts", value: "Multi-Restart")
                    ]
                ),
                SpaceXStageHotspot(
                    id: "mv-gg",
                    section: "POWERHEAD",
                    label: "Turbopump & diffuser",
                    subtitle: "Merlin 1D Powerhead + Film-Cool Manifold",
                    specs: "Identical gas-generator and turbopump assembly to sea-level Merlin 1D, routing cool fuel-rich turbine exhaust through a toroidal manifold collar around the mid-nozzle instead of a side stub.",
                    inFlight: "Injecting turbine exhaust as a protective boundary film inside the nozzle extension keeps the thin niobium alloy well below melt limits during 6+ minute burns.",
                    metrics: [
                        SpaceXComponentMetric(label: "Pressure", value: "97–108 bar"),
                        SpaceXComponentMetric(label: "Ignition", value: "Dual TEA-TEB")
                    ]
                ),
                SpaceXStageHotspot(
                    id: "mv-chamber",
                    section: "COMBUSTION",
                    label: "Regen chamber",
                    subtitle: "Cooled Upper Throat & Pintle Chamber",
                    specs: "Regeneratively cooled upper chamber and throat matching Merlin 1D's robust pintle architecture, transitioning cleanly to the bolted niobium radiation skirt below the expansion manifold.",
                    inFlight: "Throttles down smoothly late in orbital insertion to keep G-loads gentle on Crew Dragon astronauts and delicate spacecraft.",
                    metrics: [
                        SpaceXComponentMetric(label: "Vac Thrust", value: "981 kN"),
                        SpaceXComponentMetric(label: "Dry Mass", value: "~550 kg")
                    ]
                ),
                SpaceXStageHotspot(
                    id: "mv-skirt",
                    section: "VACUUM SKIRT",
                    label: "Niobium radiative bell",
                    subtitle: "165:1 Expansion Niobium-Alloy Extension",
                    specs: "Ultra-thin ~2.5 m diameter C-103 niobium-alloy skirt reinforced with slender external rings; radiates heat directly into deep space rather than relying on liquid cooling.",
                    inFlight: "Glows vivid cherry-orange (~1,300 °C) on live SpaceX webcasts while pushing vacuum specific impulse to 348 s — among the highest ever achieved by a kerolox engine.",
                    metrics: [
                        SpaceXComponentMetric(label: "Exit Diameter", value: "~2.5 m"),
                        SpaceXComponentMetric(label: "Vac Isp", value: "348 s")
                    ]
                )
            ]
        ),
        SpaceXEngine(
            id: .kestrel,
            name: "Kestrel",
            shortName: "Kestrel",
            family: "Kestrel · Historical Pressure-Fed",
            era: "2006 – 2009 · Retired (Falcon 1)",
            cycle: "Pressure-Fed (No Turbopump)",
            propellants: "RP-1 / LOX",
            vehicles: "Falcon 1 Second Stage (1×)",
            thrust: "28–31 kN (Vac)",
            specificImpulse: "317 s (Vac)",
            chamberPressure: "9.3 bar",
            dryMass: "52 kg",
            heightMeters: 1.5,
            linkedRocketID: .falcon1,
            engineering: SpaceXEngineeringNotes(
                summary: "A 52 kg pump-less upper-stage engine that carried SpaceX's first orbital payload into space in September 2008.",
                firstPrinciples: "At Falcon 1's small thrust scale, turbopumps add far more mass and failure modes than they save. Helium-pressurized tanks eliminated rotating machinery entirely, while a titanium heat exchanger warmed helium using waste chamber heat.",
                verticalIntegration: "Engineered in-house around SpaceX's signature pintle injector and a carbon-phenolic ablative liner paired with a niobium radiative skirt — teaching the team radiative nozzle craft later scaled up to MVac.",
                rapidIteration: "Refined across Falcon 1 Flights 1–5 (2006–2009), adding restartability and structural margin before retiring once Falcon 9 replaced the vehicle line."
            ),
            evolution: [],
            hotspots: [
                SpaceXStageHotspot(
                    id: "ks-feed",
                    section: "PRESSURE-FED",
                    label: "Propellant feed & valves",
                    subtitle: "Helium-Pressurized Tank-Fed Architecture",
                    specs: "Eliminated complex turbomachinery entirely: high-pressure helium pressurized the Falcon 1 Stage 2 tanks to push LOX and RP-1 directly through lightweight main propellant valves.",
                    inFlight: "A titanium heat exchanger reclaimed waste chamber heat to warm the helium pressurant, shrinking helium tank mass and boosting payload margin on Falcon 1's historic Flight 4 orbit.",
                    metrics: [
                        SpaceXComponentMetric(label: "Cycle", value: "Pressure-Fed"),
                        SpaceXComponentMetric(label: "Dry Mass", value: "52 kg")
                    ]
                ),
                SpaceXStageHotspot(
                    id: "ks-chamber",
                    section: "ABLATIVE",
                    label: "Ablative chamber",
                    subtitle: "Pintle Injector + Carbon-Phenolic Liner",
                    specs: "Used SpaceX's signature coaxial pintle injector inside an ablatively cooled combustion chamber and throat that charred gradually to carry away thermal loads at 0.93 MPa (135 psi).",
                    inFlight: "Powered Falcon 1 Flight 4 in September 2008 to make SpaceX the first privately developed liquid-fueled rocket to reach Earth orbit.",
                    metrics: [
                        SpaceXComponentMetric(label: "Pressure", value: "9.3 bar (135 psi)"),
                        SpaceXComponentMetric(label: "Cooling", value: "Ablative Throat")
                    ]
                ),
                SpaceXStageHotspot(
                    id: "ks-nozzle",
                    section: "RADIATIVE",
                    label: "Niobium vacuum nozzle",
                    subtitle: "Radiatively Cooled High-Strength Niobium",
                    specs: "High-strength niobium-alloy extension cone that radiated heat to space without liquid cooling channels, pioneering the radiative vacuum skirt technique later scaled up for Merlin Vacuum.",
                    inFlight: "Delivered 28–31 kN (6,300–6,900 lbf) of vacuum thrust at 317 s specific impulse across multi-restart orbital circularization burns.",
                    metrics: [
                        SpaceXComponentMetric(label: "Vac Thrust", value: "28–31 kN"),
                        SpaceXComponentMetric(label: "Vac Isp", value: "317 s")
                    ]
                ),
                SpaceXStageHotspot(
                    id: "ks-tvc",
                    section: "ACTUATION",
                    label: "Electromechanical TVC",
                    subtitle: "Compact Dual-Axis Gimbal Actuators",
                    specs: "Lightweight electromechanical actuators mounted on the upper stage dome gimballed the 52 kg engine in pitch and yaw while cold-gas helium thrusters managed roll.",
                    inFlight: "Provided clean attitude authority throughout the ~6-minute second-stage orbital insertion and coast phases.",
                    metrics: [
                        SpaceXComponentMetric(label: "Height", value: "1.5 m"),
                        SpaceXComponentMetric(label: "Status", value: "Retired (2009)")
                    ]
                )
            ]
        ),
        SpaceXEngine(
            id: .superDraco,
            name: "SuperDraco",
            shortName: "SuperDraco",
            family: "Draco · Hypergolic Abort Engine",
            era: "2019 – Present · Crew Dragon LAS",
            cycle: "Pressure-Fed Hypergolic",
            propellants: "NTO / MMH (Hypergolic)",
            vehicles: "Crew Dragon 2 (8× in 4 Nacelles)",
            thrust: "71 kN (16,000 lbf)",
            specificImpulse: "235 s (SL)",
            chamberPressure: "69 bar",
            dryMass: "~150 kg (est.)",
            heightMeters: 0.72,
            linkedRocketID: .dragon2,
            engineering: SpaceXEngineeringNotes(
                summary: "SpaceX's first flight-qualified 3D-printed Inconel engine — spooling to full 71 kN abort thrust in ~100 milliseconds.",
                firstPrinciples: "Launch abort cannot depend on an igniter or turbopump spin-up. Pressure-fed hypergolic NTO/MMH ignites on contact in milliseconds, and mounting eight engines inside reusable hull pods eliminates jettisoning an entire escape tower every flight.",
                verticalIntegration: "Pioneered in-house direct-metal laser sintering (DMLS) for flight rocket chambers in Hawthorne — shrinking traditional multi-month casting/brazing lead times into repeatable additive prints.",
                rapidIteration: "Originally explored for propulsive Dragon landings before NASA pivoted recovery to parachutes; SpaceX retained the fully proven abort pods, culminating in the dramatic January 2020 In-Flight Abort test."
            ),
            evolution: [],
            hotspots: [
                SpaceXStageHotspot(
                    id: "sd-valves",
                    section: "HYPERGOLIC FEED",
                    label: "Hypergolic valve manifold",
                    subtitle: "100 ms Instant-Ignition High-P Feed",
                    specs: "High-pressure helium-fed NTO oxidizer and MMH fuel valves snap open in milliseconds; because the propellants ignite spontaneously on contact, no igniter system can fail.",
                    inFlight: "Armed continuously from pad through orbit — reaching full 71 kN thrust in ~100 ms to accelerate Crew Dragon away from a booster anomaly at >4G.",
                    metrics: [
                        SpaceXComponentMetric(label: "Spool Time", value: "~100 ms"),
                        SpaceXComponentMetric(label: "Propellants", value: "NTO / MMH")
                    ]
                ),
                SpaceXStageHotspot(
                    id: "sd-chamber",
                    section: "ADDITIVE MFG",
                    label: "3D-printed Inconel chamber",
                    subtitle: "First Flight-Qualified DMLS Rocket Engine",
                    specs: "Entire combustion chamber and regenerative cooling jacket are direct-metal laser sintered (3D printed) from Inconel superalloy — drastically improving strength, ductility, and build speed.",
                    inFlight: "Operates at 6.9 MPa (1,000 psi) and deep-throttles smoothly from 100% down to 20% thrust; qualified to survive full orbital launch and splashdown environments.",
                    metrics: [
                        SpaceXComponentMetric(label: "Pressure", value: "69 bar (1,000 psi)"),
                        SpaceXComponentMetric(label: "Material", value: "DMLS Inconel")
                    ]
                ),
                SpaceXStageHotspot(
                    id: "sd-nozzle",
                    section: "EXPANSION",
                    label: "Regen canted bell",
                    subtitle: "High-Thrust Compact Escape Nozzle",
                    specs: "Short, rugged regeneratively cooled expansion bell canted outward to clear Dragon's capsule heat shield and trunk without exhaust impingement.",
                    inFlight: "Optimized for rapid sea-level to high-altitude escape impulse (235 s SL Isp, 568 kN combined across 8 engines), proven during the January 2020 In-Flight Abort test.",
                    metrics: [
                        SpaceXComponentMetric(label: "Thrust (1× / 8×)", value: "71 / 568 kN"),
                        SpaceXComponentMetric(label: "SL Isp", value: "235 s")
                    ]
                ),
                SpaceXStageHotspot(
                    id: "sd-nacelle",
                    section: "HOUSING",
                    label: "Twin abort nacelle",
                    subtitle: "Integrated Sidewall Jet-Pack Pod",
                    specs: "Aerodynamic composite/titanium pod integrated directly into Crew Dragon's outer mold line, housing two redundant SuperDraco engines per quadrant so Dragon keeps escape capability all the way to orbit.",
                    inFlight: "Eliminates the jettisonable escape tower used by Apollo and Soyuz — saving weight and allowing reuse across multiple astronaut missions.",
                    metrics: [
                        SpaceXComponentMetric(label: "Configuration", value: "4× Twin Pods"),
                        SpaceXComponentMetric(label: "Redundancy", value: "Dual-Engine")
                    ]
                )
            ]
        ),
        SpaceXEngine(
            id: .draco,
            name: "Draco",
            shortName: "Draco",
            family: "Draco · Hypergolic RCS Thruster",
            era: "2010 – Present · Dragon 1 & 2",
            cycle: "Pressure-Fed Hypergolic",
            propellants: "NTO / MMH (Hypergolic)",
            vehicles: "Dragon 1 (18×) & Dragon 2 (16× RCS)",
            thrust: "400 N (90 lbf)",
            specificImpulse: "~300 s (Vac)",
            chamberPressure: "~10 bar",
            dryMass: "~4 kg (est.)",
            heightMeters: 0.38,
            linkedRocketID: .dragon2,
            engineering: SpaceXEngineeringNotes(
                summary: "Precision 400 N hypergolic thrusters executing thousands of millisecond pulses for autonomous ISS docking and deorbit.",
                firstPrinciples: "Sharing Dragon's storable NTO/MMH hypergolic tanks keeps propellants liquid without cryogenic boil-off across 210-day orbital stays while delivering ~300 s vacuum Isp for both fine attitude pulses and major orbital burns.",
                verticalIntegration: "Built, valve-matched, and vacuum-tested in-house at SpaceX alongside Dragon's autonomous LiDAR/thermal guidance software and dual-seat pulse-modulated solenoid valves.",
                rapidIteration: "Continuously flown since Dragon 1 (2010), accumulating tens of thousands of orbital restarts across cargo resupply, NASA Commercial Crew, and free-flying private missions."
            ),
            evolution: [],
            hotspots: [
                SpaceXStageHotspot(
                    id: "dr-valves",
                    section: "PRECISION FLOW",
                    label: "Dual solenoid valves",
                    subtitle: "Millisecond Pulse-Modulated Valves",
                    specs: "Fast-acting dual-seat solenoid valves meter tiny hypergolic propellant pulses with repeatable millisecond precision for delicate orbital docking maneuvers.",
                    inFlight: "Executes thousands of microscopic attitude and translation pulses during autonomous ISS rendezvous, soft capture, and orbital phasing.",
                    metrics: [
                        SpaceXComponentMetric(label: "Thrust", value: "400 N (90 lbf)"),
                        SpaceXComponentMetric(label: "Count (Dragon 2)", value: "16× Thrusters")
                    ]
                ),
                SpaceXStageHotspot(
                    id: "dr-chamber",
                    section: "HYPERGOLIC",
                    label: "Reaction chamber",
                    subtitle: "Refractory Hypergolic Thrust Chamber",
                    specs: "Compact pressure-fed refractory-alloy chamber burning storable NTO/MMH on contact — sharing Dragon's main hypergolic propellant tanks for long-duration 210-day orbital stays.",
                    inFlight: "Fires in coordinated bursts for both orbital raising/phasing burns and the critical deorbit burn that guides Dragon safely to splashdown.",
                    metrics: [
                        SpaceXComponentMetric(label: "Propellants", value: "NTO / MMH"),
                        SpaceXComponentMetric(label: "Orbit Stay", value: "Up to 210 days")
                    ]
                ),
                SpaceXStageHotspot(
                    id: "dr-nozzle",
                    section: "VACUUM RCS",
                    label: "Radiative vacuum cone",
                    subtitle: "High-Expansion Space Maneuvering Bell",
                    specs: "Slim radiatively cooled refractory-metal bell recessed flush into Dragon's service bays and forward nosecone ring to protect it from launch and reentry aero heating.",
                    inFlight: "Delivers ~300 s vacuum specific impulse for efficient orbital attitude control, ISS approach braking, and reentry orientation trim.",
                    metrics: [
                        SpaceXComponentMetric(label: "Vac Isp", value: "~300 s"),
                        SpaceXComponentMetric(label: "Length", value: "~0.38 m")
                    ]
                )
            ]
        ),
        SpaceXEngine(
            id: .methoxRCS,
            name: "Methox RCS",
            shortName: "Methox RCS",
            family: "Starship · Gaseous Methalox RCS",
            era: "2024 – Present · Starship & HLS",
            cycle: "Autogenous Gas-Fed Hot-Gas",
            propellants: "Gaseous CH₄ / O₂",
            vehicles: "Starship · Lunar HLS Maneuvering",
            thrust: "Up to ~100 kN class (HLS)",
            specificImpulse: "~300–320 s (est.)",
            chamberPressure: "~6–20 bar",
            dryMass: "Modular pod",
            heightMeters: 0.85,
            linkedRocketID: .starshipMars,
            engineering: SpaceXEngineeringNotes(
                summary: "Hot-gas methalox thrusters turning Starship's tank ullage into high-thrust RCS and regolith-safe Lunar HLS landing engines.",
                firstPrinciples: "Eliminates separate toxic hypergolic tanks and heavy cold-gas nitrogen bottles by tapping warm gaseous CH₄ and O₂ directly from Starship's autogenously pressurized main tanks — unifying every propellant system for Earth, Moon, and Mars ISRU.",
                verticalIntegration: "Spark-torch igniters, gas-gas mixing combustors, and angled mid-body nozzle pods are co-designed with Starship's header tanks and HLS lunar-lander architecture inside one vehicle team.",
                rapidIteration: "Scaled from early Starship cold-gas tests toward high-authority hot-gas RCS and the ~100 kN ring of upper-mounted HLS thrusters that keep lunar ejecta clear during Artemis touchdowns."
            ),
            evolution: [],
            hotspots: [
                SpaceXStageHotspot(
                    id: "mr-manifold",
                    section: "ULLAGE FEED",
                    label: "Autogenous gas manifold",
                    subtitle: "Gaseous CH₄ / O₂ Ullage Tap",
                    specs: "Draws warm gaseous methane and gaseous oxygen directly from Starship's autogenously pressurized main tanks — eliminating separate toxic hypergolic tanks or heavy cold-gas nitrogen bottles.",
                    inFlight: "Unifies the entire Starship vehicle on a single non-toxic methalox propellant architecture suitable for rapid turnaround and lunar/Martian ISRU refueling.",
                    metrics: [
                        SpaceXComponentMetric(label: "Propellants", value: "Gaseous CH₄ / O₂"),
                        SpaceXComponentMetric(label: "Feed", value: "Autogenous Ullage")
                    ]
                ),
                SpaceXStageHotspot(
                    id: "mr-igniter",
                    section: "HOT-GAS",
                    label: "Spark igniter & chamber",
                    subtitle: "Torch-Ignited Methalox Combustor",
                    specs: "Integrated electric spark-torch igniter lights gaseous methalox reliably in vacuum, delivering dramatically higher specific impulse and thrust density than cold-gas thrusters.",
                    inFlight: "Provides crisp orbital docking, propellant-settling ullage burns, and high-authority pitch/roll trim in space where aerodynamic flaps have zero airflow.",
                    metrics: [
                        SpaceXComponentMetric(label: "Est. Vac Isp", value: "~300–320 s"),
                        SpaceXComponentMetric(label: "Ignition", value: "Spark Torch")
                    ]
                ),
                SpaceXStageHotspot(
                    id: "mr-nozzles",
                    section: "THRUSTER POD",
                    label: "HLS hot-gas thruster pod",
                    subtitle: "High-Mounted Lunar Terminal Nozzles",
                    specs: "Ring of high-mounted angled methalox thruster nozzles positioned high on Starship HLS's mid-body to fire cleanly above lunar regolith during terminal touchdown.",
                    inFlight: "Prevents lunar dust and rock ejecta from blasting the spacecraft during Artemis Moon landings while maintaining redundant attitude control.",
                    metrics: [
                        SpaceXComponentMetric(label: "HLS Class", value: "Up to ~100 kN"),
                        SpaceXComponentMetric(label: "Role", value: "RCS & Lunar Landing")
                    ]
                )
            ]
        )
    ]

    private static let byID: [SpaceXEngineID: SpaceXEngine] = Dictionary(uniqueKeysWithValues: engines.map { ($0.id, $0) })

    public static func engine(id: SpaceXEngineID) -> SpaceXEngine {
        byID[id] ?? engines[0]
    }
}
