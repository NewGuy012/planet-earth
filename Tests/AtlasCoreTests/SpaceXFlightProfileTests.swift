import Testing
import simd
@testable import AtlasCore

@Suite("SpaceXFlightProfile")
struct SpaceXFlightProfileTests {

    @Test("All flight vehicles produce finite bounded dual-stage telemetry, poses, and FX across full timeline")
    func allVehiclesFiniteAndBounded() {
        for vehicle in SpaceXFlightVehicle.allCases {
            for step in 0...200 {
                let t = Double(step) / 200.0
                let s = SpaceXFlightSimulator.evaluate(vehicle: vehicle, progress: t)

                #expect(s.altitudeKm.isFinite && s.altitudeKm >= 0)
                #expect(s.velocityKmh.isFinite && s.velocityKmh >= 0)
                #expect(s.machNumber.isFinite && s.machNumber >= 0)
                #expect(s.gLoad.isFinite && s.gLoad >= 0)
                #expect(s.atmosphereFraction >= 0 && s.atmosphereFraction <= 1)

                #expect(s.stage1LoxFraction >= 0 && s.stage1LoxFraction <= 1)
                #expect(s.stage1FuelFraction >= 0 && s.stage1FuelFraction <= 1)
                #expect(s.stage1ActiveEngines >= 0)
                #expect(s.vehiclePitchDeg.isFinite && s.vehiclePitchDeg >= 0)
                #expect(s.tpsTemperatureC.isFinite)

                #expect(s.upperAltitudeKm.isFinite && s.upperAltitudeKm >= 0)
                #expect(s.upperVelocityKmh.isFinite && s.upperVelocityKmh >= 0)
                #expect(s.upperLoxFraction >= 0 && s.upperLoxFraction <= 1)
                #expect(s.upperFuelFraction >= 0 && s.upperFuelFraction <= 1)
                #expect(s.upperActiveEngines >= 0)

                #expect(s.boosterThrottle >= 0 && s.boosterThrottle <= 1)
                #expect(s.upperStageThrottle >= 0 && s.upperStageThrottle <= 1)
                #expect(s.sideBoosterThrottle >= 0 && s.sideBoosterThrottle <= 1)
                #expect(s.reentryPlasma >= 0 && s.reentryPlasma <= 1)
                #expect(s.heatShieldGlow >= 0 && s.heatShieldGlow <= 1)
                #expect(s.padSteam >= 0 && s.padSteam <= 1)
                #expect(s.landingDust >= 0 && s.landingDust <= 1)
                #expect(s.chopstickClose >= 0 && s.chopstickClose <= 1)
                #expect(s.padBChopstickClose >= 0 && s.padBChopstickClose <= 1)
                #expect(s.upperReentryPlasma >= 0 && s.upperReentryPlasma <= 1)
                #expect(s.upperHeatShieldGlow >= 0 && s.upperHeatShieldGlow <= 1)
                #expect(s.upperRcsIntensity >= 0 && s.upperRcsIntensity <= 1)
                #expect(s.padBLandingDust >= 0 && s.padBLandingDust <= 1)
                #expect(s.upperStagePlumeRadiusScale >= 0)
                #expect(s.upperStagePlumeVacuum >= 0 && s.upperStagePlumeVacuum <= 1)
                #expect(s.gridFinDeploy >= 0 && s.gridFinDeploy <= 1)
                #expect(s.landingLegDeploy >= 0 && s.landingLegDeploy <= 1)

                #expect(s.booster.position.x.isFinite && s.booster.position.y.isFinite && s.booster.position.z.isFinite)
                #expect(s.directorTarget.x.isFinite && s.directorEyeOffset.z.isFinite)
            }
        }
    }

    @Test("Milestones are strictly ordered and start at 0.0")
    func milestonesMonotonic() {
        for vehicle in SpaceXFlightVehicle.allCases {
            let ms = vehicle.milestones
            #expect(ms.count >= 6)
            #expect(ms.first?.t == 0.0)
            for i in 1..<ms.count {
                #expect(ms[i].t > ms[i - 1].t)
                #expect(ms[i].t <= 1.0)
            }
        }
    }

