import Foundation
import simd

public struct BodyHitTest: Sendable {
    public let maskWidth: Int
    public let maskHeight: Int
    public let countryMask: [UInt8]
    public let tzMaskWidth: Int
    public let tzMaskHeight: Int
    public let timezoneMask: [UInt8]
    public let demWidth: Int
    public let demHeight: Int
    public let elevationMeters: [Int16]

    public init(
        maskWidth: Int = 4096,
        maskHeight: Int = 2048,
        countryMask: [UInt8],
        tzMaskWidth: Int = 2048,
        tzMaskHeight: Int = 1024,
        timezoneMask: [UInt8],
        demWidth: Int = 1024,
        demHeight: Int = 512,
        elevationMeters: [Int16]
    ) {
        self.maskWidth = maskWidth
        self.maskHeight = maskHeight
        self.countryMask = countryMask
        self.tzMaskWidth = tzMaskWidth
        self.tzMaskHeight = tzMaskHeight
        self.timezoneMask = timezoneMask
        self.demWidth = demWidth
        self.demHeight = demHeight
        self.elevationMeters = elevationMeters
    }

    /// O(1) lookup of country ID (1...195) or nil for ocean.
    public func countryID(at point: GeoPoint) -> UInt8? {
        guard maskWidth > 0, maskHeight > 0,
              case let (total, false) = maskWidth.multipliedReportingOverflow(by: maskHeight),
              countryMask.count == total,
              point.lat.isFinite, point.lon.isFinite else { return nil }
        let u = (point.lon + 180.0) / 360.0
        let v = (90.0 - point.lat) / 180.0
        let x = max(0, min(maskWidth - 1, Int(u * Double(maskWidth))))
        let y = max(0, min(maskHeight - 1, Int(v * Double(maskHeight))))
        let id = countryMask[y * maskWidth + x]
        return id == 0 ? nil : id
    }

    /// Resolves country at `point`, assisting tiny microstates within `assistAngularDeg`.
    public func countryIDWithMicrostateAssist(
        at point: GeoPoint,
        microstates: [Country],
        assistAngularDeg: Double = 0.85
    ) -> UInt8? {
        let exact = countryID(at: point)
        let targetVec = SphereMath.latLonToUnitXYZ(latDeg: point.lat, lonDeg: point.lon)
        let radiusDeg = exact == nil ? assistAngularDeg : min(0.45, assistAngularDeg * 0.6)
        let minDot = Float(cos(radiusDeg * SphereMath.degToRad))
        var bestID: UInt8?
        var bestDot = minDot
        for ms in microstates {
            let v = SphereMath.latLonToUnitXYZ(latDeg: ms.centroidLat, lonDeg: ms.centroidLon)
            let d = simd_dot(targetVec, v)
            if d >= bestDot {
                bestDot = d
                bestID = ms.id
            }
        }
        return bestID ?? exact
    }

    /// Fast O(M) microstate-assisted country lookup using precomputed unit vectors (zero trig per microstate).
    public func countryIDWithMicrostateAssist(
        at point: GeoPoint,
        microstateVectors: [(id: UInt8, vec: SIMD3<Float>)],
        assistAngularDeg: Double = 0.85
    ) -> UInt8? {
        let exact = countryID(at: point)
        let targetVec = SphereMath.latLonToUnitXYZ(latDeg: point.lat, lonDeg: point.lon)
        let radiusDeg = exact == nil ? assistAngularDeg : min(0.45, assistAngularDeg * 0.6)
        let minDot = Float(cos(radiusDeg * SphereMath.degToRad))
        var bestID: UInt8?
        var bestDot = minDot
        for ms in microstateVectors {
            let d = simd_dot(targetVec, ms.vec)
            if d >= bestDot {
                bestDot = d
                bestID = ms.id
            }
        }
        return bestID ?? exact
    }

    /// O(1) lookup of real political UTC offset in hours (e.g., 5.5 for India, 5.75 for Nepal, 8.0 for China).
    public func utcOffsetHours(at point: GeoPoint) -> Double {
        guard point.lat.isFinite, point.lon.isFinite else { return 0 }
        guard tzMaskWidth > 0, tzMaskHeight > 0,
              case let (total, false) = tzMaskWidth.multipliedReportingOverflow(by: tzMaskHeight),
              timezoneMask.count == total else {
            return max(-12.0, min(14.0, (point.lon / 15.0).rounded()))
        }
        let u = (point.lon + 180.0) / 360.0
        let v = (90.0 - point.lat) / 180.0
        let x = max(0, min(tzMaskWidth - 1, Int(u * Double(tzMaskWidth))))
        let y = max(0, min(tzMaskHeight - 1, Int(v * Double(tzMaskHeight))))
        let raw = timezoneMask[y * tzMaskWidth + x]
        if raw == 0 {
            return max(-12.0, min(14.0, (point.lon / 15.0).rounded()))
        }
        return Double(Int(raw) - 128) / 4.0
    }

