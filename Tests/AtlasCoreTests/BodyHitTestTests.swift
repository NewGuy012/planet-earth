import Foundation
import simd
import Testing
@testable import AtlasCore

@Suite("BodyHitTest")
struct BodyHitTestTests {

    @Test("Real bundled Earth mask resolves major nations, enclaves, archipelagos, and ocean")
    func earthCountryMaskLookup() throws {
        let repo = try TestFixtures.repository()

        // Major nations
        let usa = repo.hitTest.countryID(at: GeoPoint(lat: 39.8, lon: -98.6)).flatMap { repo.countryByID[$0] }
        #expect(usa?.isoA3 == "USA")

        let japan = repo.hitTest.countryID(at: GeoPoint(lat: 36.2, lon: 138.25)).flatMap { repo.countryByID[$0] }
        #expect(japan?.isoA3 == "JPN")

        let lesotho = repo.hitTest.countryID(at: GeoPoint(lat: -29.6, lon: 28.2)).flatMap { repo.countryByID[$0] }
        #expect(lesotho?.isoA3 == "LSO")

        // Open Pacific Ocean
        #expect(repo.hitTest.countryID(at: GeoPoint(lat: 0.0, lon: -140.0)) == nil)
    }

    @Test("Microstate proximity assist selects Monaco, Singapore, and Vatican City")
    func microstateAssist() throws {
        let repo = try TestFixtures.repository()
        let checks: [(GeoPoint, String)] = [
            (GeoPoint(lat: 43.7384, lon: 7.4246), "MCO"),
            (GeoPoint(lat: 1.3521, lon: 103.8198), "SGP"),
            (GeoPoint(lat: 41.9029, lon: 12.4534), "VAT")
        ]
        for (pt, iso) in checks {
            let fastHit = repo.hitTest.countryIDWithMicrostateAssist(at: pt, microstateVectors: repo.microstateVectors)
            #expect(fastHit.flatMap { repo.countryByID[$0] }?.isoA3 == iso)
        }
    }

    @Test("Political timezone mask resolves real UTC offsets (China, India, Nepal, UK, US West)")
    func politicalTimezoneLookup() throws {
        let repo = try TestFixtures.repository()
        #expect(repo.hitTest.utcOffsetHours(at: GeoPoint(lat: 31.23, lon: 121.47)) == 8.0)   // Shanghai
        #expect(repo.hitTest.utcOffsetHours(at: GeoPoint(lat: 28.61, lon: 77.21)) == 5.5)    // Delhi
        #expect(repo.hitTest.utcOffsetHours(at: GeoPoint(lat: 27.71, lon: 85.32)) == 5.75)   // Kathmandu
        #expect(repo.hitTest.utcOffsetHours(at: GeoPoint(lat: 51.50, lon: -0.12)) == 0.0)    // London
        #expect(repo.hitTest.utcOffsetHours(at: GeoPoint(lat: 37.77, lon: -122.42)) == -8.0) // San Francisco
        #expect(repo.hitTest.utcOffsetHours(at: GeoPoint(lat: 0.0, lon: -150.0)) == -10.0)   // Open Pacific fallback
    }

    @Test("Offline DEM elevation distinguishes Himalayas from Pacific ocean floor")
    func elevationDEMSanity() throws {
        let repo = try TestFixtures.repository()
        let himalaya = repo.hitTest.elevationMeters(at: GeoPoint(lat: 27.9881, lon: 86.9250))
        let pacific = repo.hitTest.elevationMeters(at: GeoPoint(lat: 11.35, lon: 142.2))
        #expect(himalaya > 4_000, "Expected high Himalayas elevation, got \(himalaya)")
        #expect(pacific < -3_000, "Expected deep Pacific floor, got \(pacific)")
        let westSeam = repo.hitTest.elevationMeters(at: GeoPoint(lat: 0.0, lon: -179.9))
        let eastSeam = repo.hitTest.elevationMeters(at: GeoPoint(lat: 0.0, lon: 179.9))
        #expect(abs(westSeam - eastSeam) < 150)
    }

    @Test("Landmark, SpaceX pad, and constellation ray hit-testing")
    func landmarkAndConstellationHit() throws {
        let repo = try TestFixtures.repository()
        let giza = BodyHitTest.hitLandmark(at: GeoPoint(lat: 30.0, lon: 31.2), landmarks: LandmarkCatalog.earthWonders)
        #expect(giza?.id == "giza")
        #expect(BodyHitTest.hitHiddenSpaceXPad(at: GeoPoint(lat: 25.997, lon: -97.156), bodyID: "earth", thresholdDeg: 0) == nil)
        #expect(BodyHitTest.hitHiddenSpaceXPad(at: GeoPoint(lat: 25.997, lon: -97.156), bodyID: "earth", thresholdDeg: .nan) == nil)
        #expect(BodyHitTest.hitHiddenSpaceXPad(at: GeoPoint(lat: 25.997, lon: -97.156), bodyID: "earth", thresholdDeg: 2.0) != nil)

        let orion = try #require(repo.constellations.first { $0.id == "Ori" })
        let ray = SphereMath.raDecToUnitXYZ(raDeg: Double(orion.segments[0]), decDeg: Double(orion.segments[1]))
        let fastHit = BodyHitTest.hitConstellation(rayDir: ray, precomputed: repo.precomputedConstellations)
        #expect(fastHit?.id == "Ori")

        // Hitting the midpoint of a constellation segment (not just endpoints) also resolves cleanly
        let a = SphereMath.raDecToUnitXYZ(raDeg: Double(orion.segments[0]), decDeg: Double(orion.segments[1]))
        let b = SphereMath.raDecToUnitXYZ(raDeg: Double(orion.segments[2]), decDeg: Double(orion.segments[3]))
        let midRay = simd_normalize(a + b)
        #expect(BodyHitTest.hitConstellation(rayDir: midRay, precomputed: repo.precomputedConstellations)?.id == "Ori")

        // Thresholds exceeding 180° / π clamp safely without cosine wraparound
        #expect(BodyHitTest.hitLandmark(at: GeoPoint(lat: 30.0, lon: 31.2), landmarks: LandmarkCatalog.earthWonders, thresholdDeg: 270)?.id == "giza")
        #expect(BodyHitTest.hitConstellation(rayDir: ray, precomputed: repo.precomputedConstellations, thresholdRad: 4.5)?.id == "Ori")
        #expect(BodyHitTest.hitConstellation(rayDir: ray, precomputed: repo.precomputedConstellations, thresholdRad: -0.1) == nil)
        #expect(BodyHitTest.hitConstellation(rayDir: .zero, precomputed: repo.precomputedConstellations) == nil)
        #expect(BodyHitTest.hitConstellation(rayDir: SIMD3(.nan, 0, 0), precomputed: repo.precomputedConstellations) == nil)
    }

    @Test("Sanitizes non-finite coordinates and guards zero-dimension masks safely")
    func nonFiniteAndZeroDimensionSafety() {
        let badPoint = GeoPoint(lat: .nan, lon: .infinity)
        #expect(badPoint.lat == 0 && badPoint.lon == 0)

        let empty = BodyHitTest(
            maskWidth: 0, maskHeight: 0, countryMask: [],
            tzMaskWidth: 0, tzMaskHeight: 0, timezoneMask: [],
            demWidth: 0, demHeight: 0, elevationMeters: []
        )
        #expect(empty.countryID(at: badPoint) == nil)
        #expect(empty.utcOffsetHours(at: badPoint) == 0)
        #expect(empty.elevationMeters(at: badPoint) == 0)
    }
}
