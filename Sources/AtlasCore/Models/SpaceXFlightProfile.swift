import Foundation
import simd

// MARK: - Flight Profile Vehicles, Cameras & Milestones

public enum SpaceXFlightVehicle: String, CaseIterable, Identifiable, Sendable {
    case starship
    case falcon9
    case falconHeavy
    case starshipMars

    public var id: String { rawValue }

    public var shortLabel: String {
        switch self {
        case .starship: "Starship"
        case .falcon9: "Falcon 9"
        case .falconHeavy: "Falcon Heavy"
        case .starshipMars: "Mars EDL"
        }
    }

    public var displayTitle: String {
        switch self {
        case .starship: "Starship & Super Heavy"
        case .falcon9: "Falcon 9 Block 5"
        case .falconHeavy: "Falcon Heavy"
        case .starshipMars: "Starship · Mars EDL"
        }
    }

    public var siteLabel: String {
        switch self {
        case .starship: "STARBASE TX · PAD A"
        case .falcon9: "KSC LC-39A → LZ-1"
        case .falconHeavy: "KSC LC-39A → LZ-1 / LZ-2"
        case .starshipMars: "MARS EDL · ARCADIA PLANITIA"
        }
    }

    public var isMarsEDL: Bool { self == .starshipMars }

    public var fuelLabel: String {
        switch self {
        case .starship, .starshipMars: "CH₄"
        case .falcon9, .falconHeavy: "RP-1"
        }
    }

    public var stage1Label: String {
        switch self {
        case .starship: "SUPER HEAVY"
        case .falcon9: "FALCON 9"
        case .falconHeavy: "SIDE BOOSTERS"
        case .starshipMars: "STARSHIP"
        }
    }

    public var stage2Label: String {
        switch self {
        case .starship: "STARSHIP"
        case .falcon9, .falconHeavy: "STAGE 2"
        case .starshipMars: "ATTITUDE & TPS"
        }
    }

    public var linkedRocketID: SpaceXRocketID {
        switch self {
        case .starship: .starship
        case .falcon9: .falcon9
        case .falconHeavy: .falconHeavy
        case .starshipMars: .starshipMars
        }
    }

    public var linkedMissionID: String {
        isMarsEDL ? "starship-mars" : "earth-launch"
    }

    public var durationSeconds: Int {
        switch self {
        case .starship: 415
        case .falcon9: 490
        case .falconHeavy: 500
        case .starshipMars: 420
        }
    }

    public var loopCycleSeconds: Double { 28.0 }
    public var touchdownHoldSeconds: Double { 2.5 }

    private static let starshipMilestones: [SpaceXFlightMilestone] = [
        SpaceXFlightMilestone(id: "ss-liftoff", t: 0.00, tickLabel: "LIFTOFF", calloutLabel: "LIFTOFF"),
        SpaceXFlightMilestone(id: "ss-maxq", t: 0.15, tickLabel: "MAX-Q", calloutLabel: "MAX-Q"),
        SpaceXFlightMilestone(id: "ss-meco", t: 0.36, tickLabel: "MECO", calloutLabel: "MOST ENGINES CUTOFF"),
        SpaceXFlightMilestone(id: "ss-hotstage", t: 0.39, tickLabel: "HOT-STAGE", calloutLabel: "HOT-STAGE SEP"),
        SpaceXFlightMilestone(id: "ss-boostback", t: 0.42, tickLabel: "BOOSTBACK", calloutLabel: "BOOSTBACK BURN"),
        SpaceXFlightMilestone(id: "ss-return", t: 0.56, tickLabel: "RETURN", calloutLabel: "GRID FIN GUIDANCE"),
        SpaceXFlightMilestone(id: "ss-entry", t: 0.72, tickLabel: "ENTRY", calloutLabel: "AERO ENTRY"),
        SpaceXFlightMilestone(id: "ss-landing", t: 0.87, tickLabel: "BURN", calloutLabel: "LANDING BURN"),
        SpaceXFlightMilestone(id: "ss-catch", t: 0.965, tickLabel: "CATCH", calloutLabel: "MECHAZILLA CATCH")
    ]

    private static let falcon9Milestones: [SpaceXFlightMilestone] = [
        SpaceXFlightMilestone(id: "f9-liftoff", t: 0.00, tickLabel: "LIFTOFF", calloutLabel: "LIFTOFF"),
        SpaceXFlightMilestone(id: "f9-maxq", t: 0.15, tickLabel: "MAX-Q", calloutLabel: "MAX-Q"),
        SpaceXFlightMilestone(id: "f9-meco", t: 0.30, tickLabel: "MECO", calloutLabel: "MECO & STAGE SEP"),
        SpaceXFlightMilestone(id: "f9-boostback", t: 0.34, tickLabel: "BOOSTBACK", calloutLabel: "BOOSTBACK BURN"),
        SpaceXFlightMilestone(id: "f9-fairing", t: 0.44, tickLabel: "FAIRING", calloutLabel: "FAIRING SEP"),
        SpaceXFlightMilestone(id: "f9-gridfins", t: 0.54, tickLabel: "FINS", calloutLabel: "GRID FINS DEPLOY"),
        SpaceXFlightMilestone(id: "f9-entry", t: 0.71, tickLabel: "ENTRY", calloutLabel: "ENTRY BURN"),
        SpaceXFlightMilestone(id: "f9-landing", t: 0.87, tickLabel: "BURN", calloutLabel: "LANDING BURN & LEGS"),
        SpaceXFlightMilestone(id: "f9-lz1", t: 0.965, tickLabel: "LZ-1", calloutLabel: "LZ-1 TOUCHDOWN")
    ]

    private static let falconHeavyMilestones: [SpaceXFlightMilestone] = [
        SpaceXFlightMilestone(id: "fh-liftoff", t: 0.00, tickLabel: "LIFTOFF", calloutLabel: "LIFTOFF"),
        SpaceXFlightMilestone(id: "fh-maxq", t: 0.15, tickLabel: "MAX-Q", calloutLabel: "MAX-Q"),
        SpaceXFlightMilestone(id: "fh-beco", t: 0.28, tickLabel: "BECO", calloutLabel: "SIDE BOOSTER SEP"),
        SpaceXFlightMilestone(id: "fh-boostback", t: 0.34, tickLabel: "BOOSTBACK", calloutLabel: "DUAL BOOSTBACK"),
        SpaceXFlightMilestone(id: "fh-meco", t: 0.42, tickLabel: "MECO", calloutLabel: "CENTER CORE MECO"),
        SpaceXFlightMilestone(id: "fh-fairing", t: 0.48, tickLabel: "FAIRING", calloutLabel: "FAIRING SEP"),
        SpaceXFlightMilestone(id: "fh-entry", t: 0.71, tickLabel: "ENTRY", calloutLabel: "ENTRY BURN"),
        SpaceXFlightMilestone(id: "fh-landing", t: 0.87, tickLabel: "BURN", calloutLabel: "LANDING BURN & LEGS"),
        SpaceXFlightMilestone(id: "fh-touchdown", t: 0.965, tickLabel: "LZ-1/2", calloutLabel: "LZ-1 / LZ-2 TOUCHDOWN")
    ]

    private static let starshipMarsMilestones: [SpaceXFlightMilestone] = [
        SpaceXFlightMilestone(id: "sm-entry", t: 0.00, tickLabel: "ENTRY", calloutLabel: "ENTRY INTERFACE"),
        SpaceXFlightMilestone(id: "sm-heating", t: 0.16, tickLabel: "HEATING", calloutLabel: "PEAK HEATING"),
        SpaceXFlightMilestone(id: "sm-belly", t: 0.48, tickLabel: "BELLY-FLOP", calloutLabel: "BELLY-FLOP DESCENT"),
        SpaceXFlightMilestone(id: "sm-flip", t: 0.76, tickLabel: "FLIP", calloutLabel: "SUPERSONIC FLIP"),
        SpaceXFlightMilestone(id: "sm-burn", t: 0.87, tickLabel: "BURN", calloutLabel: "LANDING BURN & LEGS"),
        SpaceXFlightMilestone(id: "sm-touchdown", t: 0.965, tickLabel: "LANDING", calloutLabel: "ARCADIA TOUCHDOWN")
    ]

    public var milestones: [SpaceXFlightMilestone] {
        switch self {
        case .starship: Self.starshipMilestones
        case .falcon9: Self.falcon9Milestones
        case .falconHeavy: Self.falconHeavyMilestones
        case .starshipMars: Self.starshipMarsMilestones
        }
    }

    public static func from(rocketID: SpaceXRocketID) -> SpaceXFlightVehicle {
        switch rocketID {
        case .falcon9: .falcon9
        case .falconHeavy: .falconHeavy
        case .starshipMars: .starshipMars
        case .starship, .dragon2, .falcon1: .starship
        }
    }
}

public enum SpaceXCameraMode: String, CaseIterable, Identifiable, Sendable {
    case director = "Director"
    case chase = "Chase"
    case wideArc = "Wide"

    public var id: String { rawValue }
}

public struct SpaceXFlightMilestone: Identifiable, Hashable, Sendable {
    public let id: String
    public let t: Double
    public let tickLabel: String
    public let calloutLabel: String
}

public struct SpaceXStageTransform: Sendable {
    public let position: SIMD3<Float>
    public let euler: SIMD3<Float>
    public let visible: Bool

    public static let hidden = SpaceXStageTransform(position: .zero, euler: .zero, visible: false)
}

public enum SpaceXEngineRingMode: Sendable {
    case off
    case center
    case innerMid
    case all
}

