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

    @Test("Audited vehicle physics: Starship Pad A RTLS, Falcon 9 order, Heavy stage sep, pure Mars EDL")
    func vehicleSpecificSignatures() {
        // Starship: 33-Raptor liftoff -> 3-engine hot-stage -> 13 boostback -> engine-off entry -> Pad A catch
        let ss0 = SpaceXFlightSimulator.evaluate(vehicle: .starship, progress: 0.0)
        #expect(ss0.boosterThrottle == 1.0 && ss0.stage1ActiveEngines == 33 && ss0.padSteam > 0.9)
        let ssHot = SpaceXFlightSimulator.evaluate(vehicle: .starship, progress: 0.388)
        #expect(ssHot.stage1ActiveEngines == 3 && ssHot.upperStageThrottle > 0.8 && ssHot.upperActiveEngines == 6)
        let ssBB = SpaceXFlightSimulator.evaluate(vehicle: .starship, progress: 0.48)
        #expect(ssBB.stage1ActiveEngines == 13 && ssBB.boosterThrottle > 0.5)
        let ssEntry = SpaceXFlightSimulator.evaluate(vehicle: .starship, progress: 0.72)
        #expect(ssEntry.boosterThrottle == 0.0 && ssEntry.stage1ActiveEngines == 0)
        let ssEnd = SpaceXFlightSimulator.evaluate(vehicle: .starship, progress: 1.0)
        #expect(abs(ssEnd.booster.position.x - ss0.booster.position.x) < 0.01)
        #expect(ssEnd.altitudeKm == 0 && ssEnd.velocityKmh == 0 && ssEnd.boosterThrottle == 0 && ssEnd.chopstickClose == 1.0)
        #expect(ssEnd.upperVelocityKmh > 18_000)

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
}
