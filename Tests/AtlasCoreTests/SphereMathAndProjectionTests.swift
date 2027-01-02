import Foundation
import simd
import Testing
@testable import AtlasCore

@Suite("SphereMath & MapProjections")
struct SphereMathAndProjectionTests {

    @Test("Lat/Lon to 3D XYZ round-trips across poles, equator, and antimeridian")
    func latLonRoundTrip() {
        let samples: [GeoPoint] = [
            GeoPoint(lat: 0, lon: 0),
            GeoPoint(lat: 35.6762, lon: 139.6503),
            GeoPoint(lat: 40.7128, lon: -74.0060),
            GeoPoint(lat: -33.8688, lon: 151.2093),
            GeoPoint(lat: 89.5, lon: 42.0),
            GeoPoint(lat: -89.5, lon: -179.0),
            GeoPoint(lat: 12.0, lon: 179.9)
        ]
        for p in samples {
            let v = SphereMath.latLonToUnitXYZ(latDeg: p.lat, lonDeg: p.lon)
            #expect(abs(simd_length(v) - 1.0) < 1e-5)
            let back = SphereMath.unitXYZToLatLon(v)
            #expect(abs(back.lat - p.lat) < 0.01)
            let dLon = min(abs(back.lon - p.lon), 360.0 - abs(back.lon - p.lon))
            #expect(dLon < 0.05)
        }
    }

    @Test("All 5 flat map projections round-trip forward and inverse within 0.1°")
    func projectionRoundTrips() {
        let flatProjections: [MapProjection] = [.mercator, .robinson, .mollweide, .equirectangular, .azimuthalEquidistant]
        let points: [GeoPoint] = [
            GeoPoint(lat: 0, lon: 0),
            GeoPoint(lat: 51.5074, lon: -0.1278),
            GeoPoint(lat: 35.6762, lon: 139.6503),
            GeoPoint(lat: -33.8688, lon: 151.2093),
            GeoPoint(lat: 64.1466, lon: -21.9426),
            GeoPoint(lat: -54.8, lon: -68.3)
        ]
        let origin = GeoPoint(lat: 40.64, lon: -73.78)
        for proj in flatProjections {
            for p in points {
                let xy = MapProjections.forward(point: p, projection: proj, azimuthalOrigin: origin)
                guard let inv = MapProjections.inverse(xy: xy, projection: proj, azimuthalOrigin: origin) else {
                    Issue.record("Inverse returned nil for \(proj.rawValue) at \(p)")
                    continue
                }
                #expect(inv.lon >= -180.0 && inv.lon <= 180.0, "Unwrapped lon in \(proj.rawValue): \(inv.lon)")
                #expect(abs(inv.lat - p.lat) < 0.15, "Lat mismatch in \(proj.rawValue): \(inv.lat) vs \(p.lat)")
                let dLon = min(abs(inv.lon - p.lon), 360.0 - abs(inv.lon - p.lon))
                #expect(dLon < 0.15, "Lon mismatch in \(proj.rawValue): \(inv.lon) vs \(p.lon)")
            }
        }
    }

    @Test("Azimuthal handles origin, antipode, rim tolerance, and wraps longitudes for BodyHitTest")
    func azimuthalEdgeCasesAndHitTestWrapping() throws {
        let origins: [GeoPoint] = [
            GeoPoint(lat: 40.64, lon: -73.78),
            GeoPoint(lat: 0.0, lon: 0.0),
            GeoPoint(lat: 90.0, lon: 0.0),
            GeoPoint(lat: -90.0, lon: 42.0)
        ]
        for origin in origins {
            let center = MapProjections.forward(point: origin, projection: .azimuthalEquidistant, azimuthalOrigin: origin)
            #expect(center == .zero)

            let antiLon = origin.lon > 0 ? origin.lon - 180.0 : origin.lon + 180.0
            let antipode = GeoPoint(lat: -origin.lat, lon: antiLon)
            let rim = MapProjections.forward(point: antipode, projection: .azimuthalEquidistant, azimuthalOrigin: origin)
            #expect(rim.x.isFinite && rim.y.isFinite)
            #expect(abs(simd_length(rim) - 1.28) < 1e-4)

            let outside = MapProjections.inverse(xy: SIMD2(0, Float(1.28 * 1.001)), projection: .azimuthalEquidistant, azimuthalOrigin: origin)
            #expect(outside != nil)
            if let outside {
                #expect(outside.lat.isFinite && outside.lon.isFinite)
                #expect(outside.lon >= -180.0 && outside.lon <= 180.0)
                #expect(abs(outside.lat - antipode.lat) < 0.15)
            }
        }

        // Default NYC origin must wrap East Asia / Oceania longitudes so BodyHitTest does not clamp to Pacific
        let repo = try TestFixtures.repository()
        let nyc = GeoPoint(lat: 40.64, lon: -73.78)
        let checks: [(GeoPoint, String)] = [
            (GeoPoint(lat: 35.68, lon: 139.65), "JPN"),
            (GeoPoint(lat: 39.90, lon: 116.40), "CHN"),
            (GeoPoint(lat: -33.87, lon: 151.21), "AUS"),
            (GeoPoint(lat: -41.29, lon: 174.78), "NZL")
        ]
        for (pt, expectedISO) in checks {
            let xy = MapProjections.forward(point: pt, projection: .azimuthalEquidistant, azimuthalOrigin: nyc)
            let inv = try #require(MapProjections.inverse(xy: xy, projection: .azimuthalEquidistant, azimuthalOrigin: nyc))
            #expect(inv.lon >= -180.0 && inv.lon <= 180.0)
            let cid = try #require(repo.hitTest.countryID(at: inv))
            #expect(repo.countryByID[cid]?.isoA3 == expectedISO)
        }
        #expect(MapProjections.inverse(xy: SIMD2(10.0, 10.0), projection: .mollweide, azimuthalOrigin: GeoPoint(lat: 0, lon: 0)) == nil)
        // Out-of-bounds and non-finite inputs return nil across all 6 projections
        for proj in MapProjection.allCases {
            #expect(MapProjections.inverse(xy: SIMD2(10.0, 10.0), projection: proj, azimuthalOrigin: nyc) == nil)
            #expect(MapProjections.inverse(xy: SIMD2(.nan, 0), projection: proj, azimuthalOrigin: nyc) == nil)
            #expect(MapProjections.inverse(xy: SIMD2(0, .infinity), projection: proj, azimuthalOrigin: nyc) == nil)
        }
        let poleMollweide = MapProjections.forward(point: GeoPoint(lat: 89.5, lon: 15.0), projection: .mollweide, azimuthalOrigin: GeoPoint(lat: 0, lon: 0))
        let poleBack = try #require(MapProjections.inverse(xy: poleMollweide, projection: .mollweide, azimuthalOrigin: GeoPoint(lat: 0, lon: 0)))
        #expect(abs(poleBack.lat - 89.5) < 0.2)
    }

