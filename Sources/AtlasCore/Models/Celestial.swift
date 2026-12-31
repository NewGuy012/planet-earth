import Foundation
import simd

public struct StarRecord: Codable, Sendable, Hashable {
    public let raDeg: Float
    public let decDeg: Float
    public let mag: Float
    public let bv: Float

    /// Converts B-V stellar color index to subtle realistic spectral RGB tint.
    public var rgbColor: SIMD3<Float> {
        let t = max(-0.4, min(2.0, Double(bv)))
        let r: Double
        let g: Double
        let b: Double
        if t < 0.0 {
            r = 0.72 + (t + 0.4) * 0.4
            g = 0.82 + (t + 0.4) * 0.35
            b = 1.0
        } else if t < 0.6 {
            let f = t / 0.6
            r = 0.88 + 0.12 * f
            g = 0.94 + 0.04 * f
            b = 1.0 - 0.08 * f
        } else if t < 1.2 {
            let f = (t - 0.6) / 0.6
            r = 1.0
            g = 0.98 - 0.16 * f
            b = 0.92 - 0.32 * f
        } else {
            let f = (t - 1.2) / 0.8
            r = 1.0
            g = 0.82 - 0.24 * f
            b = 0.60 - 0.24 * f
        }
        return SIMD3<Float>(Float(r), Float(g), Float(b))
    }
}

public struct Constellation: Codable, Identifiable, Sendable, Hashable {
    public let id: String
    public let name: String
    public let englishName: String
    public let brightestStar: String
    public let season: String
    public let mythology: String
    public let centroidRA: Float
    public let centroidDec: Float
    public let segments: [Float] // Flat [ra1, dec1, ra2, dec2, ...]
}

public struct CelestialCatalog: Codable, Sendable {
    public let stars: [StarRecord]
    public let constellations: [Constellation]
}
