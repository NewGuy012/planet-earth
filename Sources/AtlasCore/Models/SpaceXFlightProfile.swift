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
        case .starship: "STARBASE TX · PAD A → MECHAZILLA"
        case .falcon9: "KSC LC-39A → LZ-1"
        case .falconHeavy: "KSC LC-39A → LZ-1 / LZ-2"
        case .starshipMars: "LEO → ARCADIA PLANITIA"
        }
    }

    public var isMarsEDL: Bool { self == .starshipMars }

    public var isMethalox: Bool {
        self == .starship || self == .starshipMars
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
        case .starship: 510
        case .falcon9: 520
        case .falconHeavy: 500
        case .starshipMars: 420
        }
    }

    public var peakAltitudeKm: Double {
        switch self {
        case .starship: 215
        case .falcon9: 210
        case .falconHeavy: 220
        case .starshipMars: 125
        }
    }

    public var peakVelocityKmh: Double {
        switch self {
        case .starship: 27_400
        case .falcon9: 27_100
        case .falconHeavy: 28_200
        case .starshipMars: 27_000
        }
    }

    public var loopCycleSeconds: Double { 28.0 }
    public var touchdownHoldSeconds: Double { 2.5 }

    private static let marsAltitudeTickLabels: [(Double, String)] = [
        (0.88, "0 km"), (0.62, "40 km"), (0.36, "80 km"), (0.14, "125 km")
    ]
    private static let earthAltitudeTickLabels: [(Double, String)] = [
        (0.88, "0 km"), (0.62, "70 km"), (0.36, "140 km"), (0.12, "215 km")
    ]

    public var altitudeTickLabels: [(Double, String)] {
        isMarsEDL ? Self.marsAltitudeTickLabels : Self.earthAltitudeTickLabels
    }

    private static let starshipMilestones: [SpaceXFlightMilestone] = [
        SpaceXFlightMilestone(id: "ss-liftoff", t: 0.00, tickLabel: "LIFTOFF", calloutLabel: "33-RAPTOR LIFTOFF", anchor: SIMD2(0.155, 0.80), elbow: SIMD2(0.24, 0.80), alignRight: false, branch: .ascent),
        SpaceXFlightMilestone(id: "ss-ascent", t: 0.14, tickLabel: "MAX-Q", calloutLabel: "GRAVITY TURN · MAX-Q", anchor: SIMD2(0.255, 0.52), elbow: SIMD2(0.33, 0.52), alignRight: false, branch: .ascent),
        SpaceXFlightMilestone(id: "ss-hotstage", t: 0.30, tickLabel: "HOT-STAGE", calloutLabel: "HOT-STAGE SEPARATION", anchor: SIMD2(0.450, 0.39), elbow: SIMD2(0.36, 0.30), alignRight: true, branch: .ascent),
        SpaceXFlightMilestone(id: "ss-flip", t: 0.41, tickLabel: "FLIP", calloutLabel: "BOOSTER FLIP & RCS", anchor: SIMD2(0.620, 0.25), elbow: SIMD2(0.71, 0.21), alignRight: false, branch: .booster),
        SpaceXFlightMilestone(id: "ss-boostback", t: 0.49, tickLabel: "BOOSTBACK", calloutLabel: "13-RAPTOR BOOSTBACK", anchor: SIMD2(0.650, 0.11), elbow: SIMD2(0.74, 0.10), alignRight: false, branch: .booster),
        SpaceXFlightMilestone(id: "ss-gridfins", t: 0.59, tickLabel: "FINS", calloutLabel: "GRID FIN GUIDANCE", anchor: SIMD2(0.515, 0.18), elbow: SIMD2(0.41, 0.14), alignRight: true, branch: .booster),
        SpaceXFlightMilestone(id: "ss-entry", t: 0.69, tickLabel: "ENTRY", calloutLabel: "ENTRY BURN", anchor: SIMD2(0.465, 0.53), elbow: SIMD2(0.59, 0.53), alignRight: false, branch: .booster),
        SpaceXFlightMilestone(id: "ss-landing", t: 0.86, tickLabel: "BURN", calloutLabel: "LANDING BURN", anchor: SIMD2(0.470, 0.74), elbow: SIMD2(0.59, 0.74), alignRight: false, branch: .booster),
        SpaceXFlightMilestone(id: "ss-catch", t: 0.96, tickLabel: "CATCH", calloutLabel: "MECHAZILLA CATCH", anchor: SIMD2(0.505, 0.88), elbow: SIMD2(0.61, 0.88), alignRight: false, branch: .booster)
    ]

    private static let falcon9Milestones: [SpaceXFlightMilestone] = [
        SpaceXFlightMilestone(id: "f9-liftoff", t: 0.00, tickLabel: "LIFTOFF", calloutLabel: "9-MERLIN LIFTOFF", anchor: SIMD2(0.155, 0.80), elbow: SIMD2(0.24, 0.80), alignRight: false, branch: .ascent),
        SpaceXFlightMilestone(id: "f9-ascent", t: 0.14, tickLabel: "MAX-Q", calloutLabel: "SUPERSONIC ASCENT", anchor: SIMD2(0.255, 0.52), elbow: SIMD2(0.33, 0.52), alignRight: false, branch: .ascent),
        SpaceXFlightMilestone(id: "f9-meco", t: 0.30, tickLabel: "STAGE SEP", calloutLabel: "MECO & STAGE SEP", anchor: SIMD2(0.450, 0.39), elbow: SIMD2(0.36, 0.30), alignRight: true, branch: .ascent),
        SpaceXFlightMilestone(id: "f9-flip", t: 0.40, tickLabel: "FLIP", calloutLabel: "COLD-GAS FLIP", anchor: SIMD2(0.620, 0.25), elbow: SIMD2(0.71, 0.20), alignRight: false, branch: .booster),
        SpaceXFlightMilestone(id: "f9-fairing", t: 0.46, tickLabel: "FAIRING", calloutLabel: "FAIRING SEPARATION", anchor: SIMD2(0.715, 0.28), elbow: SIMD2(0.74, 0.37), alignRight: false, branch: .upperStage),
        SpaceXFlightMilestone(id: "f9-boostback", t: 0.50, tickLabel: "BOOSTBACK", calloutLabel: "BOOSTBACK BURN", anchor: SIMD2(0.650, 0.11), elbow: SIMD2(0.74, 0.10), alignRight: false, branch: .booster),
        SpaceXFlightMilestone(id: "f9-gridfins", t: 0.58, tickLabel: "FINS", calloutLabel: "GRID FINS DEPLOY", anchor: SIMD2(0.515, 0.18), elbow: SIMD2(0.41, 0.14), alignRight: true, branch: .booster),
        SpaceXFlightMilestone(id: "f9-entry", t: 0.69, tickLabel: "ENTRY", calloutLabel: "ENTRY BURN", anchor: SIMD2(0.465, 0.53), elbow: SIMD2(0.59, 0.53), alignRight: false, branch: .booster),
        SpaceXFlightMilestone(id: "f9-landing", t: 0.86, tickLabel: "LEGS", calloutLabel: "LANDING BURN & LEGS", anchor: SIMD2(0.470, 0.74), elbow: SIMD2(0.59, 0.74), alignRight: false, branch: .booster),
        SpaceXFlightMilestone(id: "f9-lz1", t: 0.96, tickLabel: "LZ-1", calloutLabel: "LZ-1 TOUCHDOWN", anchor: SIMD2(0.505, 0.88), elbow: SIMD2(0.61, 0.88), alignRight: false, branch: .booster)
    ]

    private static let falconHeavyMilestones: [SpaceXFlightMilestone] = [
        SpaceXFlightMilestone(id: "fh-liftoff", t: 0.00, tickLabel: "LIFTOFF", calloutLabel: "27-MERLIN LIFTOFF", anchor: SIMD2(0.155, 0.80), elbow: SIMD2(0.24, 0.80), alignRight: false, branch: .ascent),
        SpaceXFlightMilestone(id: "fh-ascent", t: 0.15, tickLabel: "MAX-Q", calloutLabel: "TRIPLE-CORE ASCENT", anchor: SIMD2(0.255, 0.52), elbow: SIMD2(0.33, 0.52), alignRight: false, branch: .ascent),
        SpaceXFlightMilestone(id: "fh-beco", t: 0.28, tickLabel: "BECO", calloutLabel: "TWIN BOOSTER SEP", anchor: SIMD2(0.450, 0.39), elbow: SIMD2(0.36, 0.30), alignRight: true, branch: .ascent),
        SpaceXFlightMilestone(id: "fh-flip", t: 0.40, tickLabel: "TANDEM", calloutLabel: "TANDEM FLIP & RCS", anchor: SIMD2(0.620, 0.25), elbow: SIMD2(0.71, 0.20), alignRight: false, branch: .booster),
        SpaceXFlightMilestone(id: "fh-fairing", t: 0.46, tickLabel: "FAIRING", calloutLabel: "CORE & FAIRING SEP", anchor: SIMD2(0.715, 0.28), elbow: SIMD2(0.74, 0.37), alignRight: false, branch: .upperStage),
        SpaceXFlightMilestone(id: "fh-boostback", t: 0.50, tickLabel: "BOOSTBACK", calloutLabel: "DUAL BOOSTBACK BURN", anchor: SIMD2(0.650, 0.11), elbow: SIMD2(0.74, 0.10), alignRight: false, branch: .booster),
        SpaceXFlightMilestone(id: "fh-entry", t: 0.69, tickLabel: "ENTRY", calloutLabel: "SYNCHRONIZED ENTRY", anchor: SIMD2(0.465, 0.53), elbow: SIMD2(0.59, 0.53), alignRight: false, branch: .booster),
        SpaceXFlightMilestone(id: "fh-landing", t: 0.86, tickLabel: "BURN", calloutLabel: "DUAL LANDING BURN", anchor: SIMD2(0.470, 0.74), elbow: SIMD2(0.59, 0.74), alignRight: false, branch: .booster),
        SpaceXFlightMilestone(id: "fh-touchdown", t: 0.96, tickLabel: "LZ-1/2", calloutLabel: "DUAL LZ-1 / LZ-2", anchor: SIMD2(0.505, 0.88), elbow: SIMD2(0.61, 0.88), alignRight: false, branch: .booster)
    ]

    private static let starshipMarsMilestones: [SpaceXFlightMilestone] = [
        SpaceXFlightMilestone(id: "sm-refuel", t: 0.00, tickLabel: "REFUEL", calloutLabel: "ORBITAL REFUEL", anchor: SIMD2(0.20, 0.16), elbow: SIMD2(0.28, 0.10), alignRight: false, branch: .mars),
        SpaceXFlightMilestone(id: "sm-tmi", t: 0.20, tickLabel: "TMI", calloutLabel: "TRANS-MARS INJECTION", anchor: SIMD2(0.35, 0.22), elbow: SIMD2(0.45, 0.18), alignRight: false, branch: .mars),
        SpaceXFlightMilestone(id: "sm-entry", t: 0.42, tickLabel: "ENTRY", calloutLabel: "MARS ENTRY · 7.5 KM/S", anchor: SIMD2(0.53, 0.43), elbow: SIMD2(0.63, 0.36), alignRight: false, branch: .mars),
        SpaceXFlightMilestone(id: "sm-belly", t: 0.62, tickLabel: "BELLY-FLOP", calloutLabel: "AERODYNAMIC DESCENT", anchor: SIMD2(0.67, 0.60), elbow: SIMD2(0.54, 0.61), alignRight: true, branch: .mars),
        SpaceXFlightMilestone(id: "sm-flip", t: 0.78, tickLabel: "FLIP", calloutLabel: "SUPERSONIC FLIP", anchor: SIMD2(0.74, 0.71), elbow: SIMD2(0.62, 0.71), alignRight: true, branch: .mars),
        SpaceXFlightMilestone(id: "sm-burn", t: 0.88, tickLabel: "BURN", calloutLabel: "LANDING BURN & LEGS", anchor: SIMD2(0.75, 0.79), elbow: SIMD2(0.62, 0.79), alignRight: true, branch: .mars),
        SpaceXFlightMilestone(id: "sm-touchdown", t: 0.96, tickLabel: "LANDING", calloutLabel: "ARCADIA TOUCHDOWN", anchor: SIMD2(0.71, 0.88), elbow: SIMD2(0.59, 0.88), alignRight: true, branch: .mars)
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
    case wideArc = "Wide Arc"

    public var id: String { rawValue }
}