    @Test("Audited vehicle physics: Starship double catch, Falcon 9 order, Heavy stage sep, pure Mars EDL")
    func vehicleSpecificSignatures() {

        // Starship Act 1: 33-Raptor liftoff -> 3-engine hot-stage -> 13 boostback -> engine-off entry -> Pad A catch
        let ss0 = SpaceXFlightSimulator.evaluate(vehicle: .starship, progress: 0.0)
        #expect(ss0.boosterThrottle == 1.0 && ss0.stage1ActiveEngines == 33 && ss0.padSteam > 0.9)
        let ssHot = SpaceXFlightSimulator.evaluate(vehicle: .starship, progress: 0.194)
        #expect(ssHot.stage1ActiveEngines == 3 && ssHot.upperStageThrottle > 0.8 && ssHot.upperActiveEngines == 6)
        let ssBB = SpaceXFlightSimulator.evaluate(vehicle: .starship, progress: 0.24)
        #expect(ssBB.stage1ActiveEngines == 13 && ssBB.boosterThrottle > 0.5)
        let ssEntry = SpaceXFlightSimulator.evaluate(vehicle: .starship, progress: 0.36)
        #expect(ssEntry.boosterThrottle == 0.0 && ssEntry.stage1ActiveEngines == 0)
        let ssPadA = SpaceXFlightSimulator.evaluate(vehicle: .starship, progress: 0.495)
        #expect(abs(ssPadA.booster.position.x - ss0.booster.position.x) < 0.01)
        #expect(ssPadA.altitudeKm == 0 && ssPadA.velocityKmh == 0 && ssPadA.boosterThrottle == 0 && ssPadA.chopstickClose == 1.0)

        // Starship Act 2: hypersonic reentry -> belly-flop -> 3-Raptor landing flip -> Pad B ship catch
        let ssReentry = SpaceXFlightSimulator.evaluate(vehicle: .starship, progress: 0.67)
        #expect(ssReentry.upperReentryPlasma > 0.85 && ssReentry.upperHeatShieldGlow > 0.85 && ssReentry.groundPadOpacity == 0.0)
        let ssBelly = SpaceXFlightSimulator.evaluate(vehicle: .starship, progress: 0.80)
        #expect(ssBelly.fwdFlapDeflect > 0.5 && ssBelly.upperActiveEngines == 0)
        let ssFlip = SpaceXFlightSimulator.evaluate(vehicle: .starship, progress: 0.90)
        #expect(ssFlip.upperActiveEngines == 3 && ssFlip.upperStageThrottle > 0.5)
        let ssEnd = SpaceXFlightSimulator.evaluate(vehicle: .starship, progress: 1.0)
        #expect(abs(ssEnd.booster.position.x - SpaceXFlightSimulator.starshipPadAX) < 0.01 && ssEnd.chopstickClose == 1.0)
        #expect(ssEnd.upperStage.visible && abs(ssEnd.upperStage.position.x - SpaceXFlightSimulator.starshipPadBX) < 0.01)
        #expect(ssEnd.altitudeKm == 0 && ssEnd.velocityKmh == 0 && ssEnd.boosterThrottle == 0)
        #expect(ssEnd.upperAltitudeKm == 0 && ssEnd.upperVelocityKmh == 0 && ssEnd.upperStageThrottle == 0 && ssEnd.padBChopstickClose == 1.0)
        #expect(ssEnd.missionSeconds == 3900)

        // Falcon 9: boostback burn occurs BEFORE fairing separation, Stage 2 accelerates independently
        let f9BB = SpaceXFlightSimulator.evaluate(vehicle: .falcon9, progress: 0.39)
        #expect(f9BB.boosterThrottle > 0.5 && f9BB.stage1ActiveEngines == 3 && f9BB.fairingSplit == 0.0)
        let f9Fair = SpaceXFlightSimulator.evaluate(vehicle: .falcon9, progress: 0.50)
        #expect(f9Fair.fairingSplit > 0.2 && f9Fair.payload.visible && f9Fair.upperActiveEngines == 1)
        let f9End = SpaceXFlightSimulator.evaluate(vehicle: .falcon9, progress: 1.0)
        #expect(f9End.altitudeKm == 0 && f9End.velocityKmh == 0 && f9End.landingLegDeploy == 1.0)

        // Falcon Heavy: Stage 2 separates forward from center core after MECO; dual side boosters land separated
        let fhPost = SpaceXFlightSimulator.evaluate(vehicle: .falconHeavy, progress: 0.60)
        #expect(simd_distance(fhPost.upperStage.position, fhPost.booster.position) > 5.0)
        #expect(fhPost.upperStageThrottle == 1.0 && fhPost.boosterThrottle == 0.0)
        let fhEnd = SpaceXFlightSimulator.evaluate(vehicle: .falconHeavy, progress: 1.0)
        #expect(fhEnd.leftBooster.visible && fhEnd.rightBooster.visible)
        #expect(simd_distance(fhEnd.leftBooster.position, fhEnd.rightBooster.position) > 3.5)
        #expect(fhEnd.landingLegDeploy == 1.0)

        // Pure Mars EDL: starts at 125 km / 27,000 km/h with legs stowed -> peak heating > 1,200 °C -> Arcadia touchdown
        let m0 = SpaceXFlightSimulator.evaluate(vehicle: .starshipMars, progress: 0.0)
        #expect(m0.altitudeKm == 125.0 && m0.velocityKmh == 27_000.0 && m0.landingLegDeploy == 0.0)
        let mHeat = SpaceXFlightSimulator.evaluate(vehicle: .starshipMars, progress: 0.30)
        #expect(mHeat.reentryPlasma > 0.85 && mHeat.heatShieldGlow > 0.85 && mHeat.tpsTemperatureC > 1_200)
        let mEnd = SpaceXFlightSimulator.evaluate(vehicle: .starshipMars, progress: 1.0)
        #expect(mEnd.altitudeKm == 0 && mEnd.velocityKmh == 0 && mEnd.gLoad == 0.38 && mEnd.landingLegDeploy == 1.0 && mEnd.boosterThrottle == 0)
    }

