import Foundation
import simd

public enum SphereMath {
    public static let degToRad = Double.pi / 180.0
    public static let radToDeg = 180.0 / Double.pi

    /// Converts geographic (latDeg, lonDeg) to right-handed unit sphere XYZ.
    /// Coordinate convention: +Y is North Pole, +Z is Prime Meridian (0° lon), +X is 90°E.
    public static func latLonToUnitXYZ(latDeg: Double, lonDeg: Double) -> SIMD3<Float> {
        let lat = latDeg * degToRad
        let lon = lonDeg * degToRad
        let cosLat = cos(lat)
        return SIMD3<Float>(
            Float(cosLat * sin(lon)),
            Float(sin(lat)),
            Float(cosLat * cos(lon))
        )
    }

    public static func unitXYZToLatLon(_ v: SIMD3<Float>) -> GeoPoint {
        let n = simd_normalize(v)
        let lat = asin(max(-1.0, min(1.0, Double(n.y)))) * radToDeg
        let lon = atan2(Double(n.x), Double(n.z)) * radToDeg
        return GeoPoint(lat: lat, lon: lon)
    }

    /// Rotates a vector around the polar +Y axis by `radians` (matches adding longitude in `latLonToUnitXYZ`).
    public static func rotateY(_ v: SIMD3<Float>, radians: Float) -> SIMD3<Float> {
        guard abs(radians) > 1e-6 else { return v }
        let c = cos(radians)
        let s = sin(radians)
        return SIMD3<Float>(v.x * c + v.z * s, v.y, -v.x * s + v.z * c)
    }

    /// Maps (latDeg, lonDeg) to standard EPSG:4326 equirectangular UV (u=0 at -180°, v=0 at +90°N).
    public static func latLonToUV(latDeg: Double, lonDeg: Double) -> SIMD2<Float> {
        let u = Float((lonDeg + 180.0) / 360.0)
        let v = Float((90.0 - latDeg) / 180.0)
        return SIMD2<Float>(u, v)
    }

    /// Converts celestial equatorial (RA deg, Dec deg) to unit sphere XYZ.
    public static func raDecToUnitXYZ(raDeg: Double, decDeg: Double) -> SIMD3<Float> {
        let ra = raDeg * degToRad
        let dec = decDeg * degToRad
        let cosDec = cos(dec)
        return SIMD3<Float>(
            Float(cosDec * sin(ra)),
            Float(sin(dec)),
            Float(cosDec * cos(ra))
        )
    }

    /// Computes unit direction toward the Sun in body-fixed coordinates for a given UTC date and axial tilt.
    public static func solarSubpointDirection(for date: Date, axialTiltDeg: Double = 23.44, rotationPeriodHours: Double = 23.9344696) -> SIMD3<Float> {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let comps = cal.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let dayOfYear = Double(cal.ordinality(of: .day, in: .year, for: date) ?? 1)
        let declinationDeg = -axialTiltDeg * cos(2.0 * .pi * (dayOfYear + 10.0) / 365.2422)
        let utcHours = Double(comps.hour ?? 12) + Double(comps.minute ?? 0) / 60.0 + Double(comps.second ?? 0) / 3600.0

        // For Earth (24h solar day): subsolar longitude is 180° at 00:00 UTC, 0° at 12:00 UTC, -90° at 18:00 UTC
        let effectivePeriod = abs(rotationPeriodHours) < 1.0 ? 24.0 : rotationPeriodHours
        let subsolarLonDeg: Double
        if abs(abs(effectivePeriod) - 23.934) < 0.2 {
            subsolarLonDeg = (12.0 - utcHours) * 15.0
        } else {
            // Normalize elapsed UTC hours against the body's sidereal rotation period
            let hoursSinceEpoch = date.timeIntervalSince1970 / 3600.0
            let phase = (hoursSinceEpoch / effectivePeriod).truncatingRemainder(dividingBy: 1.0)
            subsolarLonDeg = -phase * 360.0
        }
        return latLonToUnitXYZ(latDeg: declinationDeg, lonDeg: subsolarLonDeg)
    }

