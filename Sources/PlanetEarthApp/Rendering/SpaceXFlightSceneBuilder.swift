import Foundation
import AppKit
import ImageIO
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
    let padBChopstickLeftArm: SCNNode?
    let padBChopstickRightArm: SCNNode?
    let solarWingNodes: [(node: SCNNode, side: Float)]
    let attachStrutNodes: [SCNNode]

    // FX Rigs & Particles
    let boosterPlume: PlumeEffectRig
    let boosterNozzleOffsetY: Float
    let upperPlume: PlumeEffectRig?
    let upperNozzleOffsetY: Float
    let hotStageVent: HotStageVentEffectRig?
    let leftBoosterPlume: PlumeEffectRig?
    let rightBoosterPlume: PlumeEffectRig?
    let sideNozzleOffsetY: Float
    let reentryPlasma: PlasmaEffectRig
    let upperReentryPlasma: PlasmaEffectRig?
    let leftPlasma: PlasmaEffectRig?
    let rightPlasma: PlasmaEffectRig?
    let machConeNode: SCNNode?
    let machConeMaterial: SCNMaterial?
    let padSteamSystem: SCNParticleSystem?
    let rcsSystems: [SCNParticleSystem]
    let upperRcsSystems: [SCNParticleSystem]
    let dustSystems: [SCNParticleSystem]
    let padBDustSystem: SCNParticleSystem?

    // Heated & glowing engine/TPS materials (copied per ship so Rocket Fleet stays untouched)
    let heatShieldMaterials: [SCNMaterial]
    let tpsHeatShaderMaterials: [SCNMaterial]
    let boosterNozzleGlowMats: [SCNMaterial]
    let upperNozzleGlowMats: [SCNMaterial]
    let upperBellGlowMat: SCNMaterial?
    let sideNozzleGlowMats: [SCNMaterial]

    // Environment
    let groundGroup: SCNNode
    let planetDomeGroup: SCNNode
    let planetSphereNode: SCNNode
    let planetLimbMat: SCNMaterial
    let sunLight: SCNLight
    let ambientLight: SCNLight

    // Per-frame write caches preventing redundant NSColor allocations, KVC & particle/hinge writes
    private var lastBoosterGlow: Float = -1
    private var lastUpperGlow: Float = -1
    private var lastSideGlow: Float = -1
    private var lastUpperBellGlow: Float = -1
    private var lastTPSGlow: Float = -1
    private var lastMachIntensity: Float = -1
    private var lastGroundAlpha: Float = -1
    private var lastLimbReveal: Float = -1
    private var lastWingSmooth: Float = -1
    private var lastAttachedStruts: Bool? = nil
    private var lastGridFinDeploy: Float = -1
    private var lastLandingLegDeploy: Float = -1
    private var lastFwdFlap: Float = -999
    private var lastAftFlap: Float = -999
    private var lastChopstick: Float = -1
    private var lastPadBChopstick: Float = -1
    private var lastPadSteamRate: CGFloat = -1
    private var lastRcsRate: CGFloat = -1
    private var lastUpperRcsRate: CGFloat = -1
    private var lastDustRate: CGFloat = -1
    private var lastPadBDustRate: CGFloat = -1
    private var lastAtmo: Float = -1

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
        padBChopstickLeftArm: SCNNode? = nil,
        padBChopstickRightArm: SCNNode? = nil,
        solarWingNodes: [(SCNNode, Float)] = [],
        attachStrutNodes: [SCNNode] = [],
        boosterPlume: PlumeEffectRig,
        boosterNozzleOffsetY: Float,
        upperPlume: PlumeEffectRig? = nil,
        upperNozzleOffsetY: Float = 1.72,
        hotStageVent: HotStageVentEffectRig? = nil,
        leftBoosterPlume: PlumeEffectRig? = nil,
        rightBoosterPlume: PlumeEffectRig? = nil,
        sideNozzleOffsetY: Float = 2.50,
        reentryPlasma: PlasmaEffectRig,
        upperReentryPlasma: PlasmaEffectRig? = nil,
        leftPlasma: PlasmaEffectRig? = nil,
        rightPlasma: PlasmaEffectRig? = nil,
        machConeNode: SCNNode? = nil,
        machConeMaterial: SCNMaterial? = nil,
        padSteamSystem: SCNParticleSystem? = nil,
        rcsSystems: [SCNParticleSystem] = [],
        upperRcsSystems: [SCNParticleSystem] = [],
        dustSystems: [SCNParticleSystem] = [],
        padBDustSystem: SCNParticleSystem? = nil,
        heatShieldMaterials: [SCNMaterial] = [],
        tpsHeatShaderMaterials: [SCNMaterial] = [],
        boosterNozzleGlowMats: [SCNMaterial] = [],
        upperNozzleGlowMats: [SCNMaterial] = [],
        upperBellGlowMat: SCNMaterial? = nil,
        sideNozzleGlowMats: [SCNMaterial] = [],
        groundGroup: SCNNode,
        planetDomeGroup: SCNNode,
        planetSphereNode: SCNNode,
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
        self.padBChopstickLeftArm = padBChopstickLeftArm
        self.padBChopstickRightArm = padBChopstickRightArm
        self.solarWingNodes = solarWingNodes
        self.attachStrutNodes = attachStrutNodes
        self.boosterPlume = boosterPlume
        self.boosterNozzleOffsetY = boosterNozzleOffsetY
        self.upperPlume = upperPlume
        self.upperNozzleOffsetY = upperNozzleOffsetY
        self.hotStageVent = hotStageVent
        self.leftBoosterPlume = leftBoosterPlume
        self.rightBoosterPlume = rightBoosterPlume
        self.sideNozzleOffsetY = sideNozzleOffsetY
        self.reentryPlasma = reentryPlasma
        self.upperReentryPlasma = upperReentryPlasma
        self.leftPlasma = leftPlasma
        self.rightPlasma = rightPlasma
        self.machConeNode = machConeNode
        self.machConeMaterial = machConeMaterial
        self.padSteamSystem = padSteamSystem
        self.rcsSystems = rcsSystems
        self.upperRcsSystems = upperRcsSystems
        self.dustSystems = dustSystems
        self.padBDustSystem = padBDustSystem
        self.heatShieldMaterials = heatShieldMaterials
        self.tpsHeatShaderMaterials = tpsHeatShaderMaterials
        self.boosterNozzleGlowMats = boosterNozzleGlowMats
        self.upperNozzleGlowMats = upperNozzleGlowMats
        self.upperBellGlowMat = upperBellGlowMat
        self.sideNozzleGlowMats = sideNozzleGlowMats
        self.groundGroup = groundGroup
        self.planetDomeGroup = planetDomeGroup
        self.planetSphereNode = planetSphereNode
        self.planetLimbMat = planetLimbMat
        self.sunLight = sunLight
        self.ambientLight = ambientLight
    }

    func apply(state: SpaceXFlightState, elapsed: Double) {
        let groundAlpha = max(0, min(1, state.groundPadOpacity))
        // Primary booster / Mars ship (fades parked Pad A booster in lockstep with ground during Starship Act 2)
        let fadeParkedBooster = vehicle == .starship && state.progress > 0.50
        boosterNode.opacity = fadeParkedBooster ? CGFloat(groundAlpha) : 1.0
        boosterNode.isHidden = !state.booster.visible || (fadeParkedBooster && groundAlpha < 0.015)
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
        let fairFade = max(0, min(1, 1.0 - (state.fairingSplit - 0.72) / 0.27))
        if let fl = fairingLeftNode {
            fl.isHidden = !state.fairingLeft.visible
            fl.opacity = CGFloat(fairFade)
            fl.simdPosition = state.fairingLeft.position
            fl.eulerAngles = SCNVector3(state.fairingLeft.euler.x, state.fairingLeft.euler.y, state.fairingLeft.euler.z)
        }
        if let fr = fairingRightNode {
            fr.isHidden = !state.fairingRight.visible
            fr.opacity = CGFloat(fairFade)
            fr.simdPosition = state.fairingRight.position
            fr.eulerAngles = SCNVector3(state.fairingRight.euler.x, state.fairingRight.euler.y, state.fairingRight.euler.z)
        }
        if let p = payloadNode {
            p.isHidden = !state.payload.visible
            p.simdPosition = state.payload.position
            p.eulerAngles = SCNVector3(state.payload.euler.x, state.payload.euler.y, state.payload.euler.z)
            // Keep satellite solar wings folded inside the fairing until halves clear
            let wingT = max(0, min(1, (state.fairingSplit - 0.28) / 0.48))
            let wingSmooth = wingT * wingT * (3 - 2 * wingT)
            if abs(wingSmooth - lastWingSmooth) > 0.0005 {
                lastWingSmooth = wingSmooth
                for (wing, side) in solarWingNodes {
                    wing.position = SCNVector3(side * (0.125 + wingSmooth * 0.145), 0.04, 0)
                    wing.eulerAngles = SCNVector3(0, side * Float.pi * 0.5 * (1.0 - wingSmooth), 0)
                    wing.scale = SCNVector3(CGFloat(0.45 + 0.55 * wingSmooth), 1, 1)
                }
            }
        }

        // Hide Falcon Heavy inter-core attach struts automatically once side boosters separate
        if !attachStrutNodes.isEmpty {
            let attached = state.leftBooster.visible && state.booster.visible
                && simd_distance(state.leftBooster.position, state.booster.position) < 0.65
            if lastAttachedStruts != attached {
                lastAttachedStruts = attached
                for strut in attachStrutNodes { strut.isHidden = !attached }
            }
        }

        // Articulations: Grid fins unfold from flush (+π/2 folded flat) to horizontal steering angle (0.0)
        if !gridFinHinges.isEmpty && abs(state.gridFinDeploy - lastGridFinDeploy) > 0.0005 {
            lastGridFinDeploy = state.gridFinDeploy
            let finAngle = CGFloat((1.0 - state.gridFinDeploy) * (Float.pi * 0.48))
            for h in gridFinHinges {
                h.eulerAngles.x = finAngle
            }
        }

        // Falcon & Mars landing legs
        if abs(state.landingLegDeploy - lastLandingLegDeploy) > 0.0005 {
            lastLandingLegDeploy = state.landingLegDeploy
            let falconLegAngle = CGFloat(0.04 + state.landingLegDeploy * 1.98)
            for h in landingLegHinges { h.eulerAngles.x = falconLegAngle }
            for h in leftSideLegHinges { h.eulerAngles.x = falconLegAngle }
            for h in rightSideLegHinges { h.eulerAngles.x = falconLegAngle }

            let legT = max(0, min(1, state.landingLegDeploy))
            for (hinge, leg) in marsLegRigs {
                let extend = min(1.0, legT * 1.35)
                let swingOut = max(0.0, (legT - 0.15) / 0.85)
                leg.scale = SCNVector3(1.0, CGFloat(0.48 + extend * 0.52), 1.0)
                leg.position = SCNVector3(0, CGFloat(-0.10 - extend * 0.60), 0)
                hinge.eulerAngles.x = CGFloat(-swingOut * 0.52)
            }
        }

        // Starship Mars forward & aft belly-flop body flaps
        if !fwdFlapHinges.isEmpty && abs(state.fwdFlapDeflect - lastFwdFlap) > 0.0005 {
            lastFwdFlap = state.fwdFlapDeflect
            for (hinge, side) in fwdFlapHinges {
                hinge.eulerAngles.y = CGFloat(side * state.fwdFlapDeflect * 0.58)
            }
        }
        if !aftFlapHinges.isEmpty && abs(state.aftFlapDeflect - lastAftFlap) > 0.0005 {
            lastAftFlap = state.aftFlapDeflect
            for (hinge, side) in aftFlapHinges {
                hinge.eulerAngles.y = CGFloat(side * state.aftFlapDeflect * 0.52)
            }
        }

        // Mechazilla articulating chopsticks swing open (+0.52 rad) -> close snugly (-0.035 rad) beneath catch pins
        if let cL = chopstickLeftArm, let cR = chopstickRightArm, abs(state.chopstickClose - lastChopstick) > 0.0005 {
            lastChopstick = state.chopstickClose
            let spread = CGFloat(0.555 * (1.0 - state.chopstickClose) - 0.035)
            cL.eulerAngles.y = spread
            cR.eulerAngles.y = -spread
        }
        if let bL = padBChopstickLeftArm, let bR = padBChopstickRightArm, abs(state.padBChopstickClose - lastPadBChopstick) > 0.0005 {
            lastPadBChopstick = state.padBChopstickClose
            let spread = CGFloat(0.555 * (1.0 - state.padBChopstickClose) - 0.035)
            bL.eulerAngles.y = spread
            bR.eulerAngles.y = -spread
        }

        // Engine plume FX (scales both length & radius by active engine ring + clips cleanly at y = 0 ground)
        let (ringLenScale, ringRadScale): (Float, Float) = switch state.boosterEngineRingMode {
        case .off: (0.0, 0.0)
        case .all: (1.0, 1.0)
        case .innerMid: (0.72, 0.68)
        case .center: (0.48, 0.38)
        }
        let sideLenScale: Float = state.stage1ActiveEngines <= 2 ? 0.50 : (state.stage1ActiveEngines <= 6 ? 0.74 : 0.96)
        let sideRadScale: Float = state.stage1ActiveEngines <= 2 ? 0.38 : (state.stage1ActiveEngines <= 6 ? 0.68 : 0.96)

        let boosterClip = Self.groundClipDistance(pos: state.booster.position, eulerZ: state.booster.euler.z, nozzleOffsetY: boosterNozzleOffsetY)
        boosterPlume.update(
            throttle: state.boosterThrottle,
            vacuum: state.atmosphereFraction,
            lengthScale: ringLenScale,
            radiusScale: ringRadScale,
            groundClip: boosterClip,
            time: elapsed
        )
        let upperClip = Self.groundClipDistance(pos: state.upperStage.position, eulerZ: state.upperStage.euler.z, nozzleOffsetY: upperNozzleOffsetY)
        upperPlume?.update(
            throttle: state.upperStageThrottle,
            vacuum: state.upperStagePlumeVacuum,
            lengthScale: state.upperStagePlumeScale,
            radiusScale: state.upperStagePlumeRadiusScale,
            groundClip: upperClip,
            time: elapsed
        )
        hotStageVent?.update(intensity: state.hotStageVent, time: elapsed)

        if let lp = leftBoosterPlume {
            let clip = Self.groundClipDistance(pos: state.leftBooster.position, eulerZ: state.leftBooster.euler.z, nozzleOffsetY: sideNozzleOffsetY)
            lp.update(throttle: state.sideBoosterThrottle, vacuum: state.atmosphereFraction, lengthScale: sideLenScale, radiusScale: sideRadScale, groundClip: clip, time: elapsed)
        }
        if let rp = rightBoosterPlume {
            let clip = Self.groundClipDistance(pos: state.rightBooster.position, eulerZ: state.rightBooster.euler.z, nozzleOffsetY: sideNozzleOffsetY)
            rp.update(throttle: state.sideBoosterThrottle, vacuum: state.atmosphereFraction, lengthScale: sideLenScale, radiusScale: sideRadScale, groundClip: clip, time: elapsed)
        }

        // Dynamic engine nozzle interior & MVac niobium bell incandescence
        let isMethalox = (vehicle == .starship || vehicle == .starshipMars)
        Self.applyNozzleGlow(materials: boosterNozzleGlowMats, throttle: state.boosterThrottle, isMethalox: isMethalox, last: &lastBoosterGlow)
        Self.applyNozzleGlow(materials: upperNozzleGlowMats, throttle: state.upperStageThrottle, isMethalox: isMethalox, last: &lastUpperGlow)
        Self.applyNozzleGlow(materials: sideNozzleGlowMats, throttle: state.sideBoosterThrottle, isMethalox: false, last: &lastSideGlow)
        if let bellMat = upperBellGlowMat {
            let b = max(0, min(1, state.upperStageThrottle))
            if abs(b - lastUpperBellGlow) > 0.004 {
                lastUpperBellGlow = b
                let bc = CGFloat(b)
                bellMat.emission.contents = b > 0.04
                    ? NSColor(calibratedRed: bc * 0.95, green: bc * 0.24, blue: bc * 0.04, alpha: 1.0)
                    : NSColor.black
            }
        }

        // Reentry plasma bow-shock & ceramic heat shield incandescent glow (Falcon Heavy center core stays unheated)
        reentryPlasma.update(intensity: vehicle == .falconHeavy ? 0 : state.reentryPlasma, heatBias: state.heatShieldGlow, time: elapsed)
        upperReentryPlasma?.update(intensity: state.upperReentryPlasma, heatBias: state.upperHeatShieldGlow, time: elapsed)
        leftPlasma?.update(intensity: state.reentryPlasma, heatBias: state.heatShieldGlow, time: elapsed)
        rightPlasma?.update(intensity: state.reentryPlasma, heatBias: state.heatShieldGlow, time: elapsed)

        let tpsGlow = vehicle == .starship ? state.upperHeatShieldGlow : state.heatShieldGlow
        if abs(tpsGlow - lastTPSGlow) > 0.003 {
            lastTPSGlow = tpsGlow
            if !heatShieldMaterials.isEmpty {
                let g = CGFloat(tpsGlow)
                let emit = tpsGlow > 0.02
                    ? NSColor(calibratedRed: g * 0.85, green: g * 0.24, blue: g * 0.05, alpha: 1.0)
                    : NSColor.black
                for m in heatShieldMaterials { m.emission.contents = emit }
            }
            let num = NSNumber(value: tpsGlow)
            for m in tpsHeatShaderMaterials { m.setValue(num, forKey: "u_heat") }
        }

        // Feathered transonic Max-Q condensation collar
        if let mc = machConeNode {
            let show = state.machCone > 0.05
            if mc.isHidden == show { mc.isHidden = !show }
            if show {
                if abs(state.machCone - lastMachIntensity) > 0.002 {
                    lastMachIntensity = state.machCone
                    machConeMaterial?.setValue(NSNumber(value: state.machCone), forKey: "u_intensity")
                }
                let pulse = Float(0.96 + 0.05 * sin(elapsed * 22.0))
                mc.scale = SCNVector3(pulse, 1.0, pulse)
            }
        }

        // Particle systems (dirty-checked to avoid redundant SceneKit particle writes)
        let nextPadSteam: CGFloat = state.padSteam > 0.03 ? CGFloat(state.padSteam * 72.0) : 0
        if abs(nextPadSteam - lastPadSteamRate) > 0.25 {
            lastPadSteamRate = nextPadSteam
            padSteamSystem?.birthRate = nextPadSteam
        }
        let nextRcs: CGFloat = state.rcsIntensity > 0.05 ? CGFloat(state.rcsIntensity * 65.0) : 0
        if !rcsSystems.isEmpty && abs(nextRcs - lastRcsRate) > 0.25 {
            lastRcsRate = nextRcs
            for rcs in rcsSystems { rcs.birthRate = nextRcs }
        }
        let nextUpperRcs: CGFloat = state.upperRcsIntensity > 0.05 ? CGFloat(state.upperRcsIntensity * 65.0) : 0
        if !upperRcsSystems.isEmpty && abs(nextUpperRcs - lastUpperRcsRate) > 0.25 {
            lastUpperRcsRate = nextUpperRcs
            for rcs in upperRcsSystems { rcs.birthRate = nextUpperRcs }
        }
        let nextDust: CGFloat = state.landingDust > 0.04 ? CGFloat(state.landingDust * 62.0) : 0
        if !dustSystems.isEmpty && abs(nextDust - lastDustRate) > 0.25 {
            lastDustRate = nextDust
            for ds in dustSystems { ds.birthRate = nextDust }
        }
        let nextPadBDust: CGFloat = state.padBLandingDust > 0.04 ? CGFloat(state.padBLandingDust * 62.0) : 0
        if padBDustSystem != nil && abs(nextPadBDust - lastPadBDustRate) > 0.25 {
            lastPadBDustRate = nextPadBDust
            padBDustSystem?.birthRate = nextPadBDust
        }

        // Altitude-reactive linear ground group fade (single opacity pass keeps aprons locked to towers/boulders)
        if abs(groundAlpha - lastGroundAlpha) > 0.002 {
            lastGroundAlpha = groundAlpha
            groundGroup.isHidden = groundAlpha < 0.015
            groundGroup.opacity = CGFloat(groundAlpha)
        }

        let limbReveal = max(0, min(1, state.planetHorizonReveal))
        let hideLimb = limbReveal < 0.02
        if planetDomeGroup.isHidden != hideLimb { planetDomeGroup.isHidden = hideLimb }
        let anchor = state.chaseTarget
        planetDomeGroup.simdPosition = SIMD3(anchor.x * 0.55, max(0.0, anchor.y - 11.0), 0)
        if abs(limbReveal - lastLimbReveal) > 0.002 {
            lastLimbReveal = limbReveal
            // Fade planet sphere opacity and additive limb intensity independently (avoids limbReveal^2 double-fade).
            planetSphereNode.opacity = CGFloat(limbReveal)
            planetLimbMat.setValue(NSNumber(value: limbReveal), forKey: "u_intensity")
        }

        // Subtle shift in sunlight warmth/ambient fill from dense atmosphere to crisp vacuum contrast
        if abs(state.atmosphereFraction - lastAtmo) > 0.001 {
            lastAtmo = state.atmosphereFraction
            let atmo = CGFloat(state.atmosphereFraction)
            ambientLight.intensity = vehicle.isMarsEDL ? (160 + (1 - atmo) * 80) : (260 - atmo * 120)
            sunLight.intensity = vehicle.isMarsEDL ? 1150 : (1120 + atmo * 340)
        }
    }

    private static func groundClipDistance(pos: SIMD3<Float>, eulerZ: Float, nozzleOffsetY: Float) -> Float {
        let downY = cos(eulerZ)
        guard downY > 0.18 else { return 100.0 }
        let nozzleY = pos.y - downY * nozzleOffsetY
        return max(0.14, (nozzleY - 0.04) / downY)
    }

    private static func applyNozzleGlow(materials: [SCNMaterial], throttle: Float, isMethalox: Bool, last: inout Float) {
        guard !materials.isEmpty else { return }
        let clamped = max(0, min(1, throttle))
        guard abs(clamped - last) > 0.004 else { return }
        last = clamped
        let t = CGFloat(clamped)
        let emit: NSColor
        if clamped > 0.04 {
            emit = isMethalox
                ? NSColor(calibratedRed: t * 0.72, green: t * 0.85, blue: t * 1.15, alpha: 1.0)
                : NSColor(calibratedRed: t * 1.15, green: t * 0.68, blue: t * 0.22, alpha: 1.0)
        } else {
            emit = .black
        }
        for m in materials { m.emission.contents = emit }
    }
}

