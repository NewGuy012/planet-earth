import Foundation
import AppKit
import SceneKit
import simd
import AtlasCore

// MARK: - Live Flight Scene Container & Per-Frame Updater

@MainActor
final class BuiltFlightScene {
    let vehicle: SpaceXFlightVehicle
    let scene: SCNScene

    // Dynamic vehicle nodes
    let boosterNode: SCNNode
    let upperStageNode: SCNNode?
    let leftBoosterNode: SCNNode?
    let rightBoosterNode: SCNNode?
    let fairingLeftNode: SCNNode?
    let fairingRightNode: SCNNode?
    let payloadNode: SCNNode?

    // Articulated sub-assemblies
    let gridFinHinges: [SCNNode]
    let landingLegHinges: [SCNNode]
    let marsLegRigs: [(hinge: SCNNode, leg: SCNNode)]
    let leftSideLegHinges: [SCNNode]
    let rightSideLegHinges: [SCNNode]
    let fwdFlapHinges: [(node: SCNNode, side: Float)]
    let aftFlapHinges: [(node: SCNNode, side: Float)]
    let chopstickLeftArm: SCNNode?
    let chopstickRightArm: SCNNode?

    // FX Rigs & Particles
    let boosterPlume: PlumeEffectRig
    let upperPlume: PlumeEffectRig?
    let leftBoosterPlume: PlumeEffectRig?
    let rightBoosterPlume: PlumeEffectRig?
    let reentryPlasma: PlasmaEffectRig
    let leftPlasma: PlasmaEffectRig?
    let rightPlasma: PlasmaEffectRig?
    let machConeNode: SCNNode?
    let machConeMaterial: SCNMaterial?
    let padSteamSystem: SCNParticleSystem?
    let rcsSystems: [SCNParticleSystem]
    let dustSystems: [SCNParticleSystem]

    // Heated materials (copied per ship so Rocket Fleet stays untouched)
    let heatShieldMaterials: [SCNMaterial]

    // Environment
    let groundGroup: SCNNode
    let groundFadeMaterials: [SCNMaterial]
    let planetDomeGroup: SCNNode
    let planetLimbMat: SCNMaterial
    let sunLight: SCNLight
    let ambientLight: SCNLight

    init(
        vehicle: SpaceXFlightVehicle,
        scene: SCNScene,
        boosterNode: SCNNode,
        upperStageNode: SCNNode? = nil,
        leftBoosterNode: SCNNode? = nil,
        rightBoosterNode: SCNNode? = nil,
        fairingLeftNode: SCNNode? = nil,
        fairingRightNode: SCNNode? = nil,
        payloadNode: SCNNode? = nil,
        gridFinHinges: [SCNNode] = [],
        landingLegHinges: [SCNNode] = [],
        marsLegRigs: [(SCNNode, SCNNode)] = [],
        leftSideLegHinges: [SCNNode] = [],
        rightSideLegHinges: [SCNNode] = [],
        fwdFlapHinges: [(SCNNode, Float)] = [],
        aftFlapHinges: [(SCNNode, Float)] = [],
        chopstickLeftArm: SCNNode? = nil,
        chopstickRightArm: SCNNode? = nil,
        boosterPlume: PlumeEffectRig,
        upperPlume: PlumeEffectRig? = nil,
        leftBoosterPlume: PlumeEffectRig? = nil,
        rightBoosterPlume: PlumeEffectRig? = nil,
        reentryPlasma: PlasmaEffectRig,
        leftPlasma: PlasmaEffectRig? = nil,
        rightPlasma: PlasmaEffectRig? = nil,
        machConeNode: SCNNode? = nil,
        machConeMaterial: SCNMaterial? = nil,
        padSteamSystem: SCNParticleSystem? = nil,
        rcsSystems: [SCNParticleSystem] = [],
        dustSystems: [SCNParticleSystem] = [],
        heatShieldMaterials: [SCNMaterial] = [],
        groundGroup: SCNNode,
        groundFadeMaterials: [SCNMaterial],
        planetDomeGroup: SCNNode,
        planetLimbMat: SCNMaterial,
        sunLight: SCNLight,
        ambientLight: SCNLight
    ) {
        self.vehicle = vehicle
        self.scene = scene
        self.boosterNode = boosterNode
        self.upperStageNode = upperStageNode
        self.leftBoosterNode = leftBoosterNode
        self.rightBoosterNode = rightBoosterNode
        self.fairingLeftNode = fairingLeftNode
        self.fairingRightNode = fairingRightNode
        self.payloadNode = payloadNode
        self.gridFinHinges = gridFinHinges
        self.landingLegHinges = landingLegHinges
        self.marsLegRigs = marsLegRigs
        self.leftSideLegHinges = leftSideLegHinges
        self.rightSideLegHinges = rightSideLegHinges
        self.fwdFlapHinges = fwdFlapHinges
        self.aftFlapHinges = aftFlapHinges
        self.chopstickLeftArm = chopstickLeftArm
        self.chopstickRightArm = chopstickRightArm
        self.boosterPlume = boosterPlume
        self.upperPlume = upperPlume
        self.leftBoosterPlume = leftBoosterPlume
        self.rightBoosterPlume = rightBoosterPlume
        self.reentryPlasma = reentryPlasma
        self.leftPlasma = leftPlasma
        self.rightPlasma = rightPlasma
        self.machConeNode = machConeNode
        self.machConeMaterial = machConeMaterial
        self.padSteamSystem = padSteamSystem
        self.rcsSystems = rcsSystems
        self.dustSystems = dustSystems
        self.heatShieldMaterials = heatShieldMaterials
        self.groundGroup = groundGroup
        self.groundFadeMaterials = groundFadeMaterials
        self.planetDomeGroup = planetDomeGroup
        self.planetLimbMat = planetLimbMat
        self.sunLight = sunLight
        self.ambientLight = ambientLight
    }

