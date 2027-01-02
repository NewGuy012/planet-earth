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
        guard v.x.isFinite, v.y.isFinite, v.z.isFinite, simd_length_squared(v) > 1e-12 else {
            return GeoPoint(lat: 0, lon: 0)
        }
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

    /// Converts celestial equatorial (RA deg, Dec deg) to unit sphere XYZ.
    public static func raDecToUnitXYZ(raDeg: Double, decDeg: Double) -> SIMD3<Float> {
        latLonToUnitXYZ(latDeg: decDeg, lonDeg: raDeg)
    }

    /// Computes day-of-year (1...366) and UTC fractional hour from Unix epoch seconds without ICU Calendar overhead.
    static func utcDayAndHour(for date: Date) -> (dayOfYear: Double, utcHours: Double) {
        let t = date.timeIntervalSince1970
        let safeT = (t.isFinite && abs(t) <= 1e15) ? t : 0.0
        let secInDay = (safeT.truncatingRemainder(dividingBy: 86_400.0) + 86_400.0).truncatingRemainder(dividingBy: 86_400.0)
        let daysSinceEpoch = Int64(floor(safeT / 86_400.0))
        // Howard Hinnant's civil-from-days algorithm gives exact proleptic Gregorian year/month/day.
        let z = daysSinceEpoch + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let doe = z - era * 146_097
        let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100) // March 1 = 0
        let mp = (5 * doy + 2) / 153
        let m = mp < 10 ? mp + 3 : mp - 9
        let y = yoe + era * 400 + (m <= 2 ? 1 : 0)
        let isLeap = (y % 4 == 0 && y % 100 != 0) || (y % 400 == 0)
        let dayOfYear = m <= 2 ? (doy - 305) : (doy + (isLeap ? 61 : 60))
        return (Double(dayOfYear), secInDay / 3600.0)
    }

    /// Computes unit direction toward the Sun in body-fixed coordinates for a given UTC date and axial tilt.
    public static func solarSubpointDirection(for date: Date, axialTiltDeg: Double = 23.44, rotationPeriodHours: Double = 23.9344696) -> SIMD3<Float> {
        let (dayOfYear, utcHours) = utcDayAndHour(for: date)
        // Fold retrograde axial tilts (>90°, e.g. Venus 177.4°, Uranus 97.8°, Pluto 122.5°) to ecliptic obliquity.
        let effTilt: Double
        if axialTiltDeg.isFinite {
            let t = abs(axialTiltDeg).truncatingRemainder(dividingBy: 360.0)
            let folded = t > 180.0 ? 360.0 - t : t
            effTilt = folded > 90.0 ? 180.0 - folded : folded
        } else {
            effTilt = 0.0
        }
        let declinationDeg = -effTilt * cos(2.0 * .pi * (dayOfYear + 10.0) / 365.2422)

        // For Earth (24h solar day): subsolar longitude is 180° at 00:00 UTC, 0° at 12:00 UTC, -90° at 18:00 UTC
        let rawT = date.timeIntervalSince1970
        let safeT = (rawT.isFinite && abs(rawT) <= 1e15) ? rawT : 0.0
        let effectivePeriod = (rotationPeriodHours.isFinite && abs(rotationPeriodHours) >= 1.0) ? rotationPeriodHours : 24.0
        let subsolarLonDeg: Double
        if abs(abs(effectivePeriod) - 23.934) < 0.2 {
            subsolarLonDeg = (12.0 - utcHours) * 15.0
        } else if abs(effectivePeriod - 655.7) < 0.5 {
            // Sync Moon lighting to its real 29.53-day synodic cycle (J2000 New Moon: Jan 6 2000 18:14 UTC)
            let synodicSec = 29.530588853 * 86_400.0
            let j2000NewMoonSec = 947_182_440.0
            var frac = ((safeT - j2000NewMoonSec) / synodicSec).truncatingRemainder(dividingBy: 1.0)
            if frac < 0 { frac += 1.0 }
            // New Moon (0.0) -> ±180° (Far Side lit), First Quarter (0.25) -> +90°E, Full Moon (0.5) -> 0° (Near Side lit)
            subsolarLonDeg = (0.5 - frac) * 360.0
        } else {
            // Normalize elapsed UTC hours against the body's sidereal rotation period
            let hoursSinceEpoch = safeT / 3600.0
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
        let dirLenSq = simd_length_squared(rayDirection)
        guard dirLenSq > 1e-12 else { return nil }
        let dir = rayDirection / sqrt(dirLenSq)
        return raySphereDistanceUnit(rayOrigin: rayOrigin, unitDir: dir, center: center, radius: radius)
    }

    private static func raySphereDistanceUnit(
        rayOrigin: SIMD3<Float>,
        unitDir dir: SIMD3<Float>,
        center: SIMD3<Float> = .zero,
        radius: Float = 1.0
    ) -> Float? {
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
        let lenSq = simd_length_squared(rayDirection)
        guard lenSq > 1e-12 else { return nil }
        let dir = rayDirection / sqrt(lenSq)
        guard let t = raySphereDistanceUnit(rayOrigin: rayOrigin, unitDir: dir, center: .zero, radius: radius) else {
            return nil
        }
        return rayOrigin + dir * t
    }

    /// Returns true when the unit planet sphere at the origin blocks the line of sight from `cameraEye` to `point`.
    public static func isOccludedByUnitSphere(point: SIMD3<Float>, from cameraEye: SIMD3<Float>, sphereRadius: Float = 1.0) -> Bool {
        let toPoint = point - cameraEye
        let dist = simd_length(toPoint)
        guard dist > 1e-5 else { return false }
        guard let tHit = raySphereDistanceUnit(rayOrigin: cameraEye, unitDir: toPoint / dist, center: .zero, radius: sphereRadius) else {
            return false
        }
        return tHit < dist
    }

    private static func inclinedOrbitPoint(radius: Float, phase: Float, inclinationRad: Float) -> SIMD3<Float> {
        let z0 = radius * sin(phase)
        return SIMD3<Float>(radius * cos(phase), z0 * sin(inclinationRad), z0 * cos(inclinationRad))
    }

    // MARK: - Radius-Generic Geodesy

    /// Great-circle (Haversine) distance in kilometers on a sphere of given radius.
    public static func greatCircleDistanceKm(from a: GeoPoint, to b: GeoPoint, radiusKm: Double) -> Double {
        guard radiusKm.isFinite, radiusKm > 0,
              a.lat.isFinite, a.lon.isFinite, b.lat.isFinite, b.lon.isFinite else { return 0 }
        let lat1 = a.lat * degToRad
        let lat2 = b.lat * degToRad
        let dLat = (b.lat - a.lat) * degToRad
        let dLon = (b.lon - a.lon) * degToRad
        let h = sin(dLat * 0.5) * sin(dLat * 0.5)
            + cos(lat1) * cos(lat2) * sin(dLon * 0.5) * sin(dLon * 0.5)
        return 2.0 * radiusKm * asin(min(1.0, sqrt(h)))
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

    /// Constant-compass-bearing rhumb line (loxodrome) distance in kilometers (straight on Mercator).
    public static func rhumbLineDistanceKm(from a: GeoPoint, to b: GeoPoint, radiusKm: Double) -> Double {
        guard radiusKm.isFinite, radiusKm > 0,
              a.lat.isFinite, a.lon.isFinite, b.lat.isFinite, b.lon.isFinite else { return 0 }
        var dLon = (b.lon - a.lon) * degToRad
        if abs(dLon) > .pi { dLon = dLon > 0 ? -(2.0 * .pi - dLon) : (2.0 * .pi + dLon) }
        if abs(dLon) < 1e-12 {
            return abs(b.lat - a.lat) * degToRad * radiusKm
        }
        let maxLat = 89.9999
        let lat1 = max(-maxLat, min(maxLat, a.lat)) * degToRad
        let lat2 = max(-maxLat, min(maxLat, b.lat)) * degToRad
        let dLat = lat2 - lat1

        let dPsi = log(tan(.pi / 4.0 + lat2 / 2.0) / tan(.pi / 4.0 + lat1 / 2.0))
        let q = abs(dPsi) > 1e-10 ? dLat / dPsi : cos(lat1)
        return sqrt(dLat * dLat + q * q * dLon * dLon) * radiusKm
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
        let safeRadius = (radiusKm.isFinite && radiusKm > 0) ? radiusKm : 0
        let gcKm = safeRadius > 0 ? greatCircleDistanceKm(from: start, to: end, radiusKm: safeRadius) : 0
        let rhumbKm = safeRadius > 0 ? rhumbLineDistanceKm(from: start, to: end, radiusKm: safeRadius) : 0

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

        let validGC = gcKm.isFinite && gcKm >= 1
        let cappedGC = min(1e12, gcKm)
        let commercialMin = !validGC ? 0 : Int((cappedGC / groundSpeedKmh * 60.0 + 35.0).rounded())
        let supersonicMin = !validGC ? 0 : Int((cappedGC / 2_150.0 * 60.0 + 25.0).rounded())
        // Suborbital ballistic Starship point-to-point scales gently from ~18 to ~42 min worldwide
        let starshipMin = !validGC ? 0 : Int((18.0 + min(1.0, cappedGC / 20_000.0) * 24.0).rounded())

        return RouteComparison(
            start: start, end: end,
            greatCircleKm: gcKm, rhumbLineKm: rhumbKm,
            commercialMinutes: commercialMin,
            supersonicMinutes: supersonicMin,
            starshipMinutes: starshipMin,
            windNote: windNote,
            departureUTCOffsetHours: departureUTC,
            arrivalUTCOffsetHours: arrivalUTC,
            geodesicPoints: greatCirclePath(from: start, to: end, steps: 128),
            rhumbPoints: rhumbLinePath(from: start, to: end, steps: 128)
        )
    }

    /// Computes exact geodesic spherical polygon area in km² via Girard's spherical excess theorem.
    public static func sphericalPolygonAreaKm2(_ points: [GeoPoint], radiusKm: Double) -> Double {
        guard points.count >= 3, radiusKm.isFinite, radiusKm > 0 else { return 0 }
        var u: [SIMD3<Double>] = []
        u.reserveCapacity(points.count)
        for p in points where p.lat.isFinite && p.lon.isFinite {
            let lat = p.lat * degToRad
            let lon = p.lon * degToRad
            let cosLat = cos(lat)
            let v = SIMD3<Double>(cosLat * sin(lon), sin(lat), cosLat * cos(lon))
            if let last = u.last, simd_length_squared(v - last) < 1e-18 { continue }
            u.append(v)
        }
        if u.count >= 2, simd_length_squared(u[0] - u[u.count - 1]) < 1e-18 {
            u.removeLast()
        }
        let n = u.count
        guard n >= 3 else { return 0 }

        var turnSum = 0.0
        var validVertices = 0
        for i in 0..<n {
            let prev = u[(i + n - 1) % n]
            let curr = u[i]
            let next = u[(i + 1) % n]
            let nIn = simd_cross(prev, curr)
            let nOut = simd_cross(curr, next)
            guard simd_length_squared(nIn) > 1e-24, simd_length_squared(nOut) > 1e-24 else { continue }
            let eIn = simd_normalize(nIn)
            let eOut = simd_normalize(nOut)
            turnSum += atan2(simd_dot(simd_cross(eIn, eOut), curr), simd_dot(eIn, eOut))
            validVertices += 1
        }
        guard validVertices >= 3 else { return 0 }
        let rawExcess = abs(2.0 * .pi - abs(turnSum))
        let excess = min(rawExcess, max(0.0, 4.0 * .pi - rawExcess))
        return excess * radiusKm * radiusKm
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

    /// World position of an orbiting moon at elapsed animation time `timeSec`.
    public static func moonWorldPosition(_ moon: PlanetaryBody, timeSec: Double) -> SIMD3<Float> {
        inclinedOrbitPoint(
            radius: moon.visualOrbitRadius,
            phase: moon.visualInitialPhaseRad + Float(timeSec) * moon.visualOrbitSpeed,
            inclinationRad: moon.visualOrbitInclinationDeg * Float(degToRad)
        )
    }

    public struct ParentWorldLayout: Equatable, Sendable {
        public let distance: Float
        public let radius: Float
        public let cameraYawOffsetRad: Float
        public let cameraPitchRad: Float
        public let cameraDistance: Float

        public init(
            distance: Float,
            radius: Float,
            cameraYawOffsetRad: Float,
            cameraPitchRad: Float,
            cameraDistance: Float
        ) {
            self.distance = distance
            self.radius = radius
            self.cameraYawOffsetRad = cameraYawOffsetRad
            self.cameraPitchRad = cameraPitchRad
            self.cameraDistance = cameraDistance
        }
    }

    /// Computes camera-safe distance, radius, and Earthrise framing for a tidally locked moon's parent planet.
    public static func parentWorldLayout(for moon: PlanetaryBody, parent: PlanetaryBody) -> ParentWorldLayout {
        if moon.id == "moon" && parent.isEarth {
            return ParentWorldLayout(
                distance: 13.8,
                radius: 1.55,
                cameraYawOffsetRad: 0.47,
                cameraPitchRad: 0.18,
                cameraDistance: 3.65
            )
        }
        let orbitFactor = max(0.0, min(1.0, (moon.visualOrbitRadius - 1.45) / 1.75))
        let ratio = parent.meanRadiusKm / max(1.0, moon.meanRadiusKm)
        let sizeBoost = Float(min(1.0, max(0.0, log10(max(1.0, ratio)) / 2.4)))
        if parent.hasRings {
            let radius = max(1.45, min(1.90, 1.85 - orbitFactor * 0.35))
            let distance = 15.8 + orbitFactor * 2.8
            return ParentWorldLayout(
                distance: distance,
                radius: radius,
                cameraYawOffsetRad: 0.44,
                cameraPitchRad: 0.32,
                cameraDistance: 3.95
            )
        }
        let radius = max(1.35, min(2.55, 1.40 + sizeBoost * 1.15 - orbitFactor * 0.40))
        let distance = 13.2 + orbitFactor * 3.8
        return ParentWorldLayout(
            distance: distance,
            radius: radius,
            cameraYawOffsetRad: radius > 2.0 ? 0.51 : 0.48,
            cameraPitchRad: 0.18,
            cameraDistance: radius > 2.0 ? 3.80 : 3.65
        )
    }

    /// Tidally-locked world position of a moon's parent planet directly over the moon's near side (lat 0°, lon 0°).
    public static func parentWorldPosition(distance: Float, bodySpinRad: Float = 0) -> SIMD3<Float> {
        rotateY(SIMD3<Float>(0, 0, distance), radians: bodySpinRad)
    }

    public static let backgroundSunDistance: Float = 38.0
    public static let backgroundSunCoronaScale: Float = 3.4

    public struct BackgroundSunLayout: Equatable, Sendable {
        public let distance: Float
        public let radius: Float
        public let coronaIntensity: Float

        public init(distance: Float, radius: Float, coronaIntensity: Float) {
            self.distance = distance
            self.radius = radius
            self.coronaIntensity = coronaIntensity
        }
    }

    /// Computes camera-safe distance, apparent radius, and corona intensity for the distant Sun in single-body Day/Night view.
    public static func backgroundSunLayout(for body: PlanetaryBody) -> BackgroundSunLayout {
        let hostID = body.kind == .moon ? (body.parentID ?? body.id) : body.id
        let earthOrbitR = SolarSystemCatalog.orrerySpecByID["earth"]?.orbitRadius ?? 4.40
        let orbitR: Float
        if let spec = SolarSystemCatalog.orrerySpecByID[hostID], spec.orbitRadius > 0 {
            orbitR = spec.orbitRadius
        } else if hostID == "pluto" {
            orbitR = SolarSystemPhenomenaCatalog.plutoOrbit.semiMajorAxis
        } else {
            orbitR = earthOrbitR
        }
        let ratio = earthOrbitR / max(1.0, orbitR)
        let radius = max(0.42, min(1.30, 0.90 * pow(ratio, 0.50)))
        let coronaIntensity = max(0.85, min(1.18, 1.00 * pow(ratio, 0.14)))
        return BackgroundSunLayout(distance: backgroundSunDistance, radius: radius, coronaIntensity: coronaIntensity)
    }

    /// World position of the distant Sun along the active sunlight direction.
    public static func backgroundSunPosition(solarDir: SIMD3<Float>, distance: Float = backgroundSunDistance) -> SIMD3<Float> {
        let finite = solarDir.x.isFinite && solarDir.y.isFinite && solarDir.z.isFinite
        let lenSq = finite ? simd_length_squared(solarDir) : 0
        let unit = lenSq > 1e-12 ? (solarDir / sqrt(lenSq)) : SIMD3<Float>(0, 0, 1)
        return unit * distance
    }

    /// World position of a primary body in the Solar System overview at animation time `timeSec`.
    public static func solarSystemBodyPosition(_ spec: SolarSystemOrbitSpec, timeSec: Double) -> SIMD3<Float> {
        guard spec.orbitRadius > 0 else { return .zero }
        return inclinedOrbitPoint(
            radius: spec.orbitRadius,
            phase: spec.initialPhaseRad + Float(timeSec) * spec.angularSpeed,
            inclinationRad: spec.inclinationDeg * Float(degToRad)
        )
    }

    // MARK: - Keplerian Eccentric Orbits (Pluto & Halley's Comet)

    private struct OrbitalBasis {
        let a: Double
        let b: Double
        let e: Double
        let p: SIMD3<Double>
        let q: SIMD3<Double>

        init(_ spec: EccentricOrbitSpec) {
            e = Double(max(0.0, min(0.95, spec.eccentricity)))
            a = Double(spec.semiMajorAxis)
            b = a * sqrt(1.0 - e * e)
            let cw = cos(Double(spec.argPeriapsisDeg) * degToRad)
            let sw = sin(Double(spec.argPeriapsisDeg) * degToRad)
            let ci = cos(Double(spec.inclinationDeg) * degToRad)
            let si = sin(Double(spec.inclinationDeg) * degToRad)
            let co = cos(Double(spec.ascendingNodeDeg) * degToRad)
            let so = sin(Double(spec.ascendingNodeDeg) * degToRad)
            p = SIMD3<Double>(cw * co - sw * ci * so, sw * si, cw * so + sw * ci * co)
            q = SIMD3<Double>(-sw * co - cw * ci * so, cw * si, -sw * so + cw * ci * co)
        }

        func position(eccentricAnomalyRad E: Double) -> SIMD3<Float> {
            let xOrb = a * (cos(E) - e)
            let zOrb = b * sin(E)
            return SIMD3<Float>(p * xOrb + q * zOrb)
        }

        func velocityDir(eccentricAnomalyRad E: Double, angularSpeed: Float) -> SIMD3<Float> {
            let sign: Double = angularSpeed >= 0 ? 1.0 : -1.0
            let v = (p * (-a * sin(E)) + q * (b * cos(E))) * sign
            let len = simd_length(v)
            return len > 1e-9 ? SIMD3<Float>(v / len) : SIMD3(1, 0, 0)
        }
    }

    private static func solveEccentricAnomaly(e: Double, meanAnomalyRad: Double) -> Double {
        var m = meanAnomalyRad.isFinite ? meanAnomalyRad.truncatingRemainder(dividingBy: 2.0 * .pi) : 0.0
        if m < 0 { m += 2.0 * .pi }
        var E = e > 0.4 ? (m < .pi ? m + 0.85 * e : m - 0.85 * e) : m
        for _ in 0..<8 {
            let f = E - e * sin(E) - m
            let fp = 1.0 - e * cos(E)
            if abs(fp) < 1e-9 { break }
            let delta = f / fp
            E -= delta
            if abs(delta) < 1e-9 { break }
        }
        return E
    }

    /// Solves Kepler's equation M = E - e sin(E) via Newton-Raphson and maps to 3D heliocentric space.
    public static func eccentricOrbitPosition(_ spec: EccentricOrbitSpec, timeSec: Double) -> SIMD3<Float> {
        let m = Double(spec.initialMeanAnomalyRad) + timeSec * Double(spec.angularSpeed)
        return eccentricOrbitPosition(spec, meanAnomalyRad: m)
    }

    public static func eccentricOrbitPosition(_ spec: EccentricOrbitSpec, meanAnomalyRad: Double) -> SIMD3<Float> {
        let basis = OrbitalBasis(spec)
        return basis.position(eccentricAnomalyRad: solveEccentricAnomaly(e: basis.e, meanAnomalyRad: meanAnomalyRad))
    }

    public static func eccentricOrbitState(_ spec: EccentricOrbitSpec, timeSec: Double) -> (position: SIMD3<Float>, velocityDir: SIMD3<Float>) {
        let basis = OrbitalBasis(spec)
        let m = Double(spec.initialMeanAnomalyRad) + timeSec * Double(spec.angularSpeed)
        let E = solveEccentricAnomaly(e: basis.e, meanAnomalyRad: m)
        return (basis.position(eccentricAnomalyRad: E), basis.velocityDir(eccentricAnomalyRad: E, angularSpeed: spec.angularSpeed))
    }

    public static func eccentricOrbitVelocityDir(_ spec: EccentricOrbitSpec, timeSec: Double) -> SIMD3<Float> {
        eccentricOrbitState(spec, timeSec: timeSec).velocityDir
    }

    public static func eccentricOrbitPoints(_ spec: EccentricOrbitSpec, steps: Int = 256) -> [SIMD3<Float>] {
        let count = max(8, steps)
        let basis = OrbitalBasis(spec)
        // Step uniformly in eccentric anomaly so high-eccentricity orbits (e.g. Halley) stay smooth around perihelion.
        return (0...count).map { i in
            basis.position(eccentricAnomalyRad: Double(i) / Double(count) * 2.0 * .pi)
        }
    }

    // MARK: - 3D Space Mission Orbits

    public static func missionWorldPosition(
        _ spec: MissionOrbitSpec,
        timeSec: Double,
        solarDir: SIMD3<Float>,
        bodySpinRad: Float = 0
    ) -> SIMD3<Float> {
        switch spec {
        case .surface(let pt):
            return rotateY(latLonToUnitXYZ(latDeg: pt.lat, lonDeg: pt.lon) * 1.016, radians: bodySpinRad)
        case .orbiting(let radius, let incDeg, let speed, let phase0, let ecc):
            let theta = phase0 + Float(timeSec) * speed
            let r = radius * (1.0 - ecc * ecc) / max(0.35, 1.0 + ecc * cos(theta))
            return inclinedOrbitPoint(radius: r, phase: theta, inclinationRad: incDeg * Float(degToRad))
        case .lagrangeL2(let radius):
            let n = simd_length(solarDir) > 1e-5 ? simd_normalize(solarDir) : SIMD3<Float>(0, 0, 1)
            return -n * radius
        case .escaping(let azDeg, let incDeg, let orreryRadius):
            let az = azDeg * Float(degToRad)
            let inc = incDeg * Float(degToRad)
            let ci = cos(inc)
            return SIMD3<Float>(ci * cos(az), sin(inc), ci * sin(az)) * orreryRadius
        }
    }

    // MARK: - Mars Hohmann Transfer & Launch Window Math

    /// Signed phase angle (Mars - Earth) in (-180, 180] degrees; optimal Hohmann departure is ~+44.3° ahead of Earth.
    public static func marsPhaseAngleDeg(timeSec: Double) -> Double {
        guard timeSec.isFinite,
              let earth = SolarSystemCatalog.orrerySpecByID["earth"],
              let mars = SolarSystemCatalog.orrerySpecByID["mars"] else { return 0 }
        let eAngle = Double(earth.initialPhaseRad) + timeSec * Double(earth.angularSpeed)
        let mAngle = Double(mars.initialPhaseRad) + timeSec * Double(mars.angularSpeed)
        var diff = (mAngle - eAngle) * radToDeg
        diff = diff.truncatingRemainder(dividingBy: 360.0)
        if diff > 180.0 { diff -= 360.0 }
        if diff <= -180.0 { diff += 360.0 }
        return diff
    }

    /// Computes the next orrery time >= currentTime where Mars sits at targetPhaseDeg ahead of Earth.
    public static func nextMarsOptimalWindowTime(from currentTime: Double, targetPhaseDeg: Double = MarsTransferState.optimalPhaseDeg) -> Double {
        let safeTime = currentTime.isFinite ? currentTime : 0.0
        let safeTarget = targetPhaseDeg.isFinite ? targetPhaseDeg : MarsTransferState.optimalPhaseDeg
        guard let earth = SolarSystemCatalog.orrerySpecByID["earth"],
              let mars = SolarSystemCatalog.orrerySpecByID["mars"] else { return safeTime }
        let synodicRate = Double(earth.angularSpeed - mars.angularSpeed) // positive: Earth catches up to Mars
        guard abs(synodicRate) > 1e-6 else { return safeTime }
        let currentPhase = marsPhaseAngleDeg(timeSec: safeTime)
        var deltaDeg = (currentPhase - safeTarget).truncatingRemainder(dividingBy: 360.0)
        if deltaDeg < 0 { deltaDeg += 360.0 }
        return safeTime + (deltaDeg * degToRad) / synodicRate
    }

    /// Real-scale Earth-Mars distance in AU via law of cosines (1.000 AU & 1.524 AU circular approximation).
    public static func marsEarthDistanceAU(phaseAngleDeg: Double) -> Double {
        let rE = 1.000
        let rM = 1.524
        let cosT = cos(phaseAngleDeg * degToRad)
        return sqrt(max(0.0, rE * rE + rM * rM - 2.0 * rE * rM * cosT))
    }

    /// Position along the coplanar Hohmann semi-ellipse from r1 (periapsis at θ0) to r2 (apoapsis at θ0 + π).
    public static func hohmannTransferPosition(launchEarthAngle: Float, r1: Float, r2: Float, fraction: Float) -> SIMD3<Float> {
        let f = max(0.0, min(1.0, fraction))
        let a = (r1 + r2) * 0.5
        let e = (r2 - r1) / max(1e-4, r1 + r2)
        let nu = f * Float.pi
        let r = a * (1.0 - e * e) / max(1e-4, 1.0 + e * cos(nu))
        let theta = launchEarthAngle + nu
        return SIMD3<Float>(r * cos(theta), 0.0, r * sin(theta))
    }

    public static func hohmannTransferPoints(launchEarthAngle: Float, r1: Float, r2: Float, steps: Int = 72) -> [SIMD3<Float>] {
        let count = max(8, steps)
        return (0...count).map { i in
            hohmannTransferPosition(launchEarthAngle: launchEarthAngle, r1: r1, r2: r2, fraction: Float(i) / Float(count))
        }
    }

    // MARK: - Cosmic Alignments, Eclipses & True Size Lineup

    public static let eclipseMoonOrbitRadius: Float = 0.66
    public static let eclipseMoonVisualRadius: Float = 0.09
    public static let sizeLineupJupiterRadius: Float = 1.40

    private static let scenicEclipseAngles: [String: Float] = [
        "mercury": 2.60, "venus": 3.40, "mars": 1.55,
        "jupiter": 2.10, "saturn": 1.25, "uranus": 2.45, "neptune": 1.85
    ]

    /// Positions a planet in Grand Alignment ("Planet Parade"); phase == 0 places every world collinearly along +X.
    public static func planetParadePosition(_ spec: SolarSystemOrbitSpec, phase: Double) -> SIMD3<Float> {
        guard spec.orbitRadius > 0 else { return .zero }
        let p = phase.isFinite ? max(-1.0, min(1.0, phase)) : 0.0
        return inclinedOrbitPoint(
            radius: spec.orbitRadius,
            phase: Float(p) * spec.angularSpeed * 4.2,
            inclinationRad: spec.inclinationDeg * Float(degToRad) * Float(abs(p))
        )
    }

    /// Positions unlocked Pluto along the same heliocentric syzygy ray during Planet Parade.
    public static func planetParadePlutoPosition(phase: Double) -> SIMD3<Float> {
        let spec = SolarSystemPhenomenaCatalog.plutoOrbit
        let p = phase.isFinite ? max(-1.0, min(1.0, phase)) : 0.0
        return inclinedOrbitPoint(
            radius: 16.8,
            phase: Float(p) * spec.angularSpeed * 4.2,
            inclinationRad: spec.inclinationDeg * Float(degToRad) * Float(abs(p))
        )
    }

    /// Positions primary bodies for any SolarSystemEventPreset while keeping non-Earth planets clear of Earth–Moon eclipses.
    public static func solarEventBodyPosition(
        _ spec: SolarSystemOrbitSpec,
        preset: SolarSystemEventPreset,
        phase: Double
    ) -> SIMD3<Float> {
        guard spec.orbitRadius > 0 else { return .zero }
        switch preset {
        case .planetParade:
            return planetParadePosition(spec, phase: phase)
        case .solarEclipse, .lunarEclipse:
            if spec.bodyID == "earth" {
                return SIMD3<Float>(spec.orbitRadius, 0, 0)
            }
            // Place other planets in scenic clear sectors (+Z / -X) so none photobomb behind the Earth–Moon eclipse close-up
            let angle = scenicEclipseAngles[spec.bodyID] ?? (spec.initialPhaseRad + 2.4)
            return inclinedOrbitPoint(
                radius: spec.orbitRadius,
                phase: angle,
                inclinationRad: spec.inclinationDeg * Float(degToRad)
            )
        }
    }

    /// Positions Earth's Moon in the Solar System orrery during Solar/Lunar Eclipse sweeps.
    public static func orreryEclipseMoonPosition(
        earthPos: SIMD3<Float>,
        preset: SolarSystemEventPreset,
        phase: Double
    ) -> SIMD3<Float> {
        let p = Float(phase.isFinite ? max(-1.0, min(1.0, phase)) : 0.0)
        let len = simd_length(earthPos)
        let antiSun = len > 1e-5 ? (earthPos / len) : SIMD3<Float>(1, 0, 0)
        let toSun = -antiSun
        let tangent = SIMD3<Float>(-antiSun.z, 0, antiSun.x)
        let r = eclipseMoonOrbitRadius

        switch preset {
        case .solarEclipse:
            let sweep = p * 0.62
            let dir = toSun * cos(sweep) + tangent * sin(sweep)
            return earthPos + dir * r + SIMD3<Float>(0, sin(sweep) * 0.04, 0)
        case .lunarEclipse:
            let sweep = p * 0.68
            let dir = antiSun * cos(sweep) + tangent * sin(sweep)
            return earthPos + dir * r + SIMD3<Float>(0, sin(sweep) * 0.03, 0)
        case .planetParade:
            return earthPos + (tangent * 0.85 + antiSun * 0.52) * r
        }
    }

    public static let earthSolarEclipseMoonOrbitRadius: Float = 2.05
    public static let earthLunarEclipseMoonOrbitRadius: Float = 2.15
    public static let earthLunarEclipseUmbraRadius: Float = 0.50

    /// Positions the Moon around unit-radius Earth at the origin during Earth-view Solar or Lunar Eclipse sweeps.
    /// Sweeps prograde (West -> East) across the subsolar (solar) or antisolar (lunar) axis for phase in [-1, +1].
    public static func earthViewEclipseMoonPosition(
        solarDir: SIMD3<Float>,
        preset: SolarSystemEventPreset,
        phase: Double
    ) -> SIMD3<Float> {
        let p = Float(phase.isFinite ? max(-1.0, min(1.0, phase)) : 0.0)
        let sLen = simd_length(solarDir)
        let toSun = sLen > 1e-5 ? (solarDir / sLen) : SIMD3<Float>(0, 0, 1)
        let upRef: SIMD3<Float> = abs(toSun.y) < 0.96 ? SIMD3(0, 1, 0) : SIMD3(1, 0, 0)

        switch preset {
        case .solarEclipse:
            let tangent = simd_normalize(simd_cross(upRef, toSun))
            let lift = simd_normalize(simd_cross(toSun, tangent))
            let sweep = p * 0.52
            let dir = simd_normalize(toSun * cos(sweep) + tangent * sin(sweep) + lift * (sin(sweep) * 0.10))
            return dir * earthSolarEclipseMoonOrbitRadius
        case .lunarEclipse:
            let antiSun = -toSun
            let tangent = simd_normalize(simd_cross(upRef, antiSun))
            let lift = simd_normalize(simd_cross(antiSun, tangent))
            let sweep = p * 0.50
            let dir = simd_normalize(antiSun * cos(sweep) + tangent * (sin(sweep) * 0.24) + lift * (sin(sweep) * 0.97))
            return dir * earthLunarEclipseMoonOrbitRadius
        case .planetParade:
            let tangent = simd_normalize(simd_cross(upRef, toSun))
            return simd_normalize(tangent * 0.85 - toSun * 0.52) * earthSolarEclipseMoonOrbitRadius
        }
    }

    private static let cachedLineupWithoutPluto: [SizeLineupEntry] = buildTrueSizeLineup(includePluto: false)
    private static let cachedLineupWithPluto: [SizeLineupEntry] = buildTrueSizeLineup(includePluto: true)

    /// Exact 1:1 relative diameter horizontal lineup with Sun's right limb at x = -1.95.
    public static func trueSizeLineup(includePluto: Bool) -> [SizeLineupEntry] {
        includePluto ? cachedLineupWithPluto : cachedLineupWithoutPluto
    }

    private static func buildTrueSizeLineup(includePluto: Bool) -> [SizeLineupEntry] {
        let jupiterR = SolarSystemCatalog.body(id: "jupiter").meanRadiusKm
        let scale = Double(sizeLineupJupiterRadius) / jupiterR

        var bodies = SolarSystemCatalog.primaryBodies
        if includePluto {
            bodies.append(SolarSystemCatalog.pluto)
        }

        var entries: [SizeLineupEntry] = []
        entries.reserveCapacity(bodies.count)

        var cursorX: Float = 0.0
        var prevExtent: Float = 0.0
        var hasPlacedPlanet = false

        for body in bodies {
            let r = Float(body.meanRadiusKm * scale)

            if body.isStar {
                entries.append(SizeLineupEntry(
                    bodyID: body.id,
                    position: SIMD3<Float>(-1.95 - r, 0, 0),
                    visualRadius: r
                ))
                continue
            }

            let extent = r * (body.hasRings ? body.ringOuterRadius : 1.0)
            let centerX: Float
            if !hasPlacedPlanet {
                centerX = extent
                hasPlacedPlanet = true
            } else {
                let gap = max(0.22, max(prevExtent, extent) * 0.18 + 0.16)
                centerX = cursorX + prevExtent + gap + extent
            }
            cursorX = centerX
            prevExtent = extent

            entries.append(SizeLineupEntry(
                bodyID: body.id,
                position: SIMD3<Float>(centerX, 0, 0),
                visualRadius: r
            ))
        }
        return entries
    }

    /// Computes clean framing target and camera distance for each True Size Lineup focus preset.
    public static func sizeLineupCameraFrame(
        entries: [SizeLineupEntry],
        focus: SizeLineupFocus
    ) -> (target: SIMD3<Float>, distance: Float) {
        let planets = entries.filter { $0.bodyID != "sun" }
        guard let firstPlanet = planets.first, let lastPlanet = planets.last else {
            return (.zero, 20.0)
        }

        func outerExtent(_ entry: SizeLineupEntry) -> Float {
            let body = SolarSystemCatalog.body(id: entry.bodyID)
            return entry.visualRadius * (body.hasRings ? body.ringOuterRadius : 1.0)
        }

        switch focus {
        case .allWithSun:
            let minX: Float = -4.6
            let maxX = lastPlanet.position.x + outerExtent(lastPlanet) + 0.8
            let span = max(4.0, maxX - minX)
            return (SIMD3<Float>((minX + maxX) * 0.5, 0, 0), span * 1.15)
        case .planets:
            let minX = firstPlanet.position.x - outerExtent(firstPlanet) - 0.3
            let maxX = lastPlanet.position.x + outerExtent(lastPlanet) + 0.4
            let span = max(4.0, maxX - minX)
            return (SIMD3<Float>((minX + maxX) * 0.5, 0, 0), span * 1.06)
        case .rockyWorlds:
            let rockyIDs: Set<String> = ["mercury", "venus", "earth", "mars"]
            let rocky = planets.filter { rockyIDs.contains($0.bodyID) }
            let rFirst = rocky.first ?? firstPlanet
            let rLast = rocky.last ?? lastPlanet
            let minX = rFirst.position.x - rFirst.visualRadius - 0.12
            let maxX = rLast.position.x + rLast.visualRadius + 0.12
            let span = max(1.0, maxX - minX)
            return (SIMD3<Float>((minX + maxX) * 0.5, 0, 0), max(2.15, span * 1.48))
        }
    }

    /// Right-handed perspective projection mapping view-space [-near, -far] to Metal clip Z [0, 1].
    public static func perspective(fovyRadians: Float, aspect: Float, near: Float, far: Float) -> simd_float4x4 {
        let yScale = 1.0 / tan(fovyRadians * 0.5)
        let xScale = yScale / max(0.01, aspect)
        let zRange = far - near
        return simd_float4x4(
            SIMD4<Float>(xScale, 0, 0, 0),
            SIMD4<Float>(0, yScale, 0, 0),
            SIMD4<Float>(0, 0, -far / zRange, -1),
            SIMD4<Float>(0, 0, -(far * near) / zRange, 0)
        )
    }

    public static func lookAt(eye: SIMD3<Float>, target: SIMD3<Float> = .zero, up: SIMD3<Float> = SIMD3(0, 1, 0)) -> simd_float4x4 {
        let diff = eye - target
        let z = simd_length_squared(diff) > 1e-10 ? simd_normalize(diff) : SIMD3<Float>(0, 0, 1)
        var rawX = simd_cross(up, z)
        if simd_length_squared(rawX) < 1e-8 {
            let fallbackUp: SIMD3<Float> = abs(z.z) < 0.9 ? SIMD3(0, 0, 1) : SIMD3(1, 0, 0)
            rawX = simd_cross(fallbackUp, z)
        }
        let x = simd_normalize(rawX)
        let y = simd_cross(z, x)
        return simd_float4x4(
            SIMD4<Float>(x.x, y.x, z.x, 0),
            SIMD4<Float>(x.y, y.y, z.y, 0),
            SIMD4<Float>(x.z, y.z, z.z, 0),
            SIMD4<Float>(-simd_dot(x, eye), -simd_dot(y, eye), -simd_dot(z, eye), 1)
        )
    }
}
