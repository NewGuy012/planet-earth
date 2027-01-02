import Foundation
import simd

/// Exact forward and inverse transforms for all 5 flat map projections.
/// Output 2D plane spans approximately x ∈ [-1.92, +1.92], y ∈ [-0.96, +0.96]
/// scaled so the flat world fits naturally inside the same camera frustum as the unit sphere.
public enum MapProjections {
    /// Standard Robinson 19-row table (5° latitude intervals from 0° to 90°).
    static let robinsonPLEN: [Double] = [
        1.0000, 0.9986, 0.9954, 0.9900, 0.9822, 0.9730, 0.9600, 0.9427, 0.9216, 0.8962,
        0.8679, 0.8350, 0.7986, 0.7597, 0.7186, 0.6732, 0.6213, 0.5722, 0.5322
    ]
    static let robinsonPDFE: [Double] = [
        0.0000, 0.0620, 0.1240, 0.1860, 0.2480, 0.3100, 0.3720, 0.4340, 0.4958, 0.5571,
        0.6176, 0.6769, 0.7346, 0.7903, 0.8435, 0.8936, 0.9394, 0.9761, 1.0000
    ]

    private static let planeScaleX: Double = 1.92
    private static let planeScaleY: Double = 0.96

    private static func lerpTable(_ table: [Double], absLatDeg: Double) -> Double {
        let clamped = max(0.0, min(90.0, absLatDeg))
        let scaled = clamped / 5.0
        let i0 = min(17, Int(floor(scaled)))
        let t = scaled - Double(i0)
        return table[i0] * (1.0 - t) + table[i0 + 1] * t
    }

    /// Projects geographic coordinates to XY plane coordinates matching GlobeShaders.metal exactly.
    public static func forward(
        point: GeoPoint,
        projection: MapProjection,
        azimuthalOrigin: GeoPoint = GeoPoint(lat: 90, lon: 0)
    ) -> SIMD2<Float> {
        let lat = point.lat
        let lon = point.lon
        let phi = lat * SphereMath.degToRad
        let lam = lon * SphereMath.degToRad

        switch projection {
        case .globe3D:
            let p = SphereMath.latLonToUnitXYZ(latDeg: lat, lonDeg: lon)
            return SIMD2<Float>(p.x, p.y)

        case .equirectangular:
            return SIMD2<Float>(
                Float((lam / .pi) * planeScaleX),
                Float((phi / (.pi * 0.5)) * planeScaleY)
            )

        case .mercator:
            let cPhi = max(-85.0, min(85.0, lat)) * SphereMath.degToRad
            let yNorm = log(tan(.pi * 0.25 + cPhi * 0.5)) / .pi
            return SIMD2<Float>(
                Float((lam / .pi) * 1.52),
                Float(max(-1.05, min(1.05, yNorm)) * 1.52)
            )

        case .robinson:
            let plen = lerpTable(robinsonPLEN, absLatDeg: abs(lat))
            let pdfe = lerpTable(robinsonPDFE, absLatDeg: abs(lat))
            let sgn = lat >= 0 ? 1.0 : -1.0
            return SIMD2<Float>(
                Float((lam / .pi) * plen * planeScaleX),
                Float(sgn * pdfe * planeScaleY * 1.02)
            )

        case .mollweide:
            let theta = solveMollweideTheta(phi: phi)
            return SIMD2<Float>(
                Float((lam / .pi) * cos(theta) * planeScaleX),
                Float(sin(theta) * planeScaleY)
            )

        case .azimuthalEquidistant:
            let phi0 = azimuthalOrigin.lat * SphereMath.degToRad
            let lam0 = azimuthalOrigin.lon * SphereMath.degToRad
            let dLam = lam - lam0
            let sinPhi0 = sin(phi0), cosPhi0 = cos(phi0)
            let sinPhi = sin(phi), cosPhi = cos(phi)
            let cosDLam = cos(dLam)
            let cosC = max(-1.0, min(1.0, sinPhi0 * sinPhi + cosPhi0 * cosPhi * cosDLam))
            let c = acos(cosC)
            guard c > 1e-6 else { return .zero }
            let tx = cosPhi * sin(dLam)
            let ty = cosPhi0 * sinPhi - sinPhi0 * cosPhi * cosDLam
            let len = hypot(tx, ty)
            guard len > 1e-9 else {
                return c > .pi * 0.5 ? SIMD2<Float>(0, -1.28) : .zero
            }
            let r = (c / .pi) * 1.28
            return SIMD2<Float>(Float(tx / len * r), Float(ty / len * r))
        }
    }

