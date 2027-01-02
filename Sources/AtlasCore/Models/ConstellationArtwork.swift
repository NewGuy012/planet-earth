import Foundation
import simd

/// Celestial-atlas vector line-art outlines for 30 iconic constellations,
/// defined in each constellation's normalized tangent-plane coordinates.
public enum ConstellationArtwork {
    public struct Point2: Sendable, Hashable {
        public let x: Float
        public let y: Float
        public init(_ x: Float, _ y: Float) { self.x = x; self.y = y }
    }

    public struct Stroke: Sendable, Hashable {
        public let points: [Point2]
        public let closed: Bool
        public let smooth: Bool
        public init(_ pts: [(Float, Float)], closed: Bool = false, smooth: Bool = false) {
            self.points = pts.map { Point2($0.0, $0.1) }
            self.closed = closed
            self.smooth = smooth
        }
    }

    public struct TangentFrame: Sendable {
        let forward: SIMD3<Float>
        let screenRight: SIMD3<Float>
        let screenUp: SIMD3<Float>
        let centerU: Float
        let centerV: Float
        let halfExtent: Float

        func unitXYZ(forNormalized pt: Point2) -> SIMD3<Float> {
            let u = centerU + pt.x * halfExtent
            let v = centerV + pt.y * halfExtent
            let r2 = u * u + v * v
            let scale: Float = r2 > 0.92 ? sqrt(0.92 / r2) : 1.0
            let us = u * scale
            let vs = v * scale
            let w = sqrt(max(0.08, 1.0 - us * us - vs * vs))
            return simd_normalize(forward * w + screenRight * us + screenUp * vs)
        }

        public func normalized(fromUnitXYZ p: SIMD3<Float>) -> Point2 {
            let inv = 1.0 / max(1e-5, halfExtent)
            return Point2((simd_dot(p, screenRight) - centerU) * inv, (simd_dot(p, screenUp) - centerV) * inv)
        }
    }

    public static func strokes(for constellationID: String) -> [Stroke]? {
        catalog[constellationID]
    }

    private static let cachedSampledStrokes: [String: [[Point2]]] = catalog.mapValues { strokes in
        strokes.map { sampledPoints(for: $0, subdivisions: 8) }
    }

    /// Returns cached default-subdivision (8) sampled stroke polylines and closed flags for a constellation ID.
    public static func sampledStrokes(for constellationID: String) -> [(points: [Point2], closed: Bool)]? {
        guard let strokes = catalog[constellationID], let sampled = cachedSampledStrokes[constellationID] else { return nil }
        return zip(strokes, sampled).compactMap { stroke, pts in
            pts.count >= 2 ? (pts, stroke.closed) : nil
        }
    }

    public static func tangentFrame(for constellation: Constellation) -> TangentFrame {
        let f = SphereMath.raDecToUnitXYZ(raDeg: Double(constellation.centroidRA), decDeg: Double(constellation.centroidDec))
        let segs = constellation.segments
        var pts: [SIMD3<Float>] = []
        pts.reserveCapacity(segs.count / 2)
        var i = 0
        while i + 1 < segs.count {
            pts.append(SphereMath.raDecToUnitXYZ(raDeg: Double(segs[i]), decDeg: Double(segs[i + 1])))
            i += 2
        }
        return tangentFrame(center: f, pointsXYZ: pts)
    }

    static func tangentFrame(center f: SIMD3<Float>, pointsXYZ: [SIMD3<Float>]) -> TangentFrame {
        var sr = simd_cross(f, SIMD3<Float>(0, 1, 0))
        sr = simd_length_squared(sr) < 1e-6 ? SIMD3<Float>(1, 0, 0) : simd_normalize(sr)
        let su = simd_normalize(simd_cross(sr, f))

        var minU = Float.greatestFiniteMagnitude, maxU = -Float.greatestFiniteMagnitude
        var minV = Float.greatestFiniteMagnitude, maxV = -Float.greatestFiniteMagnitude
        for p in pointsXYZ {
            let u = simd_dot(p, sr)
            let v = simd_dot(p, su)
            minU = min(minU, u); maxU = max(maxU, u)
            minV = min(minV, v); maxV = max(maxV, v)
        }
        guard minU <= maxU else {
            return TangentFrame(forward: f, screenRight: sr, screenUp: su, centerU: 0, centerV: 0, halfExtent: 0.1)
        }
        let cx = (minU + maxU) * 0.5
        let cy = (minV + maxV) * 0.5
        let half = max(maxU - minU, maxV - minV, 0.05) * 0.5
        return TangentFrame(forward: f, screenRight: sr, screenUp: su, centerU: cx, centerV: cy, halfExtent: half)
    }