    @Test("Sanitizes non-finite and out-of-range progress inputs across all vehicles")
    func sanitizesInvalidProgress() {
        for vehicle in SpaceXFlightVehicle.allCases {
            for raw in [Double.nan, .infinity, -.infinity, -0.5, 2.5] {
                let s = SpaceXFlightSimulator.evaluate(vehicle: vehicle, progress: raw)
                #expect(s.progress >= 0 && s.progress <= 1)
                #expect(s.altitudeKm.isFinite && s.velocityKmh.isFinite && s.gLoad.isFinite)
                #expect(s.booster.position.x.isFinite && s.booster.position.y.isFinite && s.booster.position.z.isFinite)
            }
        }
    }

    @Test("Separating stages and side boosters maintain positive 3D capsule clearance without colliding")
    func stageSeparationClearance() {
        let steps = 400
        for i in 0...steps {
            let t = Double(i) / Double(steps)

            // Starship vs Super Heavy right after hot-stage separation (f = 0.195) through Pad A/B double catch
            let ss = SpaceXFlightSimulator.evaluate(vehicle: .starship, progress: t)
            if t >= 0.1975 && ss.upperStage.visible {
                let gap = capsuleClearance(
                    a: ss.booster, aLow: -2.25, aHigh: 3.11, aRadius: 0.38,
                    b: ss.upperStage, bLow: -1.54, bHigh: 2.20, bRadius: 0.38
                )
                #expect(gap > 0.15, "Starship/Super Heavy overlap at t=\(t): clearance=\(gap)")
            }

            // Falcon 9 Stage 1 vs Stage 2 once MVac slides clear of hollow interstage (t >= 0.315), including T+00:03:06 (t ≈ 0.38)
            let f9 = SpaceXFlightSimulator.evaluate(vehicle: .falcon9, progress: t)
            if t >= 0.315 && f9.upperStage.visible {
                let gap = capsuleClearance(
                    a: f9.booster, aLow: -2.50, aHigh: 3.01, aRadius: 0.25,
                    b: f9.upperStage, bLow: -0.94, bHigh: 2.58, bRadius: 0.25
                )
                #expect(gap > 0.10, "Falcon 9 Stage 1/2 overlap at t=\(t): clearance=\(gap)")
                if abs(t - 0.38) < 0.004 {
                    #expect(gap > 4.0, "Falcon 9 Stage 1/2 too close at T+00:03:06: clearance=\(gap)")
                }
            }

            // Falcon Heavy: side boosters vs center core after BECO (0.28) and center core vs Stage 2 after MECO (0.42)
            let fh = SpaceXFlightSimulator.evaluate(vehicle: .falconHeavy, progress: t)
            if t >= 0.290 {
                let gapLR = capsuleClearance(
                    a: fh.leftBooster, aLow: -2.50, aHigh: 2.97, aRadius: 0.24,
                    b: fh.rightBooster, bLow: -2.50, bHigh: 2.97, bRadius: 0.24
                )
                #expect(gapLR > 0.30, "Falcon Heavy side boosters overlap at t=\(t): clearance=\(gapLR)")

                if fh.booster.visible {
                    let gapLC = capsuleClearance(
                        a: fh.leftBooster, aLow: -2.50, aHigh: 2.97, aRadius: 0.24,
                        b: fh.booster, bLow: -2.50, bHigh: 3.01, bRadius: 0.24
                    )
                    let gapRC = capsuleClearance(
                        a: fh.rightBooster, aLow: -2.50, aHigh: 2.97, aRadius: 0.24,
                        b: fh.booster, bLow: -2.50, bHigh: 3.01, bRadius: 0.24
                    )
                    #expect(gapLC > 0.15, "Falcon Heavy left/center overlap at t=\(t): clearance=\(gapLC)")
                    #expect(gapRC > 0.15, "Falcon Heavy right/center overlap at t=\(t): clearance=\(gapRC)")
                }
            }
            if t >= 0.428 && fh.booster.visible && fh.upperStage.visible {
                let gapS2 = capsuleClearance(
                    a: fh.booster, aLow: -2.50, aHigh: 3.01, aRadius: 0.24,
                    b: fh.upperStage, bLow: -0.92, bHigh: 2.50, bRadius: 0.24
                )
                #expect(gapS2 > 0.15, "Falcon Heavy center/Stage 2 overlap at t=\(t): clearance=\(gapS2)")
            }
        }
    }