public enum SpaceXTrajectoryBranch: Sendable {
    case ascent
    case upperStage
    case booster
    case mars
}

public struct SpaceXFlightMilestone: Identifiable, Hashable, Sendable {
    public let id: String
    public let t: Double
    public let tickLabel: String
    public let calloutLabel: String
    public let anchor: SIMD2<Double>
    public let elbow: SIMD2<Double>
    public let alignRight: Bool
    public let branch: SpaceXTrajectoryBranch
}

public struct SpaceXStageTransform: Sendable {
    public let position: SIMD3<Float>
    public let euler: SIMD3<Float>
    public let visible: Bool

    public static let hidden = SpaceXStageTransform(position: .zero, euler: .zero, visible: false)
}

public enum SpaceXEngineRingMode: Sendable {
    case all
    case innerMid
    case center
}

public struct SpaceXFlightState: Sendable {
    public let vehicle: SpaceXFlightVehicle
    public let progress: Double

    // Telemetry
    public let missionSeconds: Int
    public let altitudeKm: Double
    public let velocityKmh: Double
    public let machNumber: Double
    public let gLoad: Double
    public let phaseTitle: String
    public let activeMilestoneID: String
    /// 0 = dense sea-level / Mars ground atmosphere, 1 = orbital vacuum / space
    public let atmosphereFraction: Float

    // Stage transforms (primary vehicle is `booster` on Earth, or the Ship on Mars EDL)
    public let booster: SpaceXStageTransform
    public let upperStage: SpaceXStageTransform
    public let leftBooster: SpaceXStageTransform
    public let rightBooster: SpaceXStageTransform
    public let fairingLeft: SpaceXStageTransform
    public let fairingRight: SpaceXStageTransform
    public let payload: SpaceXStageTransform
    public let tankerShip: SpaceXStageTransform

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
    /// Earth stage world coordinates (Starbase Pad A left, Catch/LZ right)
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

    public static let marsLegTouchdownY: Float = 2.95