    /// Exact inverse projection from XY plane back to geographic coordinates. Returns nil outside map boundary.
    public static func inverse(
        xy: SIMD2<Float>,
        projection: MapProjection,
        azimuthalOrigin: GeoPoint = GeoPoint(lat: 90, lon: 0)
    ) -> GeoPoint? {
        let x = Double(xy.x)
        let y = Double(xy.y)
        guard x.isFinite, y.isFinite else { return nil }

        switch projection {
        case .globe3D:
            let r2 = x * x + y * y
            guard r2 <= 1.0 else { return nil }
            let z = sqrt(1.0 - r2)
            return SphereMath.unitXYZToLatLon(SIMD3<Float>(Float(x), Float(y), Float(z)))

        case .equirectangular:
            let lon = (x / planeScaleX) * 180.0
            let lat = (y / planeScaleY) * 90.0
            guard abs(lon) <= 180.0, abs(lat) <= 90.0 else { return nil }
            return GeoPoint(lat: lat, lon: lon)

        case .mercator:
            let lon = (x / 1.52) * 180.0
            let yNorm = y / 1.52
            guard abs(lon) <= 180.0, abs(yNorm) <= 1.05 else { return nil }
            let lat = (2.0 * atan(exp(yNorm * .pi)) - .pi * 0.5) * SphereMath.radToDeg
            guard abs(lat) <= 85.5 else { return nil }
            return GeoPoint(lat: lat, lon: lon)

        case .robinson:
            let normY = abs(y) / (planeScaleY * 1.02)
            guard normY <= 1.001 else { return nil }
            let clampedY = min(1.0, normY)
            let sgn = y >= 0 ? 1.0 : -1.0
            var i0 = 0
            while i0 < 17 && robinsonPDFE[i0 + 1] < clampedY { i0 += 1 }
            let span = max(1e-9, robinsonPDFE[i0 + 1] - robinsonPDFE[i0])
            let t = (clampedY - robinsonPDFE[i0]) / span
            let absLat = (Double(i0) + t) * 5.0
            let plen = robinsonPLEN[i0] * (1.0 - t) + robinsonPLEN[i0 + 1] * t
            let lon = (x / (plen * planeScaleX)) * 180.0
            guard abs(lon) <= 180.0 else { return nil }
            return GeoPoint(lat: sgn * absLat, lon: lon)

        case .mollweide:
            let nx = x / planeScaleX
            let ny = y / planeScaleY
            guard (nx * nx + ny * ny) <= 1.002 else { return nil }
            let theta = asin(max(-1.0, min(1.0, ny)))
            let sinPhi = (2.0 * theta + sin(2.0 * theta)) / .pi
            let lat = asin(max(-1.0, min(1.0, sinPhi))) * SphereMath.radToDeg
            let cosT = cos(theta)
            let lon = cosT > 1e-6 ? (nx / cosT) * 180.0 : 0.0
            guard abs(lon) <= 180.0 else { return nil }
            return GeoPoint(lat: lat, lon: lon)

        case .azimuthalEquidistant:
            let nx = x / 1.28
            let ny = y / 1.28
            let rho = sqrt(nx * nx + ny * ny)
            guard rho <= 1.002 else { return nil }
            let c = min(.pi, rho * .pi)
            guard c > 1e-6 else { return azimuthalOrigin }
            let phi0 = azimuthalOrigin.lat * SphereMath.degToRad
            let lam0 = azimuthalOrigin.lon * SphereMath.degToRad
            let sinC = sin(c), cosC = cos(c)
            let sinPhi0 = sin(phi0), cosPhi0 = cos(phi0)
            let lat = asin(max(-1.0, min(1.0, cosC * sinPhi0 + (ny * sinC * cosPhi0) / rho))) * SphereMath.radToDeg
            let lon = (lam0 + atan2(nx * sinC, rho * cosPhi0 * cosC - ny * sinPhi0 * sinC)) * SphereMath.radToDeg
            return GeoPoint(lat: lat, lon: lon)
        }
    }

    private static func solveMollweideTheta(phi: Double) -> Double {
        let absPhi = abs(phi)
        guard absPhi < .pi * 0.5 - 1e-12 else { return phi < 0 ? -.pi * 0.5 : .pi * 0.5 }
        let sign = phi < 0 ? -1.0 : 1.0
        let target = .pi * sin(absPhi)
        // Near poles (triple root at ±π/2), solve in u = π/2 - θ where 2u - sin(2u) ≈ (4/3)u³.
        if absPhi > 1.45 {
            let rhs = .pi - target
            var u = pow(max(0.0, 0.75 * rhs), 1.0 / 3.0)
            for _ in 0..<8 {
                let denom = 2.0 - 2.0 * cos(2.0 * u)
                guard denom > 1e-14 else { break }
                let delta = (2.0 * u - sin(2.0 * u) - rhs) / denom
                u -= delta
                if abs(delta) < 1e-12 { break }
            }
            return sign * max(0.0, min(.pi * 0.5, .pi * 0.5 - u))
        }
        var theta = absPhi
        for _ in 0..<8 {
            let denom = 2.0 + 2.0 * cos(2.0 * theta)
            guard abs(denom) > 1e-10 else { break }
            let delta = (2.0 * theta + sin(2.0 * theta) - target) / denom
            theta -= delta
            if abs(delta) < 1e-9 { break }
        }
        return sign * max(0.0, min(.pi * 0.5, theta))
    }

    /// World 3D position for a lat/lon point under the active projection (flat maps lie on z = 0).
    public static func project3D(
        point: GeoPoint,
        projection: MapProjection,
        azimuthalOrigin: GeoPoint = GeoPoint(lat: 90, lon: 0),
        altitudeOffset: Float = 0
    ) -> SIMD3<Float> {
        if projection == .globe3D {
            return SphereMath.latLonToUnitXYZ(latDeg: point.lat, lonDeg: point.lon) * (1.0 + altitudeOffset)
        }
        let xy = forward(point: point, projection: projection, azimuthalOrigin: azimuthalOrigin)
        return SIMD3<Float>(xy.x, xy.y, altitudeOffset)
    }
}