    /// Instant offline elevation lookup (meters relative to sea level) with texel-centered bilinear interpolation and longitude wrap.
    public func elevationMeters(at point: GeoPoint) -> Double {
        guard demWidth > 0, demHeight > 0,
              case let (total, false) = demWidth.multipliedReportingOverflow(by: demHeight),
              elevationMeters.count == total,
              point.lat.isFinite, point.lon.isFinite else { return 0 }
        let u = (point.lon + 180.0) / 360.0
        let v = max(0.0, min(1.0, (90.0 - point.lat) / 180.0))
        let w = Double(demWidth)
        let fx = ((u * w - 0.5).truncatingRemainder(dividingBy: w) + w).truncatingRemainder(dividingBy: w)
        let fy = max(0.0, min(Double(demHeight - 1), v * Double(demHeight) - 0.5))
        let x0 = Int(floor(fx)) % demWidth
        let y0 = Int(floor(fy))
        let x1 = (x0 + 1) % demWidth
        let y1 = min(demHeight - 1, y0 + 1)
        let tx = fx - floor(fx)
        let ty = fy - Double(y0)

        let v00 = Double(elevationMeters[y0 * demWidth + x0])
        let v10 = Double(elevationMeters[y0 * demWidth + x1])
        let v01 = Double(elevationMeters[y1 * demWidth + x0])
        let v11 = Double(elevationMeters[y1 * demWidth + x1])
        let top = v00 * (1.0 - tx) + v10 * tx
        let bot = v01 * (1.0 - tx) + v11 * tx
        return top * (1.0 - ty) + bot * ty
    }

    /// Finds nearest surface landmark (Wonder / Mars rover / Moon Apollo site) within threshold degrees.
    public static func hitLandmark(
        at point: GeoPoint,
        landmarks: [PlanetaryLandmark],
        thresholdDeg: Double = 3.2
    ) -> PlanetaryLandmark? {
        let pVec = SphereMath.latLonToUnitXYZ(latDeg: point.lat, lonDeg: point.lon)
        var best: (PlanetaryLandmark, Double)?
        for lm in landmarks {
            let v = SphereMath.latLonToUnitXYZ(latDeg: lm.lat, lonDeg: lm.lon)
            let ang = Self.angularDistanceDeg(pVec, v)
            if ang <= thresholdDeg, best == nil || ang < best!.1 {
                best = (lm, ang)
            }
        }
        return best?.0
    }

    /// Finds nearest constellation to a deep-space ray direction using precomputed unit-sphere segments (zero trig/acos).
    public static func hitConstellation(
        rayDir: SIMD3<Float>,
        precomputed: [(constellation: Constellation, segmentsXYZ: [SIMD3<Float>])],
        thresholdRad: Float = 0.055
    ) -> Constellation? {
        guard rayDir.x.isFinite, rayDir.y.isFinite, rayDir.z.isFinite,
              simd_length_squared(rayDir) > 1e-8 else { return nil }
        let r = simd_normalize(rayDir)
        let minDot = cos(thresholdRad)
        var best: Constellation?
        var bestDot = minDot
        for entry in precomputed {
            let pts = entry.segmentsXYZ
            var i = 0
            while i + 1 < pts.count {
                let d = maxDotFromUnitRay(r, toUnitSegmentA: pts[i], b: pts[i + 1])
                if d >= bestDot {
                    bestDot = d
                    best = entry.constellation
                }
                i += 2
            }
        }
        return best
    }

    /// Finds nearest constellation to a deep-space ray direction (radians threshold).
    public static func hitConstellation(
        rayDir: SIMD3<Float>,
        constellations: [Constellation],
        thresholdRad: Float = 0.055
    ) -> Constellation? {
        guard rayDir.x.isFinite, rayDir.y.isFinite, rayDir.z.isFinite,
              simd_length_squared(rayDir) > 1e-8 else { return nil }
        let r = simd_normalize(rayDir)
        let minDot = cos(thresholdRad)
        var best: Constellation?
        var bestDot = minDot
        for c in constellations {
            let segs = c.segments
            var i = 0
            while i + 3 < segs.count {
                let a = SphereMath.raDecToUnitXYZ(raDeg: Double(segs[i]), decDeg: Double(segs[i + 1]))
                let b = SphereMath.raDecToUnitXYZ(raDeg: Double(segs[i + 2]), decDeg: Double(segs[i + 3]))
                let d = maxDotFromUnitRay(r, toUnitSegmentA: a, b: b)
                if d >= bestDot {
                    bestDot = d
                    best = c
                }
                i += 4
            }
        }
        return best
    }

    private static func maxDotFromUnitRay(_ r: SIMD3<Float>, toUnitSegmentA va: SIMD3<Float>, b vb: SIMD3<Float>) -> Float {
        let ab = vb - va
        let lenSq = simd_length_squared(ab)
        if lenSq < 1e-8 {
            return simd_dot(r, va)
        }
        let t = max(0.0, min(1.0, simd_dot(r - va, ab) / lenSq))
        let closest = simd_normalize(va + ab * t)
        return simd_dot(r, closest)
    }

    /// Finds nearest SpaceX hidden pad marker within threshold degrees.
    public static func hitHiddenSpaceXPad(
        at point: GeoPoint,
        bodyID: String,
        thresholdDeg: Double = 2.6
    ) -> String? {
        let pVec = SphereMath.latLonToUnitXYZ(latDeg: point.lat, lonDeg: point.lon)
        for pad in SpaceXCatalog.hiddenPads where pad.bodyID == bodyID {
            let v = SphereMath.latLonToUnitXYZ(latDeg: pad.point.lat, lonDeg: pad.point.lon)
            let ang = Self.angularDistanceDeg(pVec, v)
            if ang <= thresholdDeg { return pad.missionID }
        }
        return nil
    }

    private static func angularDistanceDeg(_ a: SIMD3<Float>, _ b: SIMD3<Float>) -> Double {
        acos(max(-1.0, min(1.0, Double(simd_dot(a, b))))) * SphereMath.radToDeg
    }
}