    public static func evaluate(vehicle: SpaceXFlightVehicle, progress rawProgress: Double) -> SpaceXFlightState {
        let t = rawProgress.isFinite ? max(0.0, min(1.0, rawProgress)) : 0.0
        switch vehicle {
        case .starship: return evaluateStarship(t: t)
        case .falcon9: return evaluateFalcon9(t: t)
        case .falconHeavy: return evaluateFalconHeavy(t: t)
        case .starshipMars: return evaluateStarshipMars(t: t)
        }
    }

    // MARK: - Starship & Super Heavy (Hot-Staging + Mechazilla Catch)

    private static func evaluateStarship(t: Double) -> SpaceXFlightState {
        let f = Float(t)
        let launchY = starshipMountBaseY + starshipBoosterPivotToBottom // 3.92
        let catchY = starshipCatchArmsY - starshipBoosterPivotToCatchPin // 4.00
        let sepT: Float = 0.30

        let bPos: SIMD3<Float>
        let bYaw: Float = 0
        let bPitchZ: Float // Negative Z tilts +Y nose toward +X
        let bThrottle: Float
        let ringMode: SpaceXEngineRingMode
        let rcs: Float
        let plasma: Float
        let steam: Float
        var dust: Float = 0
        let mach: Float
        let shake: Float
        let chopsticks: Float

        if f <= sepT {
            // Liftoff & gravity turn ascent
            let u = f / sepT
            let ease = u * u * (3.0 - 2.0 * u)
            let rise = pow(u, 1.65)
            bPos = SIMD3(
                earthLaunchX + 13.5 * pow(u, 1.85),
                launchY + 26.0 * rise,
                0
            )
            bPitchZ = -0.82 * smootherstep(remap(u, 0.14, 0.96))
            bThrottle = f < 0.27 ? 1.0 : lerp(1.0, 0.28, remap(f, 0.27, 0.30))
            ringMode = f < 0.27 ? .all : .innerMid
            rcs = 0
            plasma = 0
            steam = pow(max(0, 1.0 - remap(f, 0.0, 0.11)), 1.4)
            mach = bell(u, center: 0.48, width: 0.20) * 0.92
            shake = lerp(0.85, 0.18, ease) * (f < 0.08 ? 1.0 : (0.55 + mach * 0.45))
            chopsticks = 0
        } else {
            // Hot-staging -> Flip -> Boostback -> Coast/Grid-Fin Descent -> Entry -> Hover Catch
            let sepPos = SIMD3<Float>(earthLaunchX + 13.5, launchY + 26.0, 0)
            let flipPeak = SIMD3<Float>(earthLaunchX + 19.5, launchY + 34.5, 0.0)
            let entryPos = SIMD3<Float>(earthCatchX + 1.4, 15.2, 0.0)
            let hoverPos = SIMD3<Float>(earthCatchX, catchY + 1.9, 0.0)
            let catchPos = SIMD3<Float>(earthCatchX, catchY, 0.0)

            steam = 0
            mach = 0

            if f < 0.44 {
                let u = smootherstep(remap(f, 0.30, 0.44))
                bPos = quadBezier(sepPos, SIMD3(sepPos.x + 4.8, sepPos.y + 6.5, 0), flipPeak, u)
                // Flip 180° nose back toward pad (+X -> -X via top arc)
                bPitchZ = lerp(-0.82, 0.46, u)
                bThrottle = bell(f, center: 0.43, width: 0.05) * 0.35
                ringMode = .innerMid
                rcs = bell(f, center: 0.37, width: 0.06)
                plasma = 0
                shake = 0.08
                chopsticks = 0
            } else if f < 0.56 {
                // Boostback burn pushing apogee back over Starbase catch tower
                let u = smootherstep(remap(f, 0.44, 0.56))
                let boostEnd = SIMD3<Float>(earthCatchX + 6.2, launchY + 31.8, 0)
                bPos = quadBezier(flipPeak, SIMD3(flipPeak.x - 4.0, flipPeak.y + 3.0, 0), boostEnd, u)
                bPitchZ = lerp(0.46, 0.62, u)
                bThrottle = smoothGate(f, inStart: 0.44, inEnd: 0.47, outStart: 0.52, outEnd: 0.56) * 0.88
                ringMode = .innerMid
                rcs = 0.25 * (1.0 - bThrottle)
                plasma = 0
                shake = 0.25 * bThrottle
                chopsticks = 0
            } else if f < 0.67 {
                // High-altitude hypersonic glide turning tail-first
                let u = smootherstep(remap(f, 0.56, 0.67))
                let boostEnd = SIMD3<Float>(earthCatchX + 6.2, launchY + 31.8, 0)
                bPos = lerp(boostEnd, entryPos + SIMD3(1.8, 6.2, 0), u)
                bPitchZ = lerp(0.62, 0.14, u)
                bThrottle = 0
                ringMode = .innerMid
                rcs = 0.35 * bell(f, center: 0.60, width: 0.05)
                plasma = remap(f, 0.62, 0.67) * 0.45
                shake = 0.12 * plasma
                chopsticks = 0
            } else if f < 0.80 {
                // Entry burn + aerodynamic grid-fin descent with glowing bow-shock
                let u = smootherstep(remap(f, 0.67, 0.80))
                let startP = entryPos + SIMD3(1.8, 6.2, 0)
                bPos = lerp(startP, SIMD3(earthCatchX + 0.55, 11.2, 0), u)
                bPitchZ = lerp(0.14, 0.06, u)
                bThrottle = smoothGate(f, inStart: 0.67, inEnd: 0.69, outStart: 0.75, outEnd: 0.79) * 0.72
                ringMode = .innerMid
                rcs = 0.15
                plasma = smoothGate(f, inStart: 0.64, inEnd: 0.68, outStart: 0.75, outEnd: 0.80) * 0.92
                shake = 0.34 * max(bThrottle, plasma * 0.8)
                chopsticks = remap(f, 0.74, 0.82) * 0.15
            } else if f < 0.94 {
                // Final landing burn & precision slide between Mechazilla chopsticks
                let u = smootherstep(remap(f, 0.80, 0.94))
                bPos = lerp(SIMD3(earthCatchX + 0.55, 11.2, 0), hoverPos, u)
                bPitchZ = lerp(0.06, 0.0, smootherstep(remap(f, 0.80, 0.91)))
                let landingGate = smoothGate(f, inStart: 0.81, inEnd: 0.84, outStart: 0.92, outEnd: 0.955)
                bThrottle = landingGate * (f < 0.89 ? 0.92 : 0.52)
                ringMode = f < 0.885 ? .innerMid : .center
                rcs = 0.22 * (1.0 - remap(f, 0.89, 0.94))
                plasma = 0
                dust = landingGate * remap(f, 0.86, 0.94) * 0.55
                shake = 0.28 * bThrottle
                chopsticks = lerp(0.15, 0.38, remap(f, 0.86, 0.94))
            } else {
                // Caught by chopsticks!
                let u = smootherstep(remap(f, 0.94, 0.975))
                bPos = lerp(hoverPos, catchPos, u)
                bPitchZ = 0
                bThrottle = max(0, 1.0 - remap(f, 0.94, 0.968)) * 0.36
                ringMode = .center
                rcs = 0
                plasma = 0
                dust = max(0, 1.0 - remap(f, 0.945, 0.995)) * 0.40
                shake = bell(f, center: 0.962, width: 0.015) * 0.25
                chopsticks = lerp(0.38, 1.0, smootherstep(remap(f, 0.952, 0.985)))
            }
        }

        // Upper stage Starship trajectory (rides atop booster, then hot-stages into orbit!)
        let bUp = SIMD3<Float>(-sin(bPitchZ), cos(bPitchZ), 0)
        let shipTransform: SpaceXStageTransform
        let shipThrottle: Float
        if f < sepT {
            shipTransform = SpaceXStageTransform(
                position: bPos + bUp * starshipStackOffsetY,
                euler: SIMD3(0, 0, bPitchZ),
                visible: true
            )
            // Hot-staging ignition slightly before separation!
            shipThrottle = smoothGate(f, inStart: 0.272, inEnd: 0.295, outStart: 1.0, outEnd: 1.1)
        } else {
            let su = remap(f, sepT, 0.78)
            let sepShipStart = SIMD3<Float>(earthLaunchX + 13.5, launchY + 26.0, 0) + bUpAtStarshipSep * starshipStackOffsetY
            let shipEnd = SIMD3<Float>(42.0, 50.0, -2.5)
            let sp = quadBezier(sepShipStart, SIMD3(sepShipStart.x + 14.0, sepShipStart.y + 11.0, -0.6), shipEnd, smootherstep(su))
            let spPitch = lerp(-0.82, -1.32, smootherstep(su))
            shipTransform = SpaceXStageTransform(position: sp, euler: SIMD3(0, 0, spPitch), visible: f < 0.78)
            shipThrottle = f < 0.76 ? 1.0 : 0.0
        }

        let altKm: Double = {
            if f <= 0.30 { return 72.0 * pow(Double(f / 0.30), 1.65) }
            if f <= 0.49 { return 72.0 + 48.0 * sin(Double(remap(f, 0.30, 0.49)) * .pi * 0.5) }
            if f >= 0.965 { return 0.0 }
            let d = Double(remap(f, 0.49, 0.965))
            return max(0.0, 120.0 * pow(1.0 - d, 1.45))
        }()

        let velKmh: Double = {
            if f >= 0.965 { return 0.0 }
            if f <= 0.30 { return 5_800.0 * pow(Double(f / 0.30), 1.18) }
            if f <= 0.48 { return lerp(5_800.0, 1_900.0, Double(remap(f, 0.30, 0.48))) }
            if f <= 0.70 { return lerp(1_900.0, 6_400.0, Double(sin(Double(remap(f, 0.48, 0.70)) * .pi * 0.5))) }
            if f <= 0.82 { return lerp(6_400.0, 1_400.0, Double(remap(f, 0.70, 0.82))) }
            return max(0.0, lerp(1_400.0, 0.0, Double(smootherstep(remap(f, 0.82, 0.965)))))
        }()

        let atmo = clamp01(Float(altKm / 92.0))
        let gLoad = max(0.0, f >= 0.965 ? 1.0 : (1.0 + Double(bThrottle) * 2.6 + Double(plasma) * 3.1 + Double(shipThrottle) * 0.4))
        let milestone = activeMilestone(for: .starship, t: t)

        // Cinematic Director camera blending seamlessly across mission phases
        let (dirTarget, dirOffset, dirFOV) = starshipDirectorCamera(f: f, bPos: bPos, shipPos: shipTransform.position)
        let chaseOffset = SIMD3<Float>(-5.5 * cos(atmo * 0.4), 2.8, 12.2)
        let wideTarget = SIMD3<Float>(-1.5, 13.5, 0)
        let wideOffset = SIMD3<Float>(0, 3.0, 56.0)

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
            booster: SpaceXStageTransform(position: bPos, euler: SIMD3(0, bYaw, bPitchZ), visible: true),
            upperStage: shipTransform,
            leftBooster: .hidden,
            rightBooster: .hidden,
            fairingLeft: .hidden,
            fairingRight: .hidden,
            payload: .hidden,
            tankerShip: .hidden,
            gridFinDeploy: 1.0, // Super Heavy fins never fold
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
        if f < 0.09 {
            // Dramatic low-angle pad liftoff hero framing tower + 33 Raptor plume
            let u = smootherstep(remap(f, 0.0, 0.09))
            return (
                lerp(SIMD3(earthLaunchX, 5.2, 0), bPos + SIMD3(0, 1.0, 0), u),
                lerp(SIMD3(6.5, 2.2, 16.5), SIMD3(4.5, 1.5, 17.5), u),
                40
            )
        } else if f < 0.25 {
            let u = smootherstep(remap(f, 0.09, 0.25))
            return (
                bPos + SIMD3(0.6, 2.2, 0),
                lerp(SIMD3(4.5, 1.5, 17.5), SIMD3(0.5, 0.5, 19.5), u),
                38
            )
        } else if f < 0.42 {
            // Hot-staging hero close-up capturing vented ring ignition & booster flip!
            let mid = f < 0.34 ? lerp(bPos, shipPos, 0.32) : bPos + SIMD3(0, 0.8, 0)
            let u = smootherstep(remap(f, 0.25, 0.42))
            return (
                mid,
                lerp(SIMD3(0.5, 0.5, 19.5), SIMD3(-3.5, 1.8, 16.8), u),
                36
            )
        } else if f < 0.65 {
            let u = smootherstep(remap(f, 0.42, 0.65))
            return (
                bPos + SIMD3(0, 0.4, 0),
                lerp(SIMD3(-3.5, 1.8, 16.8), SIMD3(-5.0, 2.5, 15.5), u),
                38
            )
        } else if f < 0.82 {
            // Intense reentry bow-shock angle looking slightly upward at aft engines
            let u = smootherstep(remap(f, 0.65, 0.82))
            return (
                bPos + SIMD3(0, -0.5, 0),
                lerp(SIMD3(-5.0, 2.5, 15.5), SIMD3(6.8, -1.2, 16.5), u),
                40
            )
        } else {
            // Low heroic Mechazilla catch framing chopsticks closing around Super Heavy!
            let u = smootherstep(remap(f, 0.82, 0.96))
            return (
                lerp(bPos, SIMD3(earthCatchX, 5.2, 0), u * 0.82),
                lerp(SIMD3(6.8, -1.2, 16.5), SIMD3(8.5, 0.8, 16.0), u),
                38
            )
        }
    }