    func apply(state: SpaceXFlightState, elapsed: Double) {
        // Primary booster / Mars ship
        boosterNode.isHidden = !state.booster.visible
        boosterNode.simdPosition = state.booster.position
        boosterNode.eulerAngles = SCNVector3(state.booster.euler.x, state.booster.euler.y, state.booster.euler.z)

        if let u = upperStageNode {
            u.isHidden = !state.upperStage.visible
            u.simdPosition = state.upperStage.position
            u.eulerAngles = SCNVector3(state.upperStage.euler.x, state.upperStage.euler.y, state.upperStage.euler.z)
        }
        if let l = leftBoosterNode {
            l.isHidden = !state.leftBooster.visible
            l.simdPosition = state.leftBooster.position
            l.eulerAngles = SCNVector3(state.leftBooster.euler.x, state.leftBooster.euler.y, state.leftBooster.euler.z)
        }
        if let r = rightBoosterNode {
            r.isHidden = !state.rightBooster.visible
            r.simdPosition = state.rightBooster.position
            r.eulerAngles = SCNVector3(state.rightBooster.euler.x, state.rightBooster.euler.y, state.rightBooster.euler.z)
        }
        if let fl = fairingLeftNode {
            fl.isHidden = !state.fairingLeft.visible
            fl.simdPosition = state.fairingLeft.position
            fl.eulerAngles = SCNVector3(state.fairingLeft.euler.x, state.fairingLeft.euler.y, state.fairingLeft.euler.z)
        }
        if let fr = fairingRightNode {
            fr.isHidden = !state.fairingRight.visible
            fr.simdPosition = state.fairingRight.position
            fr.eulerAngles = SCNVector3(state.fairingRight.euler.x, state.fairingRight.euler.y, state.fairingRight.euler.z)
        }
        if let p = payloadNode {
            p.isHidden = !state.payload.visible
            p.simdPosition = state.payload.position
            p.eulerAngles = SCNVector3(state.payload.euler.x, state.payload.euler.y, state.payload.euler.z)
        }

        // Articulations: Grid fins unfold from flush (+π/2 folded flat) to horizontal steering angle (0.0)
        let finAngle = (1.0 - state.gridFinDeploy) * (Float.pi * 0.48)
        for h in gridFinHinges {
            h.eulerAngles.x = CGFloat(finAngle)
        }

        // Falcon landing legs fold UP flush (0.04 rad) and swing DOWN & OUT to 2.02 rad (~116°)
        let falconLegAngle = CGFloat(0.04 + state.landingLegDeploy * 1.98)
        for h in landingLegHinges { h.eulerAngles.x = falconLegAngle }
        for h in leftSideLegHinges { h.eulerAngles.x = falconLegAngle }
        for h in rightSideLegHinges { h.eulerAngles.x = falconLegAngle }

        // Mars legs stow flush inside the aft skirt, then telescope down and pivot radially OUTWARD (-X)
        let legT = max(0, min(1, state.landingLegDeploy))
        for (hinge, leg) in marsLegRigs {
            let extend = min(1.0, legT * 1.35)
            let swingOut = max(0.0, (legT - 0.15) / 0.85)
            leg.scale = SCNVector3(1.0, CGFloat(0.48 + extend * 0.52), 1.0)
            leg.position = SCNVector3(0, CGFloat(-0.10 - extend * 0.60), 0)
            hinge.eulerAngles.x = CGFloat(-swingOut * 0.52)
        }

        // Starship Mars forward & aft belly-flop body flaps
        for (hinge, side) in fwdFlapHinges {
            hinge.eulerAngles.y = CGFloat(side * state.fwdFlapDeflect * 0.58)
        }
        for (hinge, side) in aftFlapHinges {
            hinge.eulerAngles.y = CGFloat(side * state.aftFlapDeflect * 0.52)
        }

        // Mechazilla articulating chopsticks swing open (0.56 rad) -> close snugly (0.04 rad)
        if let cL = chopstickLeftArm, let cR = chopstickRightArm {
            let spread = CGFloat(0.52 * (1.0 - state.chopstickClose) + 0.04)
            cL.eulerAngles.y = spread
            cR.eulerAngles.y = -spread
        }

        // Engine plume FX (scales dynamically with ring mode & altitude vacuum)
        let ringScale: Float = switch state.boosterEngineRingMode {
        case .off: 0.0
        case .all: 1.0
        case .innerMid: 0.72
        case .center: 0.48
        }
        let sideScale: Float = state.stage1ActiveEngines <= 2 ? 0.52 : (state.stage1ActiveEngines <= 6 ? 0.74 : 0.94)
        boosterPlume.update(throttle: state.boosterThrottle, vacuum: state.atmosphereFraction, lengthScale: ringScale, time: elapsed)
        upperPlume?.update(throttle: state.upperStageThrottle, vacuum: max(0.55, state.atmosphereFraction), lengthScale: 1.15, time: elapsed)
        leftBoosterPlume?.update(throttle: state.sideBoosterThrottle, vacuum: state.atmosphereFraction, lengthScale: sideScale, time: elapsed)
        rightBoosterPlume?.update(throttle: state.sideBoosterThrottle, vacuum: state.atmosphereFraction, lengthScale: sideScale, time: elapsed)

        // Reentry plasma bow-shock & ceramic heat shield incandescent glow
        reentryPlasma.update(intensity: state.reentryPlasma, heatBias: state.heatShieldGlow, time: elapsed)
        leftPlasma?.update(intensity: state.reentryPlasma, time: elapsed)
        rightPlasma?.update(intensity: state.reentryPlasma, time: elapsed)

        if !heatShieldMaterials.isEmpty {
            let g = CGFloat(state.heatShieldGlow)
            let emit = g > 0.02
                ? NSColor(calibratedRed: g * 1.15, green: g * 0.34, blue: g * 0.08, alpha: 1.0)
                : NSColor.black
            for m in heatShieldMaterials { m.emission.contents = emit }
        }

        // Feathered transonic Max-Q condensation collar
        if let mc = machConeNode {
            let show = state.machCone > 0.05
            mc.isHidden = !show
            if show {
                machConeMaterial?.setValue(NSNumber(value: state.machCone), forKey: "u_intensity")
                let pulse = Float(0.96 + 0.05 * sin(elapsed * 22.0))
                mc.scale = SCNVector3(pulse, 1.0, pulse)
            }
        }

        // Particle systems (ground-hugging pad deluge steam, nitrogen RCS jets, landing dust)
        padSteamSystem?.birthRate = state.padSteam > 0.03 ? CGFloat(state.padSteam * 72.0) : 0
        for rcs in rcsSystems {
            rcs.birthRate = state.rcsIntensity > 0.05 ? CGFloat(state.rcsIntensity * 65.0) : 0
        }
        for ds in dustSystems {
            ds.birthRate = state.landingDust > 0.04 ? CGFloat(state.landingDust * 62.0) : 0
        }

        // Altitude-reactive ground fade & curved orbital planet limb
        let groundAlpha = max(0, min(1, state.groundPadOpacity))
        groundGroup.isHidden = groundAlpha < 0.02
        for gm in groundFadeMaterials {
            gm.setValue(NSNumber(value: groundAlpha), forKey: "u_opacity")
        }

        planetDomeGroup.isHidden = state.planetHorizonReveal < 0.02
        planetDomeGroup.opacity = CGFloat(state.planetHorizonReveal)
        planetLimbMat.setValue(NSNumber(value: state.planetHorizonReveal), forKey: "u_intensity")

        // Subtle shift in sunlight warmth/ambient fill from dense atmosphere to crisp vacuum contrast
        let atmo = CGFloat(state.atmosphereFraction)
        ambientLight.intensity = vehicle.isMarsEDL ? (160 + (1 - atmo) * 80) : (260 - atmo * 120)
        sunLight.intensity = vehicle.isMarsEDL ? 1150 : (1120 + atmo * 340)
    }
}

// MARK: - Live Flight 3D Scene Builder (Reusing Upgraded SpaceX PBR Primitives)

@MainActor
enum SpaceXFlightSceneBuilder {
    private static var concreteTextureCache: [String: NSImage] = [:]
    private static var arcadiaTextureCache: NSImage?
    private static var planetTextureCache: [String: NSImage] = [:]

    static func buildScene(for vehicle: SpaceXFlightVehicle, repository: AtlasRepository?) -> BuiltFlightScene {
        let scene = SCNScene()
        let mats = SpaceXMaterialLibrary.shared
        scene.background.contents = NSColor.clear
        scene.lightingEnvironment.contents = mats.studioEnvironment
        scene.lightingEnvironment.intensity = vehicle.isMarsEDL ? 1.05 : 1.25

        // Key sunlight + cool planetary rim + ambient fill
        let sun = SCNLight()
        sun.type = .directional
        sun.intensity = 1200
        sun.color = vehicle.isMarsEDL
            ? NSColor(calibratedRed: 1.0, green: 0.90, blue: 0.80, alpha: 1)
            : NSColor(calibratedRed: 1.0, green: 0.98, blue: 0.95, alpha: 1)
        let sunNode = SCNNode()
        sunNode.light = sun
        sunNode.position = SCNVector3(14, 18, 22)
        sunNode.look(at: SCNVector3Zero)
        scene.rootNode.addChildNode(sunNode)

        let rim = SCNLight()
        rim.type = .directional
        rim.intensity = 720
        rim.color = vehicle.isMarsEDL
            ? NSColor(calibratedRed: 0.95, green: 0.65, blue: 0.48, alpha: 1)
            : NSColor(calibratedRed: 0.68, green: 0.84, blue: 1.0, alpha: 1)
        let rimNode = SCNNode()
        rimNode.light = rim
        rimNode.position = SCNVector3(-16, 10, -14)
        rimNode.look(at: SCNVector3Zero)
        scene.rootNode.addChildNode(rimNode)

        let amb = SCNLight()
        amb.type = .ambient
        amb.intensity = 220
        amb.color = vehicle.isMarsEDL
            ? NSColor(calibratedRed: 0.78, green: 0.58, blue: 0.48, alpha: 1)
            : NSColor(calibratedRed: 0.66, green: 0.78, blue: 0.94, alpha: 1)
        let ambNode = SCNNode()
        ambNode.light = amb
        scene.rootNode.addChildNode(ambNode)

        // Distant curved orbital planet limb dome (Earth or Mars)
        let (planetDomeGroup, planetLimbMat) = buildPlanetHorizonDome(isMars: vehicle.isMarsEDL, repository: repository)
        scene.rootNode.addChildNode(planetDomeGroup)

        switch vehicle {
        case .starship:
            return buildStarshipFlight(scene: scene, mats: mats, groundParent: planetDomeGroup, planetLimbMat: planetLimbMat, sun: sun, amb: amb)
        case .falcon9:
            return buildFalcon9Flight(scene: scene, mats: mats, groundParent: planetDomeGroup, planetLimbMat: planetLimbMat, sun: sun, amb: amb)
        case .falconHeavy:
            return buildFalconHeavyFlight(scene: scene, mats: mats, groundParent: planetDomeGroup, planetLimbMat: planetLimbMat, sun: sun, amb: amb)
        case .starshipMars:
            return buildStarshipMarsFlight(scene: scene, mats: mats, groundParent: planetDomeGroup, planetLimbMat: planetLimbMat, sun: sun, amb: amb)
        }
    }