    /// Evaluates a stroke into smooth corner-preserving centripetal cubic curves (`smooth == true` curves every vertex;
    /// otherwise gentle organic bends curve smoothly while sharp corners stay crisp).
    public static func sampledPoints(for stroke: Stroke, subdivisions: Int = 8) -> [Point2] {
        let pts = stroke.points
        let n = pts.count
        guard n >= 2 else { return pts }
        if n < 3 || (!stroke.smooth && n < 4) {
            return stroke.closed ? (pts + [pts[0]]) : pts
        }
        let segCount = stroke.closed ? n : (n - 1)
        let sub = max(1, subdivisions)
        func at(_ idx: Int) -> Point2 {
            if stroke.closed { return pts[((idx % n) + n) % n] }
            return pts[max(0, min(n - 1, idx))]
        }
        func dist(_ a: Point2, _ b: Point2) -> Float {
            hypot(b.x - a.x, b.y - a.y)
        }
        func smoothstep(_ e0: Float, _ e1: Float, _ x: Float) -> Float {
            let t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
            return t * t * (3.0 - 2.0 * t)
        }

        var segLengths: [Float] = []
        segLengths.reserveCapacity(segCount)
        for i in 0..<segCount {
            segLengths.append(dist(pts[i], pts[(i + 1) % n]))
        }

        var tangents: [(tx: Float, ty: Float, w: Float)] = []
        tangents.reserveCapacity(n)
        for i in 0..<n {
            if !stroke.closed && (i == 0 || i == n - 1) {
                tangents.append((0, 0, 0))
                continue
            }
            let pm = at(i - 1), p = at(i), pp = at(i + 1)
            let v1x = p.x - pm.x, v1y = p.y - pm.y
            let v2x = pp.x - p.x, v2y = pp.y - p.y
            let l1 = max(1e-5, segLengths[(i + segCount - 1) % segCount])
            let l2 = max(1e-5, segLengths[i % segCount])
            let cosTurn = (v1x * v2x + v1y * v2y) / (l1 * l2)
            // Keep sharp corners (>~84° turn) crisp on non-smooth outlines while smoothing organic bends.
            let w: Float = stroke.smooth ? 1.0 : smoothstep(0.10, 0.52, cosTurn)
            let dt1 = sqrt(l1), dt2 = sqrt(l2)
            let tx = (v1x / l1 * dt2 + v2x / l2 * dt1) / (dt1 + dt2)
            let ty = (v1y / l1 * dt2 + v2y / l2 * dt1) / (dt1 + dt2)
            let tlen = max(1e-5, hypot(tx, ty))
            tangents.append((tx / tlen, ty / tlen, w))
        }

        var out: [Point2] = []
        out.reserveCapacity(segCount * sub + 1)
        for i in 0..<segCount {
            let i1 = i % n, i2 = (i + 1) % n
            let p1 = pts[i1], p2 = pts[i2]
            let t1 = tangents[i1], t2 = tangents[i2]
            if t1.w < 1e-3 && t2.w < 1e-3 {
                out.append(p1)
                continue
            }
            let segL = segLengths[i]
            let prevL = (stroke.closed || i > 0) ? segLengths[(i + segCount - 1) % segCount] : segL
            let nextL = (stroke.closed || i + 1 < n - 1) ? segLengths[(i + 1) % segCount] : segL
            let m1Scale = stroke.smooth ? segL * 0.36 : min(segL, prevL * 1.15) * 0.36 * t1.w
            let m2Scale = stroke.smooth ? segL * 0.36 : min(segL, nextL * 1.15) * 0.36 * t2.w
            let m1x = (!stroke.closed && i == 0) ? (p2.x - p1.x) * 0.33 * t2.w : t1.tx * m1Scale
            let m1y = (!stroke.closed && i == 0) ? (p2.y - p1.y) * 0.33 * t2.w : t1.ty * m1Scale
            let m2x = (!stroke.closed && i == segCount - 1) ? (p2.x - p1.x) * 0.33 * t1.w : t2.tx * m2Scale
            let m2y = (!stroke.closed && i == segCount - 1) ? (p2.y - p1.y) * 0.33 * t1.w : t2.ty * m2Scale
            let b1x = p1.x + m1x, b1y = p1.y + m1y
            let b2x = p2.x - m2x, b2y = p2.y - m2y
            for s in 0..<sub {
                let t = Float(s) / Float(sub)
                let u = 1.0 - t
                let u2 = u * u, t2f = t * t
                let x = u2 * u * p1.x + 3.0 * u2 * t * b1x + 3.0 * u * t2f * b2x + t2f * t * p2.x
                let y = u2 * u * p1.y + 3.0 * u2 * t * b1y + 3.0 * u * t2f * b2y + t2f * t * p2.y
                out.append(Point2(x, y))
            }
        }
        out.append(stroke.closed ? pts[0] : pts[n - 1])
        return out
    }

    /// Precomputes flat unit-sphere line-pair segments [a0, b0, a1, b1, ...] for Metal world-line rendering.
    static func unitSegmentsXYZ(for constellation: Constellation, center: SIMD3<Float>, pointsXYZ: [SIMD3<Float>]) -> [SIMD3<Float>] {
        guard let sampledList = cachedSampledStrokes[constellation.id] else { return [] }
        let frame = tangentFrame(center: center, pointsXYZ: pointsXYZ)
        var verts: [SIMD3<Float>] = []
        for sampled in sampledList {
            guard sampled.count >= 2 else { continue }
            verts.reserveCapacity(verts.count + (sampled.count - 1) * 2)
            var prev = frame.unitXYZ(forNormalized: sampled[0])
            for idx in 1..<sampled.count {
                let cur = frame.unitXYZ(forNormalized: sampled[idx])
                verts.append(prev)
                verts.append(cur)
                prev = cur
            }
        }
        return verts
    }

