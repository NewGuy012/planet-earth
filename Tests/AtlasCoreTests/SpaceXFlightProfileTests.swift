import Testing
import simd
@testable import AtlasCore

@Suite("SpaceXFlightProfile")
struct SpaceXFlightProfileTests {

    @Test("All flight vehicles maintain finite bounds, clearance, ground safety, and smooth continuity across 400 steps")
    func unifiedFullTimelineInvariants() {
        let steps = 400
        for vehicle in SpaceXFlightVehicle.allCases {
            var prev = SpaceXFlightSimulator.evaluate(vehicle: vehicle, progress: 0.0)
            for step in 0...steps {
                let t = Double(step) / Double(steps)
                let s = step == 0 ? prev : SpaceXFlightSimulator.evaluate(vehicle: vehicle, progress: t)

                // Telemetry, propellant, and FX bounds
                #expect(s.altitudeKm.isFinite && s.altitudeKm >= 0)
                #expect(s.velocityKmh.isFinite && s.velocityKmh >= 0)
                #expect(s.gLoad.isFinite && s.gLoad >= 0)
                #expect(s.atmosphereFraction >= 0 && s.atmosphereFraction <= 1)
                #expect(s.stage1LoxFraction >= 0 && s.stage1LoxFraction <= 1)
                #expect(s.stage1FuelFraction >= 0 && s.stage1FuelFraction <= 1)
                #expect(s.stage1ActiveEngines >= 0 && s.upperActiveEngines >= 0)
                #expect(s.vehiclePitchDeg.isFinite && s.vehiclePitchDeg >= 0 && s.tpsTemperatureC.isFinite)
                #expect(s.upperAltitudeKm.isFinite && s.upperAltitudeKm >= 0)
                #expect(s.upperVelocityKmh.isFinite && s.upperVelocityKmh >= 0)
                #expect(s.upperLoxFraction >= 0 && s.upperLoxFraction <= 1)
                #expect(s.upperFuelFraction >= 0 && s.upperFuelFraction <= 1)
                #expect(s.boosterThrottle >= 0 && s.boosterThrottle <= 1)
                #expect(s.upperStageThrottle >= 0 && s.upperStageThrottle <= 1)
                #expect(s.sideBoosterThrottle >= 0 && s.sideBoosterThrottle <= 1)
                #expect(s.reentryPlasma >= 0 && s.reentryPlasma <= 1 && s.heatShieldGlow >= 0 && s.heatShieldGlow <= 1)
                #expect(s.padSteam >= 0 && s.padSteam <= 1 && s.landingDust >= 0 && s.landingDust <= 1)
                #expect(s.chopstickClose >= 0 && s.chopstickClose <= 1 && s.padBChopstickClose >= 0 && s.padBChopstickClose <= 1)
                #expect(s.upperReentryPlasma >= 0 && s.upperReentryPlasma <= 1 && s.upperHeatShieldGlow >= 0 && s.upperHeatShieldGlow <= 1)
                #expect(s.upperRcsIntensity >= 0 && s.upperRcsIntensity <= 1 && s.padBLandingDust >= 0 && s.padBLandingDust <= 1)
                #expect(s.upperStagePlumeRadiusScale >= 0 && s.upperStagePlumeVacuum >= 0 && s.upperStagePlumeVacuum <= 1)
                #expect(s.gridFinDeploy >= 0 && s.gridFinDeploy <= 1 && s.landingLegDeploy >= 0 && s.landingLegDeploy <= 1)

                // All stage transforms & camera vectors finite
                for tf in [s.booster, s.upperStage, s.leftBooster, s.rightBooster, s.fairingLeft, s.fairingRight, s.payload] {
                    #expect(isFinite(tf.position) && isFinite(tf.euler))
                }
                #expect(isFinite(s.directorTarget) && isFinite(s.directorEyeOffset) && s.directorFOV.isFinite && s.directorFOV > 10)

                // Ground clearance across all vehicles
                #expect(s.booster.position.y >= 2.5, "\(vehicle) booster dipped below ground at t=\(t): y=\(s.booster.position.y)")
                if s.leftBooster.visible { #expect(s.leftBooster.position.y >= 2.5) }
                if s.rightBooster.visible { #expect(s.rightBooster.position.y >= 2.5) }

                // Director camera continuity
                if step > 0 {
                    let dTarget = simd_distance(s.directorTarget, prev.directorTarget)
                    let dOffset = simd_distance(s.directorEyeOffset, prev.directorEyeOffset)
                    let dFOV = abs(s.directorFOV - prev.directorFOV)
                    #expect(dTarget < 3.5, "\(vehicle) directorTarget jumped \(dTarget) at step \(step)")
                    #expect(dOffset < 2.2, "\(vehicle) directorEyeOffset jumped \(dOffset) at step \(step)")
                    #expect(dFOV < 1.5, "\(vehicle) directorFOV jumped \(dFOV) at step \(step)")
                }

                // Vehicle-specific 3D separation clearance, tower safety, and stacked telemetry
                switch vehicle {
                case .starship:
                    if t >= 0.1975 && s.upperStage.visible {
                        let gap = capsuleClearance(
                            a: s.booster, aLow: -2.25, aHigh: 3.11, aRadius: 0.38,
                            b: s.upperStage, bLow: -1.54, bHigh: 2.20, bRadius: 0.38
                        )
                        #expect(gap > 0.15, "Starship/Super Heavy overlap at t=\(t): clearance=\(gap)")
                    }
                    if s.booster.position.y < 15.0 {
                        #expect(s.reentryPlasma == 0.0, "Super Heavy plasma active near tower at t=\(t)")
                    }
                    if s.reentryPlasma > 0.01 {
                        #expect(s.groundPadOpacity == 0.0, "Ground visible during booster plasma at t=\(t)")
                    }
                    if s.upperStage.visible {
                        #expect(s.upperStage.position.y >= 2.5, "Starship dipped below ground at t=\(t)")
                        if s.upperStage.position.y < 14.0 {
                            #expect(s.upperReentryPlasma == 0.0, "Ship plasma active near tower at t=\(t)")
                        }
                        if s.upperReentryPlasma > 0.01 {
                            #expect(s.groundPadOpacity == 0.0, "Ground visible during ship plasma at t=\(t)")
                        }
                        // Act 2 belly-flop, flip, and catch approach must never intersect Pad B's 10.6u tower lattice (x in [2.62, 3.94])
                        if t >= 0.50 {
                            let shipRightEdge = s.upperStage.position.x + 0.38
                            let hitsPadBTower = shipRightEdge > 2.62 && s.upperStage.position.x - 0.38 < 3.94 && (s.upperStage.position.y - 1.72) < 10.6
                            #expect(!hitsPadBTower, "Starship intersected Pad B tower at t=\(t): pos=\(s.upperStage.position)")
                        }
                    }

                case .falcon9:
                    if t >= 0.315 && s.upperStage.visible {
                        let gap = capsuleClearance(
                            a: s.booster, aLow: -2.50, aHigh: 3.01, aRadius: 0.25,
                            b: s.upperStage, bLow: -0.94, bHigh: 2.58, bRadius: 0.25
                        )
                        #expect(gap > 0.10, "Falcon 9 Stage 1/2 overlap at t=\(t): clearance=\(gap)")
                        if abs(t - 0.38) < 0.004 {
                            #expect(gap > 4.0, "Falcon 9 Stage 1/2 too close at T+00:03:06: clearance=\(gap)")
                        }
                    }

                case .falconHeavy:
                    if t <= 0.28 {
                        #expect(s.upperAltitudeKm == s.altitudeKm && s.upperVelocityKmh == s.velocityKmh,
                                "Falcon Heavy stacked Stage 2 telemetry must match Stage 1 at t=\(t)")
                    }
                    if t >= 0.290 {
                        let gapLR = capsuleClearance(
                            a: s.leftBooster, aLow: -2.50, aHigh: 2.97, aRadius: 0.24,
                            b: s.rightBooster, bLow: -2.50, bHigh: 2.97, bRadius: 0.24
                        )
                        #expect(gapLR > 0.30, "Falcon Heavy side boosters overlap at t=\(t): clearance=\(gapLR)")
                        if s.booster.visible {
                            let gapLC = capsuleClearance(
                                a: s.leftBooster, aLow: -2.50, aHigh: 2.97, aRadius: 0.24,
                                b: s.booster, bLow: -2.50, bHigh: 3.01, bRadius: 0.24
                            )
                            let gapRC = capsuleClearance(
                                a: s.rightBooster, aLow: -2.50, aHigh: 2.97, aRadius: 0.24,
                                b: s.booster, bLow: -2.50, bHigh: 3.01, bRadius: 0.24
                            )
                            #expect(gapLC > 0.15 && gapRC > 0.15, "Falcon Heavy side/center overlap at t=\(t)")
                        }
                    }
                    if t >= 0.428 && s.booster.visible && s.upperStage.visible {
                        let gapS2 = capsuleClearance(
                            a: s.booster, aLow: -2.50, aHigh: 3.01, aRadius: 0.24,
                            b: s.upperStage, bLow: -0.92, bHigh: 2.50, bRadius: 0.24
                        )
                        #expect(gapS2 > 0.15, "Falcon Heavy center/Stage 2 overlap at t=\(t): clearance=\(gapS2)")
                    }

                case .starshipMars:
                    break
                }
                prev = s
            }
        }
    }

    @Test("RTLS boostback reverses westward and phase seams remain C0 continuous across all 4 vehicles")
    func rtlsAndPhaseSeamContinuity() {
        // Falcon 9 & Falcon Heavy boosters genuinely reverse westward (-X) during boostback burn
        let f9Start = SpaceXFlightSimulator.evaluate(vehicle: .falcon9, progress: 0.36)
        let f9End = SpaceXFlightSimulator.evaluate(vehicle: .falcon9, progress: 0.45)
        #expect(f9End.booster.position.x < f9Start.booster.position.x - 4.0)

        let fhStart = SpaceXFlightSimulator.evaluate(vehicle: .falconHeavy, progress: 0.36)
        let fhEnd = SpaceXFlightSimulator.evaluate(vehicle: .falconHeavy, progress: 0.45)
        #expect(fhEnd.leftBooster.position.x < fhStart.leftBooster.position.x - 4.0)
        #expect(fhEnd.rightBooster.position.x < fhStart.rightBooster.position.x - 3.5)

        // Falcon 9 boostback start (0.355) & entry plasma (0.685)
        let f9BB0 = SpaceXFlightSimulator.evaluate(vehicle: .falcon9, progress: 0.354)
        let f9BB1 = SpaceXFlightSimulator.evaluate(vehicle: .falcon9, progress: 0.356)
        #expect(abs(f9BB1.boosterThrottle - f9BB0.boosterThrottle) < 0.08)
        #expect(abs(f9BB1.cameraShake - f9BB0.cameraShake) < 0.05)

        let f9P0 = SpaceXFlightSimulator.evaluate(vehicle: .falcon9, progress: 0.684)
        let f9P1 = SpaceXFlightSimulator.evaluate(vehicle: .falcon9, progress: 0.686)
        #expect(abs(f9P1.reentryPlasma - f9P0.reentryPlasma) < 0.05)

        // Starship Act 1 seams: bf = 0.435 (t = 0.2175), bf = 0.775 (t = 0.3875), bf = 0.855 (t = 0.4275), bf = 0.975 (t = 0.4875)
        // and Act 2 seams: f = 0.805, 0.875, 0.915, 0.975
        for seam in [0.2175, 0.3875, 0.4275, 0.4875, 0.805, 0.875, 0.915, 0.975] {
            let s0 = SpaceXFlightSimulator.evaluate(vehicle: .starship, progress: seam - 0.001)
            let s1 = SpaceXFlightSimulator.evaluate(vehicle: .starship, progress: seam + 0.001)
            #expect(abs(s1.boosterThrottle - s0.boosterThrottle) < 0.08, "Starship boosterThrottle jump at \(seam)")
            #expect(abs(s1.upperStageThrottle - s0.upperStageThrottle) < 0.08, "Starship upperStageThrottle jump at \(seam)")
            #expect(abs(s1.landingDust - s0.landingDust) < 0.06, "Starship landingDust jump at \(seam)")
            #expect(abs(s1.padBLandingDust - s0.padBLandingDust) < 0.06, "Starship padBLandingDust jump at \(seam)")
            #expect(abs(s1.cameraShake - s0.cameraShake) < 0.05, "Starship cameraShake jump at \(seam)")
        }

        // Mars EDL heating seams (0.16, 0.48) and flip/step-down/cutoff seams (0.76, 0.86, 0.915, 0.970)
        for seam in [0.16, 0.48] {
            let m0 = SpaceXFlightSimulator.evaluate(vehicle: .starshipMars, progress: seam - 0.001)
            let m1 = SpaceXFlightSimulator.evaluate(vehicle: .starshipMars, progress: seam + 0.001)
            #expect(abs(m1.reentryPlasma - m0.reentryPlasma) < 0.05)
            #expect(abs(m1.heatShieldGlow - m0.heatShieldGlow) < 0.05)
            #expect(abs(m1.tpsTemperatureC - m0.tpsTemperatureC) < 40)
        }
        for seam in [0.76, 0.86, 0.915, 0.970] {
            let ma = SpaceXFlightSimulator.evaluate(vehicle: .starshipMars, progress: seam - 0.001)
            let mb = SpaceXFlightSimulator.evaluate(vehicle: .starshipMars, progress: seam + 0.001)
            #expect(abs(mb.boosterThrottle - ma.boosterThrottle) < 0.08, "Mars throttle jump at \(seam)")
            #expect(abs(mb.landingDust - ma.landingDust) < 0.06, "Mars dust jump at \(seam)")
            #expect(abs(mb.cameraShake - ma.cameraShake) < 0.05, "Mars shake jump at \(seam)")
            #expect(abs(mb.gLoad - ma.gLoad) < 0.25, "Mars gLoad jump at \(seam)")
        }
    }

    private func isFinite(_ v: SIMD3<Float>) -> Bool {
        v.x.isFinite && v.y.isFinite && v.z.isFinite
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

        // Starship Act 1: 33-Raptor liftoff -> 3-engine hot-stage -> 13 boostback -> engine-off entry -> 13 -> 3 powered Pad A catch
        let ss0 = SpaceXFlightSimulator.evaluate(vehicle: .starship, progress: 0.0)
        #expect(ss0.boosterThrottle == 1.0 && ss0.stage1ActiveEngines == 33 && ss0.padSteam > 0.9)
        let ssHot = SpaceXFlightSimulator.evaluate(vehicle: .starship, progress: 0.194)
        #expect(ssHot.stage1ActiveEngines == 3 && ssHot.upperStageThrottle > 0.8 && ssHot.upperActiveEngines == 6)
        let ssBB = SpaceXFlightSimulator.evaluate(vehicle: .starship, progress: 0.24)
        #expect(ssBB.stage1ActiveEngines == 13 && ssBB.boosterThrottle > 0.5)
        let ssEntry = SpaceXFlightSimulator.evaluate(vehicle: .starship, progress: 0.34)
        #expect(ssEntry.boosterThrottle == 0.0 && ssEntry.stage1ActiveEngines == 0)
        let ssBurn13 = SpaceXFlightSimulator.evaluate(vehicle: .starship, progress: 0.41)
        #expect(ssBurn13.stage1ActiveEngines == 13 && ssBurn13.boosterThrottle > 0.7 && ssBurn13.booster.position.x > ss0.booster.position.x + 1.0)
        let ssBurn3 = SpaceXFlightSimulator.evaluate(vehicle: .starship, progress: 0.486)
        let catchY = SpaceXFlightSimulator.starshipCatchArmsY - SpaceXFlightSimulator.starshipBoosterPivotToCatchPin
        #expect(ssBurn3.stage1ActiveEngines == 3 && ssBurn3.boosterThrottle > 0.5 && abs(ssBurn3.booster.position.y - catchY) < 0.05 && ssBurn3.chopstickClose > 0.95)
        let ssPadA = SpaceXFlightSimulator.evaluate(vehicle: .starship, progress: 0.495)
        #expect(abs(ssPadA.booster.position.x - ss0.booster.position.x) < 0.01)
        #expect(ssPadA.altitudeKm == 0 && ssPadA.velocityKmh == 0 && ssPadA.boosterThrottle == 0 && ssPadA.chopstickClose == 1.0)

        // Starship Act 2: hypersonic reentry -> belly-flop -> high-alt flip (3 -> 2 -> 1 Raptors) -> powered Pad B ship catch
        let ssReentry = SpaceXFlightSimulator.evaluate(vehicle: .starship, progress: 0.66)
        #expect(ssReentry.upperReentryPlasma > 0.85 && ssReentry.upperHeatShieldGlow > 0.85 && ssReentry.groundPadOpacity == 0.0)
        let ssBelly = SpaceXFlightSimulator.evaluate(vehicle: .starship, progress: 0.77)
        #expect(ssBelly.fwdFlapDeflect > 0.5 && ssBelly.upperActiveEngines == 0)
        let ssFlip3 = SpaceXFlightSimulator.evaluate(vehicle: .starship, progress: 0.84)
        #expect(ssFlip3.upperActiveEngines == 3 && ssFlip3.upperStageThrottle > 0.7 && ssFlip3.upperStage.position.y > 14.0)
        let ssSettle2 = SpaceXFlightSimulator.evaluate(vehicle: .starship, progress: 0.895)
        #expect(ssSettle2.upperActiveEngines == 2 && ssSettle2.upperStageThrottle > 0.7)
        let ssCatch1 = SpaceXFlightSimulator.evaluate(vehicle: .starship, progress: 0.973)
        let shipCatchY = SpaceXFlightSimulator.starshipCatchArmsY - SpaceXFlightSimulator.starshipShipPivotToCatchPin
        #expect(ssCatch1.upperActiveEngines == 1 && ssCatch1.upperStageThrottle > 0.5 && abs(ssCatch1.upperStage.position.y - shipCatchY) < 0.05 && ssCatch1.padBChopstickClose > 0.95)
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

        // Pure Mars EDL: starts at 125 km / 27,000 km/h -> peak heating > 1,200 °C -> 3 -> 2 -> 1 Raptor powered Arcadia touchdown
        let m0 = SpaceXFlightSimulator.evaluate(vehicle: .starshipMars, progress: 0.0)
        #expect(m0.altitudeKm == 125.0 && m0.velocityKmh == 27_000.0 && m0.landingLegDeploy == 0.0)
        let mHeat = SpaceXFlightSimulator.evaluate(vehicle: .starshipMars, progress: 0.30)
        #expect(mHeat.reentryPlasma > 0.85 && mHeat.heatShieldGlow > 0.85 && mHeat.tpsTemperatureC > 1_200)
        let mFlip3 = SpaceXFlightSimulator.evaluate(vehicle: .starshipMars, progress: 0.82)
        #expect(mFlip3.stage1ActiveEngines == 3 && mFlip3.boosterThrottle > 0.7)
        let mSettle2 = SpaceXFlightSimulator.evaluate(vehicle: .starshipMars, progress: 0.89)
        #expect(mSettle2.stage1ActiveEngines == 2 && mSettle2.boosterThrottle > 0.7)
        let mTouch1 = SpaceXFlightSimulator.evaluate(vehicle: .starshipMars, progress: 0.968)
        #expect(mTouch1.stage1ActiveEngines == 1 && mTouch1.boosterThrottle > 0.5 && mTouch1.landingLegDeploy == 1.0)
        let mEnd = SpaceXFlightSimulator.evaluate(vehicle: .starshipMars, progress: 1.0)
        #expect(mEnd.altitudeKm == 0 && mEnd.velocityKmh == 0 && mEnd.gLoad == 0.38 && mEnd.landingLegDeploy == 1.0 && mEnd.boosterThrottle == 0)
    }

    @Test("All SpaceX rockets and engines include non-empty engineering notes")
    func engineeringCatalogComplete() {
        for r in SpaceXCatalog.rockets {
            let e = r.engineering
            #expect(!e.summary.isEmpty && !e.firstPrinciples.isEmpty && !e.verticalIntegration.isEmpty && !e.rapidIteration.isEmpty)
        }
        for eng in SpaceXEngineCatalog.engines {
            let e = eng.engineering
            #expect(!e.summary.isEmpty && !e.firstPrinciples.isEmpty && !e.verticalIntegration.isEmpty && !e.rapidIteration.isEmpty)
        }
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