    // MARK: - 1. Starship & Super Heavy + Starbase Pad A & Mechazilla Tower

    private static func buildStarshipFlight(
        scene: SCNScene,
        mats: SpaceXMaterialLibrary,
        groundParent: SCNNode,
        planetLimbMat: SCNMaterial,
        sun: SCNLight,
        amb: SCNLight
    ) -> BuiltFlightScene {
        let r: Float = 0.38

        // Single Starbase Pad A complex: OLM + Mechazilla Catch Tower (true RTLS!)
        let groundGroup = SCNNode()
        var groundFadeMats: [SCNMaterial] = []
        let padAX = SpaceXFlightSimulator.starshipPadAX

        let (padAGround, padAFade) = makeConcreteApron(width: 16, depth: 14, label: "PAD A", isLZ: false)
        padAGround.position = SCNVector3(padAX, 0, 0)
        groundGroup.addChildNode(padAGround)
        groundFadeMats.append(padAFade)

        let olm = makeStarbaseOLMNode(mountY: SpaceXFlightSimulator.starshipMountBaseY, mats: mats)
        olm.position = SCNVector3(padAX, 0, 0)
        groundGroup.addChildNode(olm)

        let (towerNode, leftArm, rightArm) = makeMechazillaTowerNode(catchArmsY: SpaceXFlightSimulator.starshipCatchArmsY, mats: mats)
        towerNode.position = SCNVector3(padAX - 1.78, 0, 0)
        groundGroup.addChildNode(towerNode)
        scene.rootNode.addChildNode(groundGroup)

        // Pad deluge steam hugging the flame trench + subtle catch spray
        let steamPS = SpaceXFlightFX.makePadSteamSystem(scale: 1.15)
        let steamNode = SCNNode()
        steamNode.position = SCNVector3(padAX, 0.14, 0)
        steamNode.addParticleSystem(steamPS)
        groundGroup.addChildNode(steamNode)

        let catchDustPS = SpaceXFlightFX.makeMarsDustSystem(isEarthConcrete: true)
        let catchDustNode = SCNNode()
        catchDustNode.position = SCNVector3(padAX, 0.15, 0)
        catchDustNode.addParticleSystem(catchDustPS)
        groundGroup.addChildNode(catchDustNode)

        // Super Heavy Booster (CoM shifted +2.25 from stack)
        let boosterNode = SCNNode()
        let bTank = SpaceXRocketSceneBuilder.makeRingedBarrelNode(radius: r, height: 4.72, rings: 8, material: mats.stainlessSteel)
        bTank.position = SCNVector3(0, 0.31, 0)
        boosterNode.addChildNode(bTank)
        // Side aerodynamic chines
        for sx in [-1, 1] as [Float] {
            let chine = SCNNode(geometry: SCNBox(width: 0.075, height: 4.55, length: 0.06, chamferRadius: 0.015))
            chine.geometry?.materials = [mats.carbonComposite]
            chine.position = SCNVector3(sx * (r + 0.02), 0.31, 0)
            boosterNode.addChildNode(chine)
        }
        // Vented stainless hot-stage interstage ring
        let hs = SpaceXRocketSceneBuilder.makeHotStageRingNode(radius: r * 1.01, height: 0.34, strutPairs: 14)
        hs.position = SCNVector3(0, 2.87, 0)
        boosterNode.addChildNode(hs)
        // 4 fixed steel waffle grid fins
        for i in 0..<4 {
            let a = Float(i) * (Float.pi * 0.5) + Float.pi * 0.25
            let fin = SpaceXRocketSceneBuilder.makeGridFinNode(width: 0.36, height: 0.32, depth: 0.065, cellsX: 6, cellsY: 5, material: mats.titaniumGrid)
            fin.position = SCNVector3(cos(a) * (r + 0.18), 2.47, sin(a) * (r + 0.18))
            fin.eulerAngles = SCNVector3(Float.pi * 0.5, -a, 0)
            boosterNode.addChildNode(fin)
        }
        // 33-Raptor cluster
        let eng = SpaceXRocketSceneBuilder.makeRaptorCluster33Node(radius: r * 0.98)
        eng.position = SCNVector3(0, -2.15, 0)
        boosterNode.addChildNode(eng)

        let boosterPlume = SpaceXFlightFX.makePlumeRig(radius: r * 1.15, length: 7.4, isMethalox: true)
        boosterPlume.root.position = SCNVector3(0, -2.25, 0)
        boosterNode.addChildNode(boosterPlume.root)

        let reentryPlasma = SpaceXFlightFX.makeAftEntryPlasmaRig(radius: r * 1.08)
        reentryPlasma.root.position = SCNVector3(0, -2.05, 0)
        boosterNode.addChildNode(reentryPlasma.root)

        let rcsSystems = attachRCSPair(to: boosterNode, radius: r, y: 2.30)
        scene.rootNode.addChildNode(boosterNode)

        // Starship Upper Stage (CoM shifted -2.40 from stack)
        let shipNode = SCNNode()
        let shipTank = SpaceXRocketSceneBuilder.makeRingedBarrelNode(radius: r, height: 2.24, rings: 5, material: mats.stainlessSteel)
        shipTank.position = SCNVector3(0, -0.42, 0)
        shipNode.addChildNode(shipTank)
        let nose = SCNNode(geometry: SpaceXRocketSceneBuilder.makeOgiveGeometry(radius: r, height: 1.50, segments: 24, radialSegments: 40, material: mats.stainlessSteel))
        nose.position = SCNVector3(0, 0.70, 0)
        shipNode.addChildNode(nose)
        let tps = SCNNode(geometry: SpaceXRocketSceneBuilder.makeCurvedShellGeometry(radius: r + 0.022, height: 2.24, startAngle: Float.pi * 0.04, endAngle: Float.pi * 0.96, radialSegments: 20, material: mats.heatShieldTiles))
        tps.position = SCNVector3(0, -0.42, 0)
        shipNode.addChildNode(tps)
        // Windward ceramic TPS tiles extending all the way up the ogive nosecone
        let noseTPS = SCNNode(geometry: SpaceXRocketSceneBuilder.makeOgiveShellGeometry(radius: r + 0.018, height: 1.49, startAngle: Float.pi * 0.04, endAngle: Float.pi * 0.96, segments: 20, radialSegments: 22, material: mats.heatShieldTiles))
        noseTPS.position = SCNVector3(0, 0.70, 0)
        shipNode.addChildNode(noseTPS)
        for side in [-1, 1] as [Float] {
            let fwd = SpaceXRocketSceneBuilder.makeBodyFlapNode(width: 0.40, height: 0.72, thickness: 0.055, isForward: true, side: side)
            fwd.position = SCNVector3(side * r * 0.74, 1.34, 0)
            shipNode.addChildNode(fwd)
            let aft = SpaceXRocketSceneBuilder.makeBodyFlapNode(width: 0.56, height: 1.15, thickness: 0.070, isForward: false, side: side)
            aft.position = SCNVector3(side * r * 0.98, -1.06, 0)
            shipNode.addChildNode(aft)
        }
        // 3 RVac + 3 SL Raptors
        for i in 0..<3 {
            let a = Float(i) * (Float.pi * 2 / 3) + Float.pi / 6
            let bell = SpaceXRocketSceneBuilder.makeEngineBellNode(throatR: 0.048, exitR: 0.135, height: 0.34, outerMat: mats.niobiumVac, innerMat: mats.raptorInner)
            bell.position = SCNVector3(cos(a) * 0.20, -1.60, sin(a) * 0.20)
            shipNode.addChildNode(bell)
            let slA = a + Float.pi / 3
            let sl = SpaceXRocketSceneBuilder.makeEngineBellNode(throatR: 0.036, exitR: 0.082, height: 0.25, outerMat: mats.raptorBell, innerMat: mats.raptorInner)
            sl.position = SCNVector3(cos(slA) * 0.085, -1.57, sin(slA) * 0.085)
            shipNode.addChildNode(sl)
        }
        let shipPlume = SpaceXFlightFX.makePlumeRig(radius: r * 0.95, length: 5.4, isMethalox: true)
        shipPlume.root.position = SCNVector3(0, -1.72, 0)
        shipNode.addChildNode(shipPlume.root)

        let (machCone, machMat) = makeMachVaporCone(radius: r * 2.25, height: 1.45)
        machCone.position = SCNVector3(0, 0.85, 0)
        shipNode.addChildNode(machCone)
        scene.rootNode.addChildNode(shipNode)

        return BuiltFlightScene(
            vehicle: .starship,
            scene: scene,
            boosterNode: boosterNode,
            upperStageNode: shipNode,
            chopstickLeftArm: leftArm,
            chopstickRightArm: rightArm,
            boosterPlume: boosterPlume,
            upperPlume: shipPlume,
            reentryPlasma: reentryPlasma,
            machConeNode: machCone,
            machConeMaterial: machMat,
            padSteamSystem: steamPS,
            rcsSystems: rcsSystems,
            dustSystems: [catchDustPS],
            groundGroup: groundGroup,
            groundFadeMaterials: groundFadeMats,
            planetDomeGroup: groundParent,
            planetLimbMat: planetLimbMat,
            sunLight: sun,
            ambientLight: amb
        )
    }