    // MARK: - Falcon 9 Block 5 (Fairing Split + 4-Leg LZ-1 Landing)

    private static func evaluateFalcon9(t: Double) -> SpaceXFlightState {
        let f = Float(t)
        let launchY = falconMountBaseY + falconBoosterPivotToBottom // 2.87
        let landY = falconBoosterPivotToLegs // 2.68
        let sepT: Float = 0.30

        let bPos: SIMD3<Float>
        let bPitchZ: Float
        let bThrottle: Float
        let ringMode: SpaceXEngineRingMode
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
            bThrottle = f < 0.275 ? 1.0 : 0.0
            ringMode = .all
            rcs = 0
            plasma = 0
            steam = pow(max(0, 1.0 - remap(f, 0.0, 0.11)), 1.4)
            dust = 0
            mach = bell(u, center: 0.46, width: 0.20) * 0.88
            shake = lerp(0.75, 0.16, u)
            finsDeploy = 0
            legsDeploy = 0
        } else {
            let sepPos = SIMD3<Float>(earthLaunchX + 13.0, launchY + 25.5, 0)
            let flipPeak = SIMD3<Float>(earthLaunchX + 19.0, launchY + 34.0, 0)
            let boostEnd = SIMD3<Float>(earthCatchX + 6.0, launchY + 31.2, 0)
            let entryPos = SIMD3<Float>(earthCatchX + 1.0, 12.2, 0)
            let landPos = SIMD3<Float>(earthCatchX, landY, 0)
            steam = 0
            mach = 0
            finsDeploy = smootherstep(remap(f, 0.50, 0.58))
            legsDeploy = smootherstep(remap(f, 0.87, 0.945))

            if f < 0.44 {
                let u = smootherstep(remap(f, 0.30, 0.44))
                bPos = quadBezier(sepPos, SIMD3(sepPos.x + 4.5, sepPos.y + 6.2, 0), flipPeak, u)
                bPitchZ = lerp(-0.78, 0.44, u)
                bThrottle = 0
                ringMode = .innerMid
                rcs = bell(f, center: 0.38, width: 0.06)
                plasma = 0
                dust = 0
                shake = 0.04
            } else if f < 0.56 {
                let u = smootherstep(remap(f, 0.44, 0.56))
                bPos = quadBezier(flipPeak, SIMD3(flipPeak.x - 4.0, flipPeak.y + 3.0, 0), boostEnd, u)
                bPitchZ = lerp(0.44, 0.58, u)
                bThrottle = smoothGate(f, inStart: 0.45, inEnd: 0.48, outStart: 0.525, outEnd: 0.56) * 0.86
                ringMode = .innerMid
                rcs = 0.22 * (1.0 - bThrottle)
                plasma = 0
                dust = 0
                shake = 0.20 * bThrottle
            } else if f < 0.67 {
                let u = smootherstep(remap(f, 0.56, 0.67))
                bPos = lerp(boostEnd, entryPos + SIMD3(1.6, 5.8, 0), u)
                bPitchZ = lerp(0.58, 0.14, u)
                bThrottle = 0
                ringMode = .innerMid
                rcs = 0.25 * bell(f, center: 0.61, width: 0.05)
                plasma = remap(f, 0.62, 0.67) * 0.4
                dust = 0
                shake = 0.08 * plasma
            } else if f < 0.80 {
                let u = smootherstep(remap(f, 0.67, 0.80))
                bPos = lerp(entryPos + SIMD3(1.6, 5.8, 0), SIMD3(earthCatchX + 0.4, 9.8, 0), u)
                bPitchZ = lerp(0.14, 0.05, u)
                bThrottle = smoothGate(f, inStart: 0.67, inEnd: 0.695, outStart: 0.75, outEnd: 0.79) * 0.70
                ringMode = .innerMid
                rcs = 0.12
                plasma = smoothGate(f, inStart: 0.64, inEnd: 0.68, outStart: 0.75, outEnd: 0.80) * 0.84
                dust = 0
                shake = 0.28 * max(bThrottle, plasma * 0.7)
            } else {
                let u = smootherstep(remap(f, 0.80, 0.962))
                bPos = lerp(SIMD3(earthCatchX + 0.4, 9.8, 0), landPos, u)
                bPitchZ = lerp(0.05, 0.0, smootherstep(remap(f, 0.80, 0.92)))
                bThrottle = f < 0.962 ? smoothGate(f, inStart: 0.81, inEnd: 0.835, outStart: 0.945, outEnd: 0.964) * 0.80 : 0.0
                ringMode = .center
                rcs = 0.18 * (1.0 - remap(f, 0.90, 0.96))
                plasma = 0
                dust = smoothGate(f, inStart: 0.88, inEnd: 0.94, outStart: 0.96, outEnd: 1.0) * 0.72
                shake = 0.22 * bThrottle + bell(f, center: 0.964, width: 0.015) * 0.18
            }
        }