// MARK: - Live Flight 3D Scene Builder (Reusing Upgraded SpaceX PBR Primitives)

@MainActor
enum SpaceXFlightSceneBuilder {
    private static let concreteTextureCache: NSCache<NSString, NSImage> = {
        let c = NSCache<NSString, NSImage>()
        c.countLimit = 8
        c.totalCostLimit = 8 * 1024 * 1024
        return c
    }()
    private static var arcadiaTextureCache: NSImage?
    private static let planetTextureCache: NSCache<NSString, NSImage> = {
        let c = NSCache<NSString, NSImage>()
        c.countLimit = 4
        c.totalCostLimit = 8 * 1024 * 1024
        return c
    }()
    private static var planetLoadTasks: [String: Task<NSImage?, Never>] = [:]

    static func purgeCaches() {
        concreteTextureCache.removeAllObjects()
        arcadiaTextureCache = nil
        planetTextureCache.removeAllObjects()
        for task in planetLoadTasks.values { task.cancel() }
        planetLoadTasks.removeAll()
    }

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
        let (planetDomeGroup, planetSphereNode, planetLimbMat) = buildPlanetHorizonDome(isMars: vehicle.isMarsEDL, repository: repository)
        scene.rootNode.addChildNode(planetDomeGroup)

        switch vehicle {
        case .starship:
            return buildStarshipFlight(scene: scene, mats: mats, groundParent: planetDomeGroup, planetSphereNode: planetSphereNode, planetLimbMat: planetLimbMat, sun: sun, amb: amb)
        case .falcon9:
            return buildFalcon9Flight(scene: scene, mats: mats, groundParent: planetDomeGroup, planetSphereNode: planetSphereNode, planetLimbMat: planetLimbMat, sun: sun, amb: amb)
        case .falconHeavy:
            return buildFalconHeavyFlight(scene: scene, mats: mats, groundParent: planetDomeGroup, planetSphereNode: planetSphereNode, planetLimbMat: planetLimbMat, sun: sun, amb: amb)
        case .starshipMars:
            return buildStarshipMarsFlight(scene: scene, mats: mats, groundParent: planetDomeGroup, planetSphereNode: planetSphereNode, planetLimbMat: planetLimbMat, sun: sun, amb: amb)
        }
    }

    // MARK: - 1. Starship & Super Heavy + Starbase Pad A & Mechazilla Tower

    private static func buildStarshipFlight(
        scene: SCNScene,
        mats: SpaceXMaterialLibrary,
        groundParent: SCNNode,
        planetSphereNode: SCNNode,
        planetLimbMat: SCNMaterial,
        sun: SCNLight,
        amb: SCNLight
    ) -> BuiltFlightScene {
        let r: Float = 0.38

        // Twin Starbase catch complexes: Pad A (Booster) + Pad B (Ship, rotated π so chopsticks face oncoming -X approach)
        let groundGroup = SCNNode()
        let padAX = SpaceXFlightSimulator.starshipPadAX
        let padBX = SpaceXFlightSimulator.starshipPadBX

        let padAGround = makeConcreteApron(width: 8.2, depth: 11.0, label: "PAD A", isLZ: false)
        padAGround.position = SCNVector3(padAX, 0, 0)
        groundGroup.addChildNode(padAGround)

        let olm = makeStarbaseOLMNode(mountY: SpaceXFlightSimulator.starshipMountBaseY, mats: mats)
        olm.position = SCNVector3(padAX, 0, 0)
        groundGroup.addChildNode(olm)

        let (towerNode, leftArm, rightArm) = makeMechazillaTowerNode(catchArmsY: SpaceXFlightSimulator.starshipCatchArmsY, mats: mats)
        towerNode.position = SCNVector3(padAX - 1.78, 0, 0)
        groundGroup.addChildNode(towerNode)

        let padBGround = makeConcreteApron(width: 8.2, depth: 11.0, label: "PAD B", isLZ: false)
        padBGround.position = SCNVector3(padBX, 0, 0)
        groundGroup.addChildNode(padBGround)

        let olmB = makeStarbaseOLMNode(mountY: SpaceXFlightSimulator.starshipMountBaseY, mats: mats)
        olmB.position = SCNVector3(padBX, 0, 0)
        groundGroup.addChildNode(olmB)

        let (towerBNode, padBLeftArm, padBRightArm) = makeMechazillaTowerNode(catchArmsY: SpaceXFlightSimulator.starshipCatchArmsY, mats: mats)
        towerBNode.position = SCNVector3(padBX + 1.78, 0, 0)
        towerBNode.eulerAngles = SCNVector3(0, Float.pi, 0)
        groundGroup.addChildNode(towerBNode)
        scene.rootNode.addChildNode(groundGroup)

        // Pad deluge steam hugging Pad A flame trench + independent catch dust emitters for Pad A & Pad B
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

        let padBDustPS = SpaceXFlightFX.makeMarsDustSystem(isEarthConcrete: true)
        let padBDustNode = SCNNode()
        padBDustNode.position = SCNVector3(padBX, 0.15, 0)
        padBDustNode.addParticleSystem(padBDustPS)
        groundGroup.addChildNode(padBDustNode)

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
        // Vented stainless hot-stage interstage ring (flush between Super Heavy y=+2.67 and Ship y=+3.11)
        let hs = SpaceXRocketSceneBuilder.makeHotStageRingNode(radius: r * 1.01, height: 0.44, strutPairs: 14)
        hs.position = SCNVector3(0, 2.89, 0)
        boosterNode.addChildNode(hs)
        let hotStageVent = SpaceXFlightFX.makeHotStageVentRig(radius: r * 1.02, height: 0.44)
        hotStageVent.root.position = SCNVector3(0, 2.89, 0)
        boosterNode.addChildNode(hotStageVent.root)
        // Twin Mechazilla catch pins protruding along ±Z to rest squarely on the chopstick rails at catch
        for sz in [-1, 1] as [Float] {
            let pin = SCNNode(geometry: SCNCylinder(radius: 0.044, height: 0.14))
            pin.geometry?.materials = [mats.stainlessBrushedDark]
            pin.eulerAngles = SCNVector3(Float.pi * 0.5, 0, 0)
            pin.position = SCNVector3(0, SpaceXFlightSimulator.starshipBoosterPivotToCatchPin, sz * (r + 0.055))
            boosterNode.addChildNode(pin)
        }
        // 4 fixed steel waffle grid fins
        for i in 0..<4 {
            let a = Float(i) * (Float.pi * 0.5) + Float.pi * 0.25
            let fin = SpaceXRocketSceneBuilder.makeGridFinNode(width: 0.36, height: 0.32, depth: 0.065, cellsX: 6, cellsY: 5, material: mats.titaniumGrid)
            fin.position = SCNVector3(cos(a) * (r + 0.18), 2.47, sin(a) * (r + 0.18))
            fin.eulerAngles = SCNVector3(Float.pi * 0.5, -a, 0)
            boosterNode.addChildNode(fin)
        }
        // 33-Raptor cluster with dynamic interior nozzle glow
        let boosterNozzleInner = mats.raptorInner.copy() as! SCNMaterial
        let eng = SpaceXRocketSceneBuilder.makeRaptorCluster33Node(radius: r * 0.98, innerMat: boosterNozzleInner)
        eng.position = SCNVector3(0, -2.15, 0)
        boosterNode.addChildNode(eng)

        let boosterPlume = SpaceXFlightFX.makePlumeRig(radius: r * 1.15, length: 7.4, isMethalox: true)
        boosterPlume.root.position = SCNVector3(0, -2.25, 0)
        boosterNode.addChildNode(boosterPlume.root)

        let reentryPlasma = SpaceXFlightFX.makeAftEntryPlasmaRig(radius: r * 1.04)
        reentryPlasma.root.position = SCNVector3(0, -2.05, 0)
        boosterNode.addChildNode(reentryPlasma.root)

        let rcsSystems = attachRCSPair(to: boosterNode, radius: r, y: 2.30)
        scene.rootNode.addChildNode(boosterNode)

        // Starship Upper Stage (CoM shifted -2.40 from stack) with glowing TPS, hinged body flaps & forward catch pins
        let glowingTPS = mats.heatShieldTiles.copy() as! SCNMaterial
        glowingTPS.shaderModifiers = [.fragment: SpaceXFlightFX.tpsHeatFragmentShader]
        glowingTPS.setValue(NSNumber(value: 0.0), forKey: "u_heat")

        let shipNode = SCNNode()
        let shipTank = SpaceXRocketSceneBuilder.makeRingedBarrelNode(radius: r, height: 2.24, rings: 5, material: mats.stainlessSteel)
        shipTank.position = SCNVector3(0, -0.42, 0)
        shipNode.addChildNode(shipTank)
        let nose = SCNNode(geometry: SpaceXRocketSceneBuilder.makeOgiveGeometry(radius: r, height: 1.50, segments: 24, radialSegments: 40, material: mats.stainlessSteel))
        nose.position = SCNVector3(0, 0.70, 0)
        shipNode.addChildNode(nose)
        let tps = SCNNode(geometry: SpaceXRocketSceneBuilder.makeCurvedShellGeometry(radius: r + 0.022, height: 2.24, startAngle: Float.pi * 0.04, endAngle: Float.pi * 0.96, radialSegments: 20, material: glowingTPS))
        tps.position = SCNVector3(0, -0.42, 0)
        shipNode.addChildNode(tps)
        // Windward ceramic TPS tiles extending all the way up the ogive nosecone
        let noseTPS = SCNNode(geometry: SpaceXRocketSceneBuilder.makeOgiveShellGeometry(radius: r + 0.018, height: 1.49, startAngle: Float.pi * 0.04, endAngle: Float.pi * 0.96, segments: 20, radialSegments: 22, material: glowingTPS))
        noseTPS.position = SCNVector3(0, 0.70, 0)
        shipNode.addChildNode(noseTPS)
        // Twin forward load-bearing catch pins along local ±X (maps to world ±Z over Pad B chopsticks at yaw +π/2)
        for sx in [-1, 1] as [Float] {
            let pin = SCNNode(geometry: SCNCylinder(radius: 0.040, height: 0.14))
            pin.geometry?.materials = [mats.stainlessBrushedDark]
            pin.eulerAngles = SCNVector3(0, 0, Float.pi * 0.5)
            pin.position = SCNVector3(sx * (r + 0.055), SpaceXFlightSimulator.starshipShipPivotToCatchPin, 0)
            shipNode.addChildNode(pin)
        }
        var fwdHinges: [(SCNNode, Float)] = []
        var aftHinges: [(SCNNode, Float)] = []
        for side in [-1, 1] as [Float] {
            let fHinge = SCNNode()
            fHinge.position = SCNVector3(side * r * 0.74, 1.34, 0)
            let fwd = SpaceXRocketSceneBuilder.makeBodyFlapNode(width: 0.40, height: 0.72, thickness: 0.055, isForward: true, side: side)
            fHinge.addChildNode(fwd)
            shipNode.addChildNode(fHinge)
            fwdHinges.append((fHinge, side))

            let aHinge = SCNNode()
            aHinge.position = SCNVector3(side * r * 0.98, -1.04, 0)
            let aft = SpaceXRocketSceneBuilder.makeBodyFlapNode(width: 0.56, height: 1.15, thickness: 0.070, isForward: false, side: side)
            aHinge.addChildNode(aft)
            shipNode.addChildNode(aHinge)
            aftHinges.append((aHinge, side))
        }
        // 3 RVac + 3 SL Raptors with dynamic nozzle glow
        let shipNozzleInner = mats.raptorInner.copy() as! SCNMaterial
        for i in 0..<3 {
            let a = Float(i) * (Float.pi * 2 / 3) + Float.pi / 6
            let bell = SpaceXRocketSceneBuilder.makeEngineBellNode(throatR: 0.048, exitR: 0.135, height: 0.34, outerMat: mats.niobiumVac, innerMat: shipNozzleInner)
            bell.position = SCNVector3(cos(a) * 0.20, -1.60, sin(a) * 0.20)
            shipNode.addChildNode(bell)
            let slA = a + Float.pi / 3
            let sl = SpaceXRocketSceneBuilder.makeEngineBellNode(throatR: 0.036, exitR: 0.082, height: 0.25, outerMat: mats.raptorBell, innerMat: shipNozzleInner)
            sl.position = SCNVector3(cos(slA) * 0.085, -1.57, sin(slA) * 0.085)
            shipNode.addChildNode(sl)
        }
        let shipPlume = SpaceXFlightFX.makePlumeRig(radius: r * 0.95, length: 5.4, isMethalox: true)
        shipPlume.root.position = SCNVector3(0, -1.72, 0)
        shipNode.addChildNode(shipPlume.root)

        let shipBellyPlasma = SpaceXFlightFX.makeBellyPlasmaRig(radius: r, barrelHeight: 2.24, noseHeight: 1.50)
        shipBellyPlasma.root.position = SCNVector3(0, -0.42, 0)
        shipNode.addChildNode(shipBellyPlasma.root)

        let shipRcsSystems = attachRCSPair(to: shipNode, radius: r, y: 1.05)

        let (machCone, machMat) = makeMachVaporCone(radius: r * 2.25, height: 1.45)
        machCone.position = SCNVector3(0, 0.85, 0)
        shipNode.addChildNode(machCone)
        scene.rootNode.addChildNode(shipNode)

        return BuiltFlightScene(
            vehicle: .starship,
            scene: scene,
            boosterNode: boosterNode,
            upperStageNode: shipNode,
            fwdFlapHinges: fwdHinges,
            aftFlapHinges: aftHinges,
            chopstickLeftArm: leftArm,
            chopstickRightArm: rightArm,
            padBChopstickLeftArm: padBLeftArm,
            padBChopstickRightArm: padBRightArm,
            boosterPlume: boosterPlume,
            boosterNozzleOffsetY: 2.25,
            upperPlume: shipPlume,
            upperNozzleOffsetY: 1.72,
            hotStageVent: hotStageVent,
            reentryPlasma: reentryPlasma,
            upperReentryPlasma: shipBellyPlasma,
            machConeNode: machCone,
            machConeMaterial: machMat,
            padSteamSystem: steamPS,
            rcsSystems: rcsSystems,
            upperRcsSystems: shipRcsSystems,
            dustSystems: [catchDustPS],
            padBDustSystem: padBDustPS,
            heatShieldMaterials: [glowingTPS],
            tpsHeatShaderMaterials: [glowingTPS],
            boosterNozzleGlowMats: [boosterNozzleInner],
            upperNozzleGlowMats: [shipNozzleInner],
            groundGroup: groundGroup,
            planetDomeGroup: groundParent,
            planetSphereNode: planetSphereNode,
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
        planetSphereNode: SCNNode,
        planetLimbMat: SCNMaterial,
        sun: SCNLight,
        amb: SCNLight
    ) -> BuiltFlightScene {
        let coreR: Float = 0.25
        let fairingR: Float = 0.35

        let groundGroup = SCNNode()

        let padGround = makeConcreteApron(width: 7.4, depth: 7.4, label: "LC-39A", isLZ: false)
        padGround.position = SCNVector3(SpaceXFlightSimulator.earthLaunchX, 0, 0)
        groundGroup.addChildNode(padGround)
        let mount = makeFalconPadMountNode(mats: mats)
        mount.position = SCNVector3(SpaceXFlightSimulator.earthLaunchX, 0, 0)
        groundGroup.addChildNode(mount)

        let lz1Ground = makeConcreteApron(width: 7.4, depth: 7.4, label: "LZ-1", isLZ: true)
        lz1Ground.position = SCNVector3(SpaceXFlightSimulator.earthCatchX, 0, 0)
        groundGroup.addChildNode(lz1Ground)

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

        let (boosterNode, finHinges, legHinges, boosterPlume, plasma, rcs, boosterNozzleInner) = makeArticulatedFalconBooster(coreR: coreR, isSideBooster: false, mats: mats)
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
            solarWingNodes: upper.solarWings,
            boosterPlume: boosterPlume,
            boosterNozzleOffsetY: 2.50,
            upperPlume: upper.s2Plume,
            reentryPlasma: plasma,
            machConeNode: upper.machCone,
            machConeMaterial: upper.machMat,
            padSteamSystem: steamPS,
            rcsSystems: rcs,
            dustSystems: [dustPS],
            boosterNozzleGlowMats: [boosterNozzleInner],
            upperNozzleGlowMats: [upper.mvacInner],
            upperBellGlowMat: upper.mvacOuter,
            groundGroup: groundGroup,
            planetDomeGroup: groundParent,
            planetSphereNode: planetSphereNode,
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
        planetSphereNode: SCNNode,
        planetLimbMat: SCNMaterial,
        sun: SCNLight,
        amb: SCNLight
    ) -> BuiltFlightScene {
        let coreR: Float = 0.24
        let fairingR: Float = 0.34

        let groundGroup = SCNNode()

        let padGround = makeConcreteApron(width: 7.4, depth: 7.4, label: "LC-39A", isLZ: false)
        padGround.position = SCNVector3(SpaceXFlightSimulator.earthLaunchX, 0, 0)
        groundGroup.addChildNode(padGround)
        let mount = makeFalconPadMountNode(mats: mats, widthScale: 1.8)
        mount.position = SCNVector3(SpaceXFlightSimulator.earthLaunchX, 0, 0)
        groundGroup.addChildNode(mount)

        let lz1 = makeConcreteApron(width: 5.4, depth: 5.4, label: "LZ-1", isLZ: true)
        lz1.position = SCNVector3(SpaceXFlightSimulator.falconHeavyLZ1.x, 0, SpaceXFlightSimulator.falconHeavyLZ1.z)
        let lz2 = makeConcreteApron(width: 5.4, depth: 5.4, label: "LZ-2", isLZ: true)
        lz2.position = SCNVector3(SpaceXFlightSimulator.falconHeavyLZ2.x, 0, SpaceXFlightSimulator.falconHeavyLZ2.z)
        groundGroup.addChildNode(lz1)
        groundGroup.addChildNode(lz2)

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

        // Center Core (expended: no grid fin deploy, no legs, no entry plasma or RCS)
        let (centerNode, _, _, centerPlume, centerPlasma, _, centerNozzleInner) = makeArticulatedFalconBooster(coreR: coreR, isSideBooster: false, includeReentryFX: false, mats: mats)
        scene.rootNode.addChildNode(centerNode)

        // Twin Independent Side Boosters with aero nosecones, attach struts, grid fins, legs, plumes, plasma & RCS
        let (leftNode, leftFins, leftLegs, leftPlume, leftPlasma, leftRCS, leftNozzleInner) = makeArticulatedFalconBooster(coreR: coreR, isSideBooster: true, mats: mats)
        let (rightNode, rightFins, rightLegs, rightPlume, rightPlasma, rightRCS, rightNozzleInner) = makeArticulatedFalconBooster(coreR: coreR, isSideBooster: true, mats: mats)

        // Structural inter-core separation struts bridging side boosters to center core during ascent
        var attachStruts: [SCNNode] = []
        for (node, dir) in [(leftNode, Float(-1)), (rightNode, Float(1))] {
            let topStrut = SCNNode(geometry: SCNBox(width: 0.15, height: 0.055, length: 0.055, chamferRadius: 0.01))
            topStrut.geometry?.materials = [mats.carbonComposite]
            topStrut.position = SCNVector3(-dir * (coreR + 0.055), 1.96, 0)
            node.addChildNode(topStrut)
            attachStruts.append(topStrut)
            for sz in [-0.06, 0.06] as [Float] {
                let botStrut = SCNNode(geometry: SCNBox(width: 0.15, height: 0.048, length: 0.04, chamferRadius: 0.01))
                botStrut.geometry?.materials = [mats.carbonComposite]
                botStrut.position = SCNVector3(-dir * (coreR + 0.055), -1.85, sz)
                node.addChildNode(botStrut)
                attachStruts.append(botStrut)
            }
        }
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
            gridFinHinges: leftFins + rightFins,
            leftSideLegHinges: leftLegs,
            rightSideLegHinges: rightLegs,
            solarWingNodes: upper.solarWings,
            attachStrutNodes: attachStruts,
            boosterPlume: centerPlume,
            boosterNozzleOffsetY: 2.50,
            upperPlume: upper.s2Plume,
            leftBoosterPlume: leftPlume,
            rightBoosterPlume: rightPlume,
            sideNozzleOffsetY: 2.50,
            reentryPlasma: centerPlasma,
            leftPlasma: leftPlasma,
            rightPlasma: rightPlasma,
            machConeNode: upper.machCone,
            machConeMaterial: upper.machMat,
            padSteamSystem: steamPS,
            rcsSystems: leftRCS + rightRCS,
            dustSystems: dustSystems,
            boosterNozzleGlowMats: [centerNozzleInner],
            upperNozzleGlowMats: [upper.mvacInner],
            upperBellGlowMat: upper.mvacOuter,
            sideNozzleGlowMats: [leftNozzleInner, rightNozzleInner],
            groundGroup: groundGroup,
            planetDomeGroup: groundParent,
            planetSphereNode: planetSphereNode,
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
        planetSphereNode: SCNNode,
        planetLimbMat: SCNMaterial,
        sun: SCNLight,
        amb: SCNLight
    ) -> BuiltFlightScene {
        let r: Float = 0.56
        let padX: Float = 8.5

        // Feathered Arcadia Planitia terrain island with craters, basalt boulders & beacon ring
        let terrainNode = makeArcadiaPlanitiaTerrain()
        terrainNode.position = SCNVector3(padX, 0, 0)
        let dustPS = SpaceXFlightFX.makeMarsDustSystem(isEarthConcrete: false)
        let dustNode = SCNNode()
        dustNode.position = SCNVector3(padX, 0.15, 0)
        dustNode.addParticleSystem(dustPS)
        let groundGroup = SCNNode()
        groundGroup.addChildNode(terrainNode)
        groundGroup.addChildNode(dustNode)
        scene.rootNode.addChildNode(groundGroup)

        // Build Hero Mars Starship with copied TPS material + stagnation heat shader across belly + nose
        let glowingTPS = mats.heatShieldTiles.copy() as! SCNMaterial
        glowingTPS.shaderModifiers = [.fragment: SpaceXFlightFX.tpsHeatFragmentShader]
        glowingTPS.setValue(NSNumber(value: 0.0), forKey: "u_heat")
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

        // 6 telescoping crush-core Mars landing legs — offset +30° so zero overlap with aft body flaps at 0°/180°
        var marsLegRigs: [(SCNNode, SCNNode)] = []
        for i in 0..<6 {
            let a = Float(i) * (Float.pi * 2 / 6) + Float.pi / 6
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

        // Aft thrust puck baseplate + 3 RVac + 3 SL Raptors seated flush into aft skirt (zero gap below tank at -2.20)
        let marsPuck = SCNNode(geometry: SCNCylinder(radius: CGFloat(r * 0.96), height: 0.10))
        marsPuck.geometry?.materials = [mats.titaniumGrid]
        marsPuck.position = SCNVector3(0, -2.18, 0)
        shipNode.addChildNode(marsPuck)

        let marsNozzleInner = mats.raptorInner.copy() as! SCNMaterial
        for i in 0..<3 {
            let a = Float(i) * (Float.pi * 2 / 3) + Float.pi / 6
            let rvac = SpaceXRocketSceneBuilder.makeEngineBellNode(throatR: 0.072, exitR: 0.20, height: 0.50, outerMat: mats.niobiumVac, innerMat: marsNozzleInner)
            rvac.position = SCNVector3(cos(a) * 0.30, -2.34, sin(a) * 0.30)
            shipNode.addChildNode(rvac)
            let slA = a + Float.pi / 3
            let sl = SpaceXRocketSceneBuilder.makeEngineBellNode(throatR: 0.052, exitR: 0.12, height: 0.36, outerMat: mats.raptorBell, innerMat: marsNozzleInner)
            sl.position = SCNVector3(cos(slA) * 0.13, -2.30, sin(slA) * 0.13)
            shipNode.addChildNode(sl)
        }

        let plume = SpaceXFlightFX.makePlumeRig(radius: r * 0.92, length: 6.2, isMethalox: true)
        plume.root.position = SCNVector3(0, -2.56, 0)
        shipNode.addChildNode(plume.root)

        // Seamless unified windward plasma bow-shock sheath wrapping BOTH barrel AND ogive nose
        let bellyPlasma = SpaceXFlightFX.makeBellyPlasmaRig(radius: r, barrelHeight: 3.20, noseHeight: 2.25)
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
            boosterNozzleOffsetY: 2.56,
            reentryPlasma: bellyPlasma,
            rcsSystems: rcsSystems,
            dustSystems: [dustPS],
            heatShieldMaterials: [glowingTPS],
            tpsHeatShaderMaterials: [glowingTPS],
            boosterNozzleGlowMats: [marsNozzleInner],
            groundGroup: groundGroup,
            planetDomeGroup: groundParent,
            planetSphereNode: planetSphereNode,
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
    ) -> (
        s2Node: SCNNode,
        s2Plume: PlumeEffectRig,
        mvacOuter: SCNMaterial,
        mvacInner: SCNMaterial,
        fairL: SCNNode,
        fairR: SCNNode,
        payload: SCNNode,
        solarWings: [(SCNNode, Float)],
        machCone: SCNNode,
        machMat: SCNMaterial
    ) {
        let s2Node = SCNNode()
        let s2Tank = SpaceXRocketSceneBuilder.makeRingedBarrelNode(radius: coreR, height: s2Height, rings: 2, material: mats.falconWhiteClean)
        s2Tank.position = SCNVector3(0, 0.22, 0)
        // Carbon Payload Attach Fitting (PAF) cone seated flush atop Stage 2 tank
        let paf = SCNNode(geometry: SCNCone(topRadius: CGFloat(coreR * 0.56), bottomRadius: CGFloat(coreR * 0.94), height: 0.22))
        paf.geometry?.materials = [mats.carbonComposite]
        paf.position = SCNVector3(0, 0.22 + s2Height * 0.5 + 0.11, 0)
        let mvacOuter = mats.niobiumVac.copy() as! SCNMaterial
        let mvacInner = mats.raptorInner.copy() as! SCNMaterial
        let mvac = SpaceXRocketSceneBuilder.makeEngineBellNode(throatR: mvacThroatR, exitR: mvacExitR, height: mvacHeight, outerMat: mvacOuter, innerMat: mvacInner)
        mvac.position = SCNVector3(0, mvacY, 0)
        s2Node.addChildNode(s2Tank)
        s2Node.addChildNode(paf)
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
        let satBus = SCNNode(geometry: SCNBox(width: includeSolarPanels ? 0.22 : 0.20, height: includeSolarPanels ? 0.42 : 0.40, length: includeSolarPanels ? 0.22 : 0.20, chamferRadius: 0.02))
        satBus.geometry?.materials = [mats.goldFoil]
        payload.addChildNode(satBus)
        let dish = SCNNode(geometry: SCNCylinder(radius: 0.095, height: 0.024))
        dish.geometry?.materials = [mats.fairingWhite]
        dish.position = SCNVector3(0, 0.23, 0.03)
        dish.eulerAngles = SCNVector3(0.42, 0, 0)
        payload.addChildNode(dish)
        var solarWings: [(SCNNode, Float)] = []
        if includeSolarPanels {
            for side in [-1.0, 1.0] as [Float] {
                let panel = SCNNode(geometry: SCNBox(width: 0.28, height: 0.18, length: 0.018, chamferRadius: 0.005))
                panel.geometry?.materials = [mats.solarPanel]
                panel.position = SCNVector3(side * 0.125, 0.04, 0)
                panel.eulerAngles = SCNVector3(0, side * Float.pi * 0.5, 0)
                payload.addChildNode(panel)
                solarWings.append((panel, side))
            }
        }
        scene.rootNode.addChildNode(fairL)
        scene.rootNode.addChildNode(fairR)
        scene.rootNode.addChildNode(payload)

        let (machCone, machMat) = makeMachVaporCone(radius: machRadius, height: machHeight)
        machCone.position = SCNVector3(0, machY, 0)
        s2Node.addChildNode(machCone)
        return (s2Node, s2Plume, mvacOuter, mvacInner, fairL, fairR, payload, solarWings, machCone, machMat)
    }

    private static func makeArticulatedFalconBooster(
        coreR: Float,
        isSideBooster: Bool,
        includeReentryFX: Bool = true,
        mats: SpaceXMaterialLibrary
    ) -> (SCNNode, [SCNNode], [SCNNode], PlumeEffectRig, PlasmaEffectRig, [SCNParticleSystem], SCNMaterial) {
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
            // Hollow carbon composite interstage + internal pneumatic pusher rod
            let inter = SCNNode(geometry: SCNTube(innerRadius: CGFloat(coreR * 0.90), outerRadius: CGFloat(coreR * 1.01), height: 0.76))
            inter.geometry?.materials = [mats.carbonComposite, mats.carbonInterior, mats.stainlessBrushedDark, mats.stainlessBrushedDark]
            inter.position = SCNVector3(0, 2.63, 0)
            let pusher = SCNNode(geometry: SCNCylinder(radius: 0.028, height: 0.24))
            pusher.geometry?.materials = [mats.stainlessBrushedDark]
            pusher.position = SCNVector3(0, 2.38, 0)
            root.addChildNode(inter)
            root.addChildNode(pusher)
        }

        // 4 hinged forged titanium grid fins — shaft connects radially into interstage, folds flush OUTSIDE hull when stowed
        var finHinges: [SCNNode] = []
        let finY: Float = isSideBooster ? 1.98 : 2.52
        for i in 0..<4 {
            let a = Float(i) * (Float.pi * 0.5) + Float.pi * 0.25
            let hinge = SCNNode()
            hinge.position = SCNVector3(cos(a) * (coreR + 0.036), finY, sin(a) * (coreR + 0.036))
            // Initialize stowed (+0.48*pi) so unarticulated boosters (e.g. expended FH center core) keep fins folded
            hinge.eulerAngles = SCNVector3(Float.pi * 0.48, -a + Float.pi * 0.5, 0)
            let fin = SpaceXRocketSceneBuilder.makeGridFinNode(width: 0.26, height: 0.24, depth: 0.045, cellsX: 5, cellsY: 5, material: mats.titaniumGrid)
            // Orient fin so -X mounting shaft points radially inward (-Z) and waffle flow axis aligns vertically (Y)
            fin.position = SCNVector3(0, 0, 0.15)
            fin.eulerAngles = SCNVector3(Float.pi * 0.5, -Float.pi * 0.5, 0)
            hinge.addChildNode(fin)
            root.addChildNode(hinge)
            finHinges.append(hinge)
        }

        // 4 hinged carbon-honeycomb landing legs with sleek tapered tips folded flush UP (+Y) -> swing DOWN & OUT to 2.02 rad
        var legHinges: [SCNNode] = []
        for i in 0..<4 {
            let a = Float(i) * (Float.pi * 0.5) + Float.pi * 0.25
            let hinge = SCNNode()
            hinge.position = SCNVector3(cos(a) * (coreR + 0.03), -2.18, sin(a) * (coreR + 0.03))
            hinge.eulerAngles = SCNVector3(0, -a + Float.pi * 0.5, 0)
            let leg = SpaceXRocketSceneBuilder.makeLandingLegNode(length: 1.18, width: 0.13, taperedTip: true)
            leg.position = SCNVector3(0, 0.59, 0)
            leg.eulerAngles = SCNVector3(0, 0, Float.pi)
            hinge.addChildNode(leg)
            root.addChildNode(hinge)
            legHinges.append(hinge)
        }

        let nozzleInner = mats.raptorInner.copy() as! SCNMaterial
        let octaweb = SpaceXRocketSceneBuilder.makeOctaweb9Node(radius: coreR * 1.02, innerMat: nozzleInner)
        octaweb.position = SCNVector3(0, -2.42, 0)
        root.addChildNode(octaweb)

        let plume = SpaceXFlightFX.makePlumeRig(radius: coreR * 1.12, length: 6.4, isMethalox: false)
        plume.root.position = SCNVector3(0, -2.50, 0)
        root.addChildNode(plume.root)

        let plasma = includeReentryFX
            ? SpaceXFlightFX.makeAftEntryPlasmaRig(radius: coreR * 1.08)
            : PlasmaEffectRig(root: SCNNode(), materials: [], sparks: SCNParticleSystem(), light: SCNLight())
        if includeReentryFX {
            plasma.root.position = SCNVector3(0, -2.28, 0)
            root.addChildNode(plasma.root)
        }

        let rcs = includeReentryFX ? attachRCSPair(to: root, radius: coreR, y: finY + 0.14) : []
        return (root, finHinges, legHinges, plume, plasma, rcs, nozzleInner)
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
        return root.flattenedClone()
    }

    /// Detailed steel-lattice Mechazilla catch tower with articulating chopstick catch arms.
    private static func makeMechazillaTowerNode(catchArmsY: Float, mats: SpaceXMaterialLibrary) -> (SCNNode, SCNNode, SCNNode) {
        let tower = SCNNode()
        let lattice = SCNNode()
        let height: Float = 10.6
        let halfW: Float = 0.56
        let steel = mats.titaniumGrid

        // 4 main vertical corner columns
        let corners: [(Float, Float)] = [(-halfW, -halfW), (halfW, -halfW), (-halfW, halfW), (halfW, halfW)]
        let colGeom = SCNCylinder(radius: 0.085, height: CGFloat(height))
        colGeom.materials = [steel]
        for (cx, cz) in corners {
            let col = SCNNode(geometry: colGeom)
            col.position = SCNVector3(cx, height * 0.5, cz)
            lattice.addChildNode(col)
        }

        // Cross-braced lattice bays flattened into 1 draw call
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
                lattice.addChildNode(SpaceXRocketSceneBuilder.makeStrutNode(from: a, to: c, radius: 0.032, material: steel))
                lattice.addChildNode(SpaceXRocketSceneBuilder.makeStrutNode(from: a, to: d, radius: 0.025, material: steel))
                lattice.addChildNode(SpaceXRocketSceneBuilder.makeStrutNode(from: c, to: e, radius: 0.025, material: steel))
            }
        }
        tower.addChildNode(lattice.flattenedClone())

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

    private static func makeConcreteApron(width: CGFloat, depth: CGFloat, label: String, isLZ: Bool) -> SCNNode {
        let cacheKey = "\(label)|\(isLZ)" as NSString
        let tex: NSImage
        if let cached = concreteTextureCache.object(forKey: cacheKey) {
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
            concreteTextureCache.setObject(generated, forKey: cacheKey, cost: 512 * 512 * 4)
            tex = generated
        }
        let mat = SpaceXFlightFX.makeFeatheredGroundMaterial(diffuse: tex, fadeInner: 0.44, fadeOuter: 0.95, roughness: 0.88)
        let plane = SCNPlane(width: width, height: depth)
        plane.materials = [mat]
        let node = SCNNode(geometry: plane)
        node.eulerAngles = SCNVector3(-Float.pi * 0.5, 0, 0)
        node.castsShadow = false
        return node
    }

    private static func makeArcadiaPlanitiaTerrain() -> SCNNode {
        let tex: NSImage
        if let cached = arcadiaTextureCache {
            tex = cached
        } else {
            let generated = SpaceXMaterialLibrary.drawImage(width: 512, height: 512) { ctx, size in
                let cs = CGColorSpaceCreateDeviceRGB()
                let colors: [CGColor] = [
                    CGColor(red: 0.62, green: 0.30, blue: 0.18, alpha: 1),
                    CGColor(red: 0.48, green: 0.22, blue: 0.14, alpha: 1),
                    CGColor(red: 0.34, green: 0.16, blue: 0.11, alpha: 1)
                ]
                if let g = CGGradient(colorsSpace: cs, colors: colors as CFArray, locations: [0, 0.55, 1]) {
                    let c = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
                    ctx.drawRadialGradient(g, startCenter: c, startRadius: 10, endCenter: c, endRadius: size.width * 0.52, options: [])
                }
                // Subtle craters and regolith streaks
                for i in 0..<24 {
                    let cx = CGFloat((i * 197 + 120) % 860) * 0.5 + 40
                    let cy = CGFloat((i * 311 + 140) % 860) * 0.5 + 40
                    let cr = CGFloat(14 + (i * 19) % 44) * 0.5
                    ctx.setStrokeColor(CGColor(red: 0.72, green: 0.40, blue: 0.26, alpha: 0.32))
                    ctx.setLineWidth(2)
                    ctx.strokeEllipse(in: CGRect(x: cx - cr, y: cy - cr, width: cr * 2, height: cr * 2))
                    ctx.setFillColor(CGColor(red: 0.22, green: 0.10, blue: 0.08, alpha: 0.26))
                    ctx.fillEllipse(in: CGRect(x: cx - cr * 0.86, y: cy - cr * 0.86, width: cr * 1.72, height: cr * 1.72))
                }
                // Landing beacon ring
                let c = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
                ctx.setStrokeColor(CGColor(red: 0.96, green: 0.76, blue: 0.52, alpha: 0.65))
                ctx.setLineWidth(3)
                ctx.setLineDash(phase: 0, lengths: [11, 8])
                ctx.strokeEllipse(in: CGRect(x: c.x - 67.5, y: c.y - 67.5, width: 135, height: 135))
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
        ground.castsShadow = false
        root.addChildNode(ground)

        // Scattered low-poly Martian basalt boulders flattened into 1 draw call
        let rockMat = SpaceXMaterialLibrary.pbrMaterial(diffuse: NSColor(calibratedRed: 0.32, green: 0.16, blue: 0.12, alpha: 1), metalness: 0.05, roughness: 0.92, doubleSided: false)
        let bouldersHolder = SCNNode()
        for i in 0..<14 {
            let a = Float(i) * 0.45 + 0.2
            let dist: Float = 2.8 + Float((i * 17) % 10) * 0.38
            let s = 0.12 + Float((i * 11) % 7) * 0.045
            let rock = SCNNode(geometry: SCNBox(width: CGFloat(s * 1.4), height: CGFloat(s * 0.8), length: CGFloat(s * 1.1), chamferRadius: CGFloat(s * 0.32)))
            rock.geometry?.materials = [rockMat]
            rock.position = SCNVector3(cos(a) * dist, s * 0.28, sin(a) * dist)
            rock.eulerAngles = SCNVector3(Float(i) * 0.2, Float(i) * 1.1, 0)
            bouldersHolder.addChildNode(rock)
        }
        root.addChildNode(bouldersHolder.flattenedClone())

        return root
    }

    /// Distant textured Earth or Mars curved limb sphere with atmospheric Fresnel rim glow.
    private static func buildPlanetHorizonDome(isMars: Bool, repository: AtlasRepository?) -> (SCNNode, SCNNode, SCNMaterial) {
        let group = SCNNode()
        let radius: CGFloat = 58.0
        let sphere = SCNSphere(radius: radius)
        sphere.segmentCount = 64
        let texName = isMars ? "mars_day" : "earth_day"
        let cacheKey = texName as NSString
        let fallbackColor = isMars
            ? NSColor(calibratedRed: 0.62, green: 0.28, blue: 0.16, alpha: 1)
            : NSColor(calibratedRed: 0.10, green: 0.28, blue: 0.56, alpha: 1)
        let planetMat = SpaceXMaterialLibrary.pbrMaterial(
            diffuse: planetTextureCache.object(forKey: cacheKey) ?? fallbackColor,
            metalness: 0.0,
            roughness: 0.9,
            doubleSided: false
        )
        if planetTextureCache.object(forKey: cacheKey) == nil, let url = repository?.textureURL(named: texName) {
            let task: Task<NSImage?, Never>
            if let existing = planetLoadTasks[texName] {
                task = existing
            } else {
                let created = Task<NSImage?, Never> {
                    let decoded: (cg: CGImage, cost: Int)? = await Task.detached(priority: .utility) {
                        guard let src = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
                        let opts: [CFString: Any] = [
                            kCGImageSourceCreateThumbnailFromImageAlways: true,
                            kCGImageSourceCreateThumbnailWithTransform: true,
                            kCGImageSourceThumbnailMaxPixelSize: 1024,
                            kCGImageSourceShouldCacheImmediately: true
                        ]
                        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else { return nil }
                        return (cg, cg.bytesPerRow * cg.height)
                    }.value
                    planetLoadTasks[texName] = nil
                    guard !Task.isCancelled, let decoded else { return nil }
                    let img = NSImage(cgImage: decoded.cg, size: NSSize(width: decoded.cg.width, height: decoded.cg.height))
                    planetTextureCache.setObject(img, forKey: cacheKey, cost: decoded.cost)
                    return img
                }
                planetLoadTasks[texName] = created
                task = created
            }
            Task { @MainActor [weak planetMat] in
                if let img = await task.value {
                    planetMat?.diffuse.contents = img
                }
            }
        }
        sphere.materials = [planetMat]
        let planetNode = SCNNode(geometry: sphere)
        planetNode.position = SCNVector3(0, -64.0, -34.0)
        planetNode.eulerAngles = SCNVector3(0.35, -1.2, 0.12)
        group.addChildNode(planetNode)

        // Glowing atmospheric limb halo (back-face only so outer rim fades smoothly to zero)
        let halo = SCNSphere(radius: radius * 1.032)
        halo.segmentCount = 64
        let limbMat = SCNMaterial()
        limbMat.lightingModel = .constant
        limbMat.blendMode = .add
        limbMat.cullMode = .front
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
        return (group, planetNode, limbMat)
    }

    private static func makeMachVaporCone(radius: Float, height: Float) -> (SCNNode, SCNMaterial) {
        // Ordered bottom-to-top (increasing Y) so lathe normals and triangle winding face outward
        let profile: [(Float, Float)] = [
            (radius, -height * 0.5),
            (radius * 0.62, height * 0.08),
            (radius * 0.24, height * 0.5)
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