    // MARK: - 2. Falcon 9 Block 5 (LC-39A + Clamshell Fairing + LZ-1)

    private static func buildFalcon9Flight(
        scene: SCNScene,
        mats: SpaceXMaterialLibrary,
        groundParent: SCNNode,
        planetLimbMat: SCNMaterial,
        sun: SCNLight,
        amb: SCNLight
    ) -> BuiltFlightScene {
        let coreR: Float = 0.25
        let fairingR: Float = 0.35

        let groundGroup = SCNNode()
        var groundFadeMats: [SCNMaterial] = []

        let (padGround, padFade) = makeConcreteApron(width: 12, depth: 10, label: "LC-39A", isLZ: false)
        padGround.position = SCNVector3(SpaceXFlightSimulator.earthLaunchX, 0, 0)
        groundGroup.addChildNode(padGround)
        groundFadeMats.append(padFade)
        let mount = makeFalconPadMountNode(mats: mats)
        mount.position = SCNVector3(SpaceXFlightSimulator.earthLaunchX, 0, 0)
        groundGroup.addChildNode(mount)

        let (lz1Ground, lz1Fade) = makeConcreteApron(width: 12, depth: 10, label: "LZ-1", isLZ: true)
        lz1Ground.position = SCNVector3(SpaceXFlightSimulator.earthCatchX, 0, 0)
        groundGroup.addChildNode(lz1Ground)
        groundFadeMats.append(lz1Fade)

        let steamPS = SpaceXFlightFX.makePadSteamSystem(scale: 1.0)
        let steamNode = SCNNode()
        steamNode.position = SCNVector3(SpaceXFlightSimulator.earthLaunchX, 0.2, 0)
        steamNode.addParticleSystem(steamPS)
        groundGroup.addChildNode(steamNode)

        let dustPS = SpaceXFlightFX.makeMarsDustSystem(isEarthConcrete: true)
        let dustNode = SCNNode()
        dustNode.position = SCNVector3(SpaceXFlightSimulator.earthCatchX, 0.15, 0)
        dustNode.addParticleSystem(dustPS)
        groundGroup.addChildNode(dustNode)
        scene.rootNode.addChildNode(groundGroup)

        let (boosterNode, finHinges, legHinges, boosterPlume, plasma, rcs) = makeArticulatedFalconBooster(coreR: coreR, isSideBooster: false, mats: mats)
        scene.rootNode.addChildNode(boosterNode)

        let upper = makeFalconUpperStageAndFairings(
            scene: scene,
            coreR: coreR,
            fairingR: fairingR,
            s2Height: 1.32,
            mvacThroatR: 0.06,
            mvacExitR: 0.20,
            mvacHeight: 0.56,
            mvacY: -0.68,
            plumeR: 0.24,
            plumeY: -0.96,
            fairingHeight: 1.72,
            includeSolarPanels: true,
            machRadius: 1.4,
            machHeight: 1.15,
            machY: 0.65,
            mats: mats
        )

        return BuiltFlightScene(
            vehicle: .falcon9,
            scene: scene,
            boosterNode: boosterNode,
            upperStageNode: upper.s2Node,
            fairingLeftNode: upper.fairL,
            fairingRightNode: upper.fairR,
            payloadNode: upper.payload,
            gridFinHinges: finHinges,
            landingLegHinges: legHinges,
            boosterPlume: boosterPlume,
            upperPlume: upper.s2Plume,
            reentryPlasma: plasma,
            machConeNode: upper.machCone,
            machConeMaterial: upper.machMat,
            padSteamSystem: steamPS,
            rcsSystems: rcs,
            dustSystems: [dustPS],
            groundGroup: groundGroup,
            groundFadeMaterials: groundFadeMats,
            planetDomeGroup: groundParent,
            planetLimbMat: planetLimbMat,
            sunLight: sun,
            ambientLight: amb
        )
    }

    // MARK: - 3. Falcon Heavy (Triple-Core Liftoff + Dual LZ-1 / LZ-2 RTLS)

    private static func buildFalconHeavyFlight(
        scene: SCNScene,
        mats: SpaceXMaterialLibrary,
        groundParent: SCNNode,
        planetLimbMat: SCNMaterial,
        sun: SCNLight,
        amb: SCNLight
    ) -> BuiltFlightScene {
        let coreR: Float = 0.24
        let fairingR: Float = 0.34

        let groundGroup = SCNNode()
        var groundFadeMats: [SCNMaterial] = []

        let (padGround, padFade) = makeConcreteApron(width: 13, depth: 11, label: "LC-39A", isLZ: false)
        padGround.position = SCNVector3(SpaceXFlightSimulator.earthLaunchX, 0, 0)
        groundGroup.addChildNode(padGround)
        groundFadeMats.append(padFade)
        let mount = makeFalconPadMountNode(mats: mats, widthScale: 1.8)
        mount.position = SCNVector3(SpaceXFlightSimulator.earthLaunchX, 0, 0)
        groundGroup.addChildNode(mount)

        let (lz1, f1) = makeConcreteApron(width: 9, depth: 8, label: "LZ-1", isLZ: true)
        lz1.position = SCNVector3(SpaceXFlightSimulator.falconHeavyLZ1.x, 0, SpaceXFlightSimulator.falconHeavyLZ1.z)
        let (lz2, f2) = makeConcreteApron(width: 9, depth: 8, label: "LZ-2", isLZ: true)
        lz2.position = SCNVector3(SpaceXFlightSimulator.falconHeavyLZ2.x, 0, SpaceXFlightSimulator.falconHeavyLZ2.z)
        groundGroup.addChildNode(lz1)
        groundGroup.addChildNode(lz2)
        groundFadeMats.append(contentsOf: [f1, f2])

        let steamPS = SpaceXFlightFX.makePadSteamSystem(scale: 1.45)
        let steamNode = SCNNode()
        steamNode.position = SCNVector3(SpaceXFlightSimulator.earthLaunchX, 0.25, 0)
        steamNode.addParticleSystem(steamPS)
        groundGroup.addChildNode(steamNode)

        var dustSystems: [SCNParticleSystem] = []
        for padPos in [SpaceXFlightSimulator.falconHeavyLZ1, SpaceXFlightSimulator.falconHeavyLZ2] {
            let dp = SpaceXFlightFX.makeMarsDustSystem(isEarthConcrete: true)
            let dn = SCNNode()
            dn.position = SCNVector3(padPos.x, 0.15, padPos.z)
            dn.addParticleSystem(dp)
            groundGroup.addChildNode(dn)
            dustSystems.append(dp)
        }
        scene.rootNode.addChildNode(groundGroup)

        // Center Core (no legs deployed during flight profile)
        let (centerNode, centerFins, _, centerPlume, centerPlasma, _) = makeArticulatedFalconBooster(coreR: coreR, isSideBooster: false, mats: mats)
        scene.rootNode.addChildNode(centerNode)

        // Twin Independent Side Boosters with aero nosecones, grid fins, legs, plumes, plasma & RCS
        let (leftNode, leftFins, leftLegs, leftPlume, leftPlasma, leftRCS) = makeArticulatedFalconBooster(coreR: coreR, isSideBooster: true, mats: mats)
        let (rightNode, rightFins, rightLegs, rightPlume, rightPlasma, rightRCS) = makeArticulatedFalconBooster(coreR: coreR, isSideBooster: true, mats: mats)
        scene.rootNode.addChildNode(leftNode)
        scene.rootNode.addChildNode(rightNode)

        let upper = makeFalconUpperStageAndFairings(
            scene: scene,
            coreR: coreR,
            fairingR: fairingR,
            s2Height: 1.28,
            mvacThroatR: 0.058,
            mvacExitR: 0.19,
            mvacHeight: 0.54,
            mvacY: -0.66,
            plumeR: 0.23,
            plumeY: -0.94,
            fairingHeight: 1.66,
            includeSolarPanels: false,
            machRadius: 1.85,
            machHeight: 1.25,
            machY: 0.72,
            mats: mats
        )

        return BuiltFlightScene(
            vehicle: .falconHeavy,
            scene: scene,
            boosterNode: centerNode,
            upperStageNode: upper.s2Node,
            leftBoosterNode: leftNode,
            rightBoosterNode: rightNode,
            fairingLeftNode: upper.fairL,
            fairingRightNode: upper.fairR,
            payloadNode: upper.payload,
            gridFinHinges: centerFins + leftFins + rightFins,
            leftSideLegHinges: leftLegs,
            rightSideLegHinges: rightLegs,
            boosterPlume: centerPlume,
            upperPlume: upper.s2Plume,
            leftBoosterPlume: leftPlume,
            rightBoosterPlume: rightPlume,
            reentryPlasma: centerPlasma,
            leftPlasma: leftPlasma,
            rightPlasma: rightPlasma,
            machConeNode: upper.machCone,
            machConeMaterial: upper.machMat,
            padSteamSystem: steamPS,
            rcsSystems: leftRCS + rightRCS,
            dustSystems: dustSystems,
            groundGroup: groundGroup,
            groundFadeMaterials: groundFadeMats,
            planetDomeGroup: groundParent,
            planetLimbMat: planetLimbMat,
            sunLight: sun,
            ambientLight: amb
        )
    }