        // Upper stage + clamshell fairing separation + payload reveal
        let bUp = SIMD3<Float>(-sin(bPitchZ), cos(bPitchZ), 0)
        let sepShipUp = SIMD3<Float>(-sin(-0.78), cos(-0.78), 0)
        let sepStage2Pos = SIMD3<Float>(earthLaunchX + 13.0, launchY + 25.5, 0) + sepShipUp * falconStackOffsetY
        let s2Pos: SIMD3<Float>
        let s2Pitch: Float
        let s2Visible: Bool
        let s2Throttle: Float
        let fairingSplit = smootherstep(remap(f, 0.44, 0.56))

        if f < sepT {
            s2Pos = bPos + bUp * falconStackOffsetY
            s2Pitch = bPitchZ
            s2Visible = true
            s2Throttle = 0
        } else {
            let su = remap(f, sepT, 0.76)
            s2Pos = quadBezier(sepStage2Pos, SIMD3(sepStage2Pos.x + 12.0, sepStage2Pos.y + 10.0, -0.5), SIMD3(38.0, 48.0, -2.0), smootherstep(su))
            s2Pitch = lerp(-0.78, -1.28, smootherstep(su))
            s2Visible = f < 0.76
            s2Throttle = f > 0.315 && f < 0.74 ? 1.0 : 0.0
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
            if f <= 0.50 { return 70.0 + 44.0 * sin(Double(remap(f, 0.30, 0.50)) * .pi * 0.5) }
            if f >= 0.962 { return 0.0 }
            return max(0.0, 114.0 * pow(1.0 - Double(remap(f, 0.50, 0.962)), 1.48))
        }()
        let velKmh: Double = {
            if f >= 0.962 { return 0.0 }
            if f <= 0.30 { return 6_400.0 * pow(Double(f / 0.30), 1.18) }
            if f <= 0.49 { return lerp(6_400.0, 2_100.0, Double(remap(f, 0.30, 0.49))) }
            if f <= 0.70 { return lerp(2_100.0, 6_600.0, Double(sin(Double(remap(f, 0.49, 0.70)) * .pi * 0.5))) }
            return max(0.0, lerp(6_600.0, 0.0, Double(smootherstep(remap(f, 0.70, 0.962)))))
        }()

        let atmo = clamp01(Float(altKm / 88.0))
        let gLoad = f >= 0.962 ? 1.0 : (1.0 + Double(bThrottle) * 2.8 + Double(plasma) * 2.9)
        let milestone = activeMilestone(for: .falcon9, t: t)

        // Director shows fairing separation briefly before cutting back to LZ-1 landing
        let (dirTarget, dirOffset, dirFOV) = falconDirectorCamera(f: f, bPos: bPos, s2Pos: s2Pos, showFairingWindow: (0.43, 0.54))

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
            booster: SpaceXStageTransform(position: bPos, euler: SIMD3(0, 0, bPitchZ), visible: true),
            upperStage: SpaceXStageTransform(position: s2Pos, euler: SIMD3(0, 0, s2Pitch), visible: s2Visible),
            leftBooster: .hidden,
            rightBooster: .hidden,
            fairingLeft: fairingL,
            fairingRight: fairingR,
            payload: payloadT,
            tankerShip: .hidden,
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

    // MARK: - Falcon Heavy (Triple-Core Liftoff + Synchronized Dual RTLS)