public struct SpaceXFlightState: Sendable {
    public let vehicle: SpaceXFlightVehicle
    public let progress: Double

    // Primary / Stage 1 telemetry
    public let missionSeconds: Int
    public let altitudeKm: Double
    public let velocityKmh: Double
    public let machNumber: Double
    public let gLoad: Double
    public let phaseTitle: String
    public let activeMilestoneID: String
    /// 0 = dense sea-level / Mars ground atmosphere, 1 = orbital vacuum / space
    public let atmosphereFraction: Float

    // Authentic SpaceX webcast dual-stage telemetry
    public let stage1LoxFraction: Double
    public let stage1FuelFraction: Double
    public let stage1ActiveEngines: Int
    /// Pitch from vertical upright (0° = upright, 90° = horizontal nose-forward belly-down)
    public let vehiclePitchDeg: Double
    public let tpsTemperatureC: Double

    public let hasUpperStageTelemetry: Bool
    public let upperAltitudeKm: Double
    public let upperVelocityKmh: Double
    public let upperLoxFraction: Double
    public let upperFuelFraction: Double
    public let upperActiveEngines: Int

    // Stage transforms (primary vehicle is `booster` on Earth, or the Ship on Mars EDL)
    public let booster: SpaceXStageTransform
    public let upperStage: SpaceXStageTransform
    public let leftBooster: SpaceXStageTransform
    public let rightBooster: SpaceXStageTransform
    public let fairingLeft: SpaceXStageTransform
    public let fairingRight: SpaceXStageTransform
    public let payload: SpaceXStageTransform

    // Articulations (0...1)
    public let gridFinDeploy: Float
    public let landingLegDeploy: Float
    public let fairingSplit: Float
    public let chopstickClose: Float
    public let fwdFlapDeflect: Float
    public let aftFlapDeflect: Float

    // FX Intensities (0...1)
    public let boosterThrottle: Float
    public let boosterEngineRingMode: SpaceXEngineRingMode
    public let upperStageThrottle: Float
    public let sideBoosterThrottle: Float
    public let rcsIntensity: Float
    public let reentryPlasma: Float
    public let heatShieldGlow: Float
    public let padSteam: Float
    public let landingDust: Float
    public let machCone: Float
    public let cameraShake: Float

    // Ground & orbital backdrop cues
    public let planetHorizonReveal: Float
    public let groundPadOpacity: Float

    // Camera presets
    public let directorTarget: SIMD3<Float>
    public let directorEyeOffset: SIMD3<Float>
    public let directorFOV: Float
    public let chaseTarget: SIMD3<Float>
    public let chaseEyeOffset: SIMD3<Float>
    public let wideArcTarget: SIMD3<Float>
    public let wideArcEyeOffset: SIMD3<Float>

    public func cameraPreset(for mode: SpaceXCameraMode) -> (target: SIMD3<Float>, eyeOffset: SIMD3<Float>, fov: Float) {
        switch mode {
        case .director: (directorTarget, directorEyeOffset, directorFOV)
        case .chase: (chaseTarget, chaseEyeOffset, 42)
        case .wideArc: (wideArcTarget, wideArcEyeOffset, 38)
        }
    }
}

// MARK: - Deterministic Flight Choreography Evaluator

public enum SpaceXFlightSimulator {
    /// Starbase Pad A (true RTLS tower catch!) and Cape Canaveral pads
    public static let starshipPadAX: Float = -7.0
    public static let earthLaunchX: Float = -11.0
    public static let earthCatchX: Float = 8.0
    public static let falconHeavyLZ1 = SIMD3<Float>(6.4, 0, -1.2)
    public static let falconHeavyLZ2 = SIMD3<Float>(10.6, 0, 1.2)

    /// Vertical offsets from each stage's CoM pivot to its contact point
    public static let starshipMountBaseY: Float = 1.65
    public static let starshipBoosterPivotToBottom: Float = 2.27
    public static let starshipCatchArmsY: Float = 6.20
    public static let starshipBoosterPivotToCatchPin: Float = 2.20
    public static let starshipStackOffsetY: Float = 4.65

    public static let falconMountBaseY: Float = 0.35
    public static let falconBoosterPivotToBottom: Float = 2.52
    public static let falconBoosterPivotToLegs: Float = 2.68
    public static let falconStackOffsetY: Float = 3.39

    /// Distance from Mars Starship pivot to deployed crush-core foot pads (clears RVac bells at -2.80)
    public static let marsLegTouchdownY: Float = 3.00

    public static func evaluate(vehicle: SpaceXFlightVehicle, progress rawProgress: Double) -> SpaceXFlightState {
        let t = rawProgress.isFinite ? max(0.0, min(1.0, rawProgress)) : 0.0
        switch vehicle {
        case .starship: return evaluateStarship(t: t)
        case .falcon9: return evaluateFalcon9(t: t)
        case .falconHeavy: return evaluateFalconHeavy(t: t)
        case .starshipMars: return evaluateStarshipMars(t: t)
        }
    }

    // MARK: - 1. Starship & Super Heavy (True Starbase Pad A RTLS, Engine-Off Aero Entry)