    // MARK: - 4. Starship Mars EDL (Pure "7 Minutes of Terror" — Glowing TPS, Outward Legs & Arcadia Planitia)

    private static func buildStarshipMarsFlight(
        scene: SCNScene,
        mats: SpaceXMaterialLibrary,
        groundParent: SCNNode,
        planetLimbMat: SCNMaterial,
        sun: SCNLight,
        amb: SCNLight
    ) -> BuiltFlightScene {
        let r: Float = 0.56
        let padX: Float = 8.5

        // Feathered Arcadia Planitia terrain island with craters, basalt boulders & beacon ring
        let (terrainNode, terrainFadeMat) = makeArcadiaPlanitiaTerrain()
        terrainNode.position = SCNVector3(padX, 0, 0)
        let dustPS = SpaceXFlightFX.makeMarsDustSystem(isEarthConcrete: false)
        let dustNode = SCNNode()
        dustNode.position = SCNVector3(padX, 0.15, 0)
        dustNode.addParticleSystem(dustPS)
        let groundGroup = SCNNode()
        groundGroup.addChildNode(terrainNode)
        groundGroup.addChildNode(dustNode)
        scene.rootNode.addChildNode(groundGroup)

        // Build Hero Mars Starship with copied TPS material for dynamic incandescent glow across belly + nose
        let glowingTPS = mats.heatShieldTiles.copy() as! SCNMaterial
        let shipNode = SCNNode()

        // Stainless steel body + ogive nose
        let tank = SpaceXRocketSceneBuilder.makeRingedBarrelNode(radius: r, height: 3.20, rings: 6, material: mats.stainlessSteel)
        tank.position = SCNVector3(0, -0.60, 0)
        shipNode.addChildNode(tank)
        let nose = SCNNode(geometry: SpaceXRocketSceneBuilder.makeOgiveGeometry(radius: r, height: 2.25, segments: 24, radialSegments: 40, material: mats.stainlessSteel))
        nose.position = SCNVector3(0, 1.00, 0)
        shipNode.addChildNode(nose)

        // Panoramic crew observation windows on the LEEWARD (-Z) side so stainless top faces viewer/sky in belly-flop
        for rowIdx in 0..<2 {
            let yPos: Float = (rowIdx == 0 ? 1.94 : 1.68)
            let localR = r * (rowIdx == 0 ? 0.78 : 0.90)
            let count = rowIdx == 0 ? 5 : 7
            for k in 0..<count {
                let frac = Float(k) / Float(max(1, count - 1)) - 0.5
                let a = frac * 0.85
                let win = SCNNode(geometry: SCNBox(width: 0.085, height: 0.14, length: 0.03, chamferRadius: 0.01))
                win.geometry?.materials = [mats.cabinWindow]
                win.position = SCNVector3(sin(a) * localR, yPos, -cos(a) * localR)
                win.eulerAngles = SCNVector3(rowIdx == 0 ? 0.24 : 0.14, Float.pi - a, 0)
                shipNode.addChildNode(win)
            }
        }

        // Windward hexagonal ceramic TPS heat shield on +Z side (faces DOWN toward Mars during belly-flop)
        let tpsMain = SCNNode(geometry: SpaceXRocketSceneBuilder.makeCurvedShellGeometry(
            radius: r + 0.028, height: 3.24,
            startAngle: Float.pi * 0.04, endAngle: Float.pi * 0.96,
            radialSegments: 24, material: glowingTPS
        ))
        tpsMain.position = SCNVector3(0, -0.60, 0)
        shipNode.addChildNode(tpsMain)

        // Nose windward heat shield cap matching the exact stainless tangent-ogive curve
        let tpsNose = SCNNode(geometry: SpaceXRocketSceneBuilder.makeOgiveShellGeometry(
            radius: r + 0.026,
            height: 2.25,
            startAngle: Float.pi * 0.06,
            endAngle: Float.pi * 0.94,
            segments: 24,
            radialSegments: 22,
            material: glowingTPS
        ))
        tpsNose.position = SCNVector3(0, 1.00, 0)
        shipNode.addChildNode(tpsNose)

        // Articulated forward & aft belly-flop body flaps
        var fwdHinges: [(SCNNode, Float)] = []
        var aftHinges: [(SCNNode, Float)] = []
        for side in [-1, 1] as [Float] {
            let fHinge = SCNNode()
            fHinge.position = SCNVector3(side * r * 0.78, 1.90, 0)
            let fFlap = SpaceXRocketSceneBuilder.makeBodyFlapNode(width: 0.56, height: 1.02, thickness: 0.075, isForward: true, side: side)
            fHinge.addChildNode(fFlap)
            shipNode.addChildNode(fHinge)
            fwdHinges.append((fHinge, side))

            let aHinge = SCNNode()
            aHinge.position = SCNVector3(side * r * 0.98, -1.52, 0)
            let aFlap = SpaceXRocketSceneBuilder.makeBodyFlapNode(width: 0.78, height: 1.65, thickness: 0.095, isForward: false, side: side)
            aHinge.addChildNode(aFlap)
            shipNode.addChildNode(aHinge)
            aftHinges.append((aHinge, side))
        }

        // 6 telescoping crush-core Mars landing legs — stowed flush inside aft skirt, swinging radially OUTWARD (-X) on deploy
        var marsLegRigs: [(SCNNode, SCNNode)] = []
        for i in 0..<6 {
            let a = Float(i) * (Float.pi * 2 / 6)
            let hinge = SCNNode()
            hinge.position = SCNVector3(cos(a) * (r + 0.015), -1.78, sin(a) * (r + 0.015))
            hinge.eulerAngles = SCNVector3(0, -a + Float.pi * 0.5, 0)
            let leg = SpaceXRocketSceneBuilder.makeLandingLegNode(length: 1.40, width: 0.13)
            leg.position = SCNVector3(0, -0.10, 0)
            leg.scale = SCNVector3(1.0, 0.48, 1.0)
            hinge.addChildNode(leg)
            shipNode.addChildNode(hinge)
            marsLegRigs.append((hinge, leg))
        }

        // 3 RVac + 3 SL Raptors
        for i in 0..<3 {
            let a = Float(i) * (Float.pi * 2 / 3) + Float.pi / 6
            let rvac = SpaceXRocketSceneBuilder.makeEngineBellNode(throatR: 0.072, exitR: 0.20, height: 0.50, outerMat: mats.niobiumVac, innerMat: mats.raptorInner)
            rvac.position = SCNVector3(cos(a) * 0.30, -2.55, sin(a) * 0.30)
            shipNode.addChildNode(rvac)
            let slA = a + Float.pi / 3
            let sl = SpaceXRocketSceneBuilder.makeEngineBellNode(throatR: 0.052, exitR: 0.12, height: 0.36, outerMat: mats.raptorBell, innerMat: mats.raptorInner)
            sl.position = SCNVector3(cos(slA) * 0.13, -2.50, sin(slA) * 0.13)
            shipNode.addChildNode(sl)
        }

        let plume = SpaceXFlightFX.makePlumeRig(radius: r * 0.92, length: 6.2, isMethalox: true)
        plume.root.position = SCNVector3(0, -2.78, 0)
        shipNode.addChildNode(plume.root)

        // Full windward plasma bow-shock sheath aligned over BOTH belly AND nose ceramic heat shield
        let bellyPlasma = SpaceXFlightFX.makeBellyPlasmaRig(radius: r, height: 3.30, noseHeight: 2.28, noseY: 1.60)
        bellyPlasma.root.position = SCNVector3(0, -0.60, 0)
        shipNode.addChildNode(bellyPlasma.root)

        let rcsSystems = attachRCSPair(to: shipNode, radius: r, y: 1.50)
        scene.rootNode.addChildNode(shipNode)

        return BuiltFlightScene(
            vehicle: .starshipMars,
            scene: scene,
            boosterNode: shipNode,
            marsLegRigs: marsLegRigs,
            fwdFlapHinges: fwdHinges,
            aftFlapHinges: aftHinges,
            boosterPlume: plume,
            reentryPlasma: bellyPlasma,
            rcsSystems: rcsSystems,
            dustSystems: [dustPS],
            heatShieldMaterials: [glowingTPS],
            groundGroup: groundGroup,
            groundFadeMaterials: [terrainFadeMat],
            planetDomeGroup: groundParent,
            planetLimbMat: planetLimbMat,
            sunLight: sun,
            ambientLight: amb
        )
    }