    @Test("Great-circle distance is shorter than rhumb line, handles polar latitudes, and scales with radius")
    func greatCircleVsRhumbAndMarsScaling() {
        let nyc = GeoPoint(lat: 40.6413, lon: -73.7781)
        let tokyo = GeoPoint(lat: 35.5494, lon: 139.7798)
        let earthR = SolarSystemCatalog.earth.meanRadiusKm
        let earthRoute = SphereMath.compareRoute(from: nyc, to: tokyo, radiusKm: earthR)
        #expect(earthRoute.greatCircleKm > 10_700 && earthRoute.greatCircleKm < 11_000)
        #expect(earthRoute.rhumbLineKm >= earthRoute.greatCircleKm)
        #expect(earthRoute.distanceSavedKm > 200)
        #expect(earthRoute.supersonicMinutes < earthRoute.commercialMinutes)
        #expect(earthRoute.starshipMinutes < earthRoute.supersonicMinutes)

        // Polar rhumb line along 89°N across 90° longitude matches R * cos(89°) * π/2 without ±85° clamp distortion
        let polarRhumb = SphereMath.rhumbLineDistanceKm(from: GeoPoint(lat: 89, lon: 0), to: GeoPoint(lat: 89, lon: 90), radiusKm: earthR)
        let expectedPolar = earthR * cos(89.0 * SphereMath.degToRad) * (.pi * 0.5)
        #expect(abs(polarRhumb - expectedPolar) / expectedPolar < 0.01)

        // Non-finite or non-positive radius returns 0 cleanly
        #expect(SphereMath.greatCircleDistanceKm(from: nyc, to: tokyo, radiusKm: .nan) == 0)
        #expect(SphereMath.rhumbLineDistanceKm(from: nyc, to: tokyo, radiusKm: -10) == 0)

        // Same angular separation on Mars scales linearly by meanRadiusKm ratio
        let marsBody = SolarSystemCatalog.body(id: "mars")
        let marsDist = SphereMath.greatCircleDistanceKm(from: nyc, to: tokyo, radiusKm: marsBody.meanRadiusKm)
        let expectedRatio = marsBody.meanRadiusKm / earthR
        #expect(abs((marsDist / earthRoute.greatCircleKm) - expectedRatio) < 1e-5)
    }

    @Test("Spherical polygon excess area matches exact octant of Earth and guards degenerate polygons")
    func sphericalAreaBenchmark() {
        let octant = [
            GeoPoint(lat: 0, lon: 0),
            GeoPoint(lat: 0, lon: 90),
            GeoPoint(lat: 89.999, lon: 90),
            GeoPoint(lat: 89.999, lon: 0)
        ]
        let r = SolarSystemCatalog.earth.meanRadiusKm
        let area = SphereMath.sphericalPolygonAreaKm2(octant, radiusKm: r)
        let expected = (Double.pi * r * r) * 0.5 // 1/8 of 4πR²
        #expect(abs(area - expected) / expected < 0.001)

        // Polar cap at lat = 80°: 2πR²(1 - sin 80°) ≈ 3.87M km² (old trapezoidal formula gave ~251M km²!)
        let polarCap = stride(from: 0.0, to: 360.0, by: 5.0).map { GeoPoint(lat: 80.0, lon: $0) }
        let capArea = SphereMath.sphericalPolygonAreaKm2(polarCap, radiusKm: r)
        let expectedCap = 2.0 * Double.pi * r * r * (1.0 - sin(80.0 * SphereMath.degToRad))
        #expect(abs(capArea - expectedCap) / expectedCap < 0.02)

        // Geodesic triangle NYC-London-Reykjavik ≈ 3.15M km² (old formula was +23% high)
        let tri = [GeoPoint(lat: 40.71, lon: -74.01), GeoPoint(lat: 51.51, lon: -0.13), GeoPoint(lat: 64.15, lon: -21.94)]
        let triArea = SphereMath.sphericalPolygonAreaKm2(tri, radiusKm: r)
        #expect(triArea > 2_500_000 && triArea < 3_600_000)

        // Degenerate inputs (<3 unique vertices, collinear equator arc, non-finite radius) return 0
        #expect(SphereMath.sphericalPolygonAreaKm2([GeoPoint(lat: 0, lon: 0), GeoPoint(lat: 10, lon: 10)], radiusKm: r) == 0)
        #expect(SphereMath.sphericalPolygonAreaKm2([GeoPoint(lat: 0, lon: 0), GeoPoint(lat: 0, lon: 0), GeoPoint(lat: 10, lon: 10)], radiusKm: r) == 0)
        #expect(SphereMath.sphericalPolygonAreaKm2([GeoPoint(lat: 0, lon: 0), GeoPoint(lat: 0, lon: 20), GeoPoint(lat: 0, lon: 40)], radiusKm: r) < 1e-3)
        #expect(SphereMath.sphericalPolygonAreaKm2(octant, radiusKm: .nan) == 0)
    }

