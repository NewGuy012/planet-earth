import Foundation
import simd

// MARK: - Flight Profile Vehicles, Cameras & Milestones

public enum SpaceXFlightVehicle: String, CaseIterable, Identifiable, Sendable {
    case falcon9
    case falconHeavy
    case starship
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
        case .starship: "STARBASE TX · PAD A / PAD B"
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
        case .starship: 3900
        case .falcon9: 490
        case .falconHeavy: 500
        case .starshipMars: 420
        }
    }

    public var loopCycleSeconds: Double {
        self == .starship ? 54.0 : 28.0
    }
    public var touchdownHoldSeconds: Double { 2.5 }

    private static let starshipMilestones: [SpaceXFlightMilestone] = [
        SpaceXFlightMilestone(id: "ss-liftoff", t: 0.00, tickLabel: "LIFTOFF", calloutLabel: "LIFTOFF"),
        SpaceXFlightMilestone(id: "ss-maxq", t: 0.08, tickLabel: "MAX-Q", calloutLabel: "MAX-Q"),
        SpaceXFlightMilestone(id: "ss-hotstage", t: 0.195, tickLabel: "HOT-STAGE", calloutLabel: "HOT-STAGE SEP"),
        SpaceXFlightMilestone(id: "ss-boostback", t: 0.22, tickLabel: "BOOSTBACK", calloutLabel: "BOOSTBACK BURN"),
        SpaceXFlightMilestone(id: "ss-booster-entry", t: 0.31, tickLabel: "ENTRY", calloutLabel: "BOOSTER AERO ENTRY"),
        SpaceXFlightMilestone(id: "ss-booster-burn", t: 0.3875, tickLabel: "BURN", calloutLabel: "BOOSTER LANDING BURN"),
        SpaceXFlightMilestone(id: "ss-booster-catch", t: 0.4875, tickLabel: "PAD A", calloutLabel: "PAD A BOOSTER CATCH"),
        SpaceXFlightMilestone(id: "ss-orbit", t: 0.53, tickLabel: "ORBIT", calloutLabel: "SHIP ORBITAL COAST"),
        SpaceXFlightMilestone(id: "ss-ship-entry", t: 0.60, tickLabel: "REENTRY", calloutLabel: "STARSHIP REENTRY"),
        SpaceXFlightMilestone(id: "ss-bellyflop", t: 0.72, tickLabel: "BELLY-FLOP", calloutLabel: "BELLY-FLOP DESCENT"),
        SpaceXFlightMilestone(id: "ss-ship-flip", t: 0.805, tickLabel: "FLIP", calloutLabel: "SHIP LANDING FLIP"),
        SpaceXFlightMilestone(id: "ss-ship-catch", t: 0.975, tickLabel: "PAD B", calloutLabel: "PAD B SHIP CATCH")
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
    case single
    case dual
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
    public let gLoad: Double
    public let phaseTitle: String
    public let activeMilestoneID: String
    public let activeMilestoneIndex: Int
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
    public let padBChopstickClose: Float
    public let fwdFlapDeflect: Float
    public let aftFlapDeflect: Float

    // FX Intensities (0...1)
    public let boosterThrottle: Float
    public let boosterEngineRingMode: SpaceXEngineRingMode
    public let upperStageThrottle: Float
    public let upperStagePlumeScale: Float
    public let upperStagePlumeRadiusScale: Float
    public let upperStagePlumeVacuum: Float
    public let hotStageVent: Float
    public let sideBoosterThrottle: Float
    public let rcsIntensity: Float
    public let upperRcsIntensity: Float
    public let reentryPlasma: Float
    public let heatShieldGlow: Float
    public let upperReentryPlasma: Float
    public let upperHeatShieldGlow: Float
    public let padSteam: Float
    public let landingDust: Float
    public let padBLandingDust: Float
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
    /// Starbase twin catch towers (Pad A booster catch, Pad B ship catch) and Cape Canaveral coastal RTLS pads
    public static let starshipPadAX: Float = -7.0
    public static let starshipPadBX: Float = 1.5
    public static let earthLaunchX: Float = -11.0
    public static let earthCatchX: Float = -3.0
    public static let falconHeavyLZ1 = SIMD3<Float>(-4.0, 0, -2.4)
    public static let falconHeavyLZ2 = SIMD3<Float>(-1.6, 0, 2.4)

    /// Vertical offsets from each stage's CoM pivot to its contact point
    public static let starshipMountBaseY: Float = 1.65
    private static let starshipBoosterPivotToBottom: Float = 2.27
    public static let starshipCatchArmsY: Float = 6.20
    public static let starshipBoosterPivotToCatchPin: Float = 2.20
    public static let starshipShipPivotToCatchPin: Float = 0.62
    private static let starshipStackOffsetY: Float = 4.65

    private static let falconMountBaseY: Float = 0.35
    private static let falconBoosterPivotToBottom: Float = 2.52
    private static let falconBoosterPivotToLegs: Float = 2.68
    private static let falconStackOffsetY: Float = 3.39

    /// Distance from Mars Starship pivot to deployed crush-core foot pads (clears RVac bells at -2.80)
    private static let marsLegTouchdownY: Float = 3.00

    private static let falcon9SepShipUp = SIMD3<Float>(-sin(-0.78), cos(-0.78), 0)
    private static let falconHeavySepRight = SIMD3<Float>(cos(-0.76), sin(-0.76), 0)
    private static let falconHeavyMecoUp = SIMD3<Float>(-sin(-1.04), cos(-1.04), 0)

    public static func evaluate(vehicle: SpaceXFlightVehicle, progress rawProgress: Double) -> SpaceXFlightState {
        let t = rawProgress.isFinite ? max(0.0, min(1.0, rawProgress)) : 0.0
        switch vehicle {
        case .starship: return evaluateStarship(t: t)
        case .falcon9: return evaluateFalcon9(t: t)
        case .falconHeavy: return evaluateFalconHeavy(t: t)
        case .starshipMars: return evaluateStarshipMars(t: t)
        }
    }

    // MARK: - 1. Starship & Super Heavy (Two-Act Twin-Tower Starbase Double Catch: Pad A & Pad B)

    private static func evaluateStarship(t: Double) -> SpaceXFlightState {
        let f = Float(t)
        let act1End: Float = 0.50
        let bf = min(1.0, f / act1End)
        let launchY = starshipMountBaseY + starshipBoosterPivotToBottom // 3.92
        let catchY = starshipCatchArmsY - starshipBoosterPivotToCatchPin // 4.00
        let shipCatchY = starshipCatchArmsY - starshipShipPivotToCatchPin // 5.58
        let mecoT: Float = 0.36
        let sepT: Float = 0.39
        let sepF: Float = sepT * act1End // 0.195
        let sepPos = SIMD3<Float>(starshipPadAX + 16.5, launchY + 26.5, 0)
        let flipPeak = SIMD3<Float>(starshipPadAX + 18.0, launchY + 28.4, 0)
        let boostEnd = SIMD3<Float>(starshipPadAX + 5.6, launchY + 29.2, 0)
        let burnStart = SIMD3<Float>(starshipPadAX + 3.4, 18.2, 0)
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

        if f >= act1End {
            bPos = catchPos
            bPitchZ = 0
            bThrottle = 0
            ringMode = .off
            activeEngines = 0
            rcs = 0
            plasma = 0
            steam = 0
            mach = 0
            shake = 0
            chopsticks = 1.0
        } else if bf <= sepT {
            // Liftoff vertically clearing the tower, then gravity turn downrange
            let u = bf / sepT
            let horiz = u > 0.10 ? pow((u - 0.10) / 0.90, 1.75) : 0.0
            let rise = pow(u, 1.60)
            bPos = SIMD3(starshipPadAX + 16.5 * horiz, launchY + 26.5 * rise, 0)
            bPitchZ = -0.82 * smootherstep(remap(u, 0.12, 0.96))

            if bf < mecoT {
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
            steam = pow(max(0, 1.0 - remap(bf, 0.0, 0.065)), 1.6)
            mach = bell(u, center: 0.40, width: 0.16) * 0.85
            shake = lerp(0.80, 0.14, u) * (bf < 0.06 ? 1.0 : (0.55 + mach * 0.45))
            chopsticks = 0
        } else {
            steam = 0
            mach = 0

            if bf < 0.435 {
                // Immediate controlled flip behind accelerating Starship (C1 continuous, slower than Ship)
                let u = remap(bf, sepT, 0.435)
                bPos = cubicHermite(sepPos, SIMD3(1.8, 1.7, 0), flipPeak, SIMD3(-2.5, 1.0, 0), u)
                bPitchZ = lerp(-0.82, 0.55, smootherstep(u))
                let ramp = smootherstep(remap(bf, 0.41, 0.435))
                bThrottle = lerp(0.28, 0.86, ramp)
                ringMode = ramp > 0.35 ? .innerMid : .center
                activeEngines = ramp > 0.35 ? 13 : 3
                rcs = bell(bf, center: 0.405, width: 0.028) * 0.9
                plasma = 0
                shake = 0.14 + 0.16 * ramp
                chopsticks = 0
            } else if bf < 0.56 {
                // 13-Raptor westward boostback burn back toward Starbase Pad A
                let u = remap(bf, 0.435, 0.56)
                bPos = cubicHermite(flipPeak, SIMD3(-7.0, 2.8, 0), boostEnd, SIMD3(-8.5, -3.6, 0), u)
                bPitchZ = lerp(0.55, 0.62, smootherstep(u))
                let boostFadeOut = 1.0 - smootherstep(remap(bf, 0.525, 0.555))
                let boostEase = smootherstep(remap(bf, 0.435, 0.455))
                bThrottle = lerp(0.86, 0.88, boostEase) * boostFadeOut
                ringMode = bThrottle > 0.08 ? .innerMid : .off
                activeEngines = bThrottle > 0.08 ? 13 : 0
                rcs = 0.22 * (1.0 - bThrottle)
                plasma = 0
                shake = lerp(0.30 / 0.86, 0.24, boostEase) * bThrottle
                chopsticks = 0
            } else if bf < 0.775 {
                // Engine-off coast & high-altitude aerodynamic grid-fin descent (plasma finishes well above tower)
                let u = remap(bf, 0.56, 0.775)
                bPos = cubicHermite(boostEnd, SIMD3(-4.0, -5.0, 0), burnStart, SIMD3(-2.6, -12.8, 0), u)
                bPitchZ = lerp(0.62, -0.22, smootherstep(u))
                bThrottle = 0.0
                ringMode = .off
                activeEngines = 0
                rcs = 0.28 * bell(bf, center: 0.59, width: 0.05)
                plasma = smoothGate(bf, inStart: 0.60, inEnd: 0.64, outStart: 0.69, outEnd: 0.735) * 0.54
                shake = 0.22 * plasma
                chopsticks = 0
            } else if bf < 0.975 {
                // Authentic IFT-5/7/8 continuous landing burn: angled offshore approach, 13 -> 3 Raptors, thrust held to contact
                let u = remap(bf, 0.775, 0.975)
                let sY = 1.0 - pow(1.0 - u, 2.05)
                let sX = smootherstep(pow(u, 0.85))
                bPos = SIMD3(lerp(burnStart.x, catchPos.x, sX), lerp(burnStart.y, catchPos.y, sY), 0)
                let dampOut = 1.0 - smootherstep(remap(u, 0.86, 1.0))
                bPitchZ = -0.22 * pow(1.0 - u, 1.35) + 0.07 * bell(u, center: 0.72, width: 0.16) * dampOut
                let igniteRamp = smootherstep(remap(bf, 0.775, 0.790))
                let stepThrottle = lerp(0.96, 0.66, smootherstep(remap(bf, 0.840, 0.955)))
                let useMid = bf < 0.855
                bThrottle = igniteRamp * stepThrottle
                ringMode = useMid ? .innerMid : .center
                activeEngines = useMid ? 13 : 3
                rcs = 0.16 * (1.0 - remap(bf, 0.84, 0.94))
                plasma = 0
                dust = smoothGate(bf, inStart: 0.81, inEnd: 0.87, outStart: 0.985, outEnd: 1.0) * 0.56
                shake = 0.26 * bThrottle
                let prep = lerp(0.0, 0.36, smootherstep(remap(bf, 0.82, 0.945)))
                chopsticks = max(prep, lerp(0.36, 1.0, smootherstep(remap(bf, 0.945, 0.975))))
            } else {
                // Catch pin contact complete on Pad A chopsticks: crisp 3 -> 0 engine cutoff immediately after catch
                bPos = catchPos
                bPitchZ = 0
                let cut = 1.0 - smootherstep(remap(bf, 0.975, 0.985))
                bThrottle = 0.66 * cut
                ringMode = bThrottle > 0.04 ? .center : .off
                activeEngines = bThrottle > 0.04 ? 3 : 0
                rcs = 0
                plasma = 0
                dust = max(0, 1.0 - remap(bf, 0.975, 0.996)) * 0.56
                shake = 0.26 * bThrottle + bell(bf, center: 0.980, width: 0.010) * 0.16 * smootherstep(remap(bf, 0.975, 0.980))
                chopsticks = 1.0
            }
        }

        // Stage 1 (Booster) telemetry
        let altKm: Double = {
            if f >= act1End || bf >= 0.975 { return 0.0 }
            if bf <= sepT { return 72.0 * pow(Double(bf / sepT), 1.65) }
            if bf <= 0.56 { return 72.0 + 38.0 * sin(Double(remap(bf, sepT, 0.56)) * .pi * 0.5) }
            return max(0.0, 110.0 * pow(1.0 - Double(remap(bf, 0.56, 0.975)), 1.48))
        }()
        let velKmh: Double = {
            if f >= act1End || bf >= 0.975 { return 0.0 }
            if bf <= mecoT { return 5_850.0 * pow(Double(bf / mecoT), 1.16) }
            if bf <= sepT { return lerp(5_850.0, 5_650.0, Double(remap(bf, mecoT, sepT))) }
            if bf <= 0.54 { return lerp(5_650.0, 1_850.0, Double(remap(bf, sepT, 0.54))) }
            if bf <= 0.68 { return lerp(1_850.0, 4_850.0, Double(sin(Double(remap(bf, 0.54, 0.68)) * .pi * 0.5))) }
            if bf <= 0.775 { return lerp(4_850.0, 1_150.0, Double(remap(bf, 0.68, 0.775))) }
            if bf <= 0.855 { return lerp(1_150.0, 260.0, Double(smootherstep(remap(bf, 0.775, 0.855)))) }
            return max(0.0, lerp(260.0, 0.0, Double(smootherstep(remap(bf, 0.855, 0.975)))))
        }()
        let atmo1 = clamp01(Float(altKm / 92.0))

        // Stage 2 (Ship) telemetry — orbital insertion in Act 1, then reentry, belly-flop & Pad B catch in Act 2
        let upperAltKm: Double = {
            if f <= sepF { return altKm }
            if f <= act1End { return lerp(72.0, 188.0, Double(smootherstep(remap(f, sepF, act1End)))) }
            if f <= 0.60 { return lerp(188.0, 120.0, Double(smootherstep(remap(f, act1End, 0.60)))) }
            if f <= 0.72 { return lerp(120.0, 24.0, Double(smootherstep(remap(f, 0.60, 0.72)))) }
            if f <= 0.805 { return lerp(24.0, 2.2, Double(remap(f, 0.72, 0.805))) }
            if f <= 0.875 { return lerp(2.2, 0.55, Double(smootherstep(remap(f, 0.805, 0.875)))) }
            if f >= 0.975 { return 0.0 }
            return max(0.0, lerp(0.55, 0.0, Double(smootherstep(remap(f, 0.875, 0.975)))))
        }()
        let upperVelKmh: Double = {
            if f <= sepF { return velKmh }
            if f <= 0.38 { return lerp(5_650.0, 24_800.0, Double(pow(remap(f, sepF, 0.38), 0.92))) }
            if f <= act1End { return lerp(24_800.0, 26_500.0, Double(smootherstep(remap(f, 0.38, act1End)))) }
            if f <= 0.60 { return lerp(26_500.0, 26_200.0, Double(remap(f, act1End, 0.60))) }
            if f <= 0.72 { return lerp(26_200.0, 3_800.0, Double(smootherstep(remap(f, 0.60, 0.72)))) }
            if f <= 0.805 { return lerp(3_800.0, 1_150.0, Double(remap(f, 0.72, 0.805))) }
            if f <= 0.875 { return lerp(1_150.0, 240.0, Double(smootherstep(remap(f, 0.805, 0.875)))) }
            if f >= 0.975 { return 0.0 }
            return max(0.0, lerp(240.0, 0.0, Double(smootherstep(remap(f, 0.875, 0.975)))))
        }()

        // Atmosphere fraction transitions smoothly from Pad A ground (0.50) into orbital space (0.56) and down with Ship
        let atmo: Float = {
            if f <= act1End { return atmo1 }
            if f <= 0.56 { return smootherstep(remap(f, 0.505, 0.56)) }
            if f <= 0.60 { return 1.0 }
            return clamp01(Float(upperAltKm / 92.0))
        }()

        // Starship Upper Stage: hot-stage & climb in Act 1, then orbital reentry -> belly-flop -> high-alt flip -> Pad B catch
        let bUp = SIMD3<Float>(-sin(bPitchZ), cos(bPitchZ), 0)
        let hotVent = f < act1End ? smoothGate(bf, inStart: 0.374, inEnd: 0.386, outStart: 0.394, outEnd: 0.408) : 0.0
        let shipTransform: SpaceXStageTransform
        let shipThrottle: Float
        let shipPlumeScale: Float
        let shipPlumeRadiusScale: Float
        let shipPlumeVacuum: Float
        let upperEngines: Int
        var upperRcs: Float = 0
        let upperPlasma: Float = f >= 0.60
            ? smoothGate(f, inStart: 0.60, inEnd: 0.63, outStart: 0.70, outEnd: 0.735) * (0.62 + 0.38 * bell(f, center: 0.66, width: 0.042))
            : 0
        let upperGlow: Float = f >= 0.605
            ? smoothGate(f, inStart: 0.605, inEnd: 0.635, outStart: 0.71, outEnd: 0.77) * (0.58 + 0.42 * bell(f, center: 0.665, width: 0.045))
            : 0
        var fwdFlap: Float = 0
        var aftFlap: Float = 0
        var padBChopsticks: Float = 0
        var padBDust: Float = 0
        var act2Shake: Float = 0
        let shipFlipStart = SIMD3<Float>(starshipPadBX - 3.8, 18.0, 0)
        let shipFlipDone = SIMD3<Float>(starshipPadBX - 1.9, 12.6, 0)

        if f < sepF {
            shipTransform = SpaceXStageTransform(
                position: bPos + bUp * starshipStackOffsetY,
                euler: SIMD3(0, 0, bPitchZ),
                visible: true
            )
            let hotStart = smoothGate(bf, inStart: 0.374, inEnd: 0.386, outStart: 1.0, outEnd: 1.1)
            shipThrottle = hotStart
            shipPlumeScale = 0.06
            shipPlumeRadiusScale = 0.92
            shipPlumeVacuum = max(0.55, atmo)
            upperEngines = hotStart > 0.15 ? 6 : 0
        } else if f < act1End {
            let su = remap(bf, sepT, 0.80)
            let s = su * 0.72 + su * su * 0.28
            let sepShipStart = sepPos + bUpAtStarshipSep * starshipStackOffsetY
            let shipEnd = SIMD3<Float>(58.0, 62.0, -2.2)
            let sp = quadBezier(sepShipStart, sepShipStart + SIMD3(26.0, 22.0, -0.5), shipEnd, s)
            let spPitch = lerp(-0.82, -1.36, smootherstep(su))
            shipTransform = SpaceXStageTransform(position: sp, euler: SIMD3(0, 0, spPitch), visible: bf < 0.80)
            shipThrottle = 1.0
            shipPlumeScale = lerp(0.08, 1.15, smootherstep(remap(bf, sepT, 0.422)))
            shipPlumeRadiusScale = 0.92
            shipPlumeVacuum = max(0.55, atmo)
            upperEngines = 6
        } else if f < 0.60 {
            let u = smootherstep(remap(f, act1End, 0.60))
            let sp = lerp(SIMD3(-14.0, 24.0, 0), SIMD3(-9.5, 22.8, 0), u)
            shipTransform = SpaceXStageTransform(position: sp, euler: SIMD3(0, Float.pi * 0.5, lerp(-1.25, -1.42, u)), visible: true)
            shipThrottle = 0
            shipPlumeScale = 0
            shipPlumeRadiusScale = 0.58
            shipPlumeVacuum = 1.0
            upperEngines = 0
            upperRcs = 0.28 * bell(f, center: 0.555, width: 0.035)
            fwdFlap = 0.25 * u
            aftFlap = 0.22 * u
        } else if f < 0.72 {
            // Hypersonic belly-first Earth reentry ending high above Starbase
            let u = smootherstep(remap(f, 0.60, 0.72))
            let sp = quadBezier(SIMD3(-9.5, 22.8, 0), SIMD3(-7.0, 22.2, 0), SIMD3(-5.0, 21.2, 0), u)
            shipTransform = SpaceXStageTransform(
                position: sp,
                euler: SIMD3(sin(f * 26.0) * 0.022, Float.pi * 0.5, lerp(-1.42, -1.54, u)),
                visible: true
            )
            shipThrottle = 0
            shipPlumeScale = 0
            shipPlumeRadiusScale = 0.58
            shipPlumeVacuum = atmo
            upperEngines = 0
            fwdFlap = 0.46 + sin(f * 50.0) * 0.05
            aftFlap = 0.38 + cos(f * 44.0) * 0.05
            act2Shake = 0.46 * upperPlasma
        } else if f < 0.805 {
            // Controlled aerodynamic belly-flop down to y = 18.0, 7.4 units above Pad B's 10.6u tower
            let u = smootherstep(remap(f, 0.72, 0.805))
            let sp = lerp(SIMD3(-5.0, 21.2, 0), shipFlipStart, u)
            shipTransform = SpaceXStageTransform(
                position: sp,
                euler: SIMD3(sin(f * 20.0) * 0.030, Float.pi * 0.5, -1.54 + sin(f * 16.0) * 0.035),
                visible: true
            )
            shipThrottle = 0
            shipPlumeScale = 0
            shipPlumeRadiusScale = 0.58
            shipPlumeVacuum = atmo
            upperEngines = 0
            upperRcs = 0.14
            fwdFlap = 0.76 + sin(f * 36.0) * 0.12
            aftFlap = 0.64 + cos(f * 30.0) * 0.10
            padBChopsticks = remap(f, 0.77, 0.805) * 0.10
            act2Shake = 0.10 * (1.0 - smootherstep(remap(f, 0.785, 0.805)))
        } else if f < 0.875 {
            // High-altitude 3-Raptor flip maneuver with slight pendulum overshoot, completely clear above Pad B tower
            let u = remap(f, 0.805, 0.875)
            let sX = smootherstep(u)
            let sY = u * 0.55 + smootherstep(u) * 0.45
            let sp = SIMD3(lerp(shipFlipStart.x, shipFlipDone.x, sX), lerp(shipFlipStart.y, shipFlipDone.y, sY), 0)
            shipTransform = SpaceXStageTransform(
                position: sp,
                euler: SIMD3(0, Float.pi * 0.5, lerp(-1.54, 0.20, smootherstep(u))),
                visible: true
            )
            let igniteRamp = smootherstep(remap(f, 0.805, 0.822))
            shipThrottle = igniteRamp * 0.96
            shipPlumeScale = 0.82
            shipPlumeRadiusScale = 0.62
            shipPlumeVacuum = atmo
            upperEngines = 3
            upperRcs = bell(f, center: 0.818, width: 0.025) * 0.75
            fwdFlap = lerp(0.76, 0.06, smootherstep(u))
            aftFlap = lerp(0.64, 0.06, smootherstep(u))
            padBChopsticks = lerp(0.10, 0.24, smootherstep(u))
            padBDust = remap(f, 0.84, 0.875) * 0.22
            act2Shake = 0.28 * shipThrottle
        } else if f < 0.975 {
            // Continuous 2 -> 1 Raptor powered settle & lateral slide into Pad B chopsticks (thrust held until contact)
            let u = remap(f, 0.875, 0.975)
            let sY = 1.0 - pow(1.0 - u, 2.05)
            let sX = smootherstep(pow(u, 0.88))
            let sp = SIMD3(lerp(shipFlipDone.x, starshipPadBX, sX), lerp(shipFlipDone.y, shipCatchY, sY), 0)
            let dampOut = 1.0 - smootherstep(remap(u, 0.86, 1.0))
            let pitch = 0.20 * pow(1.0 - u, 1.40) - 0.07 * bell(u, center: 0.72, width: 0.16) * dampOut
            shipTransform = SpaceXStageTransform(position: sp, euler: SIMD3(0, Float.pi * 0.5, pitch), visible: true)
            let isTwo = f < 0.915
            shipThrottle = isTwo
                ? lerp(0.92, 0.80, smootherstep(remap(f, 0.875, 0.915)))
                : lerp(0.76, 0.58, smootherstep(remap(f, 0.915, 0.965)))
            shipPlumeScale = lerp(0.70, 0.56, smootherstep(remap(f, 0.875, 0.94)))
            shipPlumeRadiusScale = lerp(0.50, 0.38, smootherstep(remap(f, 0.875, 0.94)))
            shipPlumeVacuum = atmo
            upperEngines = isTwo ? 2 : 1
            upperRcs = 0.14 * (1.0 - smootherstep(remap(f, 0.875, 0.94)))
            fwdFlap = 0.06
            aftFlap = 0.06
            let prep = lerp(0.24, 0.36, smootherstep(remap(f, 0.875, 0.945)))
            padBChopsticks = max(prep, lerp(0.36, 1.0, smootherstep(remap(f, 0.945, 0.975))))
            padBDust = lerp(0.22, 0.56, smootherstep(remap(f, 0.875, 0.92)))
            act2Shake = 0.26 * shipThrottle
        } else {
            // Pad B catch pin contact complete: crisp 1 -> 0 Raptor cutoff immediately after chopsticks close
            let sp = SIMD3<Float>(starshipPadBX, shipCatchY, 0)
            shipTransform = SpaceXStageTransform(position: sp, euler: SIMD3(0, Float.pi * 0.5, 0), visible: true)
            let cut = 1.0 - smootherstep(remap(f, 0.975, 0.985))
            shipThrottle = 0.58 * cut
            shipPlumeScale = 0.56
            shipPlumeRadiusScale = 0.38
            shipPlumeVacuum = 0.0
            upperEngines = shipThrottle > 0.04 ? 1 : 0
            fwdFlap = 0.06
            aftFlap = 0.06
            padBChopsticks = 1.0
            padBDust = max(0, 1.0 - remap(f, 0.975, 0.996)) * 0.56
            act2Shake = 0.26 * shipThrottle + bell(f, center: 0.980, width: 0.010) * 0.16 * smootherstep(remap(f, 0.975, 0.980))
        }

        // Propellant depletion curves (Booster keeps ~2% landing reserve at Pad A catch; Ship header tanks keep ~2% at Pad B)
        let s1Lox = f >= act1End
            ? 0.02
            : stage1Propellant(f: bf, burnEnd: mecoT, boostback: (0.425, 0.55), landing: (0.775, 0.975), atSep: 0.14, atBBEnd: 0.06, reserve: 0.02)
        let s1Fuel = max(0.015, s1Lox - 0.008)
        let s2Lox: Double = {
            if bf <= 0.376 { return 1.0 }
            if f <= 0.38 { return lerp(1.0, 0.16, Double(remap(f, 0.376 * act1End, 0.38))) }
            if f <= 0.805 { return 0.16 }
            return lerp(0.16, 0.025, Double(remap(f, 0.805, 0.975)))
        }()
        let s2Fuel = max(0.015, s2Lox - 0.008)

        // Piecewise mission clock: Act 1 (0..06:55) -> orbital time-skip (06:55..48:00) -> Act 2 (48:00..01:05:00)
        let missionSec: Int = {
            if f <= 0.49 { return Int(lerp(0.0, 415.0, Double(remap(f, 0.0, 0.49)))) }
            if f <= 0.59 { return Int(lerp(415.0, 2880.0, Double(smootherstep(remap(f, 0.49, 0.59))))) }
            if f <= 0.975 { return Int(lerp(2880.0, 3900.0, Double(remap(f, 0.59, 0.975)))) }
            return 3900
        }()

        let gLoad: Double = {
            if f <= act1End {
                if bf >= 0.975 { return 1.0 }
                return max(0.0, (bThrottle > 0.05 ? Double(bThrottle) * 3.4 : 0.0) + Double(plasma) * 3.8 + (bf <= sepT ? 0.6 : 0.0))
            }
            if f >= 0.975 { return 1.0 }
            if f < 0.60 { return 0.0 } // orbital microgravity coast
            return max(0.0, Double(shipThrottle) * 2.8 + Double(upperPlasma) * 4.2 + (f >= 0.72 && f < 0.805 ? 0.8 : 0.0))
        }()

        let groundPadOpacity: Float = {
            if f <= act1End { return 1.0 - smootherstep(remap(atmo1, 0.08, 0.34)) }
            if f <= 0.555 { return 1.0 - smootherstep(remap(f, 0.505, 0.555)) }
            if f <= 0.745 { return 0.0 }
            return smootherstep(remap(f, 0.745, 0.80))
        }()
        let planetHorizonReveal: Float = {
            if f <= act1End { return smootherstep(remap(atmo1, 0.22, 0.78)) }
            if f <= 0.72 { return smootherstep(remap(f, 0.508, 0.56)) }
            return 1.0 - smootherstep(remap(f, 0.72, 0.79))
        }()

        let (milestoneIdx, milestone) = activeMilestone(for: .starship, t: t)
        let (dirTarget, dirOffset, dirFOV) = starshipDirectorCamera(f: f, bf: bf, bPos: bPos, shipPos: shipTransform.position)
        let orbitBlend = smootherstep(remap(f, 0.505, 0.575))
        let chaseTarget = lerp(bPos, shipTransform.position, orbitBlend)
        let chaseOffset = lerp(SIMD3<Float>(-5.5 * cos(atmo1 * 0.4), 2.8, 12.2), SIMD3<Float>(-4.8, 2.0, 11.4), orbitBlend)
        let wideTarget = SIMD3<Float>(-2.0, 12.5, 0)
        let wideOffset = SIMD3<Float>(0, 2.5, 62.0)

        return SpaceXFlightState(
            vehicle: .starship,
            progress: t,
            missionSeconds: missionSec,
            altitudeKm: altKm,
            velocityKmh: velKmh,
            gLoad: gLoad,
            phaseTitle: milestone.calloutLabel,
            activeMilestoneID: milestone.id,
            activeMilestoneIndex: milestoneIdx,
            atmosphereFraction: atmo,
            stage1LoxFraction: s1Lox,
            stage1FuelFraction: s1Fuel,
            stage1ActiveEngines: activeEngines,
            vehiclePitchDeg: Double(abs(f <= act1End ? bPitchZ : shipTransform.euler.z) * 180.0 / .pi),
            tpsTemperatureC: max(20.0 + Double(plasma) * 900.0, 20.0 + Double(upperGlow) * 1_440.0),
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
            padBChopstickClose: padBChopsticks,
            fwdFlapDeflect: fwdFlap,
            aftFlapDeflect: aftFlap,
            boosterThrottle: bThrottle,
            boosterEngineRingMode: ringMode,
            upperStageThrottle: shipThrottle,
            upperStagePlumeScale: shipPlumeScale,
            upperStagePlumeRadiusScale: shipPlumeRadiusScale,
            upperStagePlumeVacuum: shipPlumeVacuum,
            hotStageVent: hotVent,
            sideBoosterThrottle: 0.0,
            rcsIntensity: rcs,
            upperRcsIntensity: upperRcs,
            reentryPlasma: plasma,
            heatShieldGlow: plasma * 0.45,
            upperReentryPlasma: upperPlasma,
            upperHeatShieldGlow: upperGlow,
            padSteam: steam,
            landingDust: dust,
            padBLandingDust: padBDust,
            machCone: mach,
            cameraShake: f < act1End ? shake : act2Shake,
            planetHorizonReveal: planetHorizonReveal,
            groundPadOpacity: groundPadOpacity,
            directorTarget: dirTarget,
            directorEyeOffset: dirOffset,
            directorFOV: dirFOV,
            chaseTarget: chaseTarget,
            chaseEyeOffset: chaseOffset,
            wideArcTarget: wideTarget,
            wideArcEyeOffset: wideOffset
        )
    }

    private static let bUpAtStarshipSep = SIMD3<Float>(-sin(-0.82), cos(-0.82), 0)

    private static func starshipDirectorCamera(f: Float, bf: Float, bPos: SIMD3<Float>, shipPos: SIMD3<Float>) -> (SIMD3<Float>, SIMD3<Float>, Float) {
        let hotStageBlend = f < 0.50 ? smoothGate(bf, inStart: 0.365, inEnd: 0.39, outStart: 0.405, outEnd: 0.445) * 0.30 : 0.0
        let liftBlend = smootherstep(remap(bf, 0.0, 0.12))
        let catchBlend = smootherstep(remap(bf, 0.775, 0.965))

        let baseTarget = lerp(SIMD3(starshipPadAX, 3.8, 0), bPos + SIMD3(0.2, 0.8, 0), liftBlend)
        let stagedTarget = lerp(baseTarget, shipPos, hotStageBlend)
        let act1Target = lerp(stagedTarget, SIMD3(starshipPadAX + 0.4, 5.2, 0), catchBlend * 0.72)

        let orbitBlend = smootherstep(remap(f, 0.505, 0.575))
        let midBlend = smootherstep(remap(f, 0.70, 0.79))
        let finaleBlend = smootherstep(remap(f, 0.895, 0.985))
        let finaleMid = SIMD3<Float>((starshipPadAX + starshipPadBX) * 0.5, 5.1, 0)
        let act2Target = lerp(shipPos + SIMD3(0, -0.25 * (1.0 - midBlend), 0), finaleMid, finaleBlend)
        let target = lerp(act1Target, act2Target, orbitBlend)

        let offset: SIMD3<Float>
        let fov: Float
        if f < 0.50 {
            if bf < 0.12 {
                let u = smootherstep(remap(bf, 0.0, 0.12))
                offset = lerp(SIMD3(7.6, 2.0, 19.5), SIMD3(4.6, 1.4, 18.2), u)
                fov = lerp(40, 38, u)
            } else if bf < 0.34 {
                let u = smootherstep(remap(bf, 0.12, 0.34))
                offset = lerp(SIMD3(4.6, 1.4, 18.2), SIMD3(0.8, 0.6, 19.2), u)
                fov = lerp(38, 36, u)
            } else if bf < 0.48 {
                let u = smootherstep(remap(bf, 0.34, 0.48))
                offset = lerp(SIMD3(0.8, 0.6, 19.2), SIMD3(-3.8, 1.8, 16.5), u)
                fov = lerp(36, 37, u)
            } else if bf < 0.70 {
                let u = smootherstep(remap(bf, 0.48, 0.70))
                offset = lerp(SIMD3(-3.8, 1.8, 16.5), SIMD3(-4.2, 2.0, 16.6), u)
                fov = lerp(37, 38, u)
            } else if bf < 0.855 {
                let u = smootherstep(remap(bf, 0.70, 0.855))
                offset = lerp(SIMD3(-4.2, 2.0, 16.6), SIMD3(6.8, -0.4, 21.5), u)
                fov = lerp(38, 40, u)
            } else {
                let u = smootherstep(remap(bf, 0.855, 0.975))
                offset = lerp(SIMD3(6.8, -0.4, 21.5), SIMD3(8.6, 0.9, 19.6), u)
                fov = lerp(40, 38, u)
            }
        } else if f < 0.59 {
            let u = smootherstep(remap(f, 0.50, 0.59))
            offset = lerp(SIMD3(8.6, 0.9, 19.6), SIMD3(4.2, -0.6, 13.8), u)
            fov = 38
        } else if f < 0.72 {
            let u = smootherstep(remap(f, 0.59, 0.72))
            offset = lerp(SIMD3(4.2, -0.6, 13.8), SIMD3(4.6, 0.6, 14.0), u)
            fov = 38
        } else if f < 0.805 {
            let u = smootherstep(remap(f, 0.72, 0.805))
            offset = lerp(SIMD3(4.6, 0.6, 14.0), SIMD3(-4.8, 0.4, 20.5), u)
            fov = lerp(38, 40, u)
        } else if f < 0.905 {
            let u = smootherstep(remap(f, 0.805, 0.905))
            offset = lerp(SIMD3(-4.8, 0.4, 20.5), SIMD3(-3.6, 0.8, 22.8), u)
            fov = lerp(40, 39, u)
        } else {
            let u = smootherstep(remap(f, 0.905, 0.985))
            offset = lerp(SIMD3(-3.6, 0.8, 22.8), SIMD3(0.6, 1.3, 21.8), u)
            fov = lerp(39, 38, u)
        }
        return (target, offset, fov)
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
            bPos = SIMD3(earthLaunchX + 16.5 * pow(u, 1.80), launchY + 25.5 * pow(u, 1.60), 0)
            bPitchZ = -0.78 * smootherstep(remap(u, 0.14, 0.96))
            bThrottle = f < 0.285 ? 1.0 : 0.0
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
            let sepPos = SIMD3<Float>(earthLaunchX + 16.5, launchY + 25.5, 0)
            let flipPeak = SIMD3<Float>(sepPos.x + 1.6, sepPos.y + 2.4, 0)
            let boostEnd = SIMD3<Float>(earthCatchX + 2.8, launchY + 28.8, 0)
            let entryStart = SIMD3<Float>(earthCatchX + 1.1, 20.6, 0)
            let entryEnd = SIMD3<Float>(earthCatchX + 0.35, 11.4, 0)
            let landPos = SIMD3<Float>(earthCatchX, landY, 0)
            steam = 0
            mach = 0
            finsDeploy = smootherstep(remap(f, 0.49, 0.57))
            legsDeploy = smootherstep(remap(f, 0.875, 0.95))

            if f < 0.355 {
                let u = remap(f, sepT, 0.355)
                bPos = cubicHermite(sepPos, SIMD3(1.8, 1.8, 0), flipPeak, SIMD3(-1.6, 0.9, 0), u)
                // Hold ascent attitude until MVac nozzle clears hollow interstage lip, then initiate RCS flip
                bPitchZ = lerp(-0.78, 0.54, smootherstep(remap(f, 0.312, 0.355)))
                bThrottle = 0
                ringMode = .off
                activeEngines = 0
                rcs = bell(f, center: 0.328, width: 0.025) * 0.85
                plasma = 0
                dust = 0
                shake = 0.03
            } else if f < 0.455 {
                // True westward RTLS boostback burn (happens BEFORE fairing separation!)
                let u = remap(f, 0.355, 0.455)
                bPos = cubicHermite(flipPeak, SIMD3(-2.9, 1.6, 0), boostEnd, SIMD3(-5.2, -3.5, 0), u)
                bPitchZ = lerp(0.54, 0.64, smootherstep(u))
                bThrottle = smoothGate(f, inStart: 0.355, inEnd: 0.372, outStart: 0.425, outEnd: 0.455) * 0.88
                ringMode = bThrottle > 0.08 ? .innerMid : .off
                activeEngines = bThrottle > 0.08 ? 3 : 0
                rcs = 0.22 * (1.0 - bThrottle)
                plasma = 0
                dust = 0
                shake = 0.20 * bThrottle
            } else if f < 0.685 {
                let u = remap(f, 0.455, 0.685)
                bPos = cubicHermite(boostEnd, SIMD3(-4.2, -5.0, 0), entryStart, SIMD3(-1.4, -12.8, 0), u)
                bPitchZ = lerp(0.64, 0.14, smootherstep(u))
                bThrottle = 0
                ringMode = .off
                activeEngines = 0
                rcs = 0.25 * bell(f, center: 0.58, width: 0.05)
                plasma = smoothGate(f, inStart: 0.64, inEnd: 0.70, outStart: 0.76, outEnd: 0.805) * 0.78
                dust = 0
                shake = 0.08 * plasma
            } else if f < 0.81 {
                let u = smootherstep(remap(f, 0.685, 0.81))
                bPos = lerp(entryStart, entryEnd, u)
                bPitchZ = lerp(0.14, 0.05, u)
                bThrottle = smoothGate(f, inStart: 0.695, inEnd: 0.715, outStart: 0.765, outEnd: 0.80) * 0.74
                ringMode = bThrottle > 0.08 ? .innerMid : .off
                activeEngines = bThrottle > 0.08 ? 3 : 0
                rcs = 0.12
                plasma = smoothGate(f, inStart: 0.64, inEnd: 0.70, outStart: 0.76, outEnd: 0.805) * 0.78
                dust = 0
                shake = 0.26 * max(bThrottle, plasma * 0.7)
            } else {
                let u = smootherstep(remap(f, 0.81, 0.965))
                bPos = lerp(entryEnd, landPos, u)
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

        // Upper stage accelerates immediately downrange + clamshell fairing separation
        let sepStage2Pos = SIMD3<Float>(earthLaunchX + 16.5, launchY + 25.5, 0) + falcon9SepShipUp * falconStackOffsetY
        let s2Pos: SIMD3<Float>
        let s2Pitch: Float
        let s2Visible: Bool
        let s2Throttle: Float
        let s2PlumeScale: Float
        let fairingSplit = smootherstep(remap(f, 0.44, 0.56))

        if f < sepT {
            let bUp = SIMD3<Float>(-sin(bPitchZ), cos(bPitchZ), 0)
            s2Pos = bPos + bUp * falconStackOffsetY
            s2Pitch = bPitchZ
            s2Visible = true
            s2Throttle = 0
            s2PlumeScale = 0
        } else {
            let su = remap(f, sepT, 0.78)
            let s = su * 0.72 + su * su * 0.28 // continuous initial velocity + pneumatic pusher separation
            s2Pos = quadBezier(sepStage2Pos, sepStage2Pos + SIMD3(26.0, 23.0, -0.5), SIMD3(54.0, 56.0, -2.0), s)
            s2Pitch = lerp(-0.78, -1.30, smootherstep(su))
            s2Visible = f < 0.78
            s2Throttle = f > 0.318 ? smoothGate(f, inStart: 0.318, inEnd: 0.332, outStart: 1.0, outEnd: 1.1) : 0.0
            s2PlumeScale = lerp(0.18, 1.15, smootherstep(remap(f, 0.318, 0.36)))
        }

        let s2Up = SIMD3<Float>(-sin(s2Pitch), cos(s2Pitch), 0)
        let s2Right = SIMD3<Float>(cos(s2Pitch), sin(s2Pitch), 0)
        let fairingBase = s2Pos + s2Up * 1.72
        let fairingL = SpaceXStageTransform(
            position: fairingBase - s2Right * (fairingSplit * 1.95) - s2Up * (fairingSplit * 0.55),
            euler: SIMD3(0, 0, s2Pitch + fairingSplit * 0.65),
            visible: s2Visible && fairingSplit < 0.99
        )
        let fairingR = SpaceXStageTransform(
            position: fairingBase + s2Right * (fairingSplit * 1.95) - s2Up * (fairingSplit * 0.55),
            euler: SIMD3(0, 0, s2Pitch - fairingSplit * 0.65),
            visible: s2Visible && fairingSplit < 0.99
        )
        let payloadT = SpaceXStageTransform(
            position: s2Pos + s2Up * 1.20,
            euler: SIMD3(0, 0, s2Pitch),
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
        let s2Lox = f <= 0.315 ? 1.0 : lerp(1.0, 0.18, Double(remap(f, 0.315, 1.0)))
        let s2Fuel = f <= 0.315 ? 1.0 : lerp(1.0, 0.16, Double(remap(f, 0.315, 1.0)))

        let atmo = clamp01(Float(altKm / 88.0))
        let gLoad: Double = {
            if f >= 0.965 { return 1.0 }
            if bThrottle < 0.04 && plasma < 0.05 && f > sepT { return 0.0 }
            return max(0.0, Double(bThrottle) * 3.5 + Double(plasma) * 2.9 + (f <= sepT ? 0.6 : 0.0))
        }()
        let (milestoneIdx, milestone) = activeMilestone(for: .falcon9, t: t)
        let (dirTarget, dirOffset, dirFOV) = falconDirectorCamera(f: f, bPos: bPos, s2Pos: s2Pos, showFairingWindow: (0.43, 0.53))

        return SpaceXFlightState(
            vehicle: .falcon9,
            progress: t,
            missionSeconds: Int(t * Double(SpaceXFlightVehicle.falcon9.durationSeconds)),
            altitudeKm: altKm,
            velocityKmh: velKmh,
            gLoad: gLoad,
            phaseTitle: milestone.calloutLabel,
            activeMilestoneID: milestone.id,
            activeMilestoneIndex: milestoneIdx,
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
            padBChopstickClose: 0,
            fwdFlapDeflect: 0,
            aftFlapDeflect: 0,
            boosterThrottle: bThrottle,
            boosterEngineRingMode: ringMode,
            upperStageThrottle: s2Throttle,
            upperStagePlumeScale: s2PlumeScale,
            upperStagePlumeRadiusScale: 0.92,
            upperStagePlumeVacuum: max(0.55, atmo),
            hotStageVent: 0,
            sideBoosterThrottle: 0,
            rcsIntensity: rcs,
            upperRcsIntensity: 0,
            reentryPlasma: plasma,
            heatShieldGlow: plasma * 0.45,
            upperReentryPlasma: 0,
            upperHeatShieldGlow: 0,
            padSteam: steam,
            landingDust: dust,
            padBLandingDust: 0,
            machCone: mach,
            cameraShake: shake,
            planetHorizonReveal: smootherstep(remap(atmo, 0.22, 0.78)),
            groundPadOpacity: 1.0 - smootherstep(remap(atmo, 0.08, 0.34)),
            directorTarget: dirTarget,
            directorEyeOffset: dirOffset,
            directorFOV: dirFOV,
            chaseTarget: bPos,
            chaseEyeOffset: SIMD3(-5.0, 2.4, 11.4),
            wideArcTarget: SIMD3(-2.0, 15.5, 0),
            wideArcEyeOffset: SIMD3(0, 3.0, 56.0)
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

        let becoPos = SIMD3<Float>(earthLaunchX + 15.8, launchY + 24.0, 0)
        let mecoPos = SIMD3<Float>(19.5, 39.0, 0)
        let cPos: SIMD3<Float>
        let cPitchZ: Float
        let cThrottle: Float
        let cVisible = f < 0.78
        let steam = pow(max(0, 1.0 - remap(f, 0.0, 0.065)), 1.6)
        let mach = f <= becoT ? bell(f / becoT, center: 0.48, width: 0.16) * 0.85 : 0

        if f <= becoT {
            let u = f / becoT
            cPos = SIMD3(earthLaunchX + 15.8 * pow(u, 1.80), launchY + 24.0 * pow(u, 1.60), 0)
            cPitchZ = -0.76 * smootherstep(remap(u, 0.15, 0.96))
            cThrottle = 0.72 // Center core throttles down to save propellant
        } else if f <= mecoT {
            // Center core throttles UP to 100% and surges continuously ahead of separating side boosters
            let u = remap(f, becoT, mecoT)
            let s = u * 0.72 + u * u * 0.28
            cPos = quadBezier(becoPos, becoPos + SIMD3(8.0, 7.6, 0), mecoPos, s)
            cPitchZ = lerp(-0.76, -1.04, smootherstep(u))
            cThrottle = 1.0
        } else {
            // Expended center core coasts slower downrange after MECO so Stage 2 pulls cleanly ahead
            let u = remap(f, mecoT, 0.78)
            cPos = SIMD3(mecoPos.x + u * 6.0, mecoPos.y + u * 1.4 - u * u * 6.5, -u * 0.8)
            cPitchZ = lerp(-1.04, -1.55, u)
            cThrottle = 0.0
        }

        // Twin side boosters separate laterally at BECO, flip behind center core, boost westward to LZ-1 & LZ-2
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
            let sepL = becoPos - falconHeavySepRight * sideOffsetX
            let sepR = becoPos + falconHeavySepRight * sideOffsetX
            let peakL = SIMD3<Float>(becoPos.x + 1.6, becoPos.y + 2.4, falconHeavyLZ1.z)
            let peakR = SIMD3<Float>(becoPos.x + 1.6, becoPos.y + 2.4, falconHeavyLZ2.z)
            let boostEndL = SIMD3<Float>(falconHeavyLZ1.x + 2.8, launchY + 28.2, falconHeavyLZ1.z)
            let boostEndR = SIMD3<Float>(falconHeavyLZ2.x + 2.8, launchY + 28.2, falconHeavyLZ2.z)
            let landL = SIMD3<Float>(falconHeavyLZ1.x, landY, falconHeavyLZ1.z)
            let landR = SIMD3<Float>(falconHeavyLZ2.x, landY, falconHeavyLZ2.z)

            finsDeploy = smootherstep(remap(f, 0.49, 0.57))
            legsDeploy = smootherstep(remap(f, 0.875, 0.95))

            func sidePath(sep: SIMD3<Float>, peak: SIMD3<Float>, boostEnd: SIMD3<Float>, land: SIMD3<Float>, sideSign: Float) -> (SIMD3<Float>, SIMD3<Float>) {
                let entryStart = SIMD3<Float>(land.x + 1.1, 20.4, land.z)
                let entryEnd = SIMD3<Float>(land.x + 0.35, 11.2, land.z)
                if f < 0.35 {
                    let u = remap(f, becoT, 0.35)
                    let p = cubicHermite(sep, SIMD3(2.0, 2.0, sideSign * 3.6), peak, SIMD3(-2.0, 1.1, 0), u)
                    let roll = sideSign * bell(f, center: 0.315, width: 0.03) * 0.24
                    return (p, SIMD3(roll, 0, lerp(-0.76, 0.54, smootherstep(remap(f, 0.292, 0.35)))))
                } else if f < 0.46 {
                    // True westward RTLS dual boostback burn
                    let u = remap(f, 0.35, 0.46)
                    let p = cubicHermite(peak, SIMD3(-3.1, 1.7, 0), boostEnd, SIMD3(-4.8, -3.2, 0), u)
                    return (p, SIMD3(0, 0, lerp(0.54, 0.64, smootherstep(u))))
                } else if f < 0.69 {
                    let u = remap(f, 0.46, 0.69)
                    let p = cubicHermite(boostEnd, SIMD3(-4.0, -4.8, 0), entryStart, SIMD3(-1.3, -12.6, 0), u)
                    return (p, SIMD3(0, 0, lerp(0.64, 0.14, smootherstep(u))))
                } else if f < 0.81 {
                    let u = smootherstep(remap(f, 0.69, 0.81))
                    return (lerp(entryStart, entryEnd, u), SIMD3(0, 0, lerp(0.14, 0.05, u)))
                } else {
                    let u = smootherstep(remap(f, 0.81, 0.965))
                    return (lerp(entryEnd, land, u), SIMD3(0, 0, lerp(0.05, 0.0, smootherstep(remap(f, 0.81, 0.92)))))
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
            plasma = smoothGate(f, inStart: 0.66, inEnd: 0.70, outStart: 0.76, outEnd: 0.805) * 0.80
            dust = smoothGate(f, inStart: 0.89, inEnd: 0.945, outStart: 0.965, outEnd: 1.0) * 0.68
            shake = 0.24 * max(sideThrottle, plasma * 0.7) + bell(f, center: 0.966, width: 0.015) * 0.18
        }

        // Upper stage separates continuously forward from Center Core after MECO
        let s2Pos: SIMD3<Float>
        let s2Pitch: Float
        let s2Visible: Bool
        let s2Throttle: Float
        let s2PlumeScale: Float
        if f < mecoT {
            let cUp = SIMD3<Float>(-sin(cPitchZ), cos(cPitchZ), 0)
            s2Pos = cPos + cUp * falconStackOffsetY
            s2Pitch = cPitchZ
            s2Visible = true
            s2Throttle = 0
            s2PlumeScale = 0
        } else {
            let s2Start = mecoPos + falconHeavyMecoUp * falconStackOffsetY
            let su = remap(f, mecoT, 0.82)
            let s = su * 0.70 + su * su * 0.30
            s2Pos = quadBezier(s2Start, s2Start + SIMD3(20.0, 14.0, 0.4), SIMD3(58.0, 60.0, 1.2), s)
            s2Pitch = lerp(-1.04, -1.36, smootherstep(su))
            s2Visible = f < 0.82
            s2Throttle = f > 0.435 ? smoothGate(f, inStart: 0.435, inEnd: 0.448, outStart: 1.0, outEnd: 1.1) : 0.0
            s2PlumeScale = lerp(0.18, 1.15, smootherstep(remap(f, 0.435, 0.47)))
        }

        let s2Up = SIMD3<Float>(-sin(s2Pitch), cos(s2Pitch), 0)
        let s2Right = SIMD3<Float>(cos(s2Pitch), sin(s2Pitch), 0)
        let fairingSplit = smootherstep(remap(f, 0.48, 0.59))
        let fairBase = s2Pos + s2Up * 1.68

        let pairMid = (leftT.position + rightT.position) * 0.5
        let heroTarget = lerp(cPos, pairMid, smootherstep(remap(f, becoT, 0.32)))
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

        let upperAltKm: Double = {
            if f <= becoT { return altKm }
            if f <= mecoT { return lerp(64.0, 108.0, Double(pow(remap(f, becoT, mecoT), 1.25))) }
            return lerp(108.0, 224.0, Double(smootherstep(remap(f, mecoT, 1.0))))
        }()
        let upperVelKmh: Double = {
            if f <= becoT { return velKmh }
            if f <= mecoT { return lerp(6_100.0, 9_400.0, Double(pow(remap(f, becoT, mecoT), 1.05))) }
            return lerp(9_400.0, 27_400.0, Double(pow(remap(f, mecoT, 1.0), 0.90)))
        }()

        let s1Lox = stage1Propellant(f: f, burnEnd: becoT, boostback: (0.34, 0.46), landing: (0.695, 0.965), atSep: 0.16, atBBEnd: 0.08, reserve: 0.02)
        let s1Fuel = max(0.015, s1Lox - 0.008)
        let s2Lox = f <= 0.435 ? 1.0 : lerp(1.0, 0.18, Double(remap(f, 0.435, 1.0)))
        let s2Fuel = f <= 0.435 ? 1.0 : lerp(1.0, 0.16, Double(remap(f, 0.435, 1.0)))

        let atmo = clamp01(Float(altKm / 90.0))
        let gLoad: Double = {
            if f >= 0.965 { return 1.0 }
            if sideThrottle < 0.04 && plasma < 0.05 && f > becoT { return 0.0 }
            return max(0.0, Double(sideThrottle) * 3.4 + Double(plasma) * 2.8 + (f <= becoT ? 0.6 : 0.0))
        }()
        let (milestoneIdx, milestone) = activeMilestone(for: .falconHeavy, t: t)

        let (dirTarget, dirOffset, dirFOV) = falconHeavyDirectorCamera(f: f, heroTarget: heroTarget, s2Pos: s2Pos)

        return SpaceXFlightState(
            vehicle: .falconHeavy,
            progress: t,
            missionSeconds: Int(t * Double(SpaceXFlightVehicle.falconHeavy.durationSeconds)),
            altitudeKm: altKm,
            velocityKmh: velKmh,
            gLoad: gLoad,
            phaseTitle: milestone.calloutLabel,
            activeMilestoneID: milestone.id,
            activeMilestoneIndex: milestoneIdx,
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
            fairingLeft: SpaceXStageTransform(position: fairBase - s2Right * (fairingSplit * 1.85) - s2Up * (fairingSplit * 0.50), euler: SIMD3(0, 0, s2Pitch + fairingSplit * 0.62), visible: s2Visible && fairingSplit < 0.99),
            fairingRight: SpaceXStageTransform(position: fairBase + s2Right * (fairingSplit * 1.85) - s2Up * (fairingSplit * 0.50), euler: SIMD3(0, 0, s2Pitch - fairingSplit * 0.62), visible: s2Visible && fairingSplit < 0.99),
            payload: SpaceXStageTransform(position: s2Pos + s2Up * 1.16, euler: SIMD3(0, 0, s2Pitch), visible: s2Visible && fairingSplit > 0.02),
            gridFinDeploy: finsDeploy,
            landingLegDeploy: legsDeploy,
            fairingSplit: fairingSplit,
            chopstickClose: 0,
            padBChopstickClose: 0,
            fwdFlapDeflect: 0,
            aftFlapDeflect: 0,
            boosterThrottle: cThrottle,
            boosterEngineRingMode: cThrottle > 0.1 ? .all : .off,
            upperStageThrottle: s2Throttle,
            upperStagePlumeScale: s2PlumeScale,
            upperStagePlumeRadiusScale: 0.92,
            upperStagePlumeVacuum: max(0.55, atmo),
            hotStageVent: 0,
            sideBoosterThrottle: sideThrottle,
            rcsIntensity: rcs,
            upperRcsIntensity: 0,
            reentryPlasma: plasma,
            heatShieldGlow: plasma * 0.45,
            upperReentryPlasma: 0,
            upperHeatShieldGlow: 0,
            padSteam: steam,
            landingDust: dust,
            padBLandingDust: 0,
            machCone: mach,
            cameraShake: shake,
            planetHorizonReveal: smootherstep(remap(atmo, 0.22, 0.78)),
            groundPadOpacity: 1.0 - smootherstep(remap(atmo, 0.08, 0.34)),
            directorTarget: dirTarget,
            directorEyeOffset: dirOffset,
            directorFOV: dirFOV,
            chaseTarget: heroTarget,
            chaseEyeOffset: SIMD3(-5.8, 2.8, 13.8),
            wideArcTarget: SIMD3(-1.5, 15.5, 0),
            wideArcEyeOffset: SIMD3(0, 3.2, 58.0)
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
            let peakEnvelope = sin(remap(f, 0.16, 0.48) * .pi)
            plasma = 0.55 + 0.45 * peakEnvelope
            tileGlow = 0.38 + 0.62 * peakEnvelope
            tpsTempC = 960.0 + 500.0 * Double(peakEnvelope)
            dust = 0
            fwdFlap = 0.48 + sin(f * 34.0) * 0.06
            aftFlap = 0.40 + cos(f * 30.0) * 0.06
            legs = 0
            shake = 0.62 * plasma
            atmo = lerp(0.78, 0.34, u)
        } else if f < 0.76 {
            // Aerodynamic Belly-Flop Descent (26 -> 2.4 km) with actively trimming flaps
            let u = smootherstep(remap(f, 0.48, 0.76))
            sPos = lerp(SIMD3(6.8, 12.6, 0), SIMD3(padX - 1.2, 10.6, 0), u)
            sEuler = SIMD3(sin(f * 12.0) * 0.04, Float.pi * 0.5, -1.54 + sin(f * 9.0) * 0.05)
            throttle = 0
            ringMode = .off
            activeEngines = 0
            rcs = 0.12
            plasma = max(0, (1.0 - smootherstep(remap(f, 0.48, 0.58)))) * 0.55
            tileGlow = max(0, lerp(0.38, 0.06, u))
            tpsTempC = lerp(960.0, 220.0, Double(u))
            dust = 0
            fwdFlap = 0.78 + sin(f * 24.0) * 0.14
            aftFlap = 0.66 + cos(f * 20.0) * 0.12
            legs = 0
            shake = 0.16 * (1.0 - smootherstep(remap(f, 0.74, 0.76)))
            atmo = lerp(0.34, 0.09, u)
        } else if f < 0.86 {
            // High Supersonic Flip Maneuver — flaps tuck, 3 sea-level Raptors ignite with slight overshoot!
            let u = remap(f, 0.76, 0.86)
            let sX = smootherstep(u)
            let sY = u * 0.55 + smootherstep(u) * 0.45
            sPos = SIMD3(lerp(padX - 1.2, padX - 0.35, sX), lerp(10.6, 6.9, sY), 0)
            sEuler = SIMD3(0, lerp(Float.pi * 0.5, 0.08, smootherstep(u)), lerp(-1.54, 0.14, smootherstep(u)))
            throttle = smootherstep(remap(f, 0.76, 0.785)) * 0.96
            ringMode = .center
            activeEngines = 3
            rcs = bell(f, center: 0.785, width: 0.035) * 0.75
            plasma = 0
            tileGlow = max(0, lerp(0.06, 0.0, smootherstep(u)))
            tpsTempC = lerp(220.0, 80.0, Double(u))
            dust = remap(f, 0.82, 0.86) * 0.25
            fwdFlap = lerp(0.75, 0.04, smootherstep(u))
            aftFlap = lerp(0.65, 0.04, smootherstep(u))
            legs = 0.0
            shake = 0.34 * throttle
            atmo = lerp(0.09, 0.03, u)
        } else if f < 0.970 {
            // Continuous 2 -> 1 Raptor powered settle onto Arcadia Planitia; 6 legs telescope & swing OUTWARD
            let u = remap(f, 0.86, 0.970)
            let sY = 1.0 - pow(1.0 - u, 2.05)
            let sX = smootherstep(pow(u, 0.88))
            sPos = SIMD3(lerp(padX - 0.35, padX, sX), lerp(6.9, marsLegTouchdownY, sY), 0)
            sEuler = SIMD3(0, 0.08, 0.14 * pow(1.0 - u, 1.40))
            let isTwo = f < 0.915
            throttle = isTwo
                ? lerp(0.92, 0.80, smootherstep(remap(f, 0.86, 0.915)))
                : lerp(0.76, 0.58, smootherstep(remap(f, 0.915, 0.965)))
            ringMode = isTwo ? .dual : .single
            activeEngines = isTwo ? 2 : 1
            rcs = 0.12 * (1.0 - smootherstep(remap(f, 0.88, 0.95)))
            plasma = 0
            tileGlow = 0
            tpsTempC = lerp(80.0, 25.0, Double(u))
            dust = lerp(0.25, 0.88, smootherstep(remap(f, 0.86, 0.92)))
            fwdFlap = 0.04
            aftFlap = 0.04
            legs = smootherstep(remap(f, 0.89, 0.945))
            shake = lerp(0.34, 0.24, smootherstep(u)) * throttle
            atmo = lerp(0.03, 0.0, u)
        } else {
            // Touchdown complete on Arcadia Planitia: crisp 1 -> 0 Raptor cutoff immediately after contact
            sPos = SIMD3(padX, marsLegTouchdownY, 0)
            sEuler = SIMD3(0, 0.08, 0.0)
            let cutOff = 1.0 - smootherstep(remap(f, 0.970, 0.978))
            throttle = 0.58 * cutOff
            ringMode = throttle > 0.04 ? .single : .off
            activeEngines = throttle > 0.04 ? 1 : 0
            rcs = 0
            plasma = 0
            tileGlow = 0
            tpsTempC = 25.0
            dust = 0.88 * (1.0 - smootherstep(remap(f, 0.970, 1.0)))
            fwdFlap = 0.04
            aftFlap = 0.04
            legs = 1.0
            shake = 0.24 * throttle + bell(f, center: 0.974, width: 0.008) * 0.14 * smootherstep(remap(f, 0.970, 0.974))
            atmo = 0.0
        }

        let altKm: Double = {
            if f >= 0.970 { return 0.0 }
            if f < 0.16 { return lerp(125.0, 75.0, Double(remap(f, 0.0, 0.16))) }
            if f < 0.48 { return lerp(75.0, 26.0, Double(remap(f, 0.16, 0.48))) }
            if f < 0.76 { return lerp(26.0, 2.4, Double(remap(f, 0.48, 0.76))) }
            if f < 0.86 { return lerp(2.4, 0.55, Double(remap(f, 0.76, 0.86))) }
            return max(0.0, lerp(0.55, 0.0, Double(smootherstep(remap(f, 0.86, 0.970)))))
        }()
        let velKmh: Double = {
            if f >= 0.970 { return 0.0 }
            if f < 0.16 { return lerp(27_000.0, 24_800.0, Double(remap(f, 0.0, 0.16))) }
            if f < 0.48 { return lerp(24_800.0, 4_200.0, Double(smootherstep(remap(f, 0.16, 0.48)))) }
            if f < 0.76 { return lerp(4_200.0, 1_250.0, Double(remap(f, 0.48, 0.76))) }
            if f < 0.86 { return lerp(1_250.0, 260.0, Double(smootherstep(remap(f, 0.76, 0.86)))) }
            return max(0.0, lerp(260.0, 0.0, Double(smootherstep(remap(f, 0.86, 0.970)))))
        }()

        // Landing reserve propellant depletes smoothly during flip + terminal burn
        let marsProp = f < 0.76 ? 0.14 : lerp(0.14, 0.025, Double(remap(f, 0.76, 0.970)))
        let gLoad = f >= 0.978 ? 0.38 : (0.38 + Double(plasma) * 4.1 + Double(throttle) * 2.0)
        let (milestoneIdx, milestone) = activeMilestone(for: .starshipMars, t: t)

        let (dirTarget, dirOffset, dirFOV): (SIMD3<Float>, SIMD3<Float>, Float) = {
            let midBlend = smootherstep(remap(f, 0.42, 0.54))
            let landBlend = smootherstep(remap(f, 0.84, 0.965))
            let t0 = sPos + SIMD3(0, -0.35 * (1.0 - midBlend), 0)
            let target = lerp(t0, SIMD3(padX, 2.0, 0), landBlend * 0.72)
            let offMid = lerp(SIMD3(4.2, -1.4, 12.2), SIMD3(4.6, 0.5, 12.4), midBlend)
            let offset = lerp(offMid, SIMD3(7.2, 0.8, 15.2), landBlend)
            return (target, offset, 38)
        }()

        return SpaceXFlightState(
            vehicle: .starshipMars,
            progress: t,
            missionSeconds: Int(t * Double(SpaceXFlightVehicle.starshipMars.durationSeconds)),
            altitudeKm: altKm,
            velocityKmh: velKmh,
            gLoad: gLoad,
            phaseTitle: milestone.calloutLabel,
            activeMilestoneID: milestone.id,
            activeMilestoneIndex: milestoneIdx,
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
            padBChopstickClose: 0,
            fwdFlapDeflect: fwdFlap,
            aftFlapDeflect: aftFlap,
            boosterThrottle: throttle,
            boosterEngineRingMode: ringMode,
            upperStageThrottle: 0,
            upperStagePlumeScale: 0,
            upperStagePlumeRadiusScale: 0,
            upperStagePlumeVacuum: 0,
            hotStageVent: 0,
            sideBoosterThrottle: 0,
            rcsIntensity: rcs,
            upperRcsIntensity: 0,
            reentryPlasma: plasma,
            heatShieldGlow: tileGlow,
            upperReentryPlasma: 0,
            upperHeatShieldGlow: 0,
            padSteam: 0,
            landingDust: dust,
            padBLandingDust: 0,
            machCone: 0,
            cameraShake: shake,
            planetHorizonReveal: 1.0 - smootherstep(remap(f, 0.68, 0.84)),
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
        let liftBlend = smootherstep(remap(f, 0.0, 0.11))
        let fairFocus = smoothGate(f, inStart: showFairingWindow.0 - 0.015, inEnd: showFairingWindow.0 + 0.025, outStart: showFairingWindow.1 - 0.02, outEnd: showFairingWindow.1 + 0.025)
        let landBlend = smootherstep(remap(f, 0.82, 0.965))

        let boosterTarget = lerp(SIMD3(earthLaunchX, 3.2, 0), bPos + SIMD3(0.25, 0.65 * (1.0 - smootherstep(remap(f, 0.36, 0.62))), 0), liftBlend)
        let stageTarget = lerp(boosterTarget, s2Pos + SIMD3(0, 0.8, 0), fairFocus)
        let target = lerp(stageTarget, SIMD3(earthCatchX, 2.6, 0), landBlend * 0.78)

        let baseOffset: SIMD3<Float>
        let baseFOV: Float
        if f < 0.11 {
            let u = smootherstep(remap(f, 0.0, 0.11))
            baseOffset = lerp(SIMD3(6.2, 1.8, 17.5), SIMD3(3.8, 1.2, 17.5), u)
            baseFOV = lerp(38, 37, u)
        } else if f < 0.36 {
            let u = smootherstep(remap(f, 0.11, 0.36))
            baseOffset = lerp(SIMD3(3.8, 1.2, 17.5), SIMD3(0.8, 1.0, 17.5), u)
            baseFOV = lerp(37, 36, u)
        } else if f < 0.60 {
            let u = smootherstep(remap(f, 0.36, 0.60))
            baseOffset = lerp(SIMD3(0.8, 1.0, 17.5), SIMD3(-4.6, 1.8, 15.2), u)
            baseFOV = lerp(36, 38, u)
        } else if f < 0.82 {
            baseOffset = SIMD3(-4.6, 1.8, 15.2)
            baseFOV = 38
        } else {
            let u = smootherstep(remap(f, 0.82, 0.965))
            baseOffset = lerp(SIMD3(-4.6, 1.8, 15.2), SIMD3(7.0, 1.0, 17.2), u)
            baseFOV = 38
        }

        let offset = lerp(baseOffset, SIMD3(-2.6, 1.3, 10.6), fairFocus)
        let fov = lerp(baseFOV, 34, fairFocus)
        return (target, offset, fov)
    }

    private static func falconHeavyDirectorCamera(f: Float, heroTarget: SIMD3<Float>, s2Pos: SIMD3<Float>) -> (SIMD3<Float>, SIMD3<Float>, Float) {
        let liftBlend = smootherstep(remap(f, 0.0, 0.12))
        let fairFocus = smoothGate(f, inStart: 0.445, inEnd: 0.505, outStart: 0.535, outEnd: 0.605)
        let landBlend = smootherstep(remap(f, 0.86, 0.965))

        let lzMid = SIMD3<Float>((falconHeavyLZ1.x + falconHeavyLZ2.x) * 0.5, 2.6, 0)
        let baseTarget = lerp(SIMD3(earthLaunchX, 3.2, 0), heroTarget, liftBlend)
        let stagedTarget = lerp(baseTarget, s2Pos + SIMD3(0, 0.8, 0), fairFocus)
        let target = lerp(stagedTarget, lzMid, landBlend * 0.78)

        let baseOffset: SIMD3<Float>
        let baseFOV: Float
        if f < 0.14 {
            let u = smootherstep(remap(f, 0.0, 0.14))
            baseOffset = lerp(SIMD3(7.0, 1.8, 19.8), SIMD3(3.4, 1.6, 20.2), u)
            baseFOV = 38
        } else if f < 0.36 {
            let u = smootherstep(remap(f, 0.14, 0.36))
            baseOffset = lerp(SIMD3(3.4, 1.6, 20.2), SIMD3(0.4, 1.6, 20.5), u)
            baseFOV = 38
        } else if f < 0.66 {
            let u = smootherstep(remap(f, 0.36, 0.66))
            baseOffset = lerp(SIMD3(0.4, 1.6, 20.5), SIMD3(-4.4, 2.2, 18.8), u)
            baseFOV = 38
        } else if f < 0.82 {
            let u = smootherstep(remap(f, 0.66, 0.82))
            baseOffset = lerp(SIMD3(-4.4, 2.2, 18.8), SIMD3(2.4, 1.8, 20.2), u)
            baseFOV = lerp(38, 39.5, u)
        } else {
            let u = smootherstep(remap(f, 0.82, 0.965))
            baseOffset = lerp(SIMD3(2.4, 1.8, 20.2), SIMD3(6.6, 1.5, 21.2), u)
            baseFOV = lerp(39.5, 40, u)
        }

        let offset = lerp(baseOffset, SIMD3(-2.6, 1.3, 10.8), fairFocus)
        let fov = lerp(baseFOV, 34, fairFocus)
        return (target, offset, fov)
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

    private static func activeMilestone(for vehicle: SpaceXFlightVehicle, t: Double) -> (Int, SpaceXFlightMilestone) {
        let list = vehicle.milestones
        var bestIdx = 0
        for idx in list.indices where t + 1e-6 >= list[idx].t {
            bestIdx = idx
        }
        return (bestIdx, list[bestIdx])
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

    private static func cubicHermite(_ p0: SIMD3<Float>, _ v0: SIMD3<Float>, _ p1: SIMD3<Float>, _ v1: SIMD3<Float>, _ t: Float) -> SIMD3<Float> {
        let t2 = t * t
        let t3 = t2 * t
        return p0 * (2 * t3 - 3 * t2 + 1)
            + v0 * (t3 - 2 * t2 + t)
            + p1 * (-2 * t3 + 3 * t2)
            + v1 * (t3 - t2)
    }
}