    // MARK: - Reusable Articulated Falcon Booster & Upper Stage

    private static func makeFalconUpperStageAndFairings(
        scene: SCNScene,
        coreR: Float,
        fairingR: Float,
        s2Height: Float,
        mvacThroatR: Float,
        mvacExitR: Float,
        mvacHeight: Float,
        mvacY: Float,
        plumeR: Float,
        plumeY: Float,
        fairingHeight: Float,
        includeSolarPanels: Bool,
        machRadius: Float,
        machHeight: Float,
        machY: Float,
        mats: SpaceXMaterialLibrary
    ) -> (s2Node: SCNNode, s2Plume: PlumeEffectRig, fairL: SCNNode, fairR: SCNNode, payload: SCNNode, machCone: SCNNode, machMat: SCNMaterial) {
        let s2Node = SCNNode()
        let s2Tank = SpaceXRocketSceneBuilder.makeRingedBarrelNode(radius: coreR, height: s2Height, rings: 2, material: mats.falconWhite)
        s2Tank.position = SCNVector3(0, 0.22, 0)
        let mvac = SpaceXRocketSceneBuilder.makeEngineBellNode(throatR: mvacThroatR, exitR: mvacExitR, height: mvacHeight, outerMat: mats.niobiumVac, innerMat: mats.raptorInner)
        mvac.position = SCNVector3(0, mvacY, 0)
        s2Node.addChildNode(s2Tank)
        s2Node.addChildNode(mvac)
        let s2Plume = SpaceXFlightFX.makePlumeRig(radius: plumeR, length: 4.8, isMethalox: false)
        s2Plume.root.position = SCNVector3(0, plumeY, 0)
        s2Node.addChildNode(s2Plume.root)
        scene.rootNode.addChildNode(s2Node)

        let halfY = -fairingHeight * 0.5
        let leftHalf = SCNNode(geometry: SpaceXRocketSceneBuilder.makeFairingHalfGeometry(coreR: coreR, maxR: fairingR, height: fairingHeight, startAngle: Float.pi * 0.5, endAngle: Float.pi * 1.5, material: mats.fairingWhite))
        leftHalf.position = SCNVector3(0, halfY, 0)
        let fairL = SCNNode()
        fairL.addChildNode(leftHalf)

        let rightHalf = SCNNode(geometry: SpaceXRocketSceneBuilder.makeFairingHalfGeometry(coreR: coreR, maxR: fairingR, height: fairingHeight, startAngle: -Float.pi * 0.5, endAngle: Float.pi * 0.5, material: mats.fairingWhite))
        rightHalf.position = SCNVector3(0, halfY, 0)
        let fairR = SCNNode()
        fairR.addChildNode(rightHalf)

        let payload = SCNNode()
        let satBus = SCNNode(geometry: SCNBox(width: includeSolarPanels ? 0.24 : 0.22, height: includeSolarPanels ? 0.44 : 0.42, length: includeSolarPanels ? 0.24 : 0.22, chamferRadius: 0.02))
        satBus.geometry?.materials = [mats.dockingAccent]
        payload.addChildNode(satBus)
        if includeSolarPanels {
            for sx in [-0.28, 0.28] as [Float] {
                let panel = SCNNode(geometry: SCNBox(width: 0.30, height: 0.18, length: 0.02, chamferRadius: 0.005))
                panel.geometry?.materials = [mats.solarPanel]
                panel.position = SCNVector3(sx, 0.04, 0)
                payload.addChildNode(panel)
            }
        }
        scene.rootNode.addChildNode(fairL)
        scene.rootNode.addChildNode(fairR)
        scene.rootNode.addChildNode(payload)

        let (machCone, machMat) = makeMachVaporCone(radius: machRadius, height: machHeight)
        machCone.position = SCNVector3(0, machY, 0)
        s2Node.addChildNode(machCone)
        return (s2Node, s2Plume, fairL, fairR, payload, machCone, machMat)
    }

    private static func makeArticulatedFalconBooster(
        coreR: Float,
        isSideBooster: Bool,
        mats: SpaceXMaterialLibrary
    ) -> (SCNNode, [SCNNode], [SCNNode], PlumeEffectRig, PlasmaEffectRig, [SCNParticleSystem]) {
        let root = SCNNode()
        let tank = SpaceXRocketSceneBuilder.makeRingedBarrelNode(radius: coreR, height: 4.50, rings: 5, material: mats.falconWhite)
        root.addChildNode(tank)

        if isSideBooster {
            let nose = SCNNode(geometry: SpaceXRocketSceneBuilder.makeOgiveGeometry(radius: coreR, height: 0.72, segments: 16, radialSegments: 28, material: mats.fairingWhite))
            nose.position = SCNVector3(0, 2.25, 0)
            let collar = SCNNode(geometry: SCNCylinder(radius: CGFloat(coreR * 1.02), height: 0.34))
            collar.geometry?.materials = [mats.carbonComposite]
            collar.position = SCNVector3(0, 2.04, 0)
            root.addChildNode(nose)
            root.addChildNode(collar)
        } else {
            let inter = SCNNode(geometry: SCNCylinder(radius: CGFloat(coreR * 1.01), height: 0.76))
            inter.geometry?.materials = [mats.carbonComposite]
            inter.position = SCNVector3(0, 2.63, 0)
            root.addChildNode(inter)
        }

        // 4 hinged forged titanium grid fins
        var finHinges: [SCNNode] = []
        let finY: Float = isSideBooster ? 1.88 : 2.45
        for i in 0..<4 {
            let a = Float(i) * (Float.pi * 0.5) + Float.pi * 0.25
            let hinge = SCNNode()
            hinge.position = SCNVector3(cos(a) * (coreR + 0.03), finY, sin(a) * (coreR + 0.03))
            hinge.eulerAngles = SCNVector3(0, -a + Float.pi * 0.5, 0)
            let fin = SpaceXRocketSceneBuilder.makeGridFinNode(width: 0.24, height: 0.30, depth: 0.045, cellsX: 5, cellsY: 5, material: mats.titaniumGrid)
            fin.position = SCNVector3(0, -0.15, 0.14)
            fin.eulerAngles = SCNVector3(Float.pi * 0.5, 0, 0)
            hinge.addChildNode(fin)
            root.addChildNode(hinge)
            finHinges.append(hinge)
        }

        // 4 hinged carbon-honeycomb landing legs folded flush UP (+Y) -> swing DOWN & OUT to 2.02 rad!
        var legHinges: [SCNNode] = []
        for i in 0..<4 {
            let a = Float(i) * (Float.pi * 0.5) + Float.pi * 0.25
            let hinge = SCNNode()
            hinge.position = SCNVector3(cos(a) * (coreR + 0.03), -2.18, sin(a) * (coreR + 0.03))
            hinge.eulerAngles = SCNVector3(0, -a + Float.pi * 0.5, 0)
            let leg = SpaceXRocketSceneBuilder.makeLandingLegNode(length: 1.18, width: 0.13)
            // Leg pivot sits at bottom (-0.59) -> offset up +0.59 so foot sits at bottom when swung down
            leg.position = SCNVector3(0, 0.59, 0)
            leg.eulerAngles = SCNVector3(0, 0, Float.pi)
            hinge.addChildNode(leg)
            root.addChildNode(hinge)
            legHinges.append(hinge)
        }

        let octaweb = SpaceXRocketSceneBuilder.makeOctaweb9Node(radius: coreR * 1.02)
        octaweb.position = SCNVector3(0, -2.42, 0)
        root.addChildNode(octaweb)

        let plume = SpaceXFlightFX.makePlumeRig(radius: coreR * 1.12, length: 6.4, isMethalox: false)
        plume.root.position = SCNVector3(0, -2.50, 0)
        root.addChildNode(plume.root)

        let plasma = SpaceXFlightFX.makeAftEntryPlasmaRig(radius: coreR * 1.12)
        plasma.root.position = SCNVector3(0, -2.28, 0)
        root.addChildNode(plasma.root)

        let rcs = attachRCSPair(to: root, radius: coreR, y: finY + 0.18)
        return (root, finHinges, legHinges, plume, plasma, rcs)
    }