    /// Nearest non-negative distance along a ray to a sphere at `center`, or nil if missed.
    public static func raySphereDistance(
        rayOrigin: SIMD3<Float>,
        rayDirection: SIMD3<Float>,
        center: SIMD3<Float> = .zero,
        radius: Float = 1.0
    ) -> Float? {
        let dir = simd_normalize(rayDirection)
        let oc = rayOrigin - center
        let b = simd_dot(oc, dir)
        let c = simd_dot(oc, oc) - radius * radius
        let disc = b * b - c
        guard disc >= 0 else { return nil }
        let t = -b - sqrt(disc)
        return t >= 0 ? t : nil
    }

    /// Ray-sphere intersection returning the nearest hit point in front of rayOrigin.
    public static func raySphereIntersection(rayOrigin: SIMD3<Float>, rayDirection: SIMD3<Float>, radius: Float = 1.0) -> SIMD3<Float>? {
        let dir = simd_normalize(rayDirection)
        guard let t = raySphereDistance(rayOrigin: rayOrigin, rayDirection: dir, center: .zero, radius: radius) else {
            return nil
        }
        return rayOrigin + dir * t
    }

    /// Returns true when the unit planet sphere at the origin blocks the line of sight from `cameraEye` to `point`.
    public static func isOccludedByUnitSphere(point: SIMD3<Float>, from cameraEye: SIMD3<Float>, sphereRadius: Float = 1.0) -> Bool {
        let toPoint = point - cameraEye
        let dist = simd_length(toPoint)
        guard dist > 1e-5 else { return false }
        guard let tHit = raySphereDistance(rayOrigin: cameraEye, rayDirection: toPoint / dist, center: .zero, radius: sphereRadius) else {
            return false
        }
        return tHit < dist
    }

    /// Shortest angular distance (radians) between a unit ray direction and a great-circle arc segment.
    public static func angularDistanceFromRay(_ rayDir: SIMD3<Float>, toSegmentA a: SIMD3<Float>, b: SIMD3<Float>) -> Float {
        let r = simd_normalize(rayDir)
        let va = simd_normalize(a)
        let vb = simd_normalize(b)
        let ab = vb - va
        let lenSq = simd_length_squared(ab)
        if lenSq < 1e-8 {
            return acos(max(-1.0, min(1.0, simd_dot(r, va))))
        }
        // Project ray onto segment chord, clamp, then normalize onto sphere
        let t = max(0.0, min(1.0, simd_dot(r - va, ab) / lenSq))
        let closest = simd_normalize(va + ab * t)
        return acos(max(-1.0, min(1.0, simd_dot(r, closest))))
    }

    // MARK: - Radius-Generic Geodesy

    /// Great-circle (Haversine) distance in kilometers on a sphere of given radius.
    public static func greatCircleDistanceKm(from a: GeoPoint, to b: GeoPoint, radiusKm: Double) -> Double {
        let lat1 = a.lat * degToRad
        let lat2 = b.lat * degToRad
        let dLat = (b.lat - a.lat) * degToRad
        let dLon = (b.lon - a.lon) * degToRad
        let h = sin(dLat * 0.5) * sin(dLat * 0.5)
            + cos(lat1) * cos(lat2) * sin(dLon * 0.5) * sin(dLon * 0.5)
        return 2.0 * radiusKm * asin(min(1.0, sqrt(h)))
    }

    /// Initial forward azimuth (0° = North, 90° = East) along great-circle path.
    public static func initialBearingDeg(from a: GeoPoint, to b: GeoPoint) -> Double {
        let lat1 = a.lat * degToRad
        let lat2 = b.lat * degToRad
        let dLon = (b.lon - a.lon) * degToRad
        let y = sin(dLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon)
        let brng = atan2(y, x) * radToDeg
        return (brng + 360.0).truncatingRemainder(dividingBy: 360.0)
    }