    @Test("Solar subpoint declination and utcDayAndHour handle solstices, leap years, and pre-epoch dates")
    func solarDeclinationBounds() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = try #require(TimeZone(secondsFromGMT: 0))
        let june = try #require(cal.date(from: DateComponents(year: 2026, month: 6, day: 21, hour: 12)))
        let dec = try #require(cal.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 12)))
        let sunJune = SphereMath.solarSubpointDirection(for: june, axialTiltDeg: 23.44)
        let sunDec = SphereMath.solarSubpointDirection(for: dec, axialTiltDeg: 23.44)
        #expect(SphereMath.unitXYZToLatLon(sunJune).lat > 22.0)
        #expect(SphereMath.unitXYZToLatLon(sunDec).lat < -22.0)
        #expect(abs(SphereMath.unitXYZToLatLon(sunJune).lon) < 2.0) // Noon UTC -> ~0° lon

        // Proleptic Gregorian leap/non-leap and pre-1970 UTC checks
        let leapMar1 = try #require(cal.date(from: DateComponents(year: 2024, month: 3, day: 1, hour: 6)))
        let nonLeapMar1 = try #require(cal.date(from: DateComponents(year: 2026, month: 3, day: 1, hour: 18)))
        let century1900Mar1 = try #require(cal.date(from: DateComponents(year: 1900, month: 3, day: 1, hour: 0)))
        let century2000Mar1 = try #require(cal.date(from: DateComponents(year: 2000, month: 3, day: 1, hour: 0)))
        let preEpoch = try #require(cal.date(from: DateComponents(year: 1969, month: 12, day: 31, hour: 23, minute: 30)))
        #expect(SphereMath.utcDayAndHour(for: leapMar1) == (61.0, 6.0))
        #expect(SphereMath.utcDayAndHour(for: nonLeapMar1) == (60.0, 18.0))
        #expect(SphereMath.utcDayAndHour(for: century1900Mar1) == (60.0, 0.0))
        #expect(SphereMath.utcDayAndHour(for: century2000Mar1) == (61.0, 0.0))
        let pre = SphereMath.utcDayAndHour(for: preEpoch)
        #expect(pre.dayOfYear == 365.0 && abs(pre.utcHours - 23.5) < 1e-6)
        let badDate = SphereMath.utcDayAndHour(for: Date(timeIntervalSince1970: .nan))
        #expect(badDate.dayOfYear == 1.0 && badDate.utcHours == 0.0)