    private static func evaluateStarship(t: Double) -> SpaceXFlightState {
        let f = Float(t)
        let launchY = starshipMountBaseY + starshipBoosterPivotToBottom // 3.92
        let catchY = starshipCatchArmsY - starshipBoosterPivotToCatchPin // 4.00
        let mecoT: Float = 0.36
        let sepT: Float = 0.39
        let sepPos = SIMD3<Float>(starshipPadAX + 16.5, launchY + 26.5, 0)
        let flipPeak = SIMD3<Float>(starshipPadAX + 20.5, launchY + 34.0, 0)
        let boostEnd = SIMD3<Float>(starshipPadAX + 6.2, launchY + 31.2, 0)
        let entryPos = SIMD3<Float>(starshipPadAX + 1.5, 16.8, 0)
        let hoverPos = SIMD3<Float>(starshipPadAX, catchY + 1.8, 0)
        let catchPos = SIMD3<Float>(starshipPadAX, catchY, 0)

        let bPos: SIMD3<Float>
        let bPitchZ: Float
        let bThrottle: Float
        let ringMode: SpaceXEngineRingMode
        let activeEngines: Int
        let rcs: Float
        let plasma: Float
        let steam: Float
        var dust: Float = 0
        let mach: Float
        let shake: Float
        let chopsticks: Float

        if f <= sepT {
            // Liftoff vertically clearing the tower, then gravity turn downrange
            let u = f / sepT
            let horiz = u > 0.10 ? pow((u - 0.10) / 0.90, 1.75) : 0.0
            let rise = pow(u, 1.60)
            bPos = SIMD3(starshipPadAX + 16.5 * horiz, launchY + 26.5 * rise, 0)
            bPitchZ = -0.82 * smootherstep(remap(u, 0.12, 0.96))

            if f < mecoT {
                bThrottle = 1.0
                ringMode = .all
                activeEngines = 33
            } else {
                // MECO: 30 engines shut down, 3 center Raptors stay lit during hot-staging
                bThrottle = 0.32
                ringMode = .center
                activeEngines = 3
            }
            rcs = 0
            plasma = 0
            // Brief deluge steam hugs Pad A flame trench and clears fast
            steam = pow(max(0, 1.0 - remap(f, 0.0, 0.065)), 1.6)
            mach = bell(u, center: 0.40, width: 0.16) * 0.85
            shake = lerp(0.80, 0.14, u) * (f < 0.06 ? 1.0 : (0.55 + mach * 0.45))
            chopsticks = 0
        } else {
            steam = 0
            mach = 0

            if f < 0.43 {
                // Immediate flip toward Pad A right after hot-stage separation
                let u = smootherstep(remap(f, sepT, 0.43))
                bPos = quadBezier(sepPos, SIMD3(sepPos.x + 2.8, sepPos.y + 4.8, 0), flipPeak, u)
                bPitchZ = lerp(-0.82, 0.50, u)
                let ramp = smootherstep(remap(f, 0.405, 0.43))
                bThrottle = lerp(0.28, 0.86, ramp)
                ringMode = ramp > 0.35 ? .innerMid : .center
                activeEngines = ramp > 0.35 ? 13 : 3
                rcs = bell(f, center: 0.40, width: 0.03) * 0.9
                plasma = 0
                shake = 0.14 + 0.16 * ramp
                chopsticks = 0
            } else if f < 0.55 {
                // 13-Raptor Boostback Burn back toward Starbase Pad A
                let u = smootherstep(remap(f, 0.43, 0.55))
                bPos = quadBezier(flipPeak, SIMD3(flipPeak.x - 4.5, flipPeak.y + 3.0, 0), boostEnd, u)
                bPitchZ = lerp(0.50, 0.60, u)
                bThrottle = smoothGate(f, inStart: 0.425, inEnd: 0.44, outStart: 0.52, outEnd: 0.55) * 0.88
                ringMode = bThrottle > 0.08 ? .innerMid : .off
                activeEngines = bThrottle > 0.08 ? 13 : 0
                rcs = 0.22 * (1.0 - bThrottle)
                plasma = 0
                shake = 0.24 * bThrottle
                chopsticks = 0
            } else if f < 0.87 {
                // Engine-off coast & aerodynamic grid-fin descent (real Super Heavy skips entry burn!)
                let u = smootherstep(remap(f, 0.55, 0.87))
                bPos = quadBezier(boostEnd, SIMD3(starshipPadAX + 3.0, 21.0, 0), SIMD3(starshipPadAX + 0.5, 11.4, 0), u)
                bPitchZ = lerp(0.60, 0.06, smootherstep(remap(f, 0.55, 0.84)))
                bThrottle = 0.0
                ringMode = .off
                activeEngines = 0
                rcs = 0.28 * bell(f, center: 0.59, width: 0.05)
                // Subtle natural aero plasma glow on aft skirt (no retropropulsion)
                plasma = smoothGate(f, inStart: 0.67, inEnd: 0.72, outStart: 0.79, outEnd: 0.84) * 0.48
                shake = 0.22 * plasma
                chopsticks = remap(f, 0.79, 0.87) * 0.14
            } else if f < 0.942 {
                // Precision 13 → 3 Raptor landing burn
                let u = smootherstep(remap(f, 0.87, 0.942))
                bPos = lerp(SIMD3(starshipPadAX + 0.5, 11.4, 0), hoverPos, u)
                bPitchZ = lerp(0.06, 0.0, smootherstep(remap(f, 0.87, 0.925)))
                let landingGate = smoothGate(f, inStart: 0.865, inEnd: 0.882, outStart: 0.96, outEnd: 0.975)
                let useMid = f < 0.922
                bThrottle = landingGate * (useMid ? 0.92 : 0.54)
                ringMode = useMid ? .innerMid : .center
                activeEngines = useMid ? 13 : 3
                rcs = 0.16 * (1.0 - remap(f, 0.91, 0.942))
                plasma = 0
                dust = landingGate * remap(f, 0.89, 0.942) * 0.48
                shake = 0.26 * bThrottle
                chopsticks = lerp(0.14, 0.38, remap(f, 0.89, 0.942))
            } else {
                // Final hover slide & chopstick catch on the SAME Pad A tower!
                let u = smootherstep(remap(f, 0.942, 0.975))
                bPos = lerp(hoverPos, catchPos, u)
                bPitchZ = 0
                bThrottle = max(0, 1.0 - remap(f, 0.942, 0.966)) * 0.38
                ringMode = bThrottle > 0.04 ? .center : .off
                activeEngines = bThrottle > 0.04 ? 3 : 0
                rcs = 0
                plasma = 0
                dust = max(0, 1.0 - remap(f, 0.945, 0.992)) * 0.35
                shake = bell(f, center: 0.966, width: 0.015) * 0.22
                chopsticks = lerp(0.38, 1.0, smootherstep(remap(f, 0.954, 0.985)))
            }
        }
        _ = entryPos

        // Starship Upper Stage rides atop booster, then hot-stages into orbital ascent
        let bUp = SIMD3<Float>(-sin(bPitchZ), cos(bPitchZ), 0)
        let shipTransform: SpaceXStageTransform
        let shipThrottle: Float
        let upperEngines: Int
        if f < sepT {
            shipTransform = SpaceXStageTransform(
                position: bPos + bUp * starshipStackOffsetY,
                euler: SIMD3(0, 0, bPitchZ),
                visible: true
            )
            // Hot-staging ignites 6 Raptors slightly before physical separation
            let hotStart = smoothGate(f, inStart: 0.376, inEnd: 0.388, outStart: 1.0, outEnd: 1.1)
            shipThrottle = hotStart
            upperEngines = hotStart > 0.15 ? 6 : 0
        } else {
            let su = remap(f, sepT, 0.80)
            let sepShipStart = sepPos + bUpAtStarshipSep * starshipStackOffsetY
            let shipEnd = SIMD3<Float>(46.0, 52.0, -2.5)
            let sp = quadBezier(sepShipStart, SIMD3(sepShipStart.x + 15.0, sepShipStart.y + 11.0, -0.6), shipEnd, smootherstep(su))
            let spPitch = lerp(-0.82, -1.36, smootherstep(su))
            shipTransform = SpaceXStageTransform(position: sp, euler: SIMD3(0, 0, spPitch), visible: f < 0.80)
            shipThrottle = 1.0
            upperEngines = 6
        }

        // Stage 1 (Booster) telemetry
        let altKm: Double = {
            if f <= sepT { return 72.0 * pow(Double(f / sepT), 1.65) }
            if f <= 0.56 { return 72.0 + 38.0 * sin(Double(remap(f, sepT, 0.56)) * .pi * 0.5) }
            if f >= 0.968 { return 0.0 }
            return max(0.0, 110.0 * pow(1.0 - Double(remap(f, 0.56, 0.968)), 1.48))
        }()
        let velKmh: Double = {
            if f >= 0.968 { return 0.0 }
            if f <= mecoT { return 5_850.0 * pow(Double(f / mecoT), 1.16) }
            if f <= sepT { return lerp(5_850.0, 5_650.0, Double(remap(f, mecoT, sepT))) }
            if f <= 0.54 { return lerp(5_650.0, 1_850.0, Double(remap(f, sepT, 0.54))) }
            if f <= 0.72 { return lerp(1_850.0, 4_850.0, Double(sin(Double(remap(f, 0.54, 0.72)) * .pi * 0.5))) }
            if f <= 0.87 { return lerp(4_850.0, 1_150.0, Double(remap(f, 0.72, 0.87))) }
            return max(0.0, lerp(1_150.0, 0.0, Double(smootherstep(remap(f, 0.87, 0.968)))))
        }()

        // Stage 2 (Ship) independent telemetry — climbs to orbital insertion while Booster returns
        let upperAltKm: Double = f <= sepT
            ? altKm
            : lerp(72.0, 188.0, Double(smootherstep(remap(f, sepT, 1.0))))
        let upperVelKmh: Double = f <= sepT
            ? velKmh
            : lerp(5_650.0, 24_800.0, Double(pow(remap(f, sepT, 1.0), 0.92)))

        // Propellant depletion curves (Booster keeps ~2% landing reserve at catch)
        let s1Lox = stage1Propellant(f: f, burnEnd: mecoT, boostback: (0.425, 0.55), landing: (0.865, 0.968), atSep: 0.14, atBBEnd: 0.06, reserve: 0.02)
        let s1Fuel = max(0.015, s1Lox - 0.008)
        let s2Lox = f <= 0.376 ? 1.0 : max(0.18, lerp(1.0, 0.22, Double(remap(f, 0.376, 1.0))))
        let s2Fuel = f <= 0.376 ? 1.0 : max(0.16, lerp(1.0, 0.20, Double(remap(f, 0.376, 1.0))))

        let atmo = clamp01(Float(altKm / 92.0))
        let gLoad: Double = {
            if f >= 0.968 { return 1.0 }
            if f > 0.55 && f < 0.67 { return 0.0 } // ballistic microgravity coast
            return max(0.0, (bThrottle > 0.05 ? Double(bThrottle) * 3.4 : 0.0) + Double(plasma) * 3.8 + (f <= sepT ? 0.6 : 0.0))
        }()
        let milestone = activeMilestone(for: .starship, t: t)

        let (dirTarget, dirOffset, dirFOV) = starshipDirectorCamera(f: f, bPos: bPos, shipPos: shipTransform.position)
        let chaseOffset = SIMD3<Float>(-5.5 * cos(atmo * 0.4), 2.8, 12.2)
        let wideTarget = SIMD3<Float>(2.0, 14.5, 0)
        let wideOffset = SIMD3<Float>(0, 2.5, 58.0)

        return SpaceXFlightState(
            vehicle: .starship,
            progress: t,
            missionSeconds: Int(t * Double(SpaceXFlightVehicle.starship.durationSeconds)),
            altitudeKm: altKm,
            velocityKmh: velKmh,
            machNumber: velKmh / 1225.0,
            gLoad: gLoad,
            phaseTitle: milestone.calloutLabel,
            activeMilestoneID: milestone.id,
            atmosphereFraction: atmo,
            stage1LoxFraction: s1Lox,
            stage1FuelFraction: s1Fuel,
            stage1ActiveEngines: activeEngines,
            vehiclePitchDeg: Double(abs(bPitchZ) * 180.0 / .pi),
            tpsTemperatureC: 20.0 + Double(plasma) * 900.0,
            hasUpperStageTelemetry: true,
            upperAltitudeKm: upperAltKm,
            upperVelocityKmh: upperVelKmh,
            upperLoxFraction: s2Lox,
            upperFuelFraction: s2Fuel,
            upperActiveEngines: upperEngines,
            booster: SpaceXStageTransform(position: bPos, euler: SIMD3(0, 0, bPitchZ), visible: true),
            upperStage: shipTransform,
            leftBooster: .hidden,
            rightBooster: .hidden,
            fairingLeft: .hidden,
            fairingRight: .hidden,
            payload: .hidden,
            gridFinDeploy: 1.0,
            landingLegDeploy: 0.0,
            fairingSplit: 0.0,
            chopstickClose: chopsticks,
            fwdFlapDeflect: 0.0,
            aftFlapDeflect: 0.0,
            boosterThrottle: bThrottle,
            boosterEngineRingMode: ringMode,
            upperStageThrottle: shipThrottle,
            sideBoosterThrottle: 0.0,
            rcsIntensity: rcs,
            reentryPlasma: plasma,
            heatShieldGlow: 0.0,
            padSteam: steam,
            landingDust: dust,
            machCone: mach,
            cameraShake: shake,
            planetHorizonReveal: smootherstep(remap(atmo, 0.25, 0.85)),
            groundPadOpacity: 1.0 - smootherstep(remap(atmo, 0.22, 0.65)) * 0.85,
            directorTarget: dirTarget,
            directorEyeOffset: dirOffset,
            directorFOV: dirFOV,
            chaseTarget: bPos,
            chaseEyeOffset: chaseOffset,
            wideArcTarget: wideTarget,
            wideArcEyeOffset: wideOffset
        )
    }