    private static func slerpUnitDirection(from v0: SIMD3<Float>, to v1: SIMD3<Float>, t: Double, omega: Double) -> SIMD3<Float> {
        if omega < 1e-6 { return v0 }
        if omega > .pi - 1e-4 {
            let ref: SIMD3<Float> = abs(v0.y) < 0.9 ? SIMD3(0, 1, 0) : SIMD3(1, 0, 0)
            let ortho = simd_normalize(simd_cross(v0, ref))
            let angle = Float(t * omega)
            return simd_normalize(v0 * cos(angle) + ortho * sin(angle))
        }
        let sinOmega = sin(omega)
        let w0 = Float(sin((1.0 - t) * omega) / sinOmega)
        let w1 = Float(sin(t * omega) / sinOmega)
        return simd_normalize(v0 * w0 + v1 * w1)
    }

    /// Spherical linear interpolation waypoints along the shortest great-circle path.
    public static func greatCirclePath(from a: GeoPoint, to b: GeoPoint, steps: Int = 64) -> [GeoPoint] {
        let count = max(1, steps)
        let v0 = latLonToUnitXYZ(latDeg: a.lat, lonDeg: a.lon)
        let v1 = latLonToUnitXYZ(latDeg: b.lat, lonDeg: b.lon)
        let dot = max(-1.0, min(1.0, Double(simd_dot(v0, v1))))
        let omega = acos(dot)
        guard omega > 1e-6 else { return [a, b] }
        return (0...count).map { i in
            let t = Double(i) / Double(count)
            return unitXYZToLatLon(slerpUnitDirection(from: v0, to: v1, t: t, omega: omega))
        }
    }

    /// Constant-compass-bearing rhumb line (loxodrome) distance and bearing (straight on Mercator).
    public static func rhumbLine(from a: GeoPoint, to b: GeoPoint, radiusKm: Double) -> (distanceKm: Double, bearingDeg: Double) {
        let maxLat = 85.0
        let lat1 = max(-maxLat, min(maxLat, a.lat)) * degToRad
        let lat2 = max(-maxLat, min(maxLat, b.lat)) * degToRad
        let dLat = lat2 - lat1
        var dLon = (b.lon - a.lon) * degToRad
        if abs(dLon) > .pi { dLon = dLon > 0 ? -(2.0 * .pi - dLon) : (2.0 * .pi + dLon) }

        let dPsi = log(tan(.pi / 4.0 + lat2 / 2.0) / tan(.pi / 4.0 + lat1 / 2.0))
        let q = abs(dPsi) > 1e-10 ? dLat / dPsi : cos(lat1)
        let dist = sqrt(dLat * dLat + q * q * dLon * dLon) * radiusKm
        let brng = (atan2(dLon, dPsi) * radToDeg + 360.0).truncatingRemainder(dividingBy: 360.0)
        return (dist, brng)
    }

    /// Waypoints along a constant-bearing rhumb line (linear in Mercator space).
    public static func rhumbLinePath(from a: GeoPoint, to b: GeoPoint, steps: Int = 64) -> [GeoPoint] {
        let count = max(1, steps)
        let maxLat = 85.0
        let psi1 = log(tan(.pi / 4.0 + max(-maxLat, min(maxLat, a.lat)) * degToRad / 2.0))
        let psi2 = log(tan(.pi / 4.0 + max(-maxLat, min(maxLat, b.lat)) * degToRad / 2.0))
        var dLon = b.lon - a.lon
        if dLon > 180 { dLon -= 360 }
        if dLon < -180 { dLon += 360 }
        return (0...count).map { i in
            let t = Double(i) / Double(count)
            let psi = psi1 + (psi2 - psi1) * t
            let lat = (2.0 * atan(exp(psi)) - .pi / 2.0) * radToDeg
            let lon = a.lon + dLon * t
            return GeoPoint(lat: lat, lon: lon)
        }
    }