    private static func evaluateFalconHeavy(t: Double) -> SpaceXFlightState {
        let f = Float(t)
        let launchY = falconMountBaseY + falconBoosterPivotToBottom // 2.87
        let landY = falconBoosterPivotToLegs // 2.68
        let sideOffsetX: Float = 0.57
        let becoT: Float = 0.28
        let mecoT: Float = 0.44

        // Center core keeps climbing past side-booster separation (BECO)!
        let cPos: SIMD3<Float>
        let cPitchZ: Float
        let cThrottle: Float
        let cVisible = f < 0.72
        let steam = pow(max(0, 1.0 - remap(f, 0.0, 0.11)), 1.4)
        let mach = f <= becoT ? bell(f / becoT, center: 0.48, width: 0.20) * 0.90 : 0

        if f <= becoT {
            let u = f / becoT
            cPos = SIMD3(earthLaunchX + 12.2 * pow(u, 1.85), launchY + 24.0 * pow(u, 1.65), 0)
            cPitchZ = -0.76 * smootherstep(remap(u, 0.15, 0.96))
            cThrottle = 0.72 // Center core throttles down to save propellant!
        } else {
            let u = remap(f, becoT, 0.72)
            let becoPos = SIMD3<Float>(earthLaunchX + 12.2, launchY + 24.0, 0)
            cPos = quadBezier(becoPos, SIMD3(becoPos.x + 13.0, becoPos.y + 13.0, 0), SIMD3(36.0, 48.0, 0), smootherstep(u))
            cPitchZ = lerp(-0.76, -1.26, smootherstep(u))
            cThrottle = f < mecoT ? 1.0 : 0.0
        }

        // Twin side boosters separate together at BECO, peel outward cleanly, flip in tandem, and land side-by-side at LZ-1 & LZ-2!
        let leftT: SpaceXStageTransform
        let rightT: SpaceXStageTransform
        let sideThrottle: Float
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
            rcs = 0
            plasma = 0
            dust = 0
            shake = lerp(0.95, 0.24, f / becoT)
            finsDeploy = 0
            legsDeploy = 0
        } else {
            let becoPos = SIMD3<Float>(earthLaunchX + 12.2, launchY + 24.0, 0)
            let bRightSep = SIMD3<Float>(cos(-0.76), sin(-0.76), 0)
            let sepL = becoPos - bRightSep * sideOffsetX
            let sepR = becoPos + bRightSep * sideOffsetX
            let peakL = SIMD3<Float>(earthLaunchX + 18.2, launchY + 32.0, -2.0)
            let peakR = SIMD3<Float>(earthLaunchX + 18.2, launchY + 32.0, 2.0)
            let boostEndL = SIMD3<Float>(falconHeavyLZ1.x + 5.0, launchY + 29.8, falconHeavyLZ1.z)
            let boostEndR = SIMD3<Float>(falconHeavyLZ2.x + 5.0, launchY + 29.8, falconHeavyLZ2.z)
            let landL = SIMD3<Float>(falconHeavyLZ1.x, landY, falconHeavyLZ1.z)
            let landR = SIMD3<Float>(falconHeavyLZ2.x, landY, falconHeavyLZ2.z)

            finsDeploy = smootherstep(remap(f, 0.50, 0.58))
            legsDeploy = smootherstep(remap(f, 0.87, 0.945))

            func sidePath(sep: SIMD3<Float>, peak: SIMD3<Float>, boostEnd: SIMD3<Float>, land: SIMD3<Float>, sideSign: Float) -> (SIMD3<Float>, SIMD3<Float>) {
                if f < 0.44 {
                    let u = smootherstep(remap(f, becoT, 0.44))
                    let p = quadBezier(sep, SIMD3(sep.x + 4.0, sep.y + 5.8, sideSign * 1.4), peak, u)
                    let roll = sideSign * bell(f, center: 0.33, width: 0.05) * 0.24
                    return (p, SIMD3(roll, 0, lerp(-0.76, 0.44, u)))
                } else if f < 0.56 {
                    let u = smootherstep(remap(f, 0.44, 0.56))
                    let p = quadBezier(peak, SIMD3(peak.x - 3.6, peak.y + 2.8, (peak.z + boostEnd.z) * 0.5), boostEnd, u)
                    return (p, SIMD3(0, 0, lerp(0.44, 0.58, u)))
                } else if f < 0.67 {
                    let u = smootherstep(remap(f, 0.56, 0.67))
                    let entry = SIMD3<Float>(land.x + 1.1, 15.8, land.z)
                    return (lerp(boostEnd, entry, u), SIMD3(0, 0, lerp(0.58, 0.14, u)))
                } else if f < 0.80 {
                    let u = smootherstep(remap(f, 0.67, 0.80))
                    let start = SIMD3<Float>(land.x + 1.1, 15.8, land.z)
                    let end = SIMD3<Float>(land.x + 0.35, 9.6, land.z)
                    return (lerp(start, end, u), SIMD3(0, 0, lerp(0.14, 0.05, u)))
                } else {
                    let u = smootherstep(remap(f, 0.80, 0.962))
                    let start = SIMD3<Float>(land.x + 0.35, 9.6, land.z)
                    return (lerp(start, land, u), SIMD3(0, 0, lerp(0.05, 0.0, smootherstep(remap(f, 0.80, 0.92)))))
                }
            }

            let lp = sidePath(sep: sepL, peak: peakL, boostEnd: boostEndL, land: landL, sideSign: -1)
            let rp = sidePath(sep: sepR, peak: peakR, boostEnd: boostEndR, land: landR, sideSign: 1)
            leftT = SpaceXStageTransform(position: lp.0, euler: lp.1, visible: true)
            rightT = SpaceXStageTransform(position: rp.0, euler: rp.1, visible: true)

            let bb = smoothGate(f, inStart: 0.45, inEnd: 0.48, outStart: 0.525, outEnd: 0.56) * 0.86
            let eb = smoothGate(f, inStart: 0.67, inEnd: 0.695, outStart: 0.75, outEnd: 0.79) * 0.72
            let lb = f < 0.962 ? smoothGate(f, inStart: 0.81, inEnd: 0.835, outStart: 0.945, outEnd: 0.964) * 0.82 : 0.0
            sideThrottle = max(bb, max(eb, lb))
            rcs = f < 0.44 ? bell(f, center: 0.37, width: 0.06) : (f < 0.67 ? 0.25 * bell(f, center: 0.60, width: 0.05) : 0.14 * (1.0 - remap(f, 0.90, 0.96)))
            plasma = smoothGate(f, inStart: 0.64, inEnd: 0.68, outStart: 0.75, outEnd: 0.80) * 0.86
            dust = smoothGate(f, inStart: 0.88, inEnd: 0.94, outStart: 0.96, outEnd: 1.0) * 0.80
            shake = 0.26 * max(sideThrottle, plasma * 0.7) + bell(f, center: 0.964, width: 0.015) * 0.20
        }

        // Upper stage + fairings ride atop center core
        let cUp = SIMD3<Float>(-sin(cPitchZ), cos(cPitchZ), 0)
        let s2Pos = cPos + cUp * falconStackOffsetY
        let fairingSplit = smootherstep(remap(f, 0.46, 0.56))
        let cRight = SIMD3<Float>(cos(cPitchZ), sin(cPitchZ), 0)
        let fairBase = s2Pos + cUp * 1.68