    // Coordinates aligned to each constellation's tangent plane in [-1, 1] space
    // (screenRight = -RA direction matching the real night sky, screenUp = +Dec North).
    private static let catalog: [String: [Stroke]] = [
        // 1. Orion — The Hunter (raised club left, lion-skin shield/bow right, belt, sword, tunic)
        "Ori": [
            Stroke([(-0.18, 0.24), (-0.17, 0.39), (-0.08, 0.45), (0.01, 0.39), (0.02, 0.24), (-0.08, 0.19)], closed: true, smooth: true),
            Stroke([(-0.46, 0.18), (-0.24, 0.22), (-0.08, 0.18), (0.14, 0.12), (0.20, -0.02), (0.06, -0.34), (0.16, -0.58), (0.04, -0.62), (-0.08, -0.64), (-0.20, -0.61), (-0.32, -0.56), (-0.22, -0.34), (-0.42, -0.04)], closed: true),
            Stroke([(-0.46, 0.18), (-0.58, 0.32), (-0.72, 0.56), (-0.64, 0.66), (-0.50, 0.36), (-0.36, 0.18)]),
            Stroke([(-0.72, 0.58), (-0.60, 0.96), (-0.50, 1.08), (-0.34, 1.00), (-0.43, 0.86), (-0.57, 0.60)], closed: true),
            Stroke([(0.14, 0.12), (0.44, 0.26), (0.64, 0.35), (0.64, 0.26), (0.36, 0.10), (0.16, 0.02)]),
            // Bow & curved lion-skin shield
            Stroke([(0.30, 0.74), (0.48, 0.68), (0.62, 0.54), (0.72, 0.28), (0.74, 0.06), (0.67, -0.18), (0.52, -0.30), (0.46, -0.22), (0.59, -0.06), (0.60, 0.24), (0.49, 0.48), (0.31, 0.64)], closed: true, smooth: true),
            Stroke([(0.31, 0.69), (0.50, -0.26)]),
            Stroke([(-0.22, -0.50), (-0.08, -0.45), (0.06, -0.39)]),
            Stroke([(-0.02, -0.48), (0.10, -0.72), (0.03, -0.76), (-0.08, -0.52)]),
            Stroke([(0.11, -0.58), (0.20, -0.78), (0.32, -0.94), (0.20, -0.98), (0.06, -0.80), (-0.02, -0.62)]),
            Stroke([(-0.18, -0.58), (-0.24, -0.82), (-0.34, -1.02), (-0.22, -1.04), (-0.11, -0.82), (-0.08, -0.62)]),
        ],

        // 2. Ursa Major — Great Bear (long tail = Big Dipper handle, snout right, 4 bear legs)
        "UMa": [
            Stroke([
                // Bushy tail top -> rump -> humped bear shoulders -> neck -> rounded ears -> snout
                (-1.05, 0.36), (-0.92, 0.50), (-0.72, 0.58), (-0.50, 0.54),
                (-0.34, 0.58), (-0.10, 0.62), (0.14, 0.72), (0.38, 0.76),
                (0.50, 0.88), (0.58, 0.78), (0.66, 0.88), (0.72, 0.78),
                (0.96, 0.78), (1.02, 0.68), (0.86, 0.58), (0.62, 0.56),
                // Chest -> outstretched upper front leg & paw
                (0.60, 0.40), (0.76, 0.30), (1.04, 0.20), (1.08, 0.08),
                (0.94, 0.06), (0.70, 0.16), (0.48, 0.26),
                // Lower front leg & clawed paw
                (0.38, 0.06), (0.52, -0.18), (0.58, -0.28), (0.44, -0.34),
                (0.32, -0.24), (0.20, -0.02),
                // Deep furry belly
                (0.08, -0.02), (-0.02, -0.06),
                // Middle/rear leg dropping to -0.78
                (0.06, -0.38), (0.04, -0.74), (-0.08, -0.80), (-0.18, -0.72),
                (-0.18, -0.38), (-0.28, -0.06),
                // Hind haunch & underside of tail
                (-0.44, 0.18), (-0.58, 0.36), (-0.78, 0.40), (-0.98, 0.28)
            ], closed: true),
            // Shoulder fur & eye detail
            Stroke([(0.12, 0.58), (0.20, 0.32), (0.14, 0.12)], smooth: true),
            Stroke([(0.78, 0.70), (0.82, 0.70)]),
        ],

        // 3. Cassiopeia — Seated Queen on an ornate high-backed Throne (framing the W)
        "Cas": [
            // Ornate high-backed chair / throne frame tracing W starline
            Stroke([(-1.08, 1.02), (-0.98, 0.98), (-0.82, 0.18), (-0.14, 0.04), (0.08, -0.82), (0.98, -0.50), (1.06, -0.62), (0.08, -1.04), (-0.12, -0.12), (-0.86, 0.02), (-1.10, 0.94)], closed: true),
            // Finial knob atop throne post
            Stroke([(-1.12, 1.06), (-1.04, 1.16), (-0.96, 1.06), (-1.04, 0.98)], closed: true),
            // Queen's head & 3-point crown
            Stroke([(-0.40, 0.34), (-0.42, 0.50), (-0.28, 0.60), (-0.14, 0.50), (-0.16, 0.32), (-0.28, 0.26)], closed: true, smooth: true),
            Stroke([(-0.40, 0.56), (-0.44, 0.76), (-0.34, 0.66), (-0.28, 0.80), (-0.22, 0.66), (-0.12, 0.74), (-0.16, 0.56)]),
            // Seated robe, waist, lap & outstretched feet on footrest
            Stroke([(-0.44, 0.22), (-0.64, -0.02), (-0.48, -0.04), (-0.18, -0.06), (0.14, -0.26), (0.58, -0.44), (0.70, -0.60), (0.48, -0.68), (0.18, -0.66), (0.06, -0.16), (-0.18, 0.24)], closed: true),
            // Raised arm holding a slender royal scepter/mirror
            Stroke([(-0.14, 0.22), (0.10, 0.34), (0.28, 0.52)]),
            Stroke([(0.20, 0.56), (0.30, 0.68), (0.40, 0.58), (0.30, 0.46)], closed: true, smooth: true),
        ],

        // 4. Cygnus — Graceful Flying Swan with wide scalloped feathered wings
        "Cyg": [
            // Plump swan torso, arched S-neck & beak (top-right), pointed tail (bottom-left)
            Stroke([
                (-0.96, -0.92), (-0.62, -0.78), (-0.26, -0.52), (-0.06, -0.28),
                (0.28, 0.14), (0.50, 0.52), (0.58, 0.86), (0.76, 1.06),
                (0.84, 1.02), (0.70, 0.84), (0.64, 0.48), (0.48, 0.08),
                (0.18, -0.32), (-0.18, -0.68), (-0.66, -0.96)
            ], closed: true, smooth: true),
            // Broad feathered upper-left wing
            Stroke([
                (-0.08, -0.04), (-0.22, 0.24), (-0.42, 0.54), (-0.66, 0.72),
                (-0.56, 0.48), (-0.70, 0.44), (-0.52, 0.24), (-0.62, 0.18),
                (-0.42, 0.04), (-0.48, -0.08), (-0.22, -0.20)
            ], closed: true),
            // Broad feathered lower-right wing
            Stroke([
                (0.12, -0.18), (0.42, -0.38), (0.72, -0.66), (0.98, -1.04),
                (0.70, -0.92), (0.64, -1.02), (0.46, -0.80), (0.38, -0.88),
                (0.24, -0.66), (0.14, -0.70), (-0.04, -0.36)
            ], closed: true),
        ],

        // 5. Scorpius — Fierce Scorpion (twin pincers top-right, segmented tail & stinger bottom-left)
        "Sco": [
            Stroke([
                (0.68, 0.72), (0.46, 0.60), (0.28, 0.42), (0.10, 0.14), (0.04, -0.20),
                (0.04, -0.54), (0.02, -0.92), (-0.34, -1.04), (-0.74, -1.06),
                (-0.98, -0.82), (-0.90, -0.64), (-0.74, -0.46), (-0.82, -0.68),
                (-0.84, -0.82), (-0.64, -0.92), (-0.32, -0.88), (-0.14, -0.76),
                (-0.14, -0.42), (-0.16, -0.12), (0.08, 0.32), (0.28, 0.54), (0.50, 0.68)
            ], closed: true, smooth: true),
            // Upper pincer claw
            Stroke([(0.62, 0.68), (0.76, 0.84), (0.78, 1.06), (0.88, 0.90), (0.98, 1.04), (0.98, 0.78), (0.74, 0.60)]),
            // Lower pincer claw
            Stroke([(0.62, 0.62), (0.82, 0.62), (1.04, 0.48), (0.90, 0.44), (1.00, 0.32), (0.78, 0.38), (0.54, 0.54)]),
            // Curved scorpion legs
            Stroke([(0.20, 0.36), (-0.04, 0.44), (-0.18, 0.28)]),
            Stroke([(0.12, 0.18), (-0.16, 0.22), (-0.30, 0.04)]),
            Stroke([(0.06, -0.02), (-0.24, -0.02), (-0.38, -0.20)]),
            Stroke([(0.34, 0.42), (0.58, 0.34), (0.68, 0.16)]),
            Stroke([(0.22, 0.22), (0.46, 0.14), (0.54, -0.06)]),
        ],

        // 6. Taurus — Charging Bull (sculpted snout, long curved horns, humped shoulders & front hooves)
        "Tau": [
            // Bull head, neck hump, barrel chest & forequarters
            Stroke([
                (-0.22, 0.06), (-0.12, 0.22), (0.02, 0.34), (0.22, 0.38), (0.34, 0.46),
                (0.58, 0.32), (0.86, 0.04), (1.08, -0.24), (1.06, -0.52),
                (0.84, -0.50), (0.58, -0.34), (0.32, -0.22), (0.08, -0.06), (-0.10, -0.04)
            ], closed: true),
            // Bull nostril/jaw contour
            Stroke([(-0.18, 0.08), (-0.08, -0.02), (0.04, 0.04)]),
            // Upper sweeping bull horn (Elnath)
            Stroke([(0.02, 0.30), (-0.22, 0.56), (-0.50, 0.80), (-0.80, 1.04), (-0.64, 0.72), (-0.36, 0.42), (0.08, 0.22)], smooth: true),
            // Lower sweeping bull horn (Zeta Tauri)
            Stroke([(-0.14, 0.18), (-0.44, 0.34), (-0.76, 0.46), (-1.06, 0.54), (-0.76, 0.32), (-0.42, 0.18), (-0.06, 0.10)], smooth: true),
            // Ear behind brow
            Stroke([(0.16, 0.34), (0.24, 0.52), (0.36, 0.40)]),
            // Bent front leg left & reaching foreleg right with split hooves
            Stroke([(0.44, -0.28), (0.48, -0.54), (0.38, -0.70), (0.28, -0.66), (0.36, -0.48), (0.30, -0.22)]),
            Stroke([(0.92, -0.48), (0.98, -0.76), (0.86, -1.04), (0.74, -1.02), (0.82, -0.74), (0.74, -0.46)]),
        ],

        // 7. Leo — Regal Lion (fluffy mane, rounded ears, arched cat back, legs & tufted tail)
        "Leo": [
            Stroke([
                // Tail base -> arched spine -> neck -> fluffy mane spikes -> ears -> muzzle -> jaw -> mane chest
                (-1.00, -0.28), (-0.82, 0.02), (-0.54, 0.18), (-0.26, 0.20), (0.14, 0.14),
                (0.38, 0.30), (0.48, 0.48), (0.62, 0.58), (0.72, 0.66), (0.80, 0.58),
                (0.92, 0.56), (1.06, 0.42), (1.04, 0.28), (0.88, 0.24), (0.84, 0.12),
                (0.76, -0.04), (0.84, -0.18), (0.76, -0.26), (0.74, -0.44),
                // Front paw (Regulus)
                (0.88, -0.52), (0.82, -0.60), (0.58, -0.56), (0.56, -0.34),
                // Tucked feline belly -> rear haunch -> rear paw
                (0.28, -0.24), (-0.18, -0.24), (-0.36, -0.36), (-0.36, -0.50),
                (-0.56, -0.50), (-0.58, -0.30), (-0.78, -0.24)
            ], closed: true),
            // Tufted lion tail tip
            Stroke([(-1.00, -0.28), (-1.14, -0.42), (-1.04, -0.52), (-0.94, -0.40)], closed: true, smooth: true),
            // Inner curved mane line
            Stroke([(0.44, 0.32), (0.36, 0.12), (0.44, -0.06), (0.58, -0.20)], smooth: true),
        ],

        // 8. Crux — Ornate Flared Southern Cross
        "Cru": [
            Stroke([
                (0.06, 1.08), (0.19, 0.80), (0.13, 0.44), (0.48, 0.48), (0.78, 0.39),
                (0.50, 0.24), (0.14, 0.20), (0.18, -0.76), (0.06, -1.08), (-0.06, -0.76),
                (-0.02, 0.16), (-0.46, 0.14), (-0.78, 0.19), (-0.46, 0.34),
                (-0.02, 0.38), (-0.08, 0.80)
            ], closed: true),
            Stroke([(0.06, 0.22), (0.20, 0.36), (0.06, 0.50), (-0.08, 0.36)], closed: true),
        ],

        // 9. Andromeda — Chained Princess in Flowing Gown
        "And": [
            // Head & flowing hair (Alpheratz)
            Stroke([(0.58, 0.40), (0.64, 0.58), (0.82, 0.58), (0.92, 0.42), (0.84, 0.24), (0.66, 0.24)], closed: true, smooth: true),
            // Shoulders -> fitted waist -> flared billowing skirt (down-left)
            Stroke([(0.60, 0.28), (0.34, 0.14), (0.08, -0.06), (-0.08, -0.24), (-0.28, -0.50), (-0.54, -0.88), (-0.18, -0.88), (0.06, -0.66), (0.30, -0.56), (0.16, -0.34), (0.10, -0.22), (0.28, 0.00), (0.58, 0.14)], closed: true),
            // Upper arm reaching up-left + wrist shackle
            Stroke([(0.34, 0.14), (-0.08, 0.30), (-0.36, 0.64), (-0.64, 0.82)]),
            Stroke([(-0.74, 0.82), (-0.64, 0.92), (-0.56, 0.82), (-0.66, 0.72)], closed: true),
            // Lower arm reaching left + wrist shackle
            Stroke([(0.12, -0.06), (-0.42, 0.04), (-0.76, 0.32), (-1.04, 0.54)]),
            Stroke([(-1.12, 0.54), (-1.02, 0.64), (-0.94, 0.54), (-1.04, 0.44)], closed: true),
            // Soft chain drape between shackles
            Stroke([(-0.68, 0.80), (-0.82, 0.70), (-0.98, 0.58)], smooth: true),
        ],

        // 10. Pegasus — Winged Horse leaping upside-down (Great Square + arched wing + equine head)
        "Peg": [
            // Sleek equine barrel, arched horse neck, sculpted muzzle & ears (bottom-right)
            Stroke([
                // Rump -> back -> shoulder -> raised front legs base
                (-0.98, -0.14), (-1.04, 0.18), (-0.84, 0.62), (-0.44, 0.62), (-0.06, 0.54),
                // Chest sweeping down-right into arched horse neck & sculpted head
                (0.08, 0.18), (0.04, -0.14), (0.34, -0.44), (0.64, -0.78), (0.86, -0.76),
                (1.06, -0.58), (0.98, -0.44), (0.74, -0.48), (0.66, -0.34), (0.58, -0.46),
                (0.42, -0.26), (0.14, 0.02), (-0.10, -0.22), (-0.54, -0.26)
            ], closed: true),
            // Dramatic swept feathered wing rising from shoulder/back
            Stroke([
                (-0.84, 0.62), (-0.98, 0.84), (-0.82, 0.98), (-0.64, 0.92),
                (-0.46, 1.00), (-0.28, 0.88), (-0.12, 0.78), (-0.06, 0.54)
            ], smooth: true),
            // Swept trailing feather vanes
            Stroke([(-0.80, 0.94), (-0.64, 0.62)], smooth: true),
            Stroke([(-0.52, 0.96), (-0.42, 0.62)], smooth: true),
            Stroke([(-0.28, 0.86), (-0.24, 0.58)], smooth: true),
            // Upper galloping horse foreleg with bent knee & hoof
            Stroke([(-0.04, 0.52), (0.28, 0.60), (0.62, 0.76), (0.72, 0.70), (0.64, 0.64), (0.28, 0.48), (0.02, 0.36)]),
            // Lower galloping horse foreleg
            Stroke([(0.06, 0.28), (0.42, 0.26), (0.70, 0.34), (1.02, 0.36), (0.98, 0.26), (0.68, 0.22), (0.14, 0.14)]),
        ],

        // 11. Gemini — Twin Brothers side by side holding hands
        "Gem": [
            // Twin 1 (Castor): head, shoulder, tunic, two legs
            Stroke([(-0.78, 0.82), (-0.66, 0.88), (-0.62, 1.02), (-0.74, 1.08), (-0.86, 1.00), (-0.86, 0.86)], closed: true, smooth: true),
            Stroke([(-0.64, 0.82), (-0.28, 0.76), (0.28, 0.36), (0.86, 0.10), (1.06, 0.08), (1.00, -0.04), (0.78, -0.04), (0.22, 0.18), (-0.24, 0.54), (-0.56, 0.68)]),
            Stroke([(-0.34, 0.66), (-0.50, 0.40), (-0.68, 0.26)]),
            // Twin 2 (Pollux): head, shoulder, tunic, two legs
            Stroke([(-1.04, 0.44), (-0.92, 0.50), (-0.88, 0.64), (-1.00, 0.70), (-1.12, 0.62), (-1.10, 0.48)], closed: true, smooth: true),
            Stroke([(-0.88, 0.46), (-0.68, 0.26), (-0.42, -0.04), (-0.06, -0.22), (0.58, -0.56), (0.44, -0.94), (0.30, -0.98), (0.36, -0.66), (-0.18, -0.34), (-0.54, -0.14), (-0.80, 0.22)]),
            // Linked outer arms
            Stroke([(-0.46, -0.06), (-0.42, -0.62), (-0.52, -0.64), (-0.58, -0.10)]),
            Stroke([(-0.66, 0.72), (-0.86, 0.50)]),
        ],

        // 12. Sagittarius — Centaur Archer with Bow & Drawn Arrow
        "Sgr": [
            Stroke([(-0.34, 0.88), (-0.30, 1.06), (-0.16, 1.04), (-0.14, 0.86), (-0.24, 0.78)], closed: true, smooth: true),
            Stroke([(-0.22, 0.78), (-0.02, 0.60), (0.14, 0.34), (0.04, 0.04), (-0.24, 0.16), (-0.38, 0.44), (-0.30, 0.76)]),
            Stroke([(0.88, 0.56), (0.62, 0.30), (0.68, -0.06), (0.58, -0.38), (0.64, -0.60)], smooth: true),
            Stroke([(0.88, 0.56), (0.64, -0.60)]),
            Stroke([(-0.18, 0.44), (0.94, -0.14)]),
            Stroke([(0.80, -0.18), (0.96, -0.15), (0.86, -0.02)]),
            Stroke([(-0.18, 0.22), (-0.52, 0.42), (-0.86, 0.32), (-0.94, -0.04), (-0.88, -0.44), (-0.78, -0.88), (-0.66, -0.86), (-0.74, -0.34), (-0.36, -0.06), (-0.36, -0.72), (-0.32, -1.04), (-0.22, -1.00), (-0.22, -0.64), (-0.04, -0.14)], smooth: true),
        ],

        // 13. Lyra — Classical Greek Lyre / Harp
        "Lyr": [
            Stroke([(-0.74, -0.96), (-0.42, -1.08), (-0.06, -0.92), (-0.04, -0.66), (-0.34, -0.64), (-0.68, -0.74)], closed: true, smooth: true),
            Stroke([(-0.68, -0.76), (-0.56, -0.22), (-0.40, 0.24), (-0.12, 0.54), (0.18, 0.94)], smooth: true),
            Stroke([(-0.08, -0.68), (0.12, -0.14), (0.34, 0.32), (0.72, 0.76)], smooth: true),
            Stroke([(0.14, 1.02), (0.32, 1.08), (0.74, 0.80), (0.68, 0.68), (0.28, 0.92)], closed: true),
            Stroke([(-0.56, -0.76), (0.18, 0.92)]),
            Stroke([(-0.42, -0.72), (0.32, 0.86)]),
            Stroke([(-0.28, -0.68), (0.46, 0.80)]),
            Stroke([(-0.14, -0.66), (0.60, 0.74)]),
        ],

        // 14. Canis Major — Proud Seated/Leaping Great Hound (facing up-left, tail lower-right)
        "CMa": [
            Stroke([
                // Snout -> brow -> perked ear -> back of head/neck -> arched back -> haunch -> hind paw
                (-0.48, 0.64), (-0.30, 0.86), (-0.14, 1.08), (-0.02, 1.00), (0.04, 0.76),
                (0.18, 0.56),
                // Reaching raised front leg (right)
                (0.56, 0.48), (0.80, 0.40), (0.76, 0.30), (0.22, 0.36),
                // Slender dog waist & chest
                (0.06, 0.14), (-0.14, -0.44), (-0.10, -0.72),
                // Sweeping curved tail (bottom-right)
                (0.38, -0.82), (0.84, -1.00), (0.80, -1.08), (0.32, -0.96), (-0.22, -0.90),
                // Standing hind leg (bottom-left)
                (-0.46, -0.72), (-0.78, -1.04), (-0.88, -0.98), (-0.54, -0.62),
                // Belly & chest back up to Sirius collar & throat
                (-0.28, -0.26), (-0.08, 0.18), (-0.24, 0.38), (-0.44, 0.48)
            ], closed: true),
            // Collar line across chest
            Stroke([(-0.20, 0.42), (0.14, 0.52)]),
            // Ear flap crease
            Stroke([(-0.14, 0.90), (-0.08, 0.68)]),
        ],

        // 15. Aries — Curled-Horn Ram facing right
        "Ari": [
            Stroke([
                // Woolly arched back -> neck -> ram brow -> blunt snout -> jaw -> chest
                (-1.02, 0.52), (-0.96, 0.68), (-0.64, 0.74), (-0.26, 0.66), (0.18, 0.46),
                (0.58, 0.24), (0.88, 0.02), (1.06, -0.36), (1.06, -0.58), (0.94, -0.64),
                (0.76, -0.52), (0.64, -0.26),
                // Bent front ram leg & hoof
                (0.52, -0.48), (0.44, -0.72), (0.32, -0.68), (0.38, -0.42), (0.32, -0.18),
                // Fluffy belly
                (-0.14, -0.12), (-0.48, -0.02),
                // Rear leg & hoof
                (-0.62, -0.30), (-0.78, -0.38), (-0.84, -0.28), (-0.70, 0.00),
                // Curled stubby tail
                (-1.00, 0.18), (-1.12, 0.34)
            ], closed: true),
            // Twin swept-back horns / ear detail
            Stroke([(0.66, 0.18), (0.58, 0.42), (0.36, 0.46), (0.20, 0.30), (0.24, 0.08), (0.42, 0.06), (0.44, 0.20)], smooth: true),
            Stroke([(0.68, 0.14), (0.82, 0.28), (0.86, 0.10)]),
            // Wool scallop accent along back
            Stroke([(-0.74, 0.44), (-0.54, 0.48), (-0.34, 0.36), (-0.14, 0.36)], smooth: true),
        ],

        // 16. Cancer — Broad-Shelled Crab with Two Arched Claws & Walking Legs
        "Cnc": [
            // Wide scalloped crab carapace
            Stroke([(-0.56, 0.06), (-0.44, 0.34), (-0.14, 0.44), (0.16, 0.34), (0.26, 0.06), (0.14, -0.22), (-0.14, -0.30), (-0.44, -0.22)], closed: true),
            // Eye stalks
            Stroke([(-0.24, 0.42), (-0.28, 0.56)]),
            Stroke([(-0.04, 0.42), (0.00, 0.56)]),
            // Upper claw curving into open crescent pincer
            Stroke([(-0.18, 0.42), (-0.22, 0.72), (-0.38, 0.94), (-0.26, 1.08), (-0.20, 0.90), (-0.10, 1.08), (0.00, 0.92), (-0.10, 0.72), (-0.10, 0.42)]),
            // Bottom-left open pincer claw
            Stroke([(-0.34, -0.24), (-0.52, -0.54), (-0.74, -0.70), (-0.64, -0.84), (-0.54, -0.68), (-0.46, -0.86), (-0.34, -0.70), (-0.22, -0.28)]),
            // Bottom-right open pincer claw
            Stroke([(0.12, -0.18), (0.36, -0.58), (0.58, -0.92), (0.48, -1.08), (0.38, -0.88), (0.28, -1.06), (0.20, -0.88), (0.04, -0.26)]),
            // Three jointed crab legs on each side
            Stroke([(-0.52, 0.24), (-0.78, 0.38), (-0.90, 0.20)]),
            Stroke([(-0.56, 0.06), (-0.84, 0.08), (-0.96, -0.12)]),
            Stroke([(-0.50, -0.12), (-0.76, -0.22), (-0.86, -0.42)]),
            Stroke([(0.20, 0.24), (0.48, 0.38), (0.60, 0.20)]),
            Stroke([(0.26, 0.06), (0.54, 0.08), (0.66, -0.12)]),
            Stroke([(0.18, -0.12), (0.46, -0.22), (0.56, -0.42)]),
        ],

        // 17. Virgo — Winged Maiden in Flowing Gown holding a wheat stalk
        "Vir": [
            Stroke([(0.06, 0.44), (0.14, 0.62), (0.28, 0.58), (0.32, 0.40), (0.20, 0.32)], closed: true, smooth: true),
            Stroke([(0.24, 0.32), (0.44, 0.06), (0.12, -0.26), (-0.10, -0.58), (-0.68, -0.38), (-1.04, -0.32), (-1.02, 0.14), (-0.48, 0.16), (-0.18, 0.08), (0.08, 0.22)], closed: true),
            Stroke([(0.42, 0.06), (0.72, 0.00), (0.98, 0.08), (1.02, 0.34)]),
            // Feathered maiden wing
            Stroke([(-0.08, 0.12), (-0.34, 0.44), (-0.74, 0.50), (-0.56, 0.32), (-0.70, 0.26), (-0.44, 0.16)]),
        ],

        // 18. Libra — Balanced Celestial Scales
        "Lib": [
            Stroke([(0.00, 1.04), (-0.06, 1.12), (-0.12, 1.04), (-0.06, 0.96)], closed: true),
            Stroke([(-0.06, 0.96), (-0.06, 0.40)]),
            Stroke([(-0.62, 0.50), (-0.06, 0.42), (0.64, 0.30)]),
            Stroke([(-0.51, 0.48), (-0.74, -0.52)]),
            Stroke([(-0.51, 0.48), (-0.32, -0.52)]),
            Stroke([(-0.78, -0.52), (-0.68, -0.84), (-0.52, -0.94), (-0.36, -0.84), (-0.28, -0.52)], closed: true, smooth: true),
            Stroke([(0.55, 0.33), (0.14, -0.52)]),
            Stroke([(0.55, 0.33), (0.64, -0.52)]),
            Stroke([(0.08, -0.52), (0.18, -0.78), (0.36, -0.86), (0.56, -0.78), (0.68, -0.52)], closed: true, smooth: true),
        ],

        // 19. Capricornus — Sea-Goat (horned goat forequarters right, curving fish tail left)
        "Cap": [
            // Goat head, beard, chest, tucked foreleg, tapering fish body & sweeping tail fin
            Stroke([
                (1.06, 0.62), (0.98, 0.38), (0.82, 0.22), (0.66, 0.04),
                (0.56, -0.26), (0.40, -0.54), (0.24, -0.72), (0.08, -0.60),
                (-0.18, -0.40), (-0.56, -0.18), (-0.86, 0.14), (-0.98, 0.32),
                // Forked fish caudal fin (left)
                (-1.20, 0.10), (-1.06, 0.36), (-1.16, 0.64), (-0.88, 0.42),
                // Upper curved fish spine back to goat neck
                (-0.62, 0.28), (-0.26, 0.26), (0.12, 0.32), (0.50, 0.46), (0.80, 0.60)
            ], closed: true),
            // Twin swept-back goat horns
            Stroke([(0.92, 0.60), (0.76, 0.88), (0.50, 0.92)], smooth: true),
            Stroke([(1.00, 0.58), (0.90, 0.84), (0.68, 0.96)], smooth: true),
            // Goat beard & shoulder line dividing goat/fish half
            Stroke([(1.00, 0.38), (1.04, 0.22), (0.90, 0.28)]),
            Stroke([(0.24, 0.34), (0.14, 0.00), (-0.02, -0.28)], smooth: true),
        ],

        // 20. Aquarius — Kneeling Water-Bearer pouring streams from an amphora urn
        "Aqr": [
            // Head
            Stroke([(-0.24, 0.52), (-0.16, 0.72), (0.00, 0.70), (0.04, 0.50)], closed: true, smooth: true),
            // Shoulders, tunic torso & kneeling leg
            Stroke([(-0.34, 0.44), (-0.10, 0.50), (0.20, 0.38), (0.30, 0.10), (0.06, -0.22), (-0.14, 0.08), (-0.36, 0.22)], closed: true),
            // Left arm holding pouring amphora urn
            Stroke([(0.20, 0.36), (0.54, 0.22), (0.78, 0.12)]),
            Stroke([(0.68, 0.24), (0.98, 0.10), (1.04, -0.06), (0.86, -0.14), (0.62, 0.02)], closed: true),
            // Right arm holding lower edge of pouring veil
            Stroke([(-0.30, 0.36), (-0.48, 0.12)]),
            // Three parallel wavy water streams cascading down-left
            Stroke([(-0.46, 0.12), (-0.64, -0.10), (-0.56, -0.32), (-0.66, -0.58)], smooth: true),
            Stroke([(-0.52, 0.06), (-0.76, -0.14), (-0.72, -0.36), (-0.82, -0.58)], smooth: true),
            Stroke([(-0.58, 0.00), (-0.86, -0.20), (-1.04, -0.44)], smooth: true),
        ],

        // 21. Pisces — Two Distinct Fishes Tied by a Flowing V-Ribbon
        "Psc": [
            // Northern fish (facing up-left)
            Stroke([(-0.42, 0.66), (-0.28, 0.48), (-0.34, 0.26), (-0.42, 0.16), (-0.50, 0.28), (-0.54, 0.48)], closed: true),
            Stroke([(-0.42, 0.66), (-0.56, 0.84), (-0.42, 0.76), (-0.28, 0.84)], closed: true),
            // Western fish (facing right)
            Stroke([(0.38, -0.48), (0.54, -0.32), (0.80, -0.34), (0.94, -0.48), (0.80, -0.66), (0.54, -0.66)], closed: true),
            Stroke([(0.92, -0.48), (1.12, -0.34), (1.06, -0.50), (1.12, -0.66)], closed: true),
            // Flowing ribbon cord tying both tails at the V knot
            Stroke([(-0.42, 0.20), (-0.66, -0.06), (-0.84, -0.36), (-1.02, -0.64), (-0.74, -0.48), (-0.36, -0.40), (0.38, -0.46)], smooth: true),
        ],

        // 22. Ursa Minor — Cute Little Bear Cub (Polaris at tail tip top)
        "UMi": [
            Stroke([
                // Long tail tip (Polaris) curving down into little bear back, ears, snout & stubby paws
                (0.20, 1.06), (0.04, 0.76), (-0.18, 0.28), (-0.12, -0.22),
                (-0.34, -0.40), (-0.42, -0.58), (-0.32, -0.80), (-0.08, -1.06),
                (0.08, -1.08), (0.28, -0.94), (0.38, -0.78), (0.32, -0.60),
                (0.42, -0.50), (0.28, -0.40), (0.14, -0.34), (0.08, -0.18),
                (-0.02, 0.28), (0.14, 0.68)
            ], closed: true),
            // Little bear feet
            Stroke([(-0.26, -0.80), (-0.38, -0.96), (-0.22, -1.00)]),
            Stroke([(0.20, -0.96), (0.36, -1.08), (0.40, -0.96)]),
        ],

        // 23. Draco — Winding Horned Serpent Dragon
        "Dra": [
            // Fierce horned dragon head (bottom-left)
            Stroke([(-0.40, -0.72), (-0.44, -1.04), (-0.10, -1.00), (-0.06, -0.80), (-0.26, -0.66)], closed: true),
            Stroke([(-0.42, -0.76), (-0.64, -0.62), (-0.48, -0.86)]),
            Stroke([(-0.18, -0.70), (-0.10, -0.52), (-0.28, -0.66)]),
            // Tapering coiling dragon body ribbon
            Stroke([(-0.32, -0.70), (-0.58, -0.38), (-0.78, -0.08), (-0.48, 0.14), (-0.06, -0.18), (0.28, -0.34), (0.50, -0.40), (0.72, -0.22), (0.86, 0.24), (0.80, 0.76), (0.78, 1.06)], smooth: true),
            Stroke([(-0.16, -0.66), (-0.38, -0.32), (-0.60, -0.04), (-0.36, 0.04), (0.02, -0.28), (0.32, -0.48), (0.54, -0.52), (0.64, -0.32), (0.72, 0.22), (0.68, 0.74), (0.74, 1.06)], smooth: true),
            // Barbed arrow tail tip
            Stroke([(0.70, 0.90), (0.78, 1.10), (0.86, 0.92)], closed: true),
            // Jagged dorsal spikes
            Stroke([(-0.84, 0.04), (-0.72, 0.22), (-0.56, 0.16), (-0.44, 0.28), (-0.30, 0.12)]),
        ],

        // 24. Aquila — Soaring Eagle with Scalloped Wingtips & Fanned Tail
        "Aql": [
            Stroke([
                // Head & hooked beak (up-left) -> left wing with feather notches
                (-0.14, 0.78), (-0.26, 0.72), (-0.38, 0.48), (-0.62, 0.08),
                (-0.96, -0.56), (-0.74, -0.50), (-0.78, -0.64), (-0.54, -0.48),
                (-0.54, -0.60), (-0.26, -0.40), (0.10, -0.32),
                // Fanned eagle tail (bottom-right)
                (0.50, -0.76), (0.86, -1.06), (0.98, -0.96), (0.90, -0.76),
                (0.70, -0.48), (0.48, -0.16),
                // Swept right wing with feather notches
                (0.68, 0.44), (0.94, 1.06), (0.62, 0.92), (0.58, 1.02),
                (0.32, 0.80), (0.26, 0.86), (-0.04, 0.58)
            ], closed: true),
        ],

        // 25. Hercules — Heroic Kneeling Strongman
        "Her": [
            // Helmeted head (lower center)
            Stroke([(0.04, -0.58), (0.20, -0.54), (0.26, -0.68), (0.12, -0.76)], closed: true, smooth: true),
            // Broad heroic chest, waist & short tunic
            Stroke([(-0.22, 0.46), (0.34, 0.54), (0.40, 0.00), (0.22, -0.06), (0.10, -0.42), (-0.16, -0.40), (-0.24, 0.02)], closed: true),
            // Outstretched arms (upper-left & lower-left club)
            Stroke([(-0.22, 0.44), (-0.68, 0.52), (-0.68, 0.42), (-0.22, 0.34)]),
            Stroke([(-0.18, -0.26), (-0.58, -0.08), (-0.90, 0.02), (-0.92, -0.10), (-0.58, -0.20), (-0.18, -0.38)]),
            // Kneeling muscular legs
            Stroke([(0.34, 0.54), (0.44, 0.86), (0.56, 1.04), (0.90, 0.82), (0.82, 0.72), (0.54, 0.86), (0.44, 0.50)]),
            Stroke([(-0.14, -0.40), (-0.16, -1.04), (-0.26, -1.02), (-0.24, -0.40)]),
            Stroke([(0.34, 0.00), (0.56, -0.56), (0.68, -0.72), (0.58, -0.78), (0.42, -0.56), (0.22, -0.06)]),
        ],

        // 26. Perseus — Striding Hero with Raised Sword & Shield
        "Per": [
            Stroke([(-0.10, 0.80), (0.02, 1.06), (0.16, 0.84), (0.02, 0.72)], closed: true),
            Stroke([
                (-0.04, 0.72), (-0.30, 0.48), (-0.48, 0.24), (-0.46, -0.18),
                (-0.62, -0.44), (-0.60, -0.82), (-0.46, -1.04), (-0.30, -0.96),
                (-0.42, -0.62), (-0.20, -0.18), (0.02, 0.14), (0.14, -0.24),
                (0.28, -0.36), (0.34, -0.18), (0.16, 0.16), (0.14, 0.50)
            ], closed: true),
            // Raised arm & gleaming curved sword (upper-right)
            Stroke([(0.06, 0.50), (0.36, 0.58), (0.52, 0.68)]),
            Stroke([(0.48, 0.66), (0.86, 1.00), (0.96, 0.94), (0.56, 0.58)], closed: true),
            // Left arm holding round shield (Medusa)
            Stroke([(-0.46, 0.24), (-0.70, 0.32)]),
            Stroke([(-0.96, 0.30), (-0.88, 0.48), (-0.70, 0.46), (-0.66, 0.28), (-0.76, 0.16), (-0.92, 0.18)], closed: true, smooth: true),
        ],

        // 27. Auriga — Helmeted Charioteer with Cape & Little Goat
        "Aur": [
            // Pointed helmeted head (Capella peak at top)
            Stroke([(-0.44, 0.72), (-0.36, 1.06), (-0.16, 0.80), (-0.24, 0.62)], closed: true),
            // Shoulders & draped cloak pentagon
            Stroke([(-0.48, 0.32), (0.16, 0.40), (0.38, 0.18), (0.56, -0.62), (0.04, -1.06), (-0.54, -0.34)], closed: true),
            // Waist belt & flowing shoulder scarf
            Stroke([(-0.48, -0.18), (0.44, -0.22)]),
            Stroke([(0.16, 0.36), (0.46, 0.24), (0.44, -0.04)]),
        ],

        // 28. Delphinus — Sleek Leaping Dolphin
        "Del": [
            Stroke([
                (-0.78, 1.02), (-0.52, 0.94), (-0.10, 0.98), (0.16, 0.82),
                (0.32, 0.46), (0.56, -0.34), (0.76, -1.04), (0.54, -0.82),
                (0.38, -0.26), (0.10, 0.28), (-0.36, 0.50), (-0.62, 0.72)
            ], closed: true, smooth: true),
            Stroke([(0.04, 0.96), (0.26, 1.14), (0.26, 0.74)]),
            Stroke([(-0.20, 0.48), (-0.38, 0.22), (-0.04, 0.34)]),
            Stroke([(0.70, -0.96), (0.98, -0.92), (0.64, -0.78)], closed: true),
        ],

        // 29. Corona Borealis — Ornate Jeweled Northern Crown
        "CrB": [
            Stroke([(0.72, 0.78), (1.06, 0.14), (0.68, -0.56), (0.14, -0.74), (-0.32, -0.78), (-0.82, -0.54), (-1.06, 0.32)], smooth: true),
            Stroke([(0.54, 0.62), (0.82, 0.08), (0.52, -0.40), (0.10, -0.54), (-0.26, -0.56), (-0.62, -0.38), (-0.84, 0.24)], smooth: true),
            // Tall pointed crown spires
            Stroke([(0.54, 0.62), (0.72, 1.02), (0.84, 0.54)]),
            Stroke([(0.82, 0.08), (1.20, 0.18), (0.92, -0.22)]),
            Stroke([(-0.08, -0.56), (0.04, -1.04), (0.24, -0.60)]),
            Stroke([(-0.56, -0.42), (-0.96, -0.76), (-0.82, -0.22)]),
            Stroke([(-0.84, 0.24), (-1.10, 0.60), (-1.06, 0.12)]),
        ],

        // 30. Canis Minor — Cute Running Little Hound (head upper-right, tail lower-left)
        "CMi": [
            Stroke([
                (-0.92, -0.78), (-0.70, -0.44), (-0.26, -0.02), (0.26, 0.44),
                (0.58, 0.82), (0.76, 1.02), (1.06, 0.98), (1.12, 0.84),
                (0.92, 0.68), (0.76, 0.52), (0.50, 0.20), (0.04, -0.26),
                (-0.40, -0.66), (-0.74, -0.90)
            ], closed: true, smooth: true),
            // Perked ear & wagging tail
            Stroke([(0.58, 0.82), (0.42, 1.08), (0.70, 1.00)]),
            Stroke([(-0.90, -0.76), (-1.16, -0.62), (-1.04, -0.50)]),
            // Four cute running legs
            Stroke([(0.54, 0.26), (0.82, 0.04)]),
            Stroke([(0.38, 0.12), (0.56, -0.14)]),
            Stroke([(-0.50, -0.72), (-0.36, -1.06)]),
            Stroke([(-0.70, -0.86), (-0.82, -1.12)]),
        ],
    ]
}