    /// Compares great-circle vs. rhumb line distances and estimates commercial, supersonic, & suborbital flight times.
    public static func compareRoute(
        from start: GeoPoint,
        to end: GeoPoint,
        radiusKm: Double = 6_371.0088,
        departureUTC: Double = 0,
        arrivalUTC: Double = 0
    ) -> RouteComparison {
        let gcKm = greatCircleDistanceKm(from: start, to: end, radiusKm: radiusKm)
        let initBrng = initialBearingDeg(from: start, to: end)
        let rhumb = rhumbLine(from: start, to: end, radiusKm: radiusKm)

        // Prevailing mid-latitude westerly jet-stream wind effect on Earth
        var dLon = end.lon - start.lon
        if dLon > 180 { dLon -= 360 }
        if dLon < -180 { dLon += 360 }
        let isEastbound = dLon >= 0
        let midLat = abs((start.lat + end.lat) * 0.5)
        let inJetBand = midLat >= 22.0 && midLat <= 64.0
        let groundSpeedKmh: Double
        let windNote: String
        if inJetBand && abs(dLon) > 15.0 {
            groundSpeedKmh = isEastbound ? 935.0 : 815.0
            windNote = isEastbound ? "Tailwind boost (jet stream)" : "Headwind drag (jet stream)"
        } else {
            groundSpeedKmh = 880.0
            windNote = "Calm average winds"
        }

        let commercialMin = gcKm < 1 ? 0 : Int((gcKm / groundSpeedKmh * 60.0 + 35.0).rounded())
        let supersonicMin = gcKm < 1 ? 0 : Int((gcKm / 2_150.0 * 60.0 + 25.0).rounded())
        // Suborbital ballistic Starship point-to-point scales gently from ~18 to ~42 min worldwide
        let starshipMin = gcKm < 1 ? 0 : Int((18.0 + min(1.0, gcKm / 20_000.0) * 24.0).rounded())

        return RouteComparison(
            start: start, end: end,
            greatCircleKm: gcKm, rhumbLineKm: rhumb.distanceKm,
            initialBearingDeg: initBrng, rhumbBearingDeg: rhumb.bearingDeg,
            commercialMinutes: commercialMin,
            supersonicMinutes: supersonicMin,
            starshipMinutes: starshipMin,
            isEastbound: isEastbound,
            windNote: windNote,
            departureUTCOffsetHours: departureUTC,
            arrivalUTCOffsetHours: arrivalUTC,
            geodesicPoints: greatCirclePath(from: start, to: end, steps: 64),
            rhumbPoints: rhumbLinePath(from: start, to: end, steps: 64)
        )
    }

    /// Computes spherical polygon area in km² using signed trapezoidal/excess integration on a sphere of radiusKm.
    public static func sphericalPolygonAreaKm2(_ points: [GeoPoint], radiusKm: Double) -> Double {
        guard points.count >= 3 else { return 0 }
        // Exact Chamberlain-Duquette / spherical excess sum formula
        var total = 0.0
        let n = points.count
        for i in 0..<n {
            let p1 = points[i]
            let p2 = points[(i + 1) % n]
            let lon1 = p1.lon * degToRad
            let lon2 = p2.lon * degToRad
            var dLon = lon2 - lon1
            if dLon > .pi { dLon -= 2.0 * .pi }
            if dLon < -.pi { dLon += 2.0 * .pi }
            let lat1 = p1.lat * degToRad
            let lat2 = p2.lat * degToRad
            total += dLon * (sin(lat1) + sin(lat2))
        }
        return abs(total) * 0.5 * radiusKm * radiusKm
    }

    /// Generates an elevated 3D orbital/ballistic arc for SpaceX trajectories.
    public static func elevatedArcPoints(from a: GeoPoint, to b: GeoPoint, peakAltitudeRatio: Float, steps: Int = 64) -> [SIMD3<Float>] {
        let count = max(1, steps)
        let v0 = latLonToUnitXYZ(latDeg: a.lat, lonDeg: a.lon)
        let v1 = latLonToUnitXYZ(latDeg: b.lat, lonDeg: b.lon)
        let dot = max(-1.0, min(1.0, Double(simd_dot(v0, v1))))
        let omega = acos(dot)
        return (0...count).map { i in
            let t = Double(i) / Double(count)
            let dir = slerpUnitDirection(from: v0, to: v1, t: t, omega: omega)
            let alt = sin(t * .pi) * Double(peakAltitudeRatio)
            return dir * Float(1.003 + alt)
        }
    }