    private static let bUpAtStarshipSep = SIMD3<Float>(-sin(-0.82), cos(-0.82), 0)

    private static func starshipDirectorCamera(f: Float, bPos: SIMD3<Float>, shipPos: SIMD3<Float>) -> (SIMD3<Float>, SIMD3<Float>, Float) {
        if f < 0.10 {
            let u = smootherstep(remap(f, 0.0, 0.10))
            return (
                lerp(SIMD3(starshipPadAX, 3.8, 0), bPos + SIMD3(0, 0.4, 0), u),
                lerp(SIMD3(7.6, 2.0, 19.5), SIMD3(4.8, 1.4, 19.5), u),
                40
            )
        } else if f < 0.32 {
            let u = smootherstep(remap(f, 0.10, 0.32))
            return (
                bPos + SIMD3(0.4, 1.8, 0),
                lerp(SIMD3(4.5, 1.4, 17.5), SIMD3(0.6, 0.6, 19.2), u),
                38
            )
        } else if f < 0.48 {
            let mid = f < 0.415 ? lerp(bPos, shipPos, 0.30) : bPos + SIMD3(0, 0.6, 0)
            let u = smootherstep(remap(f, 0.32, 0.48))
            return (
                mid,
                lerp(SIMD3(0.6, 0.6, 19.2), SIMD3(-3.8, 1.8, 16.5), u),
                36
            )
        } else if f < 0.72 {
            let u = smootherstep(remap(f, 0.48, 0.72))
            return (
                bPos + SIMD3(0, 0.2, 0),
                lerp(SIMD3(-3.8, 1.8, 16.5), SIMD3(-4.8, 2.2, 15.8), u),
                38
            )
        } else if f < 0.86 {
            let u = smootherstep(remap(f, 0.72, 0.86))
            return (
                bPos + SIMD3(0, -0.4, 0),
                lerp(SIMD3(-4.8, 2.2, 15.8), SIMD3(6.8, -0.8, 16.2), u),
                40
            )
        } else {
            let u = smootherstep(remap(f, 0.86, 0.965))
            return (
                lerp(bPos, SIMD3(starshipPadAX, 3.9, 0), u * 0.84),
                lerp(SIMD3(6.8, -0.8, 16.2), SIMD3(8.6, 0.9, 18.2), u),
                38
            )
        }
    }

    // MARK: - 2. Falcon 9 Block 5 (Boostback BEFORE Fairing Sep + LZ-1)

    private static func evaluateFalcon9(t: Double) -> SpaceXFlightState {
        let f = Float(t)
        let launchY = falconMountBaseY + falconBoosterPivotToBottom // 2.87
        let landY = falconBoosterPivotToLegs // 2.68
        let sepT: Float = 0.30

        let bPos: SIMD3<Float>
        let bPitchZ: Float
        let bThrottle: Float
        let ringMode: SpaceXEngineRingMode
        let activeEngines: Int
        let rcs: Float
        let plasma: Float
        let steam: Float
        let dust: Float
        let mach: Float
        let shake: Float
        let finsDeploy: Float
        let legsDeploy: Float

        if f <= sepT {
            let u = f / sepT
            bPos = SIMD3(earthLaunchX + 13.0 * pow(u, 1.85), launchY + 25.5 * pow(u, 1.65), 0)
            bPitchZ = -0.78 * smootherstep(remap(u, 0.14, 0.96))
            bThrottle = f < 0.28 ? 1.0 : 0.0
            ringMode = bThrottle > 0.05 ? .all : .off
            activeEngines = bThrottle > 0.05 ? 9 : 0
            rcs = 0
            plasma = 0
            steam = pow(max(0, 1.0 - remap(f, 0.0, 0.065)), 1.6)
            dust = 0
            mach = bell(u, center: 0.48, width: 0.16) * 0.82
            shake = lerp(0.75, 0.14, u)
            finsDeploy = 0
            legsDeploy = 0
        } else {
            let sepPos = SIMD3<Float>(earthLaunchX + 13.0, launchY + 25.5, 0)
            let flipPeak = SIMD3<Float>(earthLaunchX + 16.5, launchY + 31.8, 0)
            let boostEnd = SIMD3<Float>(earthCatchX + 5.8, launchY + 30.8, 0)
            let entryPos = SIMD3<Float>(earthCatchX + 1.0, 12.2, 0)
            let landPos = SIMD3<Float>(earthCatchX, landY, 0)
            steam = 0
            mach = 0
            finsDeploy = smootherstep(remap(f, 0.49, 0.57))
            legsDeploy = smootherstep(remap(f, 0.875, 0.95))

            if f < 0.355 {
                let u = smootherstep(remap(f, sepT, 0.355))
                bPos = quadBezier(sepPos, SIMD3(sepPos.x + 2.4, sepPos.y + 4.2, 0), flipPeak, u)
                bPitchZ = lerp(-0.78, 0.46, u)
                bThrottle = 0
                ringMode = .off
                activeEngines = 0
                rcs = bell(f, center: 0.328, width: 0.025) * 0.85
                plasma = 0
                dust = 0
                shake = 0.03
            } else if f < 0.455 {
                // Boostback burn happens BEFORE fairing separation!
                let u = smootherstep(remap(f, 0.355, 0.455))
                bPos = quadBezier(flipPeak, SIMD3(flipPeak.x - 3.6, flipPeak.y + 3.0, 0), boostEnd, u)
                bPitchZ = lerp(0.46, 0.58, u)
                bThrottle = smoothGate(f, inStart: 0.34, inEnd: 0.365, outStart: 0.425, outEnd: 0.455) * 0.88
                ringMode = bThrottle > 0.08 ? .innerMid : .off
                activeEngines = bThrottle > 0.08 ? 3 : 0
                rcs = 0.22 * (1.0 - bThrottle)
                plasma = 0
                dust = 0
                shake = 0.20 * bThrottle
            } else if f < 0.685 {
                let u = smootherstep(remap(f, 0.455, 0.685))
                bPos = lerp(boostEnd, entryPos + SIMD3(1.6, 5.8, 0), u)
                bPitchZ = lerp(0.58, 0.14, u)
                bThrottle = 0
                ringMode = .off
                activeEngines = 0
                rcs = 0.25 * bell(f, center: 0.58, width: 0.05)
                plasma = remap(f, 0.64, 0.685) * 0.36
                dust = 0
                shake = 0.08 * plasma
            } else if f < 0.81 {
                let u = smootherstep(remap(f, 0.685, 0.81))
                bPos = lerp(entryPos + SIMD3(1.6, 5.8, 0), SIMD3(earthCatchX + 0.4, 9.8, 0), u)
                bPitchZ = lerp(0.14, 0.05, u)
                bThrottle = smoothGate(f, inStart: 0.695, inEnd: 0.715, outStart: 0.765, outEnd: 0.80) * 0.74
                ringMode = bThrottle > 0.08 ? .innerMid : .off
                activeEngines = bThrottle > 0.08 ? 3 : 0
                rcs = 0.12
                plasma = smoothGate(f, inStart: 0.66, inEnd: 0.70, outStart: 0.76, outEnd: 0.81) * 0.80
                dust = 0
                shake = 0.26 * max(bThrottle, plasma * 0.7)
            } else {
                let u = smootherstep(remap(f, 0.81, 0.965))
                bPos = lerp(SIMD3(earthCatchX + 0.4, 9.8, 0), landPos, u)
                bPitchZ = lerp(0.05, 0.0, smootherstep(remap(f, 0.81, 0.93)))
                bThrottle = f < 0.965 ? smoothGate(f, inStart: 0.855, inEnd: 0.875, outStart: 0.948, outEnd: 0.967) * 0.82 : 0.0
                ringMode = bThrottle > 0.05 ? .center : .off
                activeEngines = bThrottle > 0.05 ? 1 : 0
                rcs = 0.18 * (1.0 - remap(f, 0.90, 0.965))
                plasma = 0
                dust = smoothGate(f, inStart: 0.89, inEnd: 0.945, outStart: 0.965, outEnd: 1.0) * 0.62
                shake = 0.20 * bThrottle + bell(f, center: 0.966, width: 0.015) * 0.18
            }
        }

        // Upper stage + clamshell fairing separation (after boostback begins!)
        let bUp = SIMD3<Float>(-sin(bPitchZ), cos(bPitchZ), 0)
        let sepShipUp = SIMD3<Float>(-sin(-0.78), cos(-0.78), 0)
        let sepStage2Pos = SIMD3<Float>(earthLaunchX + 13.0, launchY + 25.5, 0) + sepShipUp * falconStackOffsetY
        let s2Pos: SIMD3<Float>
        let s2Pitch: Float
        let s2Visible: Bool
        let s2Throttle: Float
        let fairingSplit = smootherstep(remap(f, 0.44, 0.55))

        if f < sepT {
            s2Pos = bPos + bUp * falconStackOffsetY
            s2Pitch = bPitchZ
            s2Visible = true
            s2Throttle = 0
        } else {
            let su = remap(f, sepT, 0.78)
            s2Pos = quadBezier(sepStage2Pos, SIMD3(sepStage2Pos.x + 13.0, sepStage2Pos.y + 10.5, -0.5), SIMD3(40.0, 49.0, -2.0), smootherstep(su))
            s2Pitch = lerp(-0.78, -1.30, smootherstep(su))
            s2Visible = f < 0.78
            s2Throttle = f > 0.315 ? 1.0 : 0.0
        }

        let s2Up = SIMD3<Float>(-sin(s2Pitch), cos(s2Pitch), 0)
        let s2Right = SIMD3<Float>(cos(s2Pitch), sin(s2Pitch), 0)
        let fairingBase = s2Pos + s2Up * 1.72
        let fairingL = SpaceXStageTransform(
            position: fairingBase - s2Right * (fairingSplit * 1.65) + s2Up * (fairingSplit * 0.35),
            euler: SIMD3(0, 0, s2Pitch + fairingSplit * 0.55),
            visible: s2Visible && fairingSplit < 0.99
        )
        let fairingR = SpaceXStageTransform(
            position: fairingBase + s2Right * (fairingSplit * 1.65) + s2Up * (fairingSplit * 0.35),
            euler: SIMD3(0, 0, s2Pitch - fairingSplit * 0.55),
            visible: s2Visible && fairingSplit < 0.99
        )
        let payloadT = SpaceXStageTransform(
            position: fairingBase - s2Up * 0.14 + s2Up * (fairingSplit * 0.25),
            euler: SIMD3(0, fairingSplit * 0.6, s2Pitch),
            visible: s2Visible && fairingSplit > 0.02
        )

        let altKm: Double = {
            if f <= 0.30 { return 70.0 * pow(Double(f / 0.30), 1.65) }
            if f <= 0.48 { return 70.0 + 44.0 * sin(Double(remap(f, 0.30, 0.48)) * .pi * 0.5) }
            if f >= 0.965 { return 0.0 }
            return max(0.0, 114.0 * pow(1.0 - Double(remap(f, 0.48, 0.965)), 1.48))
        }()
        let velKmh: Double = {
            if f >= 0.965 { return 0.0 }
            if f <= 0.30 { return 6_400.0 * pow(Double(f / 0.30), 1.18) }
            if f <= 0.46 { return lerp(6_400.0, 2_050.0, Double(remap(f, 0.30, 0.46))) }
            if f <= 0.70 { return lerp(2_050.0, 6_500.0, Double(sin(Double(remap(f, 0.46, 0.70)) * .pi * 0.5))) }
            return max(0.0, lerp(6_500.0, 0.0, Double(smootherstep(remap(f, 0.70, 0.965)))))
        }()

        let upperAltKm = f <= sepT ? altKm : lerp(70.0, 205.0, Double(smootherstep(remap(f, sepT, 1.0))))
        let upperVelKmh = f <= sepT ? velKmh : lerp(6_400.0, 26_800.0, Double(pow(remap(f, sepT, 1.0), 0.92)))

        let s1Lox = stage1Propellant(f: f, burnEnd: 0.28, boostback: (0.34, 0.455), landing: (0.695, 0.965), atSep: 0.16, atBBEnd: 0.08, reserve: 0.02)
        let s1Fuel = max(0.015, s1Lox - 0.008)
        let s2Lox = f <= 0.315 ? 1.0 : max(0.14, lerp(1.0, 0.18, Double(remap(f, 0.315, 1.0))))
        let s2Fuel = f <= 0.315 ? 1.0 : max(0.12, lerp(1.0, 0.16, Double(remap(f, 0.315, 1.0))))

        let atmo = clamp01(Float(altKm / 88.0))
        let gLoad: Double = {
            if f >= 0.965 { return 1.0 }
            if bThrottle < 0.04 && plasma < 0.05 && f > sepT { return 0.0 }
            return max(0.0, Double(bThrottle) * 3.5 + Double(plasma) * 2.9 + (f <= sepT ? 0.6 : 0.0))
        }()
        let milestone = activeMilestone(for: .falcon9, t: t)
        let (dirTarget, dirOffset, dirFOV) = falconDirectorCamera(f: f, bPos: bPos, s2Pos: s2Pos, showFairingWindow: (0.43, 0.53))

        return SpaceXFlightState(
            vehicle: .falcon9,
            progress: t,
            missionSeconds: Int(t * Double(SpaceXFlightVehicle.falcon9.durationSeconds)),
            altitudeKm: altKm,
            velocityKmh: velKmh,
            machNumber: velKmh / 1225.0,
            gLoad: gLoad,
            phaseTitle: milestone.calloutLabel,
            activeMilestoneID: milestone.id,
            atmosphereFraction: atmo,
            stage1LoxFraction: s1Lox,
            stage1FuelFraction: s1Fuel,
            stage1ActiveEngines: activeEngines,
            vehiclePitchDeg: Double(abs(bPitchZ) * 180.0 / .pi),
            tpsTemperatureC: 20.0 + Double(plasma) * 850.0,
            hasUpperStageTelemetry: true,
            upperAltitudeKm: upperAltKm,
            upperVelocityKmh: upperVelKmh,
            upperLoxFraction: s2Lox,
            upperFuelFraction: s2Fuel,
            upperActiveEngines: s2Throttle > 0.1 ? 1 : 0,
            booster: SpaceXStageTransform(position: bPos, euler: SIMD3(0, 0, bPitchZ), visible: true),
            upperStage: SpaceXStageTransform(position: s2Pos, euler: SIMD3(0, 0, s2Pitch), visible: s2Visible),
            leftBooster: .hidden,
            rightBooster: .hidden,
            fairingLeft: fairingL,
            fairingRight: fairingR,
            payload: payloadT,
            gridFinDeploy: finsDeploy,
            landingLegDeploy: legsDeploy,
            fairingSplit: fairingSplit,
            chopstickClose: 0,
            fwdFlapDeflect: 0,
            aftFlapDeflect: 0,
            boosterThrottle: bThrottle,
            boosterEngineRingMode: ringMode,
            upperStageThrottle: s2Throttle,
            sideBoosterThrottle: 0,
            rcsIntensity: rcs,
            reentryPlasma: plasma,
            heatShieldGlow: 0,
            padSteam: steam,
            landingDust: dust,
            machCone: mach,
            cameraShake: shake,
            planetHorizonReveal: smootherstep(remap(atmo, 0.25, 0.85)),
            groundPadOpacity: 1.0 - smootherstep(remap(atmo, 0.22, 0.65)) * 0.85,
            directorTarget: dirTarget,
            directorEyeOffset: dirOffset,
            directorFOV: dirFOV,
            chaseTarget: bPos,
            chaseEyeOffset: SIMD3(-5.0, 2.4, 11.4),
            wideArcTarget: SIMD3(-1.5, 13.0, 0),
            wideArcEyeOffset: SIMD3(0, 2.8, 54.0)
        )
    }