    // MARK: - 3D Environment Set Pieces (Starbase, Mechazilla, Pads, Mars, Planet Limb)

    private static func makeStarbaseOLMNode(mountY: Float, mats: SpaceXMaterialLibrary) -> SCNNode {
        let root = SCNNode()
        let ring = SCNNode(geometry: SCNTube(innerRadius: 0.52, outerRadius: 0.88, height: 0.34))
        ring.geometry?.materials = [mats.stainlessBrushedDark]
        ring.position = SCNVector3(0, mountY - 0.17, 0)
        root.addChildNode(ring)

        for i in 0..<6 {
            let a = Float(i) * (Float.pi * 2 / 6)
            let leg = SCNNode(geometry: SCNCylinder(radius: 0.14, height: CGFloat(mountY)))
            leg.geometry?.materials = [mats.titaniumGrid]
            leg.position = SCNVector3(cos(a) * 0.72, mountY * 0.5, sin(a) * 0.72)
            root.addChildNode(leg)
        }
        return root
    }

    /// Detailed steel-lattice Mechazilla catch tower with articulating chopstick catch arms.
    private static func makeMechazillaTowerNode(catchArmsY: Float, mats: SpaceXMaterialLibrary) -> (SCNNode, SCNNode, SCNNode) {
        let tower = SCNNode()
        let height: Float = 10.6
        let halfW: Float = 0.56
        let steel = mats.titaniumGrid

        // 4 main vertical corner columns
        let corners: [(Float, Float)] = [(-halfW, -halfW), (halfW, -halfW), (-halfW, halfW), (halfW, halfW)]
        for (cx, cz) in corners {
            let col = SCNNode(geometry: SCNCylinder(radius: 0.085, height: CGFloat(height)))
            col.geometry?.materials = [steel]
            col.position = SCNVector3(cx, height * 0.5, cz)
            tower.addChildNode(col)
        }

        // Cross-braced lattice bays all the way up
        let bays = 8
        let bayH = height / Float(bays)
        for b in 0..<bays {
            let y0 = Float(b) * bayH
            let y1 = y0 + bayH
            let ringPairs: [(Int, Int)] = [(0, 1), (1, 3), (3, 2), (2, 0)]
            for (i, j) in ringPairs {
                let a = SIMD3<Float>(corners[i].0, y0, corners[i].1)
                let c = SIMD3<Float>(corners[j].0, y0, corners[j].1)
                let d = SIMD3<Float>(corners[j].0, y1, corners[j].1)
                let e = SIMD3<Float>(corners[i].0, y1, corners[i].1)
                tower.addChildNode(SpaceXRocketSceneBuilder.makeStrutNode(from: a, to: c, radius: 0.032, material: steel))
                tower.addChildNode(SpaceXRocketSceneBuilder.makeStrutNode(from: a, to: d, radius: 0.025, material: steel))
                tower.addChildNode(SpaceXRocketSceneBuilder.makeStrutNode(from: c, to: e, radius: 0.025, material: steel))
            }
        }

        // Carriage collar riding at catch height + two articulating chopstick arms pointing along +X
        let carriage = SCNNode(geometry: SCNBox(width: 1.32, height: 0.62, length: 1.48, chamferRadius: 0.04))
        carriage.geometry?.materials = [mats.stainlessBrushedDark]
        carriage.position = SCNVector3(0.08, catchArmsY, 0)
        tower.addChildNode(carriage)

        let armLen: Float = 2.22
        func makeArm(zSign: Float) -> SCNNode {
            let hinge = SCNNode()
            hinge.position = SCNVector3(0.62, catchArmsY, zSign * 0.56)
            let beam = SCNNode(geometry: SCNBox(width: CGFloat(armLen), height: 0.24, length: 0.16, chamferRadius: 0.03))
            beam.geometry?.materials = [mats.stainlessBrushedDark]
            beam.position = SCNVector3(armLen * 0.5, 0, 0)
            let rail = SCNNode(geometry: SCNBox(width: CGFloat(armLen * 0.85), height: 0.08, length: 0.08, chamferRadius: 0.02))
            rail.geometry?.materials = [mats.dockingAccent]
            rail.position = SCNVector3(armLen * 0.55, 0.14, -zSign * 0.07)
            hinge.addChildNode(beam)
            hinge.addChildNode(rail)
            return hinge
        }

        let leftArm = makeArm(zSign: -1)
        let rightArm = makeArm(zSign: 1)
        tower.addChildNode(leftArm)
        tower.addChildNode(rightArm)

        return (tower, leftArm, rightArm)
    }

    private static func makeFalconPadMountNode(mats: SpaceXMaterialLibrary, widthScale: Float = 1.0) -> SCNNode {
        let node = SCNNode()
        let base = SCNNode(geometry: SCNBox(width: CGFloat(1.35 * widthScale), height: 0.36, length: 1.35, chamferRadius: 0.04))
        base.geometry?.materials = [mats.stainlessBrushedDark]
        base.position = SCNVector3(0, 0.18, 0)
        node.addChildNode(base)
        // Strongback tower behind pad
        let back = SCNNode(geometry: SCNBox(width: 0.32, height: 5.2, length: 0.28, chamferRadius: 0.03))
        back.geometry?.materials = [mats.titaniumGrid]
        back.position = SCNVector3(-0.75 * widthScale, 2.6, -0.78)
        back.eulerAngles = SCNVector3(0, 0, 0.05)
        node.addChildNode(back)
        return node
    }