    /// Generates a closed circular inclined orbital ring (e.g. ISS 51.6°, Hubble 28.5°).
    public static func inclinedOrbitRing(inclinationDeg: Double, altitudeRatio: Float, eccentricity: Float = 0, ascendingNodeDeg: Double = 25, steps: Int = 96) -> [SIMD3<Float>] {
        let inc = Float(inclinationDeg * degToRad)
        let node = Float(ascendingNodeDeg * degToRad)
        return (0...steps).map { i in
            let theta = Float(i) / Float(steps) * Float.pi * 2.0
            let r = altitudeRatio * (1.0 - eccentricity * eccentricity) / max(0.3, 1.0 + eccentricity * cos(theta))
            // Point in orbital plane
            let xOrb = r * cos(theta)
            let zOrb = r * sin(theta)
            // Tilt by inclination around X axis
            let y1 = zOrb * sin(inc)
            let z1 = zOrb * cos(inc)
            // Rotate ascending node around Y axis
            let x2 = xOrb * cos(node) + z1 * sin(node)
            let z2 = -xOrb * sin(node) + z1 * cos(node)
            return SIMD3<Float>(x2, y1, z2)
        }
    }

    /// World position of an orbiting moon at elapsed animation time `timeSec`.
    public static func moonWorldPosition(_ moon: PlanetaryBody, timeSec: Double) -> SIMD3<Float> {
        let phase = moon.visualInitialPhaseRad + Float(timeSec) * moon.visualOrbitSpeed
        let inc = moon.visualOrbitInclinationDeg * Float(degToRad)
        let r = moon.visualOrbitRadius
        let x = r * cos(phase)
        let z0 = r * sin(phase)
        let y = z0 * sin(inc)
        let z = z0 * cos(inc)
        return SIMD3<Float>(x, y, z)
    }

    /// World position of a primary body in the Solar System overview at animation time `timeSec`.
    public static func solarSystemBodyPosition(_ spec: SolarSystemOrbitSpec, timeSec: Double) -> SIMD3<Float> {
        guard spec.orbitRadius > 0 else { return .zero }
        let phase = spec.initialPhaseRad + Float(timeSec) * spec.angularSpeed
        let inc = spec.inclinationDeg * Float(degToRad)
        let r = spec.orbitRadius
        let x = r * cos(phase)
        let z0 = r * sin(phase)
        return SIMD3<Float>(x, z0 * sin(inc), z0 * cos(inc))
    }

    /// Standard look-at and perspective matrix helpers (no SceneKit dependency).
    public static func perspective(fovyRadians: Float, aspect: Float, near: Float, far: Float) -> simd_float4x4 {
        let yScale = 1.0 / tan(fovyRadians * 0.5)
        let xScale = yScale / max(0.01, aspect)
        let zRange = far - near
        return simd_float4x4(
            SIMD4<Float>(xScale, 0, 0, 0),
            SIMD4<Float>(0, yScale, 0, 0),
            SIMD4<Float>(0, 0, -(far + near) / zRange, -1),
            SIMD4<Float>(0, 0, -(2 * far * near) / zRange, 0)
        )
    }

    public static func lookAt(eye: SIMD3<Float>, target: SIMD3<Float> = .zero, up: SIMD3<Float> = SIMD3(0, 1, 0)) -> simd_float4x4 {
        let z = simd_normalize(eye - target)
        let x = simd_normalize(simd_cross(up, z))
        let y = simd_cross(z, x)
        return simd_float4x4(
            SIMD4<Float>(x.x, y.x, z.x, 0),
            SIMD4<Float>(x.y, y.y, z.y, 0),
            SIMD4<Float>(x.z, y.z, z.z, 0),
            SIMD4<Float>(-simd_dot(x, eye), -simd_dot(y, eye), -simd_dot(z, eye), 1)
        )
    }
}