    // MARK: - 3. Falcon Heavy (Stage 2 Separation + Synchronized Dual LZ-1/LZ-2 RTLS)

    private static func evaluateFalconHeavy(t: Double) -> SpaceXFlightState {
        let f = Float(t)
        let launchY = falconMountBaseY + falconBoosterPivotToBottom // 2.87
        let landY = falconBoosterPivotToLegs // 2.68
        let sideOffsetX: Float = 0.57
        let becoT: Float = 0.28
        let mecoT: Float = 0.42

        let becoPos = SIMD3<Float>(earthLaunchX + 12.2, launchY + 24.0, 0)
        let mecoPos = SIMD3<Float>(earthLaunchX + 24.5, launchY + 34.0, 0)
        let cPos: SIMD3<Float>
        let cPitchZ: Float
        let cThrottle: Float
        let cVisible = f < 0.78
        let steam = pow(max(0, 1.0 - remap(f, 0.0, 0.065)), 1.6)
        let mach = f <= becoT ? bell(f / becoT, center: 0.48, width: 0.16) * 0.85 : 0

        if f <= becoT {
            let u = f / becoT
            cPos = SIMD3(earthLaunchX + 12.2 * pow(u, 1.85), launchY + 24.0 * pow(u, 1.65), 0)
            cPitchZ = -0.76 * smootherstep(remap(u, 0.15, 0.96))
            cThrottle = 0.72 // Center core throttles down to save propellant
        } else if f <= mecoT {
            let u = smootherstep(remap(f, becoT, mecoT))
            cPos = quadBezier(becoPos, SIMD3(becoPos.x + 6.0, becoPos.y + 6.2, 0), mecoPos, u)
            cPitchZ = lerp(-0.76, -1.04, u)
            cThrottle = 1.0
        } else {
            // Expended center core coasts slowly downrange after MECO
            let u = remap(f, mecoT, 0.78)
            cPos = SIMD3(mecoPos.x + u * 8.0, mecoPos.y + u * 2.5 - u * u * 5.0, -u * 0.5)
            cPitchZ = lerp(-1.04, -1.55, u)
            cThrottle = 0.0
        }

        // Twin side boosters separate at BECO, flip, boostback, enter, and land simultaneously at LZ-1 & LZ-2
        let leftT: SpaceXStageTransform
        let rightT: SpaceXStageTransform
        let sideThrottle: Float
        let activeEngines: Int
        let rcs: Float
        let plasma: Float
        let dust: Float
        let shake: Float
        let finsDeploy: Float
        let legsDeploy: Float

        if f <= becoT {
            let cRight = SIMD3<Float>(cos(cPitchZ), sin(cPitchZ), 0)
            leftT = SpaceXStageTransform(position: cPos - cRight * sideOffsetX, euler: SIMD3(0, 0, cPitchZ), visible: true)
            rightT = SpaceXStageTransform(position: cPos + cRight * sideOffsetX, euler: SIMD3(0, 0, cPitchZ), visible: true)
            sideThrottle = 1.0
            activeEngines = 18 // 2 × 9 side Merlins
            rcs = 0
            plasma = 0
            dust = 0
            shake = lerp(0.90, 0.22, f / becoT)
            finsDeploy = 0
            legsDeploy = 0
        } else {
            let bRightSep = SIMD3<Float>(cos(-0.76), sin(-0.76), 0)
            let sepL = becoPos - bRightSep * sideOffsetX
            let sepR = becoPos + bRightSep * sideOffsetX
            let peakL = SIMD3<Float>(earthLaunchX + 16.0, launchY + 30.8, -2.0)
            let peakR = SIMD3<Float>(earthLaunchX + 16.0, launchY + 30.8, 2.0)
            let boostEndL = SIMD3<Float>(falconHeavyLZ1.x + 5.0, launchY + 29.6, falconHeavyLZ1.z)
            let boostEndR = SIMD3<Float>(falconHeavyLZ2.x + 5.0, launchY + 29.6, falconHeavyLZ2.z)
            let landL = SIMD3<Float>(falconHeavyLZ1.x, landY, falconHeavyLZ1.z)
            let landR = SIMD3<Float>(falconHeavyLZ2.x, landY, falconHeavyLZ2.z)

            finsDeploy = smootherstep(remap(f, 0.49, 0.57))
            legsDeploy = smootherstep(remap(f, 0.875, 0.95))

            func sidePath(sep: SIMD3<Float>, peak: SIMD3<Float>, boostEnd: SIMD3<Float>, land: SIMD3<Float>, sideSign: Float) -> (SIMD3<Float>, SIMD3<Float>) {
                if f < 0.35 {
                    let u = smootherstep(remap(f, becoT, 0.35))
                    let p = quadBezier(sep, SIMD3(sep.x + 2.4, sep.y + 4.0, sideSign * 1.3), peak, u)
                    let roll = sideSign * bell(f, center: 0.315, width: 0.03) * 0.24
                    return (p, SIMD3(roll, 0, lerp(-0.76, 0.46, u)))
                } else if f < 0.46 {
                    let u = smootherstep(remap(f, 0.35, 0.46))
                    let p = quadBezier(peak, SIMD3(peak.x - 3.6, peak.y + 2.8, (peak.z + boostEnd.z) * 0.5), boostEnd, u)
                    return (p, SIMD3(0, 0, lerp(0.46, 0.58, u)))
                } else if f < 0.69 {
                    let u = smootherstep(remap(f, 0.46, 0.69))
                    let entry = SIMD3<Float>(land.x + 1.1, 15.8, land.z)
                    return (lerp(boostEnd, entry, u), SIMD3(0, 0, lerp(0.58, 0.14, u)))
                } else if f < 0.81 {
                    let u = smootherstep(remap(f, 0.69, 0.81))
                    let start = SIMD3<Float>(land.x + 1.1, 15.8, land.z)
                    let end = SIMD3<Float>(land.x + 0.35, 9.6, land.z)
                    return (lerp(start, end, u), SIMD3(0, 0, lerp(0.14, 0.05, u)))
                } else {
                    let u = smootherstep(remap(f, 0.81, 0.965))
                    let start = SIMD3<Float>(land.x + 0.35, 9.6, land.z)
                    return (lerp(start, land, u), SIMD3(0, 0, lerp(0.05, 0.0, smootherstep(remap(f, 0.81, 0.92)))))
                }
            }

            let lp = sidePath(sep: sepL, peak: peakL, boostEnd: boostEndL, land: landL, sideSign: -1)
            let rp = sidePath(sep: sepR, peak: peakR, boostEnd: boostEndR, land: landR, sideSign: 1)
            leftT = SpaceXStageTransform(position: lp.0, euler: lp.1, visible: true)
            rightT = SpaceXStageTransform(position: rp.0, euler: rp.1, visible: true)

            let bb = smoothGate(f, inStart: 0.34, inEnd: 0.365, outStart: 0.43, outEnd: 0.46) * 0.86
            let eb = smoothGate(f, inStart: 0.695, inEnd: 0.715, outStart: 0.765, outEnd: 0.80) * 0.74
            let lb = f < 0.965 ? smoothGate(f, inStart: 0.855, inEnd: 0.875, outStart: 0.948, outEnd: 0.967) * 0.82 : 0.0
            sideThrottle = max(bb, max(eb, lb))
            if lb > 0.06 {
                activeEngines = 2
            } else if bb > 0.08 || eb > 0.08 {
                activeEngines = 6
            } else {
                activeEngines = 0
            }
            rcs = f < 0.35 ? bell(f, center: 0.315, width: 0.03) : (f < 0.69 ? 0.24 * bell(f, center: 0.58, width: 0.05) : 0.14 * (1.0 - remap(f, 0.90, 0.965)))
            plasma = smoothGate(f, inStart: 0.66, inEnd: 0.70, outStart: 0.76, outEnd: 0.81) * 0.82
            dust = smoothGate(f, inStart: 0.89, inEnd: 0.945, outStart: 0.965, outEnd: 1.0) * 0.68
            shake = 0.24 * max(sideThrottle, plasma * 0.7) + bell(f, center: 0.966, width: 0.015) * 0.18
        }

        // Upper stage separates cleanly from Center Core after MECO!
        let cUp = SIMD3<Float>(-sin(cPitchZ), cos(cPitchZ), 0)
        let s2Pos: SIMD3<Float>
        let s2Pitch: Float
        let s2Visible: Bool
        let s2Throttle: Float
        if f < mecoT {
            s2Pos = cPos + cUp * falconStackOffsetY
            s2Pitch = cPitchZ
            s2Visible = true
            s2Throttle = 0
        } else {
            let mecoUp = SIMD3<Float>(-sin(-1.04), cos(-1.04), 0)
            let s2Start = mecoPos + mecoUp * falconStackOffsetY
            let su = smootherstep(remap(f, mecoT, 0.82))
            s2Pos = quadBezier(s2Start, SIMD3(s2Start.x + 14.0, s2Start.y + 12.0, 0.3), SIMD3(48.0, 54.0, 1.0), su)
            s2Pitch = lerp(-1.04, -1.36, su)
            s2Visible = f < 0.82
            s2Throttle = f > 0.435 ? 1.0 : 0.0
        }

        let s2Up = SIMD3<Float>(-sin(s2Pitch), cos(s2Pitch), 0)
        let s2Right = SIMD3<Float>(cos(s2Pitch), sin(s2Pitch), 0)
        let fairingSplit = smootherstep(remap(f, 0.48, 0.58))
        let fairBase = s2Pos + s2Up * 1.68

        let pairMid = (leftT.position + rightT.position) * 0.5
        let heroTarget: SIMD3<Float> = f <= becoT ? cPos : pairMid
        let altKm: Double = {
            if f <= becoT { return 64.0 * pow(Double(f / becoT), 1.65) }
            if f <= 0.46 { return 64.0 + 48.0 * sin(Double(remap(f, becoT, 0.46)) * .pi * 0.5) }
            if f >= 0.965 { return 0.0 }
            return max(0.0, 112.0 * pow(1.0 - Double(remap(f, 0.46, 0.965)), 1.48))
        }()
        let velKmh: Double = {
            if f >= 0.965 { return 0.0 }
            if f <= becoT { return 6_100.0 * pow(Double(f / becoT), 1.18) }
            if f <= 0.45 { return lerp(6_100.0, 1_950.0, Double(remap(f, becoT, 0.45))) }
            if f <= 0.70 { return lerp(1_950.0, 6_450.0, Double(sin(Double(remap(f, 0.45, 0.70)) * .pi * 0.5))) }
            return max(0.0, lerp(6_450.0, 0.0, Double(smootherstep(remap(f, 0.70, 0.965)))))
        }()

        let upperAltKm = f <= mecoT ? lerp(0.0, 108.0, Double(pow(remap(f, 0.0, mecoT), 1.5))) : lerp(108.0, 224.0, Double(smootherstep(remap(f, mecoT, 1.0))))
        let upperVelKmh = f <= mecoT ? lerp(0.0, 9_400.0, Double(pow(remap(f, 0.0, mecoT), 1.12))) : lerp(9_400.0, 27_400.0, Double(pow(remap(f, mecoT, 1.0), 0.90)))

        let s1Lox = stage1Propellant(f: f, burnEnd: becoT, boostback: (0.34, 0.46), landing: (0.695, 0.965), atSep: 0.16, atBBEnd: 0.08, reserve: 0.02)
        let s1Fuel = max(0.015, s1Lox - 0.008)
        let s2Lox = f <= 0.435 ? 1.0 : max(0.14, lerp(1.0, 0.18, Double(remap(f, 0.435, 1.0))))
        let s2Fuel = f <= 0.435 ? 1.0 : max(0.12, lerp(1.0, 0.16, Double(remap(f, 0.435, 1.0))))

        let atmo = clamp01(Float(altKm / 90.0))
        let gLoad: Double = {
            if f >= 0.965 { return 1.0 }
            if sideThrottle < 0.04 && plasma < 0.05 && f > becoT { return 0.0 }
            return max(0.0, Double(sideThrottle) * 3.4 + Double(plasma) * 2.8 + (f <= becoT ? 0.6 : 0.0))
        }()
        let milestone = activeMilestone(for: .falconHeavy, t: t)

        let dirOffset: SIMD3<Float> = {
            if f < 0.12 { return SIMD3(7.0, 1.8, 19.8) }
            if f < 0.40 { return SIMD3(1.0, 1.5, 20.5) }
            if f < 0.80 { return SIMD3(-4.2, 2.2, 18.8) }
            return SIMD3(6.2, 1.4, 21.0)
        }()
        let dirTarget = f > 0.88 ? lerp(pairMid, SIMD3((falconHeavyLZ1.x + falconHeavyLZ2.x) * 0.5, 2.6, 0), smootherstep(remap(f, 0.88, 0.965))) : heroTarget

        return SpaceXFlightState(
            vehicle: .falconHeavy,
            progress: t,
            missionSeconds: Int(t * Double(SpaceXFlightVehicle.falconHeavy.durationSeconds)),
            altitudeKm: altKm,
            velocityKmh: velKmh,
            machNumber: velKmh / 1225.0,
            gLoad: gLoad,
            phaseTitle: milestone.calloutLabel,
            activeMilestoneID: milestone.id,
            atmosphereFraction: atmo,
            stage1LoxFraction: s1Lox,
            stage1FuelFraction: s1Fuel,
            stage1ActiveEngines: activeEngines,
            vehiclePitchDeg: Double(abs(f <= becoT ? cPitchZ : leftT.euler.z) * 180.0 / .pi),
            tpsTemperatureC: 20.0 + Double(plasma) * 840.0,
            hasUpperStageTelemetry: true,
            upperAltitudeKm: upperAltKm,
            upperVelocityKmh: upperVelKmh,
            upperLoxFraction: s2Lox,
            upperFuelFraction: s2Fuel,
            upperActiveEngines: s2Throttle > 0.1 ? 1 : 0,
            booster: SpaceXStageTransform(position: cPos, euler: SIMD3(0, 0, cPitchZ), visible: cVisible),
            upperStage: SpaceXStageTransform(position: s2Pos, euler: SIMD3(0, 0, s2Pitch), visible: s2Visible),
            leftBooster: leftT,
            rightBooster: rightT,
            fairingLeft: SpaceXStageTransform(position: fairBase - s2Right * (fairingSplit * 1.5), euler: SIMD3(0, 0, s2Pitch + fairingSplit * 0.5), visible: s2Visible && fairingSplit < 0.99),
            fairingRight: SpaceXStageTransform(position: fairBase + s2Right * (fairingSplit * 1.5), euler: SIMD3(0, 0, s2Pitch - fairingSplit * 0.5), visible: s2Visible && fairingSplit < 0.99),
            payload: SpaceXStageTransform(position: fairBase - s2Up * 0.14, euler: SIMD3(0, 0.4, s2Pitch), visible: s2Visible && fairingSplit > 0.02),
            gridFinDeploy: finsDeploy,
            landingLegDeploy: legsDeploy,
            fairingSplit: fairingSplit,
            chopstickClose: 0,
            fwdFlapDeflect: 0,
            aftFlapDeflect: 0,
            boosterThrottle: cThrottle,
            boosterEngineRingMode: f < becoT ? .all : (cThrottle > 0.1 ? .innerMid : .off),
            upperStageThrottle: s2Throttle,
            sideBoosterThrottle: sideThrottle,
            rcsIntensity: rcs,
            reentryPlasma: plasma,
            heatShieldGlow: 0,
            padSteam: steam,
            landingDust: dust,
            machCone: mach,
            cameraShake: shake,
            planetHorizonReveal: smootherstep(remap(atmo, 0.25, 0.85)),
            groundPadOpacity: 1.0 - smootherstep(remap(atmo, 0.22, 0.65)) * 0.85,
            directorTarget: dirTarget,
            directorEyeOffset: dirOffset,
            directorFOV: f > 0.80 ? 40 : 38,
            chaseTarget: heroTarget,
            chaseEyeOffset: SIMD3(-5.8, 2.8, 13.8),
            wideArcTarget: SIMD3(-1.5, 13.0, 0),
            wideArcEyeOffset: SIMD3(0, 3.0, 56.0)
        )
    }

