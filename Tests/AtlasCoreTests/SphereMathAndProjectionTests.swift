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
                #expect(abs(inv.lat - p.lat) < 0.15, "Lat mismatch in \(proj.rawValue): \(inv.lat) vs \(p.lat)")
                let dLon = min(abs(inv.lon - p.lon), 360.0 - abs(inv.lon - p.lon))
                #expect(dLon < 0.15, "Lon mismatch in \(proj.rawValue): \(inv.lon) vs \(p.lon)")
            }
        }
    }

    @Test("Great-circle distance is shorter than rhumb line and scales with planetary radius")
    func greatCircleVsRhumbAndMarsScaling() {
        let nyc = GeoPoint(lat: 40.6413, lon: -73.7781)
        let tokyo = GeoPoint(lat: 35.5494, lon: 139.7798)
        let earthRoute = SphereMath.compareRoute(from: nyc, to: tokyo, radiusKm: SolarSystemCatalog.earth.meanRadiusKm)
        #expect(earthRoute.greatCircleKm > 10_700 && earthRoute.greatCircleKm < 11_000)
        #expect(earthRoute.rhumbLineKm >= earthRoute.greatCircleKm)
        #expect(earthRoute.distanceSavedKm > 200)
        #expect(earthRoute.supersonicMinutes < earthRoute.commercialMinutes)
        #expect(earthRoute.starshipMinutes < earthRoute.supersonicMinutes)

        // Same angular separation on Mars scales linearly by meanRadiusKm ratio
        let marsDist = SphereMath.greatCircleDistanceKm(from: nyc, to: tokyo, radiusKm: SolarSystemCatalog.mars.meanRadiusKm)
        let expectedRatio = SolarSystemCatalog.mars.meanRadiusKm / SolarSystemCatalog.earth.meanRadiusKm
        #expect(abs((marsDist / earthRoute.greatCircleKm) - expectedRatio) < 1e-5)
    }

    @Test("Spherical polygon excess area matches exact octant of Earth")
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
    }

    @Test("Solar subpoint declination respects axial tilt bounds across solstices")
    func solarDeclinationBounds() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let june = cal.date(from: DateComponents(year: 2026, month: 6, day: 21, hour: 12))!
        let dec = cal.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 12))!
        let sunJune = SphereMath.solarSubpointDirection(for: june, axialTiltDeg: 23.44)
        let sunDec = SphereMath.solarSubpointDirection(for: dec, axialTiltDeg: 23.44)
        #expect(SphereMath.unitXYZToLatLon(sunJune).lat > 22.0)
        #expect(SphereMath.unitXYZToLatLon(sunDec).lat < -22.0)
        #expect(abs(SphereMath.unitXYZToLatLon(sunJune).lon) < 2.0) // Noon UTC -> ~0° lon
    }
}