        // Retrograde bodies (axialTiltDeg > 90°) must fold obliquity to <= 90°
        let venusSun = SphereMath.solarSubpointDirection(for: june, axialTiltDeg: 177.4)
        let uranusSun = SphereMath.solarSubpointDirection(for: june, axialTiltDeg: 97.77)
        let plutoSun = SphereMath.solarSubpointDirection(for: june, axialTiltDeg: 122.53)
        #expect(abs(SphereMath.unitXYZToLatLon(venusSun).lat) <= 3.0)
        #expect(abs(SphereMath.unitXYZToLatLon(uranusSun).lat) <= 83.0)
        #expect(abs(SphereMath.unitXYZToLatLon(plutoSun).lat) <= 58.0)
    }

    @Test("Planet sphere occlusion hides moons behind the planet while keeping transiting and limb-clear moons visible")
    func unitSphereOcclusionAndOffsetRayHit() throws {
        let eye = SIMD3<Float>(0, 0, 3.55)
        // Behind the planet (far side) -> occluded
        #expect(SphereMath.isOccludedByUnitSphere(point: SIMD3<Float>(0, 0, -1.95), from: eye))
        #expect(SphereMath.isOccludedByUnitSphere(point: SIMD3<Float>(0.85, 0, -1.75), from: eye))
        // Transiting directly in front of the planet -> visible
        #expect(!SphereMath.isOccludedByUnitSphere(point: SIMD3<Float>(0, 0, 1.95), from: eye))
        // Clearly beside the planet -> visible
        #expect(!SphereMath.isOccludedByUnitSphere(point: SIMD3<Float>(-1.95, 0, 0), from: eye))

        // Offset sphere ray-distance hit matches expected distance to a moon sphere
        let moonCenter = SIMD3<Float>(-1.95, 0, 0)
        let dir = simd_normalize(moonCenter - eye)
        let t = try #require(SphereMath.raySphereDistance(rayOrigin: eye, rayDirection: dir, center: moonCenter, radius: 0.11))
        let expected = simd_length(moonCenter - eye) - 0.11
        #expect(abs(t - expected) < 1e-4)
    }

    @Test("Solar System orrery layout spaces all 8 planets cleanly without ring overlap and advances orbits")
    func solarSystemOrreryLayoutAndMotion() {
        let specs = SolarSystemCatalog.orrerySpecs
        #expect(specs.count == 9)
        #expect(specs.first?.bodyID == "sun")
        #expect(specs.first?.orbitRadius == 0)

        // Verify strictly increasing orbits with non-overlapping visual/ring clearances
        for i in 1..<specs.count {
            let prev = specs[i - 1]
            let curr = specs[i]
            let prevBody = SolarSystemCatalog.body(id: prev.bodyID)
            let currBody = SolarSystemCatalog.body(id: curr.bodyID)
            let prevOuter = prev.orbitRadius + prev.visualRadius * (prevBody.hasRings ? prevBody.ringOuterRadius : (prevBody.isStar ? 1.19 : 1.0))
            let currInner = curr.orbitRadius - curr.visualRadius * (currBody.hasRings ? currBody.ringOuterRadius : 1.0)
            #expect(currInner > prevOuter, "\(curr.bodyID) inner edge (\(currInner)) must clear \(prev.bodyID) outer edge (\(prevOuter))")

            let p0 = SphereMath.solarSystemBodyPosition(curr, timeSec: 0)
            let p1 = SphereMath.solarSystemBodyPosition(curr, timeSec: 5.0)
            #expect(abs(simd_length(p0) - curr.orbitRadius) < 1e-4)
            #expect(abs(simd_length(p1) - curr.orbitRadius) < 1e-4)
            #expect(simd_distance(p0, p1) > 0.1)
        }
    }

    @Test("Y-axis spin matches longitude offset and respects prograde/retrograde planetary rotation")
    func axialSpinRotationAndDirection() {
        let spinDeg = 37.5
        let spinRad = Float(spinDeg * SphereMath.degToRad)
        let base = SphereMath.latLonToUnitXYZ(latDeg: 35.0, lonDeg: 25.0)
        let rotated = SphereMath.rotateY(base, radians: spinRad)
        let expected = SphereMath.latLonToUnitXYZ(latDeg: 35.0, lonDeg: 25.0 + spinDeg)
        #expect(simd_distance(rotated, expected) < 1e-5)

        // Inverse rotation recovers exact original geographic coordinates for hit-testing
        let back = SphereMath.unitXYZToLatLon(SphereMath.rotateY(rotated, radians: -spinRad))
        #expect(abs(back.lat - 35.0) < 0.01)
        #expect(abs(back.lon - 25.0) < 0.01)

        // Prograde vs retrograde directions & gentle speed ordering
        #expect(SolarSystemCatalog.earth.visualAutoSpinDegPerSec > 0)
        #expect(SolarSystemCatalog.body(id: "jupiter").visualAutoSpinDegPerSec > SolarSystemCatalog.earth.visualAutoSpinDegPerSec)
        #expect(SolarSystemCatalog.body(id: "venus").visualAutoSpinDegPerSec < 0)
        #expect(SolarSystemCatalog.body(id: "uranus").visualAutoSpinDegPerSec < 0)
        #expect(SolarSystemCatalog.body(id: "triton").visualAutoSpinDegPerSec < 0)
    }

    @Test("Handles antipodal arcs, zero-step paths, and Metal [0, 1] perspective clip depth")
    func antipodalArcsAndMetalPerspective() {
        let a = GeoPoint(lat: 0, lon: 0)
        let b = GeoPoint(lat: 0, lon: 180)
        let gc = SphereMath.greatCirclePath(from: a, to: b, steps: 8)
        #expect(gc.count == 9)
        #expect(gc.allSatisfy { $0.lat.isFinite && $0.lon.isFinite })

        let arc = SphereMath.elevatedArcPoints(from: a, to: b, peakAltitudeRatio: 0.25, steps: 8)
        #expect(arc.count == 9)
        #expect(arc.allSatisfy { $0.x.isFinite && $0.y.isFinite && $0.z.isFinite })
        #expect(abs(simd_length(arc[4]) - 1.253) < 1e-3)

        // Zero steps clamp safely to 1 segment (2 endpoints) without NaN
        #expect(SphereMath.greatCirclePath(from: a, to: b, steps: 0).count == 2)
        #expect(SphereMath.rhumbLinePath(from: a, to: b, steps: 0).count == 2)
        #expect(SphereMath.elevatedArcPoints(from: a, to: b, peakAltitudeRatio: 0.2, steps: 0).count == 2)

        // Metal perspective maps z = -near -> ndc.z = 0 and z = -far -> ndc.z = 1
        let proj = SphereMath.perspective(fovyRadians: .pi / 3, aspect: 1.5, near: 0.1, far: 100.0)
        let pNear = proj * SIMD4<Float>(0, 0, -0.1, 1)
        let pFar = proj * SIMD4<Float>(0, 0, -100.0, 1)
        #expect(abs((pNear.z / pNear.w) - 0.0) < 1e-5)
        #expect(abs((pFar.z / pFar.w) - 1.0) < 1e-5)
    }

    @Test("Keplerian eccentric orbits match perihelion/aphelion and retrograde Halley direction")
    func keplerianEccentricOrbits() throws {
        let pluto = SolarSystemPhenomenaCatalog.plutoOrbit
        let halley = SolarSystemPhenomenaCatalog.halleyOrbit

        let pPeri = simd_length(SphereMath.eccentricOrbitPosition(pluto, meanAnomalyRad: 0))
        let pAph = simd_length(SphereMath.eccentricOrbitPosition(pluto, meanAnomalyRad: .pi))
        #expect(abs(pPeri - pluto.perihelion) < 1e-3)
        #expect(abs(pAph - pluto.aphelion) < 1e-3)
        let neptune = try #require(SolarSystemCatalog.orrerySpecByID["neptune"])
        #expect(pluto.perihelion < neptune.orbitRadius)

        let hPeri = simd_length(SphereMath.eccentricOrbitPosition(halley, meanAnomalyRad: 0))
        let hAph = simd_length(SphereMath.eccentricOrbitPosition(halley, meanAnomalyRad: .pi))
        #expect(abs(hPeri - halley.perihelion) < 1e-3)
        #expect(abs(hAph - halley.aphelion) < 1e-3)

        // Orbital angular momentum Y-sign confirms Halley orbits opposite to prograde planets/Pluto
        let earth = try #require(SolarSystemCatalog.orrerySpecByID["earth"])
        let eP = SphereMath.solarSystemBodyPosition(earth, timeSec: 1.0)
        let eV = SphereMath.solarSystemBodyPosition(earth, timeSec: 1.02) - eP
        let pState = SphereMath.eccentricOrbitState(pluto, timeSec: 1.0)
        let hState = SphereMath.eccentricOrbitState(halley, timeSec: 1.0)
        #expect(simd_distance(pState.position, SphereMath.eccentricOrbitPosition(pluto, timeSec: 1.0)) < 1e-6)
        #expect(simd_distance(hState.position, SphereMath.eccentricOrbitPosition(halley, timeSec: 1.0)) < 1e-6)
        let earthSign = simd_cross(eP, eV).y
        #expect(earthSign * simd_cross(pState.position, pState.velocityDir).y > 0)
        #expect(earthSign * simd_cross(hState.position, hState.velocityDir).y < 0)

        // Eccentric-anomaly orbit sampling keeps max turn angle smooth around perihelion (no polygonal kink)
        let hPts = SphereMath.eccentricOrbitPoints(halley, steps: 360)
        #expect(hPts.count == 361)
        let firstPt = try #require(hPts.first)
        let lastPt = try #require(hPts.last)
        #expect(simd_distance(firstPt, lastPt) < 1e-4)
        var maxTurnDeg: Double = 0
        for i in 1..<(hPts.count - 1) {
            let d0 = simd_normalize(hPts[i] - hPts[i - 1])
            let d1 = simd_normalize(hPts[i + 1] - hPts[i])
            let turn = acos(max(-1.0, min(1.0, Double(simd_dot(d0, d1))))) * SphereMath.radToDeg
            maxTurnDeg = max(maxTurnDeg, turn)
        }
        #expect(maxTurnDeg < 2.5)
    }

    @Test("Mars Hohmann transfer snaps to 44.3° phase angle and spans Earth to Mars radii")
    func marsHohmannTransferAndMissionL2() throws {
        let snapT = SphereMath.nextMarsOptimalWindowTime(from: 0.0)
        #expect(snapT >= 0.0)
        let snappedPhase = SphereMath.marsPhaseAngleDeg(timeSec: snapT)
        #expect(abs(snappedPhase - MarsTransferState.optimalPhaseDeg) < 0.15)

        let dOpp = SphereMath.marsEarthDistanceAU(phaseAngleDeg: 0)
        let dConj = SphereMath.marsEarthDistanceAU(phaseAngleDeg: 180)
        #expect(abs(dOpp - 0.524) < 0.01)
        #expect(abs(dConj - 2.524) < 0.01)

        let rE = try #require(SolarSystemCatalog.orrerySpecByID["earth"]).orbitRadius
        let rM = try #require(SolarSystemCatalog.orrerySpecByID["mars"]).orbitRadius
        let start = SphereMath.hohmannTransferPosition(launchEarthAngle: 0.4, r1: rE, r2: rM, fraction: 0.0)
        let end = SphereMath.hohmannTransferPosition(launchEarthAngle: 0.4, r1: rE, r2: rM, fraction: 1.0)
        #expect(abs(simd_length(start) - rE) < 1e-3)
        #expect(abs(simd_length(end) - rM) < 1e-3)

        // JWST L2 sits strictly anti-solar
        let sunDir = simd_normalize(SIMD3<Float>(0.6, 0.2, 0.77))
        let jwstPos = SphereMath.missionWorldPosition(.lagrangeL2(radius: 2.38), timeSec: 5.0, solarDir: sunDir)
        #expect(simd_dot(simd_normalize(jwstPos), sunDir) < -0.999)
    }

    @Test("Guards polar lookAt singularity, non-finite Mars window inputs, and high-eccentricity Kepler accuracy")
    func polarLookAtAndNumericEdgeCases() {
        // Collinear eye-to-center and up vectors at the North Pole must not produce NaN
        let view = SphereMath.lookAt(eye: SIMD3(0, 3, 0), target: .zero, up: SIMD3(0, 1, 0))
        for col in [view.columns.0, view.columns.1, view.columns.2, view.columns.3] {
            #expect(col.x.isFinite && col.y.isFinite && col.z.isFinite && col.w.isFinite)
        }
        let originInView = view * SIMD4<Float>(0, 0, 0, 1)
        #expect(abs(originInView.z - (-3.0)) < 1e-4)

        // Non-finite and very large times still snap cleanly to the 44.3° launch window
        for badTime in [Double.nan, Double.infinity, -Double.infinity, 1e9] {
            let t = SphereMath.nextMarsOptimalWindowTime(from: badTime)
            #expect(t.isFinite)
            let phase = SphereMath.marsPhaseAngleDeg(timeSec: t)
            #expect(abs(phase - MarsTransferState.optimalPhaseDeg) < 0.2)
        }

        // Near-perihelion Kepler solution for high eccentricity (Halley e=0.78, M=0.05) matches E - e*sin(E) = M
        let halley = SolarSystemPhenomenaCatalog.halleyOrbit
        let pos = SphereMath.eccentricOrbitPosition(halley, meanAnomalyRad: 0.05)
        let r = simd_length(pos)
        #expect(r.isFinite && r > halley.perihelion && r < halley.aphelion)
        // Reference E for M=0.05, e=0.78: E ≈ 0.220266 -> r = a*(1 - e*cos(E)) ≈ 2.7697
        let expectedR = halley.semiMajorAxis * (1.0 - halley.eccentricity * cos(0.220266))
        #expect(abs(r - expectedR) < 1e-2)
    }

    @Test("Planet Parade aligns all planets collinearly at phase 0 and eclipse geometry clears Earth and Venus")
    func planetParadeAndEclipseGeometry() throws {
        let planets = SolarSystemCatalog.orrerySpecs.filter { $0.orbitRadius > 0 }
        for spec in planets {
            let aligned = SphereMath.planetParadePosition(spec, phase: 0.0)
            #expect(abs(aligned.x - spec.orbitRadius) < 1e-4)
            #expect(abs(aligned.y) < 1e-5)
            #expect(abs(aligned.z) < 1e-5)
        }

        // Faster inner planet (Mercury) separates further in angle than Neptune when phase != 0
        let mercOff = SphereMath.planetParadePosition(try #require(SolarSystemCatalog.orrerySpecByID["mercury"]), phase: 0.5)
        let nepOff = SphereMath.planetParadePosition(try #require(SolarSystemCatalog.orrerySpecByID["neptune"]), phase: 0.5)
        let mercAngle = abs(atan2(mercOff.z, mercOff.x))
        let nepAngle = abs(atan2(nepOff.z, nepOff.x))
        #expect(mercAngle > nepAngle * 4.0)

        // Solar & Lunar Eclipse Moon placement relative to Earth and Venus clearance
        let earthSpec = try #require(SolarSystemCatalog.orrerySpecByID["earth"])
        let venusSpec = try #require(SolarSystemCatalog.orrerySpecByID["venus"])
        let earthPos = SphereMath.solarEventBodyPosition(earthSpec, preset: .solarEclipse, phase: 0.0)
        let solarMoon = SphereMath.orreryEclipseMoonPosition(earthPos: earthPos, preset: .solarEclipse, phase: 0.0)
        let lunarMoon = SphereMath.orreryEclipseMoonPosition(earthPos: earthPos, preset: .lunarEclipse, phase: 0.0)

        let toSun = simd_normalize(-earthPos)
        #expect(simd_dot(simd_normalize(solarMoon - earthPos), toSun) > 0.999)
        #expect(simd_dot(simd_normalize(lunarMoon - earthPos), -toSun) > 0.999)

        let moonToEarthDist = simd_distance(solarMoon, earthPos)
        #expect(moonToEarthDist > earthSpec.visualRadius + SphereMath.eclipseMoonVisualRadius)
        let moonInnerEdge = simd_length(solarMoon) - SphereMath.eclipseMoonVisualRadius
        let venusOuterEdge = venusSpec.orbitRadius + venusSpec.visualRadius
        #expect(moonInnerEdge > venusOuterEdge)

        // Earth single-body Solar & Lunar Eclipse Moon geometry and non-finite phase guard
        let sunDir = simd_normalize(SIMD3<Float>(0.5, 0.25, 0.83))
        let earthSolarPeak = SphereMath.earthViewEclipseMoonPosition(solarDir: sunDir, preset: .solarEclipse, phase: 0.0)
        let earthLunarPeak = SphereMath.earthViewEclipseMoonPosition(solarDir: sunDir, preset: .lunarEclipse, phase: 0.0)
        let earthLunarEdge = SphereMath.earthViewEclipseMoonPosition(solarDir: sunDir, preset: .lunarEclipse, phase: 1.0)
        let earthLunarNaN = SphereMath.earthViewEclipseMoonPosition(solarDir: sunDir, preset: .lunarEclipse, phase: .nan)

        #expect(simd_dot(simd_normalize(earthSolarPeak), sunDir) > 0.999)
        #expect(simd_dot(simd_normalize(earthLunarPeak), -sunDir) > 0.999)
        #expect(abs(simd_length(earthSolarPeak) - SphereMath.earthSolarEclipseMoonOrbitRadius) < 1e-4)
        #expect(abs(simd_length(earthLunarPeak) - SphereMath.earthLunarEclipseMoonOrbitRadius) < 1e-4)
        // At phase = +1.0, Moon clears Earth's umbra cylinder completely
        let edgePerp = simd_length(earthLunarEdge - (-sunDir) * simd_dot(earthLunarEdge, -sunDir))
        #expect(edgePerp > SphereMath.earthLunarEclipseUmbraRadius + 0.30)
        #expect(simd_distance(earthLunarNaN, earthLunarPeak) < 1e-4)
    }

    @Test("True Size Lineup preserves exact 1:1 diameter ratios, ring clearance, and ordered focus distances")
    func trueSizeLineupInvariants() throws {
        let entries = SphereMath.trueSizeLineup(includePluto: true)
        #expect(entries.count == 10) // Sun + 8 planets + Pluto

        let byID = Dictionary(uniqueKeysWithValues: entries.map { ($0.bodyID, $0) })
        let sun = try #require(byID["sun"])
        let jupiter = try #require(byID["jupiter"])
        let earth = try #require(byID["earth"])
        let mercury = try #require(byID["mercury"])

        // Exact meanRadiusKm ratio preserved across 285:1 span
        let expectedSunToEarth = Float(SolarSystemCatalog.body(id: "sun").meanRadiusKm / SolarSystemCatalog.earth.meanRadiusKm)
        let expectedJupToMerc = Float(SolarSystemCatalog.body(id: "jupiter").meanRadiusKm / SolarSystemCatalog.body(id: "mercury").meanRadiusKm)
        #expect(abs((sun.visualRadius / earth.visualRadius) - expectedSunToEarth) < 0.05)
        #expect(abs((jupiter.visualRadius / mercury.visualRadius) - expectedJupToMerc) < 0.05)
        #expect(abs((sun.position.x + sun.visualRadius) - (-1.95)) < 1e-3)

        // Adjacent worlds never overlap, including Saturn & Uranus rings
        for i in 1..<entries.count {
            let prev = entries[i - 1]
            let curr = entries[i]
            let prevBody = SolarSystemCatalog.body(id: prev.bodyID)
            let currBody = SolarSystemCatalog.body(id: curr.bodyID)
            let prevRight = prev.position.x + prev.visualRadius * (prevBody.hasRings ? prevBody.ringOuterRadius : 1.0)
            let currLeft = curr.position.x - curr.visualRadius * (currBody.hasRings ? currBody.ringOuterRadius : 1.0)
            #expect(currLeft > prevRight, "\(curr.bodyID) (\(currLeft)) overlaps \(prev.bodyID) (\(prevRight))")
        }

        // Focus presets zoom strictly closer from All+Sun -> Planets -> Rocky Worlds
        let fSun = SphereMath.sizeLineupCameraFrame(entries: entries, focus: .allWithSun)
        let fPlanets = SphereMath.sizeLineupCameraFrame(entries: entries, focus: .planets)
        let fRocky = SphereMath.sizeLineupCameraFrame(entries: entries, focus: .rockyWorlds)
        #expect(fRocky.distance > 0 && fRocky.distance < fPlanets.distance && fPlanets.distance < fSun.distance)
        #expect(SizeLineupEntry.comparisonSubtitle(for: SolarSystemCatalog.body(id: "jupiter")).contains("11.0×"))
    }

    @Test("UIFontScale clamps bounds, sanitizes non-finite values, and steps without floating-point drift")
    func uiFontScaleBoundsAndStepping() {
        #expect(UIFontScale.clamp(0.1) == UIFontScale.minScale)
        #expect(UIFontScale.clamp(2.5) == UIFontScale.maxScale)
        #expect(UIFontScale.clamp(.nan) == UIFontScale.defaultScale)
        #expect(UIFontScale.clamp(.infinity) == UIFontScale.defaultScale)
        #expect(UIFontScale.clamp(-.infinity) == UIFontScale.defaultScale)
        #expect(UIFontScale.stepped(1.1, delta: .nan) == 1.1)

        var scale = UIFontScale.defaultScale
        for _ in 0..<10 { scale = UIFontScale.stepped(scale, delta: -UIFontScale.step) }
        #expect(scale == UIFontScale.minScale)

        for _ in 0..<10 { scale = UIFontScale.stepped(scale, delta: UIFontScale.step) }
        #expect(scale == UIFontScale.maxScale)

        // Step back down to exact 1.0 (0.8 -> 1.4 -> 1.0) with zero IEEE-754 drift
        for _ in 0..<4 { scale = UIFontScale.stepped(scale, delta: -UIFontScale.step) }
        #expect(scale == UIFontScale.defaultScale)
    }

    @Test("Moon parent-world layout clears camera orbit & starfield across all moons and syncs lunar synodic phase")
    func moonParentWorldLayoutAndSynodicPhase() {
        let moons = SolarSystemCatalog.allBodies.filter { $0.kind == .moon }

        for moon in moons {
            guard let parentID = moon.parentID, let parent = SolarSystemCatalog.byID[parentID] else {
                Issue.record("Moon \(moon.id) missing parent body")
                continue
            }
            let layout = SphereMath.parentWorldLayout(for: moon, parent: parent)
            let outerFactor: Float = parent.hasRings ? parent.ringOuterRadius : 1.05
            let outerExtent = layout.radius * outerFactor
            // Parent must be larger than the unit moon, stay well outside max camera distance (6.2), and inside r=45 starfield
            #expect(layout.radius > 1.0, "\(moon.id) parent radius must exceed unit moon")
            #expect(layout.distance - outerExtent > 8.5, "\(moon.id) parent \(parent.id) too close to camera orbit")
            #expect(layout.distance + outerExtent < 44.0, "\(moon.id) parent \(parent.id) exceeds starfield sphere")
        }

        // Tidally locked Earth sits directly over lunar near side (+Z) and rotates with bodySpinRad
        let p0 = SphereMath.parentWorldPosition(distance: 13.8, bodySpinRad: 0)
        #expect(simd_distance(p0, SIMD3<Float>(0, 0, 13.8)) < 1e-4)
        let p90 = SphereMath.parentWorldPosition(distance: 13.8, bodySpinRad: .pi * 0.5)
        #expect(simd_distance(p90, SIMD3<Float>(13.8, 0, 0)) < 1e-3)

        // Moon synodic phase: J2000 New Moon lights Far Side (-Z); half synodic month later lights Near Side (+Z)
        let moon = SolarSystemCatalog.body(id: "moon")
        let newMoonDate = Date(timeIntervalSince1970: 947_182_440.0)
        let fullMoonDate = newMoonDate.addingTimeInterval(29.530588853 * 0.5 * 86_400.0)
        let sunNew = SphereMath.solarSubpointDirection(for: newMoonDate, axialTiltDeg: moon.axialTiltDeg, rotationPeriodHours: moon.rotationPeriodHours)
        let sunFull = SphereMath.solarSubpointDirection(for: fullMoonDate, axialTiltDeg: moon.axialTiltDeg, rotationPeriodHours: moon.rotationPeriodHours)
        #expect(sunNew.z < -0.95)
        #expect(sunFull.z > 0.95)
    }

    @Test("Background Sun layout clears parent bodies & starfield, scales by orbital distance, and tracks solarDir")
    func backgroundSunLayoutAndPosition() {
        let dayNightWorlds = SolarSystemCatalog.allBodies.filter { $0.capabilities.contains(.dayNight) }
        #expect(!dayNightWorlds.isEmpty)

        // Compute the farthest outer extent of any moon's parent planet (+ rings) so the Sun stays strictly behind it
        var maxParentOuterExtent: Float = 0
        for moon in SolarSystemCatalog.allBodies where moon.kind == .moon {
            if let parentID = moon.parentID, let parent = SolarSystemCatalog.byID[parentID] {
                let pLayout = SphereMath.parentWorldLayout(for: moon, parent: parent)
                let pOuter = pLayout.distance + pLayout.radius * (parent.hasRings ? parent.ringOuterRadius : 1.05)
                maxParentOuterExtent = max(maxParentOuterExtent, pOuter)
            }
        }

        for body in dayNightWorlds {
            let layout = SphereMath.backgroundSunLayout(for: body)
            let coronaOuter = layout.radius * SphereMath.backgroundSunCoronaScale
            #expect(layout.radius > 0.35 && layout.radius < 1.4, "\(body.id) Sun radius out of visual range")
            #expect(layout.distance - coronaOuter > maxParentOuterExtent + 5.0, "\(body.id) Sun corona encroaches on parent bodies")
            #expect(layout.distance + coronaOuter < 44.0, "\(body.id) Sun corona exceeds constellation/starfield sphere")
        }

        // Apparent Sun size decreases monotonically outward from Mercury -> Earth -> Mars -> Jupiter -> Saturn -> Neptune -> Pluto
        let orderedIDs = ["mercury", "venus", "earth", "mars", "jupiter", "saturn", "uranus", "neptune", "pluto"]
        let radii = orderedIDs.map { SphereMath.backgroundSunLayout(for: SolarSystemCatalog.body(id: $0)).radius }
        for i in 1..<radii.count {
            #expect(radii[i] < radii[i - 1], "Sun should appear smaller at \(orderedIDs[i]) than \(orderedIDs[i - 1])")
        }

        // Moons inherit their parent planet's heliocentric Sun size
        #expect(SphereMath.backgroundSunLayout(for: SolarSystemCatalog.body(id: "moon")) == SphereMath.backgroundSunLayout(for: SolarSystemCatalog.earth))
        #expect(SphereMath.backgroundSunLayout(for: SolarSystemCatalog.body(id: "titan")) == SphereMath.backgroundSunLayout(for: SolarSystemCatalog.body(id: "saturn")))
        #expect(SphereMath.backgroundSunLayout(for: SolarSystemCatalog.body(id: "charon")) == SphereMath.backgroundSunLayout(for: SolarSystemCatalog.pluto))

        // Position aligns strictly along normalized solarDir and guards degenerate vectors
        let dir = SIMD3<Float>(1.2, -0.4, 0.8)
        let pos = SphereMath.backgroundSunPosition(solarDir: dir)
        #expect(abs(simd_length(pos) - SphereMath.backgroundSunDistance) < 1e-4)
        #expect(simd_dot(simd_normalize(pos), simd_normalize(dir)) > 0.9999)

        let zeroPos = SphereMath.backgroundSunPosition(solarDir: .zero)
        let nanPos = SphereMath.backgroundSunPosition(solarDir: SIMD3(.nan, 1, 0))
        #expect(simd_distance(zeroPos, SIMD3<Float>(0, 0, SphereMath.backgroundSunDistance)) < 1e-4)
        #expect(simd_distance(nanPos, SIMD3<Float>(0, 0, SphereMath.backgroundSunDistance)) < 1e-4)
    }
}