    // MARK: - 4. Starship Mars EDL ("7 Minutes of Terror" — Pure Atmospheric Entry to Arcadia Touchdown)

    private static func evaluateStarshipMars(t: Double) -> SpaceXFlightState {
        let f = Float(t)
        let padX: Float = 8.5
        let sPos: SIMD3<Float>
        let sEuler: SIMD3<Float>
        let throttle: Float
        let ringMode: SpaceXEngineRingMode
        let activeEngines: Int
        let rcs: Float
        let plasma: Float
        let tileGlow: Float
        let tpsTempC: Double
        let dust: Float
        let fwdFlap: Float
        let aftFlap: Float
        let legs: Float
        let shake: Float
        let atmo: Float

        if f < 0.16 {
            // Entry Interface (125 -> 75 km, 27,000 -> 24,800 km/h) — horizontal belly-down over Mars limb
            let u = smootherstep(remap(f, 0.0, 0.16))
            sPos = quadBezier(SIMD3(-9.0, 23.5, 0), SIMD3(-4.0, 21.8, 0), SIMD3(0.0, 19.0, 0), u)
            sEuler = SIMD3(0, Float.pi * 0.5, lerp(-1.38, -1.50, u))
            throttle = 0
            ringMode = .off
            activeEngines = 0
            rcs = 0.22 * (1.0 - u)
            plasma = smootherstep(remap(f, 0.04, 0.16)) * 0.55
            tileGlow = smootherstep(remap(f, 0.05, 0.16)) * 0.38
            tpsTempC = lerp(-60.0, 960.0, Double(u))
            dust = 0
            fwdFlap = 0.32
            aftFlap = 0.26
            legs = 0
            shake = 0.22 * plasma
            atmo = lerp(1.0, 0.78, u)
        } else if f < 0.48 {
            // Peak Heating (75 -> 26 km, 24,800 -> 4,200 km/h) — intense plasma enveloping nose + belly TPS
            let u = smootherstep(remap(f, 0.16, 0.48))
            sPos = quadBezier(SIMD3(0.0, 19.0, 0), SIMD3(4.0, 16.2, 0), SIMD3(6.8, 12.6, 0), u)
            sEuler = SIMD3(sin(f * 16.0) * 0.025, Float.pi * 0.5, lerp(-1.50, -1.54, u))
            throttle = 0
            ringMode = .off
            activeEngines = 0
            rcs = 0
            plasma = 0.55 + 0.45 * bell(f, center: 0.30, width: 0.14)
            tileGlow = 0.38 + 0.62 * bell(f, center: 0.32, width: 0.15)
            tpsTempC = 960.0 + 500.0 * Double(bell(f, center: 0.31, width: 0.14))
            dust = 0
            fwdFlap = 0.48 + sin(f * 34.0) * 0.06
            aftFlap = 0.40 + cos(f * 30.0) * 0.06
            legs = 0
            shake = 0.62 * plasma
            atmo = lerp(0.78, 0.34, u)
        } else if f < 0.76 {
            // Aerodynamic Belly-Flop Descent (26 -> 2.4 km) with actively trimming flaps
            let u = smootherstep(remap(f, 0.48, 0.76))
            sPos = lerp(SIMD3(6.8, 12.6, 0), SIMD3(padX - 0.3, 8.2, 0), u)
            sEuler = SIMD3(sin(f * 12.0) * 0.04, Float.pi * 0.5, -1.54 + sin(f * 9.0) * 0.05)
            throttle = 0
            ringMode = .off
            activeEngines = 0
            rcs = 0.12
            plasma = max(0, (1.0 - remap(f, 0.48, 0.56))) * 0.35
            tileGlow = max(0, lerp(0.56, 0.06, u))
            tpsTempC = lerp(920.0, 220.0, Double(u))
            dust = 0
            fwdFlap = 0.78 + sin(f * 24.0) * 0.14
            aftFlap = 0.66 + cos(f * 20.0) * 0.12
            legs = 0
            shake = 0.16
            atmo = lerp(0.34, 0.09, u)
        } else if f < 0.87 {
            // Iconic Supersonic Flip Maneuver — flaps tuck, 3 sea-level Raptors ignite!
            let u = smootherstep(remap(f, 0.76, 0.87))
            sPos = lerp(SIMD3(padX - 0.3, 8.2, 0), SIMD3(padX, 5.4, 0), u)
            sEuler = SIMD3(0, lerp(Float.pi * 0.5, 0.08, u), lerp(-1.54, 0.08, u))
            throttle = smoothGate(f, inStart: 0.76, inEnd: 0.785, outStart: 1.0, outEnd: 1.05) * 0.96
            ringMode = .center
            activeEngines = 3
            rcs = bell(f, center: 0.785, width: 0.035) * 0.75
            plasma = 0
            tileGlow = max(0, lerp(0.06, 0.0, u))
            tpsTempC = lerp(220.0, 80.0, Double(u))
            dust = remap(f, 0.84, 0.87) * 0.25
            fwdFlap = lerp(0.75, 0.04, u)
            aftFlap = lerp(0.65, 0.04, u)
            legs = 0.0
            shake = 0.34
            atmo = lerp(0.09, 0.03, u)
        } else {
            // Vertical Raptor touchdown onto Arcadia Planitia; 6 legs telescope & swing OUTWARD
            let u = smootherstep(remap(f, 0.87, 0.965))
            sPos = lerp(SIMD3(padX, 5.4, 0), SIMD3(padX, marsLegTouchdownY, 0), u)
            sEuler = SIMD3(0, 0.08, lerp(0.08, 0.0, smootherstep(remap(f, 0.87, 0.93))))
            throttle = f < 0.965 ? smoothGate(f, inStart: 0.865, inEnd: 0.875, outStart: 0.948, outEnd: 0.967) * 0.68 : 0.0
            ringMode = throttle > 0.04 ? .center : .off
            activeEngines = throttle > 0.04 ? 3 : 0
            rcs = 0.12 * (1.0 - remap(f, 0.90, 0.965))
            plasma = 0
            tileGlow = 0
            tpsTempC = lerp(80.0, 25.0, Double(u))
            dust = smoothGate(f, inStart: 0.87, inEnd: 0.93, outStart: 0.965, outEnd: 1.0) * 0.85
            fwdFlap = 0.04
            aftFlap = 0.04
            legs = smootherstep(remap(f, 0.89, 0.945))
            shake = 0.22 * throttle + bell(f, center: 0.966, width: 0.015) * 0.18
            atmo = lerp(0.03, 0.0, u)
        }

        let altKm: Double = {
            if f >= 0.965 { return 0.0 }
            if f < 0.16 { return lerp(125.0, 75.0, Double(remap(f, 0.0, 0.16))) }
            if f < 0.48 { return lerp(75.0, 26.0, Double(remap(f, 0.16, 0.48))) }
            if f < 0.76 { return lerp(26.0, 2.4, Double(remap(f, 0.48, 0.76))) }
            if f < 0.87 { return lerp(2.4, 0.65, Double(remap(f, 0.76, 0.87))) }
            return max(0.0, lerp(0.65, 0.0, Double(smootherstep(remap(f, 0.87, 0.965)))))
        }()
        let velKmh: Double = {
            if f >= 0.965 { return 0.0 }
            if f < 0.16 { return lerp(27_000.0, 24_800.0, Double(remap(f, 0.0, 0.16))) }
            if f < 0.48 { return lerp(24_800.0, 4_200.0, Double(smootherstep(remap(f, 0.16, 0.48)))) }
            if f < 0.76 { return lerp(4_200.0, 1_250.0, Double(remap(f, 0.48, 0.76))) }
            if f < 0.87 { return lerp(1_250.0, 380.0, Double(smootherstep(remap(f, 0.76, 0.87)))) }
            return max(0.0, lerp(380.0, 0.0, Double(smootherstep(remap(f, 0.87, 0.965)))))
        }()

        // Landing reserve propellant depletes smoothly during flip + terminal burn
        let marsProp = f < 0.76 ? 0.14 : max(0.02, lerp(0.14, 0.025, Double(remap(f, 0.76, 0.965))))
        let gLoad = f >= 0.965 ? 0.38 : (0.38 + Double(plasma) * 4.1 + Double(throttle) * 2.0)
        let milestone = activeMilestone(for: .starshipMars, t: t)

        let (dirTarget, dirOffset, dirFOV): (SIMD3<Float>, SIMD3<Float>, Float) = {
            if f < 0.48 {
                return (sPos + SIMD3(0, -0.35, 0), SIMD3(4.2, -1.4, 12.2), 38)
            } else if f < 0.86 {
                return (sPos, SIMD3(4.6, 0.5, 12.4), 38)
            } else {
                let u = smootherstep(remap(f, 0.86, 0.965))
                return (lerp(sPos, SIMD3(padX, 2.0, 0), u * 0.72), lerp(SIMD3(4.6, 0.5, 12.4), SIMD3(7.2, 0.8, 15.2), u), 38)
            }
        }()

        return SpaceXFlightState(
            vehicle: .starshipMars,
            progress: t,
            missionSeconds: Int(t * Double(SpaceXFlightVehicle.starshipMars.durationSeconds)),
            altitudeKm: altKm,
            velocityKmh: velKmh,
            machNumber: velKmh / 864.0, // Mars CO₂ speed of sound ≈ 240 m/s
            gLoad: gLoad,
            phaseTitle: milestone.calloutLabel,
            activeMilestoneID: milestone.id,
            atmosphereFraction: atmo,
            stage1LoxFraction: marsProp,
            stage1FuelFraction: max(0.015, marsProp - 0.008),
            stage1ActiveEngines: activeEngines,
            vehiclePitchDeg: Double(abs(sEuler.z) * 180.0 / .pi),
            tpsTemperatureC: tpsTempC,
            hasUpperStageTelemetry: false,
            upperAltitudeKm: 0,
            upperVelocityKmh: 0,
            upperLoxFraction: 0,
            upperFuelFraction: 0,
            upperActiveEngines: 0,
            booster: SpaceXStageTransform(position: sPos, euler: sEuler, visible: true),
            upperStage: .hidden,
            leftBooster: .hidden,
            rightBooster: .hidden,
            fairingLeft: .hidden,
            fairingRight: .hidden,
            payload: .hidden,
            gridFinDeploy: 0,
            landingLegDeploy: legs,
            fairingSplit: 0,
            chopstickClose: 0,
            fwdFlapDeflect: fwdFlap,
            aftFlapDeflect: aftFlap,
            boosterThrottle: throttle,
            boosterEngineRingMode: ringMode,
            upperStageThrottle: 0,
            sideBoosterThrottle: 0,
            rcsIntensity: rcs,
            reentryPlasma: plasma,
            heatShieldGlow: tileGlow,
            padSteam: 0,
            landingDust: dust,
            machCone: 0,
            cameraShake: shake,
            planetHorizonReveal: f < 0.72 ? 1.0 : lerp(1.0, 0.2, remap(f, 0.72, 0.92)),
            groundPadOpacity: f < 0.65 ? 0.0 : smootherstep(remap(f, 0.65, 0.88)),
            directorTarget: dirTarget,
            directorEyeOffset: dirOffset,
            directorFOV: dirFOV,
            chaseTarget: sPos,
            chaseEyeOffset: SIMD3(-4.2, 1.8, 10.2),
            wideArcTarget: SIMD3(0.0, 12.5, 0),
            wideArcEyeOffset: SIMD3(0, 2.0, 44.0)
        )
    }