    @Test("RTLS boostback moves westward, Super Heavy plasma clears tower height, and no stage clips below ground")
    func rtlsBoostbackAndTowerSafety() {
        // Falcon 9 & Falcon Heavy boosters genuinely reverse westward (-X) during boostback burn
        let f9Start = SpaceXFlightSimulator.evaluate(vehicle: .falcon9, progress: 0.36)
        let f9End = SpaceXFlightSimulator.evaluate(vehicle: .falcon9, progress: 0.45)
        #expect(f9End.booster.position.x < f9Start.booster.position.x - 4.0)

        let fhStart = SpaceXFlightSimulator.evaluate(vehicle: .falconHeavy, progress: 0.36)
        let fhEnd = SpaceXFlightSimulator.evaluate(vehicle: .falconHeavy, progress: 0.45)
        #expect(fhEnd.leftBooster.position.x < fhStart.leftBooster.position.x - 4.0)
        #expect(fhEnd.rightBooster.position.x < fhStart.rightBooster.position.x - 3.5)

        // Starship reentry plasma is strictly off near the 10.6-unit Mechazilla tower, and ground fades completely at peak plasma
        for step in 0...400 {
            let t = Double(step) / 400.0
            for vehicle in SpaceXFlightVehicle.allCases {
                let s = SpaceXFlightSimulator.evaluate(vehicle: vehicle, progress: t)
                #expect(s.booster.position.y >= 2.5, "\(vehicle) booster dipped below ground clearance at t=\(t): y=\(s.booster.position.y)")
                if s.leftBooster.visible { #expect(s.leftBooster.position.y >= 2.5) }
                if s.rightBooster.visible { #expect(s.rightBooster.position.y >= 2.5) }

                guard vehicle == .starship else { continue }
                if s.booster.position.y < 15.0 {
                    #expect(s.reentryPlasma == 0.0, "Starship reentry plasma active near tower at t=\(t), y=\(s.booster.position.y)")
                }
                if s.reentryPlasma > 0.01 {
                    #expect(s.groundPadOpacity == 0.0, "Ground/tower visible during Starship booster plasma at t=\(t)")
                }
                if s.upperStage.visible && s.upperStage.position.y < 14.0 {
                    #expect(s.upperReentryPlasma == 0.0, "Ship reentry plasma active near tower at t=\(t), y=\(s.upperStage.position.y)")
                }
                if s.upperReentryPlasma > 0.01 {
                    #expect(s.groundPadOpacity == 0.0, "Ground/tower visible during Ship reentry plasma at t=\(t)")
                }
                if s.upperStage.visible {
                    #expect(s.upperStage.position.y >= 2.5, "Starship upper stage dipped below ground clearance at t=\(t): y=\(s.upperStage.position.y)")
                }
            }
        }

        // Verify smoothed plasma transitions have no step jump at Falcon 9 (0.685) or Mars EDL (0.16, 0.48)
        let f9Before = SpaceXFlightSimulator.evaluate(vehicle: .falcon9, progress: 0.684)
        let f9After = SpaceXFlightSimulator.evaluate(vehicle: .falcon9, progress: 0.686)
        #expect(abs(f9After.reentryPlasma - f9Before.reentryPlasma) < 0.05)

        for seam in [0.16, 0.48] {
            let mBefore = SpaceXFlightSimulator.evaluate(vehicle: .starshipMars, progress: seam - 0.001)
            let mAfter = SpaceXFlightSimulator.evaluate(vehicle: .starshipMars, progress: seam + 0.001)
            #expect(abs(mAfter.reentryPlasma - mBefore.reentryPlasma) < 0.05)
            #expect(abs(mAfter.heatShieldGlow - mBefore.heatShieldGlow) < 0.05)
            #expect(abs(mAfter.tpsTemperatureC - mBefore.tpsTemperatureC) < 40)
        }
    }

    @Test("Director cameras transition smoothly without abrupt single-step jumps")
    func directorCameraContinuity() {
        let steps = 400
        for vehicle in SpaceXFlightVehicle.allCases {
            var prev = SpaceXFlightSimulator.evaluate(vehicle: vehicle, progress: 0.0)
            for i in 1...steps {
                let cur = SpaceXFlightSimulator.evaluate(vehicle: vehicle, progress: Double(i) / Double(steps))
                let dTarget = simd_distance(cur.directorTarget, prev.directorTarget)
                let dOffset = simd_distance(cur.directorEyeOffset, prev.directorEyeOffset)
                let dFOV = abs(cur.directorFOV - prev.directorFOV)
                #expect(dTarget < 3.5, "\(vehicle) directorTarget jumped \(dTarget) at step \(i)")
                #expect(dOffset < 2.2, "\(vehicle) directorEyeOffset jumped \(dOffset) at step \(i)")
                #expect(dFOV < 1.5, "\(vehicle) directorFOV jumped \(dFOV) at step \(i)")
                prev = cur
            }
        }
    }

    // MARK: - 3D Capsule Clearance Geometry Helpers

    private func capsuleClearance(
        a: SpaceXStageTransform, aLow: Float, aHigh: Float, aRadius: Float,
        b: SpaceXStageTransform, bLow: Float, bHigh: Float, bRadius: Float
    ) -> Float {
        let aUp = SIMD3<Float>(-sin(a.euler.z), cos(a.euler.z), 0)
        let bUp = SIMD3<Float>(-sin(b.euler.z), cos(b.euler.z), 0)
        // Inset capsule spine by radius so rounded endcaps match the exact physical [low, high] stage bounds
        let dist = segmentDistance(
            a.position + aUp * (aLow + aRadius), a.position + aUp * (aHigh - aRadius),
            b.position + bUp * (bLow + bRadius), b.position + bUp * (bHigh - bRadius)
        )
        return dist - (aRadius + bRadius)
    }

    private func segmentDistance(_ p1: SIMD3<Float>, _ q1: SIMD3<Float>, _ p2: SIMD3<Float>, _ q2: SIMD3<Float>) -> Float {
        let d1 = q1 - p1
        let d2 = q2 - p2
        let r = p1 - p2
        let a = simd_dot(d1, d1)
        let e = simd_dot(d2, d2)
        let f = simd_dot(d2, r)
        var s: Float = 0
        var t: Float = 0

        if a <= 1e-6 && e <= 1e-6 { return simd_length(r) }
        if a <= 1e-6 {
            t = max(0, min(1, f / e))
        } else {
            let c = simd_dot(d1, r)
            if e <= 1e-6 {
                s = max(0, min(1, -c / a))
            } else {
                let b = simd_dot(d1, d2)
                let denom = a * e - b * b
                s = denom != 0 ? max(0, min(1, (b * f - c * e) / denom)) : 0
                t = (b * s + f) / e
                if t < 0 {
                    t = 0
                    s = max(0, min(1, -c / a))
                } else if t > 1 {
                    t = 1
                    s = max(0, min(1, (b - c) / a))
                }
            }
        }
        return simd_length((p1 + d1 * s) - (p2 + d2 * t))
    }
}