        let pairMid = (leftT.position + rightT.position) * 0.5
        let heroTarget: SIMD3<Float> = f <= becoT ? cPos : pairMid
        let altKm: Double = {
            if f <= becoT { return 64.0 * pow(Double(f / becoT), 1.65) }
            if f <= 0.50 { return 64.0 + 48.0 * sin(Double(remap(f, becoT, 0.50)) * .pi * 0.5) }
            if f >= 0.962 { return 0.0 }
            return max(0.0, 112.0 * pow(1.0 - Double(remap(f, 0.50, 0.962)), 1.48))
        }()
        let velKmh: Double = {
            if f >= 0.962 { return 0.0 }
            if f <= becoT { return 6_100.0 * pow(Double(f / becoT), 1.18) }
            if f <= 0.48 { return lerp(6_100.0, 2_000.0, Double(remap(f, becoT, 0.48))) }
            if f <= 0.70 { return lerp(2_000.0, 6_500.0, Double(sin(Double(remap(f, 0.48, 0.70)) * .pi * 0.5))) }
            return max(0.0, lerp(6_500.0, 0.0, Double(smootherstep(remap(f, 0.70, 0.962)))))
        }()

        let atmo = clamp01(Float(altKm / 90.0))
        let gLoad = f >= 0.962 ? 1.0 : (1.0 + Double(sideThrottle) * 2.7 + Double(plasma) * 2.8)
        let milestone = activeMilestone(for: .falconHeavy, t: t)

        let dirOffset: SIMD3<Float> = {
            if f < 0.12 { return SIMD3(6.8, 2.0, 17.5) }
            if f < 0.40 { return SIMD3(1.0, 1.5, 20.5) }
            if f < 0.80 { return SIMD3(-4.2, 2.2, 18.8) }
            return SIMD3(5.8, 1.5, 19.2)
        }()
        let dirTarget = f > 0.88 ? lerp(pairMid, SIMD3((falconHeavyLZ1.x + falconHeavyLZ2.x) * 0.5, 3.8, 0), smootherstep(remap(f, 0.88, 0.96))) : heroTarget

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
            booster: SpaceXStageTransform(position: cPos, euler: SIMD3(0, 0, cPitchZ), visible: cVisible),
            upperStage: SpaceXStageTransform(position: s2Pos, euler: SIMD3(0, 0, cPitchZ), visible: cVisible),
            leftBooster: leftT,
            rightBooster: rightT,
            fairingLeft: SpaceXStageTransform(position: fairBase - cRight * (fairingSplit * 1.5), euler: SIMD3(0, 0, cPitchZ + fairingSplit * 0.5), visible: cVisible && fairingSplit < 0.99),
            fairingRight: SpaceXStageTransform(position: fairBase + cRight * (fairingSplit * 1.5), euler: SIMD3(0, 0, cPitchZ - fairingSplit * 0.5), visible: cVisible && fairingSplit < 0.99),
            payload: SpaceXStageTransform(position: fairBase - cUp * 0.14, euler: SIMD3(0, 0.4, cPitchZ), visible: cVisible && fairingSplit > 0.02),
            tankerShip: .hidden,
            gridFinDeploy: finsDeploy,
            landingLegDeploy: legsDeploy,
            fairingSplit: fairingSplit,
            chopstickClose: 0,
            fwdFlapDeflect: 0,
            aftFlapDeflect: 0,
            boosterThrottle: cThrottle,
            boosterEngineRingMode: f < becoT ? .all : .innerMid,
            upperStageThrottle: f > mecoT && cVisible ? 1.0 : 0.0,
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

    // MARK: - Starship Mars Architecture (Refuel → TMI → Plasma Entry → Belly-Flop → Flip → Touchdown)