    private static func falconDirectorCamera(f: Float, bPos: SIMD3<Float>, s2Pos: SIMD3<Float>, showFairingWindow: (Float, Float)) -> (SIMD3<Float>, SIMD3<Float>, Float) {
        if f < 0.09 {
            let u = smootherstep(remap(f, 0.0, 0.09))
            return (lerp(SIMD3(earthLaunchX, 3.2, 0), bPos, u), lerp(SIMD3(6.2, 1.8, 17.5), SIMD3(4.4, 1.2, 17.5), u), 38)
        } else if f < showFairingWindow.0 {
            return (bPos + SIMD3(0.4, 1.2, 0), SIMD3(0.8, 1.0, 17.5), 36)
        } else if f <= showFairingWindow.1 {
            return (s2Pos + SIMD3(0, 0.8, 0), SIMD3(-2.8, 1.4, 10.5), 34)
        } else if f < 0.82 {
            return (bPos, SIMD3(-4.6, 1.8, 15.2), 38)
        } else {
            let u = smootherstep(remap(f, 0.82, 0.965))
            return (lerp(bPos, SIMD3(earthCatchX, 2.6, 0), u * 0.78), lerp(SIMD3(-4.6, 1.8, 15.2), SIMD3(7.2, 0.9, 17.0), u), 38)
        }
    }

