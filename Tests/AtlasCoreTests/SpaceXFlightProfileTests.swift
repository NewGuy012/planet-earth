import Testing
import simd
@testable import AtlasCore

@Suite("SpaceXFlightProfile")
struct SpaceXFlightProfileTests {

    @Test("All flight vehicles produce finite bounded telemetry, poses, and FX across full timeline")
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

    @Test("Milestones are strictly ordered and start at liftoff/refuel")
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

    @Test("Vehicle signatures: Starship catch, Falcon 9 fairing+legs, Heavy dual cores, Mars plasma+belly-flop")
    func vehicleSpecificSignatures() {
        // Starship liftoff -> hot-staging -> Mechazilla catch
        let ss0 = SpaceXFlightSimulator.evaluate(vehicle: .starship, progress: 0.0)
        #expect(ss0.boosterThrottle == 1.0 && ss0.padSteam > 0.9)
        let ssHot = SpaceXFlightSimulator.evaluate(vehicle: .starship, progress: 0.295)
        #expect(ssHot.upperStageThrottle > 0.8)
        let ssEnd = SpaceXFlightSimulator.evaluate(vehicle: .starship, progress: 1.0)
        #expect(ssEnd.altitudeKm == 0 && ssEnd.velocityKmh == 0 && ssEnd.boosterThrottle == 0 && ssEnd.chopstickClose == 1.0)

        // Falcon 9 fairing split & 4-leg touchdown
        let f9Fair = SpaceXFlightSimulator.evaluate(vehicle: .falcon9, progress: 0.50)
        #expect(f9Fair.fairingSplit > 0.2 && f9Fair.payload.visible)
        let f9End = SpaceXFlightSimulator.evaluate(vehicle: .falcon9, progress: 1.0)
        #expect(f9End.altitudeKm == 0 && f9End.velocityKmh == 0 && f9End.landingLegDeploy == 1.0)

        // Falcon Heavy twin side boosters land separated on LZ-1 and LZ-2
        let fhEnd = SpaceXFlightSimulator.evaluate(vehicle: .falconHeavy, progress: 1.0)
        #expect(fhEnd.leftBooster.visible && fhEnd.rightBooster.visible)
        #expect(simd_distance(fhEnd.leftBooster.position, fhEnd.rightBooster.position) > 3.5)
        #expect(fhEnd.landingLegDeploy == 1.0)

        // Mars EDL tanker refuel -> plasma peak -> 6-leg landing
        let mRefuel = SpaceXFlightSimulator.evaluate(vehicle: .starshipMars, progress: 0.08)
        #expect(mRefuel.tankerShip.visible)
        let mEntry = SpaceXFlightSimulator.evaluate(vehicle: .starshipMars, progress: 0.50)
        #expect(mEntry.reentryPlasma > 0.85 && mEntry.heatShieldGlow > 0.8)
        let mEnd = SpaceXFlightSimulator.evaluate(vehicle: .starshipMars, progress: 1.0)
        #expect(mEnd.altitudeKm == 0 && mEnd.velocityKmh == 0 && mEnd.landingLegDeploy == 1.0 && mEnd.boosterThrottle == 0)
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