    private static func evaluateStarshipMars(t: Double) -> SpaceXFlightState {
        let f = Float(t)
        let sPos: SIMD3<Float>
        let sEuler: SIMD3<Float>
        let throttle: Float
        let ringMode: SpaceXEngineRingMode
        let rcs: Float
        let plasma: Float
        let tileGlow: Float
        let dust: Float
        let fwdFlap: Float
        let aftFlap: Float
        let legs: Float
        let shake: Float
        let atmo: Float
        let tankerT: SpaceXStageTransform

        if f < 0.20 {
            // LEO Orbital Refuel pass (nose-to-nose / belly-to-belly docked tanker separating)
            let u = smootherstep(remap(f, 0.0, 0.20))
            sPos = SIMD3(lerp(-14.0, -7.0, u), 26.0, 0)
            sEuler = SIMD3(0, 0.35, -Float.pi * 0.48)
            let tankerDrift = smootherstep(remap(f, 0.12, 0.20)) * 3.8
            tankerT = SpaceXStageTransform(
                position: sPos + SIMD3(0, 1.38 + tankerDrift, 0.25 + tankerDrift * 0.3),
                euler: SIMD3(0, 0.35, Float.pi * 0.52),
                visible: true
            )
            throttle = 0
            ringMode = .all
            rcs = bell(f, center: 0.15, width: 0.04) * 0.7
            plasma = 0
            tileGlow = 0
            dust = 0
            fwdFlap = 0.05
            aftFlap = 0.05
            legs = 0
            shake = 0
            atmo = 1.0
        } else if f < 0.40 {
            // Trans-Mars Injection burn (massive vacuum Raptor plume!)
            let u = smootherstep(remap(f, 0.20, 0.40))
            sPos = quadBezier(SIMD3(-7.0, 26.0, 0), SIMD3(-1.5, 25.0, 0), SIMD3(4.0, 21.5, 0), u)
            sEuler = SIMD3(0, lerp(0.35, Float.pi * 0.5, smootherstep(remap(f, 0.32, 0.40))), lerp(-Float.pi * 0.48, -Float.pi * 0.42, u))
            tankerT = .hidden
            throttle = smoothGate(f, inStart: 0.20, inEnd: 0.23, outStart: 0.34, outEnd: 0.38) * 1.0
            ringMode = .all
            rcs = bell(f, center: 0.37, width: 0.03) * 0.4
            plasma = 0
            tileGlow = 0
            dust = 0
            fwdFlap = 0.15
            aftFlap = 0.15
            legs = 0
            shake = 0.22 * throttle
            atmo = lerp(1.0, 0.90, u)
        } else if f < 0.62 {
            // 7.5 km/s Hyperbolic Mars Atmospheric Entry — heat shield +Z rotated DOWN toward -Y!
            let u = smootherstep(remap(f, 0.40, 0.62))
            sPos = quadBezier(SIMD3(4.0, 21.5, 0), SIMD3(7.0, 17.5, 0), SIMD3(8.5, 13.0, 0), u)
            // R_y(+π/2) then R_z(-π/2): +Z heatshield faces -Y (down), nose points +X
            sEuler = SIMD3(0, Float.pi * 0.5, lerp(-1.32, -1.52, u))
            tankerT = .hidden
            throttle = 0
            ringMode = .innerMid
            rcs = 0
            plasma = smoothGate(f, inStart: 0.40, inEnd: 0.46, outStart: 0.56, outEnd: 0.64) * 1.0
            tileGlow = smoothGate(f, inStart: 0.41, inEnd: 0.47, outStart: 0.58, outEnd: 0.72) * 0.95
            dust = 0
            fwdFlap = 0.45 + sin(f * 38.0) * 0.06
            aftFlap = 0.38 + cos(f * 34.0) * 0.06
            legs = 0
            shake = 0.65 * plasma
            atmo = lerp(0.90, 0.42, u)
        } else if f < 0.77 {
            // Aerodynamic belly-flop descent with articulating body flaps
            let u = smootherstep(remap(f, 0.62, 0.77))
            sPos = lerp(SIMD3(8.5, 13.0, 0), SIMD3(9.4, 8.2, 0), u)
            sEuler = SIMD3(sin(f * 14.0) * 0.04, Float.pi * 0.5, -1.54 + sin(f * 10.0) * 0.05)
            tankerT = .hidden
            throttle = 0
            ringMode = .center
            rcs = 0.15
            plasma = max(0, (1.0 - remap(f, 0.62, 0.68))) * 0.25
            tileGlow = max(0, lerp(0.65, 0.08, u))
            dust = 0
            fwdFlap = 0.78 + sin(f * 26.0) * 0.14
            aftFlap = 0.65 + cos(f * 22.0) * 0.12
            legs = 0
            shake = 0.18
            atmo = lerp(0.42, 0.12, u)
        } else if f < 0.87 {
            // Iconic Supersonic Flip Maneuver! Flaps fold and 3 sea-level Raptors ignite!
            let u = smootherstep(remap(f, 0.77, 0.87))
            sPos = lerp(SIMD3(9.4, 8.2, 0), SIMD3(9.8, 5.4, 0), u)
            sEuler = SIMD3(0, lerp(Float.pi * 0.5, 0.12, u), lerp(-1.54, 0.08, u))
            tankerT = .hidden
            throttle = smoothGate(f, inStart: 0.765, inEnd: 0.79, outStart: 0.99, outEnd: 1.05) * 0.96
            ringMode = .center
            rcs = bell(f, center: 0.79, width: 0.04) * 0.75
            plasma = 0
            tileGlow = max(0, lerp(0.08, 0.0, u))
            dust = remap(f, 0.83, 0.87) * 0.28
            fwdFlap = lerp(0.75, 0.05, u)
            aftFlap = lerp(0.65, 0.05, u)
            legs = smootherstep(remap(f, 0.84, 0.93))
            shake = 0.34
            atmo = lerp(0.12, 0.03, u)
        } else {
            // Vertical Raptor touchdown onto dusty Arcadia Planitia on 6 self-leveling legs
            let u = smootherstep(remap(f, 0.87, 0.962))
            sPos = lerp(SIMD3(9.8, 5.4, 0), SIMD3(9.8, marsLegTouchdownY, 0), u)
            sEuler = SIMD3(0, 0.12, lerp(0.08, 0.0, smootherstep(remap(f, 0.87, 0.93))))
            tankerT = .hidden
            throttle = f < 0.962 ? smoothGate(f, inStart: 0.87, inEnd: 0.88, outStart: 0.945, outEnd: 0.964) * 0.65 : 0.0
            ringMode = .center
            rcs = 0.12 * (1.0 - remap(f, 0.90, 0.96))
            plasma = 0
            tileGlow = 0
            dust = smoothGate(f, inStart: 0.86, inEnd: 0.92, outStart: 0.96, outEnd: 1.0) * 0.95
            fwdFlap = 0.05
            aftFlap = 0.05
            legs = smootherstep(remap(f, 0.84, 0.93))
            shake = 0.24 * throttle + bell(f, center: 0.964, width: 0.015) * 0.18
            atmo = lerp(0.03, 0.0, u)
        }

        let altKm: Double = {
            if f < 0.20 { return 250.0 }
            if f < 0.40 { return lerp(250.0, 125.0, Double(remap(f, 0.20, 0.40))) }
            if f >= 0.962 { return 0.0 }
            return max(0.0, 125.0 * pow(1.0 - Double(remap(f, 0.40, 0.962)), 1.5))
        }()
        let velKmh: Double = {
            if f >= 0.962 { return 0.0 }
            if f < 0.20 { return 27_600.0 }
            if f < 0.40 { return lerp(27_600.0, 27_000.0, Double(remap(f, 0.20, 0.40))) }
            if f < 0.65 { return lerp(27_000.0, 1_800.0, Double(smootherstep(remap(f, 0.40, 0.65)))) }
            return max(0.0, lerp(1_800.0, 0.0, Double(smootherstep(remap(f, 0.65, 0.962)))))
        }()

        let gLoad = f >= 0.962 ? 0.38 : (0.38 + Double(plasma) * 4.4 + Double(throttle) * 1.9)
        let milestone = activeMilestone(for: .starshipMars, t: t)

        // Director camera frames tanker refuel, dramatic plasma belly, supersonic flip, and Arcadia touchdown
        let (dirTarget, dirOffset, dirFOV): (SIMD3<Float>, SIMD3<Float>, Float) = {
            if f < 0.20 {
                return (sPos + SIMD3(0, 0.8, 0), SIMD3(2.5, 1.8, 12.2), 36)
            } else if f < 0.40 {
                return (sPos, SIMD3(-4.5, 2.0, 13.0), 38)
            } else if f < 0.64 {
                return (sPos + SIMD3(0, -0.3, 0), SIMD3(4.2, -1.8, 11.8), 38)
            } else if f < 0.86 {
                return (sPos, SIMD3(4.5, 0.5, 12.0), 38)
            } else {
                let u = smootherstep(remap(f, 0.86, 0.96))
                return (lerp(sPos, SIMD3(9.8, 2.8, 0), u * 0.72), lerp(SIMD3(4.5, 0.5, 12.0), SIMD3(6.8, 0.8, 13.2), u), 38)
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
            booster: SpaceXStageTransform(position: sPos, euler: sEuler, visible: true),
            upperStage: .hidden,
            leftBooster: .hidden,
            rightBooster: .hidden,
            fairingLeft: .hidden,
            fairingRight: .hidden,
            payload: .hidden,
            tankerShip: tankerT,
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
            wideArcTarget: SIMD3(-1.0, 14.0, 0),
            wideArcEyeOffset: SIMD3(0, 2.0, 46.0)
        )
    }

    private static func falconDirectorCamera(f: Float, bPos: SIMD3<Float>, s2Pos: SIMD3<Float>, showFairingWindow: (Float, Float)) -> (SIMD3<Float>, SIMD3<Float>, Float) {
        if f < 0.09 {
            let u = smootherstep(remap(f, 0.0, 0.09))
            return (lerp(SIMD3(earthLaunchX, 4.0, 0), bPos, u), lerp(SIMD3(5.8, 1.8, 15.0), SIMD3(4.0, 1.2, 16.0), u), 38)
        } else if f < 0.43 {
            return (bPos + SIMD3(0.4, 1.2, 0), SIMD3(0.8, 1.0, 17.5), 36)
        } else if f >= showFairingWindow.0 && f <= showFairingWindow.1 {
            // Brief cinematic cut to Stage 2 clamshell fairing separation!
            return (s2Pos + SIMD3(0, 0.8, 0), SIMD3(-2.8, 1.4, 10.5), 34)
        } else if f < 0.82 {
            return (bPos, SIMD3(-4.6, 1.8, 15.2), 38)
        } else {
            let u = smootherstep(remap(f, 0.82, 0.96))
            return (lerp(bPos, SIMD3(earthCatchX, 3.8, 0), u * 0.78), lerp(SIMD3(-4.6, 1.8, 15.2), SIMD3(6.8, 0.9, 14.8), u), 38)
        }
    }

    // MARK: - Helpers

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