    // MARK: - Helpers

    private static func stage1Propellant(
        f: Float,
        burnEnd: Float,
        boostback: (Float, Float),
        landing: (Float, Float),
        atSep: Double,
        atBBEnd: Double,
        reserve: Double
    ) -> Double {
        if f <= burnEnd {
            return lerp(1.0, atSep, Double(pow(remap(f, 0.0, burnEnd), 1.05)))
        } else if f < boostback.0 {
            return atSep
        } else if f <= boostback.1 {
            return lerp(atSep, atBBEnd, Double(remap(f, boostback.0, boostback.1)))
        } else if f < landing.0 {
            return atBBEnd
        } else {
            return lerp(atBBEnd, reserve, Double(remap(f, landing.0, landing.1)))
        }
    }

    private static func activeMilestone(for vehicle: SpaceXFlightVehicle, t: Double) -> SpaceXFlightMilestone {
        let list = vehicle.milestones
        var best = list[0]
        for m in list where t + 1e-6 >= m.t {
            best = m
        }
        return best
    }

    private static func clamp01(_ x: Float) -> Float { max(0, min(1, x)) }

    private static func remap(_ x: Float, _ a: Float, _ b: Float) -> Float {
        guard b > a else { return x >= b ? 1 : 0 }
        return clamp01((x - a) / (b - a))
    }

    private static func smootherstep(_ x: Float) -> Float {
        let c = clamp01(x)
        return c * c * c * (c * (c * 6 - 15) + 10)
    }

    private static func bell(_ x: Float, center: Float, width: Float) -> Float {
        let d = (x - center) / max(1e-4, width)
        return exp(-d * d * 2.5)
    }

    private static func smoothGate(_ x: Float, inStart: Float, inEnd: Float, outStart: Float, outEnd: Float) -> Float {
        smootherstep(remap(x, inStart, inEnd)) * (1.0 - smootherstep(remap(x, outStart, outEnd)))
    }

    private static func lerp(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }
    private static func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
    private static func lerp(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ t: Float) -> SIMD3<Float> { a + (b - a) * t }

    private static func quadBezier(_ p0: SIMD3<Float>, _ p1: SIMD3<Float>, _ p2: SIMD3<Float>, _ t: Float) -> SIMD3<Float> {
        let inv = 1.0 - t
        return p0 * (inv * inv) + p1 * (2.0 * inv * t) + p2 * (t * t)
    }
}