    private static func makeConcreteApron(width: CGFloat, depth: CGFloat, label: String, isLZ: Bool) -> (SCNNode, SCNMaterial) {
        let cacheKey = "\(label)|\(isLZ)"
        let tex: NSImage
        if let cached = concreteTextureCache[cacheKey] {
            tex = cached
        } else {
            let generated = SpaceXMaterialLibrary.drawImage(width: 512, height: 512) { ctx, size in
                ctx.setFillColor(CGColor(red: 0.16, green: 0.17, blue: 0.20, alpha: 1))
                ctx.fill(CGRect(origin: .zero, size: size))
                // Subtle concrete grid
                ctx.setStrokeColor(CGColor(red: 0.30, green: 0.33, blue: 0.38, alpha: 0.25))
                ctx.setLineWidth(1.5)
                for p in stride(from: CGFloat(0), through: size.width, by: 64) {
                    ctx.move(to: CGPoint(x: p, y: 0)); ctx.addLine(to: CGPoint(x: p, y: size.height))
                    ctx.move(to: CGPoint(x: 0, y: p)); ctx.addLine(to: CGPoint(x: size.width, y: p))
                }
                ctx.strokePath()

                if isLZ {
                    let c = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
                    ctx.setStrokeColor(CGColor(red: 0.88, green: 0.90, blue: 0.94, alpha: 0.82))
                    ctx.setLineWidth(10)
                    ctx.strokeEllipse(in: CGRect(x: c.x - 110, y: c.y - 110, width: 220, height: 220))
                    ctx.setLineWidth(6)
                    ctx.strokeEllipse(in: CGRect(x: c.x - 140, y: c.y - 140, width: 280, height: 280))
                    // Iconic SpaceX X
                    ctx.setStrokeColor(CGColor(red: 0.92, green: 0.94, blue: 0.98, alpha: 0.90))
                    ctx.setLineWidth(14)
                    ctx.move(to: CGPoint(x: c.x - 56, y: c.y - 56)); ctx.addLine(to: CGPoint(x: c.x + 56, y: c.y + 56))
                    ctx.move(to: CGPoint(x: c.x - 56, y: c.y + 56)); ctx.addLine(to: CGPoint(x: c.x + 56, y: c.y - 56))
                    ctx.strokePath()
                } else {
                    let c = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
                    ctx.setStrokeColor(CGColor(red: 0.50, green: 0.72, blue: 1.0, alpha: 0.45))
                    ctx.setLineWidth(4)
                    ctx.strokeEllipse(in: CGRect(x: c.x - 95, y: c.y - 95, width: 190, height: 190))
                }

                let attrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.monospacedSystemFont(ofSize: 34, weight: .bold),
                    .foregroundColor: NSColor.white.withAlphaComponent(0.45)
                ]
                let ns = label as NSString
                let sz = ns.size(withAttributes: attrs)
                ns.draw(at: CGPoint(x: (size.width - sz.width) * 0.5, y: 42), withAttributes: attrs)
            }
            concreteTextureCache[cacheKey] = generated
            tex = generated
        }
        let mat = SpaceXFlightFX.makeFeatheredGroundMaterial(diffuse: tex, fadeInner: 0.44, fadeOuter: 0.95, roughness: 0.88)
        let plane = SCNPlane(width: width, height: depth)
        plane.materials = [mat]
        let node = SCNNode(geometry: plane)
        node.eulerAngles = SCNVector3(-Float.pi * 0.5, 0, 0)
        return (node, mat)
    }

    private static func makeArcadiaPlanitiaTerrain() -> (SCNNode, SCNMaterial) {
        let tex: NSImage
        if let cached = arcadiaTextureCache {
            tex = cached
        } else {
            let generated = SpaceXMaterialLibrary.drawImage(width: 1024, height: 1024) { ctx, size in
                let cs = CGColorSpaceCreateDeviceRGB()
                let colors: [CGColor] = [
                    CGColor(red: 0.62, green: 0.30, blue: 0.18, alpha: 1),
                    CGColor(red: 0.48, green: 0.22, blue: 0.14, alpha: 1),
                    CGColor(red: 0.34, green: 0.16, blue: 0.11, alpha: 1)
                ]
                if let g = CGGradient(colorsSpace: cs, colors: colors as CFArray, locations: [0, 0.55, 1]) {
                    let c = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
                    ctx.drawRadialGradient(g, startCenter: c, startRadius: 20, endCenter: c, endRadius: size.width * 0.52, options: [])
                }
                // Subtle craters and regolith streaks
                for i in 0..<24 {
                    let cx = CGFloat((i * 197 + 120) % 860) + 80
                    let cy = CGFloat((i * 311 + 140) % 860) + 80
                    let cr = CGFloat(14 + (i * 19) % 44)
                    ctx.setStrokeColor(CGColor(red: 0.72, green: 0.40, blue: 0.26, alpha: 0.32))
                    ctx.setLineWidth(4)
                    ctx.strokeEllipse(in: CGRect(x: cx - cr, y: cy - cr, width: cr * 2, height: cr * 2))
                    ctx.setFillColor(CGColor(red: 0.22, green: 0.10, blue: 0.08, alpha: 0.26))
                    ctx.fillEllipse(in: CGRect(x: cx - cr * 0.86, y: cy - cr * 0.86, width: cr * 1.72, height: cr * 1.72))
                }
                // Landing beacon ring
                let c = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
                ctx.setStrokeColor(CGColor(red: 0.96, green: 0.76, blue: 0.52, alpha: 0.65))
                ctx.setLineWidth(6)
                ctx.setLineDash(phase: 0, lengths: [22, 16])
                ctx.strokeEllipse(in: CGRect(x: c.x - 135, y: c.y - 135, width: 270, height: 270))
            }
            arcadiaTextureCache = generated
            tex = generated
        }
        let mat = SpaceXFlightFX.makeFeatheredGroundMaterial(diffuse: tex, fadeInner: 0.38, fadeOuter: 0.94, roughness: 0.95)
        let plane = SCNPlane(width: 18, height: 18)
        plane.materials = [mat]
        let root = SCNNode()
        let ground = SCNNode(geometry: plane)
        ground.eulerAngles = SCNVector3(-Float.pi * 0.5, 0, 0)
        root.addChildNode(ground)

        // Scattered low-poly Martian basalt boulders outside the touchdown apron
        let rockMat = SpaceXMaterialLibrary.pbrMaterial(diffuse: NSColor(calibratedRed: 0.32, green: 0.16, blue: 0.12, alpha: 1), metalness: 0.05, roughness: 0.92, doubleSided: false)
        for i in 0..<14 {
            let a = Float(i) * 0.45 + 0.2
            let dist: Float = 2.8 + Float((i * 17) % 10) * 0.38
            let s = 0.12 + Float((i * 11) % 7) * 0.045
            let rock = SCNNode(geometry: SCNBox(width: CGFloat(s * 1.4), height: CGFloat(s * 0.8), length: CGFloat(s * 1.1), chamferRadius: CGFloat(s * 0.32)))
            rock.geometry?.materials = [rockMat]
            rock.position = SCNVector3(cos(a) * dist, s * 0.28, sin(a) * dist)
            rock.eulerAngles = SCNVector3(Float(i) * 0.2, Float(i) * 1.1, 0)
            root.addChildNode(rock)
        }

        return (root, mat)
    }

    /// Distant textured Earth or Mars curved limb sphere with atmospheric Fresnel rim glow.
    private static func buildPlanetHorizonDome(isMars: Bool, repository: AtlasRepository?) -> (SCNNode, SCNMaterial) {
        let group = SCNNode()
        let radius: CGFloat = 58.0
        let sphere = SCNSphere(radius: radius)
        sphere.segmentCount = 64
        let texName = isMars ? "mars_day" : "earth_day"
        let cachedPlanet: NSImage? = {
            if let img = planetTextureCache[texName] { return img }
            guard let url = repository?.textureURL(named: texName), let img = NSImage(contentsOf: url) else { return nil }
            planetTextureCache[texName] = img
            return img
        }()
        let diffuse: Any = cachedPlanet
            ?? (isMars ? NSColor(calibratedRed: 0.62, green: 0.28, blue: 0.16, alpha: 1) : NSColor(calibratedRed: 0.10, green: 0.28, blue: 0.56, alpha: 1))
        let planetMat = SpaceXMaterialLibrary.pbrMaterial(diffuse: diffuse, metalness: 0.0, roughness: 0.9, doubleSided: false)
        sphere.materials = [planetMat]
        let planetNode = SCNNode(geometry: sphere)
        planetNode.position = SCNVector3(0, -64.0, -34.0)
        planetNode.eulerAngles = SCNVector3(0.35, -1.2, 0.12)
        group.addChildNode(planetNode)

        // Glowing atmospheric limb halo
        let halo = SCNSphere(radius: radius * 1.032)
        halo.segmentCount = 64
        let limbMat = SCNMaterial()
        limbMat.lightingModel = .constant
        limbMat.blendMode = .add
        limbMat.writesToDepthBuffer = false
        limbMat.shaderModifiers = [.fragment: SpaceXFlightFX.planetLimbFragmentShader]
        let limbColor = isMars ? SCNVector3(0.95, 0.48, 0.24) : SCNVector3(0.28, 0.62, 1.0)
        limbMat.setValue(NSValue(scnVector3: limbColor), forKey: "u_limbColor")
        limbMat.setValue(NSNumber(value: 0.0), forKey: "u_intensity")
        halo.materials = [limbMat]
        let haloNode = SCNNode(geometry: halo)
        haloNode.position = planetNode.position
        haloNode.renderingOrder = 2
        group.addChildNode(haloNode)

        group.isHidden = true
        return (group, limbMat)
    }

    private static func makeMachVaporCone(radius: Float, height: Float) -> (SCNNode, SCNMaterial) {
        let profile: [(Float, Float)] = [
            (radius * 0.24, height * 0.5),
            (radius * 0.62, height * 0.08),
            (radius, -height * 0.5)
        ]
        let m = SpaceXFlightFX.makeTransonicVaporMaterial()
        let node = SCNNode(geometry: SpaceXRocketSceneBuilder.makeLatheGeometry(profile: profile, radialSegments: 32, material: m))
        node.isHidden = true
        node.renderingOrder = 10
        node.castsShadow = false
        return (node, m)
    }

    private static func attachRCSPair(to node: SCNNode, radius: Float, y: Float) -> [SCNParticleSystem] {
        var systems: [SCNParticleSystem] = []
        for sx in [-1, 1] as [Float] {
            let ps = SpaceXFlightFX.makeRCSJetSystem()
            ps.emittingDirection = SCNVector3(sx, 0.25, 0)
            let emitter = SCNNode()
            emitter.position = SCNVector3(sx * (radius + 0.02), y, 0)
            emitter.addParticleSystem(ps)
            node.addChildNode(emitter)
            systems.append(ps)
        }
        return systems
    }
}
