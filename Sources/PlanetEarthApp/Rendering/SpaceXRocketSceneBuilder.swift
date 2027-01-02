import Foundation
import AppKit
import SceneKit
import simd
import AtlasCore

// MARK: - Procedural PBR Materials & Studio Softbox Environment

@MainActor
final class SpaceXMaterialLibrary {
    private static var _shared: SpaceXMaterialLibrary?
    static var shared: SpaceXMaterialLibrary {
        if let existing = _shared { return existing }
        let lib = SpaceXMaterialLibrary()
        _shared = lib
        return lib
    }

    static func purge() {
        _shared = nil
    }

    lazy var studioEnvironment: NSImage = Self.makeStudioEnvironmentMap()
    private lazy var falconTextures = Self.makeFalconHullTextures(withSoot: true)
    private lazy var nozzleRibNormal = Self.makeNozzleRibNormalTexture()

    lazy var stainlessSteel: SCNMaterial = {
        let (steelDiff, steelNormal, steelRough) = Self.makeStainlessTextures()
        let m = Self.pbrMaterial(diffuse: steelDiff, metalness: 0.90, roughness: 1.0, doubleSided: true)
        m.normal.contents = steelNormal
        m.normal.intensity = 0.62
        m.roughness.contents = steelRough
        m.diffuse.mipFilter = .linear
        m.normal.mipFilter = .linear
        m.roughness.mipFilter = .linear
        return m
    }()

    let stainlessBrushedDark: SCNMaterial = SpaceXMaterialLibrary.pbrMaterial(
        diffuse: NSColor(calibratedRed: 0.44, green: 0.48, blue: 0.56, alpha: 1),
        metalness: 0.88,
        roughness: 0.28,
        doubleSided: true
    )

    lazy var heatShieldTiles: SCNMaterial = {
        let (hexDiff, hexBump, hexRough) = Self.makeHexTileTextures()
        let m = Self.pbrMaterial(diffuse: hexDiff, metalness: 0.22, roughness: 1.0, doubleSided: true)
        m.normal.contents = hexBump
        m.normal.intensity = 1.25
        m.roughness.contents = hexRough
        m.normal.wrapS = .repeat
        m.normal.wrapT = .repeat
        m.roughness.wrapS = .repeat
        m.roughness.wrapT = .repeat
        let tile = SCNMatrix4MakeScale(2.0, 2.0, 1.0)
        m.diffuse.contentsTransform = tile
        m.normal.contentsTransform = tile
        m.roughness.contentsTransform = tile
        m.diffuse.mipFilter = .linear
        m.normal.mipFilter = .linear
        m.roughness.mipFilter = .linear
        return m
    }()

    lazy var falconWhite: SCNMaterial = {
        let (falconDiff, falconNormal, falconRough) = falconTextures
        let m = Self.pbrMaterial(diffuse: falconDiff, metalness: 0.05, roughness: 1.0, doubleSided: false)
        m.normal.contents = falconNormal
        m.normal.intensity = 0.45
        m.roughness.contents = falconRough
        m.diffuse.mipFilter = .linear
        m.normal.mipFilter = .linear
        m.roughness.mipFilter = .linear
        return m
    }()

    lazy var falconWhiteClean: SCNMaterial = {
        let (falconCleanDiff, _, falconCleanRough) = Self.makeFalconHullTextures(withSoot: false, includeNormal: false)
        let m = Self.pbrMaterial(diffuse: falconCleanDiff, metalness: 0.05, roughness: 1.0, doubleSided: false)
        m.normal.contents = falconTextures.1
        m.normal.intensity = 0.45
        m.roughness.contents = falconCleanRough
        m.diffuse.mipFilter = .linear
        m.normal.mipFilter = .linear
        m.roughness.mipFilter = .linear
        return m
    }()

    let falconCoastBand: SCNMaterial = SpaceXMaterialLibrary.pbrMaterial(
        diffuse: NSColor(calibratedRed: 0.20, green: 0.22, blue: 0.26, alpha: 1),
        metalness: 0.14,
        roughness: 0.54,
        doubleSided: false
    )

    lazy var fairingWhite: SCNMaterial = {
        let (fairDiff, fairNorm) = Self.makeFairingTextures()
        let m = Self.pbrMaterial(diffuse: fairDiff, metalness: 0.05, roughness: 0.44, doubleSided: true)
        m.normal.contents = fairNorm
        m.normal.intensity = 0.45
        m.diffuse.mipFilter = .linear
        return m
    }()

    lazy var dragonHull: SCNMaterial = {
        let (dragonDiff, dragonNorm, dragonRough) = Self.makeDragonHullTextures()
        let m = Self.pbrMaterial(diffuse: dragonDiff, metalness: 0.06, roughness: 1.0, doubleSided: true)
        m.normal.contents = dragonNorm
        m.normal.intensity = 0.65
        m.roughness.contents = dragonRough
        m.diffuse.mipFilter = .linear
        return m
    }()

    lazy var carbonComposite: SCNMaterial = {
        let (carbonDiff, carbonNorm) = Self.makeCarbonWeaveTextures()
        let m = Self.pbrMaterial(diffuse: carbonDiff, metalness: 0.24, roughness: 0.44, doubleSided: true)
        m.normal.contents = carbonNorm
        m.normal.intensity = 0.55
        m.diffuse.contentsTransform = SCNMatrix4MakeScale(4.5, 4.5, 1)
        m.normal.contentsTransform = SCNMatrix4MakeScale(4.5, 4.5, 1)
        return m
    }()

    let carbonInterior: SCNMaterial = SpaceXMaterialLibrary.pbrMaterial(
        diffuse: NSColor(calibratedRed: 0.06, green: 0.07, blue: 0.09, alpha: 1),
        metalness: 0.18,
        roughness: 0.72,
        doubleSided: true
    )

    let titaniumGrid: SCNMaterial = SpaceXMaterialLibrary.pbrMaterial(
        diffuse: NSColor(calibratedRed: 0.34, green: 0.38, blue: 0.44, alpha: 1),
        metalness: 0.72,
        roughness: 0.44,
        doubleSided: true
    )

    lazy var raptorBell: SCNMaterial = {
        let m = Self.pbrMaterial(diffuse: NSColor(calibratedRed: 0.23, green: 0.29, blue: 0.42, alpha: 1), metalness: 0.88, roughness: 0.24, doubleSided: true)
        m.normal.contents = nozzleRibNormal
        m.normal.intensity = 0.55
        m.emission.contents = NSColor(calibratedRed: 0.01, green: 0.02, blue: 0.04, alpha: 1)
        return m
    }()

    let raptorInner: SCNMaterial = SpaceXMaterialLibrary.pbrMaterial(
        diffuse: NSColor(calibratedRed: 0.09, green: 0.12, blue: 0.20, alpha: 1),
        metalness: 0.72,
        roughness: 0.42,
        doubleSided: true
    )

    lazy var niobiumVac: SCNMaterial = {
        let m = Self.pbrMaterial(diffuse: NSColor(calibratedRed: 0.30, green: 0.32, blue: 0.38, alpha: 1), metalness: 0.86, roughness: 0.28, doubleSided: true)
        m.normal.contents = nozzleRibNormal
        m.normal.intensity = 0.45
        return m
    }()

    lazy var solarPanel: SCNMaterial = {
        let (solarDiff, solarNorm) = Self.makeSolarArrayTextures()
        let m = Self.pbrMaterial(diffuse: solarDiff, metalness: 0.42, roughness: 0.18, doubleSided: true)
        m.normal.contents = solarNorm
        m.normal.intensity = 0.50
        m.diffuse.mipFilter = .linear
        return m
    }()

    lazy var thermalRadiator: SCNMaterial = {
        let m = Self.pbrMaterial(diffuse: Self.makeRadiatorTexture(), metalness: 0.06, roughness: 0.52, doubleSided: true)
        m.diffuse.mipFilter = .linear
        return m
    }()

    let cabinWindow: SCNMaterial = {
        let m = SpaceXMaterialLibrary.pbrMaterial(diffuse: NSColor(calibratedRed: 0.04, green: 0.09, blue: 0.18, alpha: 1), metalness: 0.36, roughness: 0.06, doubleSided: false)
        m.emission.contents = NSColor(calibratedRed: 0.05, green: 0.12, blue: 0.24, alpha: 1)
        return m
    }()

    let dockingAccent: SCNMaterial = SpaceXMaterialLibrary.pbrMaterial(
        diffuse: NSColor(calibratedRed: 0.78, green: 0.66, blue: 0.38, alpha: 1),
        metalness: 0.88,
        roughness: 0.26,
        doubleSided: true
    )

    lazy var goldFoil: SCNMaterial = {
        let m = Self.pbrMaterial(diffuse: NSColor(calibratedRed: 0.84, green: 0.64, blue: 0.22, alpha: 1), metalness: 0.92, roughness: 0.28, doubleSided: true)
        m.normal.contents = Self.makeFoilCrinkleNormal()
        m.normal.intensity = 0.85
        return m
    }()

    lazy var studioFloor: SCNMaterial = {
        let m = Self.pbrMaterial(diffuse: Self.makeStudioGridTexture(), metalness: 0.12, roughness: 0.78, doubleSided: false)
        m.transparency = 0.58
        return m
    }()

    lazy var turntableDisc: SCNMaterial = {
        let m = Self.pbrMaterial(diffuse: Self.makeTurntableTexture(), metalness: 0.0, roughness: 0.96, doubleSided: false)
        m.lightingModel = .lambert
        m.transparencyMode = .aOne
        m.writesToDepthBuffer = false
        m.diffuse.mipFilter = .linear
        return m
    }()

    private init() {}

    static func pbrMaterial(diffuse: Any, metalness: CGFloat, roughness: CGFloat, doubleSided: Bool) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = diffuse
        m.metalness.contents = metalness
        m.roughness.contents = roughness
        m.isDoubleSided = doubleSided
        m.diffuse.wrapS = .repeat
        m.diffuse.wrapT = .repeat
        return m
    }

    static func drawImage(width: Int, height: Int, _ body: (CGContext, CGSize) -> Void) -> NSImage {
        let size = CGSize(width: width, height: height)
        guard width > 0, height > 0,
              let rep = NSBitmapImageRep(
                bitmapDataPlanes: nil,
                pixelsWide: width,
                pixelsHigh: height,
                bitsPerSample: 8,
                samplesPerPixel: 4,
                hasAlpha: true,
                isPlanar: false,
                colorSpaceName: .deviceRGB,
                bytesPerRow: 0,
                bitsPerPixel: 0
              ),
              let gctx = NSGraphicsContext(bitmapImageRep: rep) else {
            return NSImage(size: size)
        }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = gctx
        body(gctx.cgContext, size)
        NSGraphicsContext.restoreGraphicsState()
        let img = NSImage(size: size)
        img.addRepresentation(rep)
        return img
    }

    /// Single-channel 8-bit grayscale texture generator (4× smaller RAM/VRAM than RGBA for roughness maps).
    static func drawGrayscaleImage(width: Int, height: Int, _ body: (CGContext, CGSize) -> Void) -> NSImage {
        let size = CGSize(width: width, height: height)
        guard width > 0, height > 0,
              let ctx = CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width,
                space: CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGImageAlphaInfo.none.rawValue
              ) else {
            return NSImage(size: size)
        }
        body(ctx, size)
        guard let cg = ctx.makeImage() else { return NSImage(size: size) }
        return NSImage(cgImage: cg, size: size)
    }

    /// High-resolution 1024×512 studio softbox equirectangular IBL map with crisp cylindrical steel reflections.
    private static func makeStudioEnvironmentMap() -> NSImage {
        drawImage(width: 1024, height: 512) { ctx, size in
            let w = size.width
            let h = size.height
            let cs = CGColorSpaceCreateDeviceRGB()

            // Base vertical gradient (cool zenith -> balanced mid-horizon -> dark ground bounce)
            let bgColors: [CGColor] = [
                CGColor(red: 0.14, green: 0.18, blue: 0.25, alpha: 1),
                CGColor(red: 0.24, green: 0.29, blue: 0.37, alpha: 1),
                CGColor(red: 0.32, green: 0.37, blue: 0.45, alpha: 1),
                CGColor(red: 0.12, green: 0.15, blue: 0.20, alpha: 1),
                CGColor(red: 0.05, green: 0.07, blue: 0.10, alpha: 1)
            ]
            if let grad = CGGradient(colorsSpace: cs, colors: bgColors as CFArray, locations: [0, 0.36, 0.49, 0.56, 1]) {
                ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: 0), options: [])
            }

            // Crisp horizon reflection band for curved polished steel & chrome bells
            let horizonBand: [CGColor] = [
                CGColor(red: 0.90, green: 0.95, blue: 1.0, alpha: 0),
                CGColor(red: 0.95, green: 0.98, blue: 1.0, alpha: 0.34),
                CGColor(red: 1.0, green: 0.96, blue: 0.90, alpha: 0)
            ]
            if let hg = CGGradient(colorsSpace: cs, colors: horizonBand as CFArray, locations: [0, 0.5, 1]) {
                ctx.drawLinearGradient(hg, start: CGPoint(x: 0, y: h * 0.44), end: CGPoint(x: 0, y: h * 0.56), options: [])
            }

            // Overhead diffused softbox (kept controlled so nose tips keep shading)
            let topBox = CGRect(x: w * 0.14, y: h * 0.74, width: w * 0.72, height: h * 0.18)
            ctx.setFillColor(CGColor(red: 0.84, green: 0.88, blue: 0.94, alpha: 0.68))
            ctx.fill(topBox)

            // Warm solar key softbox + cool vertical rim strip lights
            let strips: [(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)] = [
                (0.15, 0.080, 0.88, 1.00, 0.96, 0.90),
                (0.32, 0.030, 0.52, 0.84, 0.92, 1.00),
                (0.47, 0.050, 0.66, 0.92, 0.96, 1.00),
                (0.75, 0.100, 0.86, 0.86, 0.94, 1.00),
                (0.91, 0.042, 0.56, 0.98, 0.94, 0.88)
            ]
            for (cx, widthFrac, alpha, r, g, b) in strips {
                let x0 = (cx - widthFrac * 0.5) * w
                let sw = widthFrac * w
                let stripColors: [CGColor] = [
                    CGColor(red: r, green: g, blue: b, alpha: 0),
                    CGColor(red: r, green: g, blue: b, alpha: alpha),
                    CGColor(red: r, green: g, blue: b, alpha: alpha),
                    CGColor(red: r, green: g, blue: b, alpha: 0)
                ]
                if let gr = CGGradient(colorsSpace: cs, colors: stripColors as CFArray, locations: [0, 0.34, 0.66, 1]) {
                    ctx.saveGState()
                    ctx.clip(to: CGRect(x: x0, y: h * 0.14, width: sw, height: h * 0.74))
                    ctx.drawLinearGradient(gr, start: CGPoint(x: x0, y: 0), end: CGPoint(x: x0 + sw, y: 0), options: [])
                    ctx.restoreGState()
                }
            }
        }
    }

    /// 1024×2048 304L brushed stainless steel diffuse, normal, and roughness maps with realistic weld seams.
    private static func makeStainlessTextures() -> (NSImage, NSImage, NSImage) {
        let w = 1024
        let h = 2048
        let ringCount = 16
        let ringH = CGFloat(h) / CGFloat(ringCount)

        let diffuse = drawImage(width: w, height: h) { ctx, size in
            ctx.setFillColor(CGColor(red: 0.80, green: 0.83, blue: 0.87, alpha: 1))
            ctx.fill(CGRect(origin: .zero, size: size))

            for i in 0..<ringCount {
                let y = CGFloat(i) * ringH
                let shade: CGFloat = (i % 2 == 0) ? 0.83 : 0.76
                let delta = CGFloat((i * 19 + 5) % 9) * 0.008
                ctx.setFillColor(CGColor(red: shade + delta, green: shade + 0.018 + delta, blue: shade + 0.045 + delta, alpha: 1))
                ctx.fill(CGRect(x: 0, y: y, width: size.width, height: ringH))

                // Subtle vertical heat-tint sheen across welds
                ctx.setFillColor(CGColor(red: 0.42, green: 0.45, blue: 0.52, alpha: 0.56))
                ctx.fill(CGRect(x: 0, y: y, width: size.width, height: 4.5))
                ctx.setFillColor(CGColor(red: 0.58, green: 0.54, blue: 0.48, alpha: 0.16))
                ctx.fill(CGRect(x: 0, y: y + 4.5, width: size.width, height: 9.0))
                ctx.setFillColor(CGColor(red: 0.95, green: 0.97, blue: 1.0, alpha: 0.34))
                ctx.fill(CGRect(x: 0, y: y + 4.5, width: size.width, height: 2.5))

                // Vertical longitudinal weld line (offset slightly per ring)
                let vx = CGFloat((i * 173 + 80) % (w - 40)) + 20
                ctx.setFillColor(CGColor(red: 0.48, green: 0.52, blue: 0.58, alpha: 0.42))
                ctx.fill(CGRect(x: vx, y: y, width: 3.0, height: ringH))
            }

            // Fine horizontal brushed grain lines
            for y in stride(from: CGFloat(0), to: size.height, by: 3.0) {
                let v = (sin(y * 0.9) * 0.5 + 0.5) * 0.7 + (sin(y * 3.1) * 0.5 + 0.5) * 0.3
                ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.025 + 0.04 * v))
                ctx.fill(CGRect(x: 0, y: y, width: size.width, height: 1.5))
            }
        }

        let normal = drawImage(width: w, height: h) { ctx, size in
            ctx.setFillColor(CGColor(red: 0.5, green: 0.5, blue: 1.0, alpha: 1))
            ctx.fill(CGRect(origin: .zero, size: size))
            for i in 0..<ringCount {
                let y = CGFloat(i) * ringH
                // Upper/lower slope pair creating physical weld ridge in normal space
                ctx.setFillColor(CGColor(red: 0.5, green: 0.30, blue: 0.88, alpha: 1))
                ctx.fill(CGRect(x: 0, y: y, width: size.width, height: 3.0))
                ctx.setFillColor(CGColor(red: 0.5, green: 0.70, blue: 0.88, alpha: 1))
                ctx.fill(CGRect(x: 0, y: y + 3.0, width: size.width, height: 3.0))

                let vx = CGFloat((i * 173 + 80) % (w - 40)) + 20
                ctx.setFillColor(CGColor(red: 0.34, green: 0.5, blue: 0.90, alpha: 1))
                ctx.fill(CGRect(x: vx, y: y, width: 2.0, height: ringH))
                ctx.setFillColor(CGColor(red: 0.66, green: 0.5, blue: 0.90, alpha: 1))
                ctx.fill(CGRect(x: vx + 2.0, y: y, width: 2.0, height: ringH))
            }
        }

        // Compact 16×256 1-channel grayscale roughness map for 16 horizontal stainless weld bands (4 KB vs 8 MB RGBA).
        let roughH = 256
        let roughRingH = CGFloat(roughH) / CGFloat(ringCount)
        let roughness = drawGrayscaleImage(width: 16, height: roughH) { ctx, size in
            ctx.setFillColor(CGColor(gray: 0.32, alpha: 1))
            ctx.fill(CGRect(origin: .zero, size: size))
            for i in 0..<ringCount {
                let y = CGFloat(i) * roughRingH
                let rVal: CGFloat = 0.28 + CGFloat((i * 13) % 7) * 0.022
                ctx.setFillColor(CGColor(gray: rVal, alpha: 1))
                ctx.fill(CGRect(x: 0, y: y, width: size.width, height: roughRingH))
                ctx.setFillColor(CGColor(gray: 0.50, alpha: 1))
                ctx.fill(CGRect(x: 0, y: y, width: size.width, height: 1.5))
            }
        }

        return (diffuse, normal, roughness)
    }

    /// Seamless tileable 512×512 hexagonal ceramic TPS tile diffuse, normal & 1-channel roughness textures (2× tiled).
    private static func makeHexTileTextures() -> (NSImage, NSImage, NSImage) {
        // Exact periodic lattice (6 pairs = 12 columns across 512 px, 10 rows across 512 px) wraps seamlessly at both edges.
        let tileW: CGFloat = 512.0
        let tileH: CGFloat = 512.0
        let pairCols = 6
        let rows = 10
        let dx = tileW / CGFloat(pairCols * 2) // 1.5 * rx
        let dy = tileH / CGFloat(rows)
        let rx = dx / 1.5
        let ry = dy / sqrt(3.0)

        let diff = drawImage(width: Int(tileW), height: Int(tileH)) { ctx, size in
            ctx.setFillColor(CGColor(red: 0.035, green: 0.04, blue: 0.055, alpha: 1))
            ctx.fill(CGRect(origin: .zero, size: size))
            for col in -1...(pairCols * 2 + 1) {
                let x = CGFloat(col) * dx
                let yOffset: CGFloat = ((col & 1) == 0) ? 0 : dy * 0.5
                let wrapCol = ((col % (pairCols * 2)) + pairCols * 2) % (pairCols * 2)
                for row in -1...(rows + 1) {
                    let y = CGFloat(row) * dy + yOffset
                    let wrapRow = ((row % rows) + rows) % rows
                    let hash = Double(((wrapCol * 73) ^ (wrapRow * 137)) & 63) / 63.0
                    let tone = CGFloat(0.095 + hash * 0.07)
                    let hex = Self.hexPath(center: CGPoint(x: x, y: y), rx: rx - 2.4, ry: ry - 2.4)
                    ctx.addPath(hex)
                    ctx.setFillColor(CGColor(red: tone, green: tone * 1.03, blue: tone * 1.12, alpha: 1))
                    ctx.fillPath()
                    ctx.addPath(hex)
                    ctx.setStrokeColor(CGColor(red: 0.28, green: 0.31, blue: 0.38, alpha: 0.32))
                    ctx.setLineWidth(1.2)
                    ctx.strokePath()
                }
            }
        }

        let normal = drawImage(width: Int(tileW), height: Int(tileH)) { ctx, size in
            ctx.setFillColor(CGColor(red: 0.5, green: 0.5, blue: 1.0, alpha: 1))
            ctx.fill(CGRect(origin: .zero, size: size))
            for col in -1...(pairCols * 2 + 1) {
                let x = CGFloat(col) * dx
                let yOffset: CGFloat = ((col & 1) == 0) ? 0 : dy * 0.5
                for row in -1...(rows + 1) {
                    let y = CGFloat(row) * dy + yOffset
                    let hex = Self.hexPath(center: CGPoint(x: x, y: y), rx: rx - 1.8, ry: ry - 1.8)
                    ctx.addPath(hex)
                    ctx.setStrokeColor(CGColor(red: 0.28, green: 0.28, blue: 0.65, alpha: 1))
                    ctx.setLineWidth(3.2)
                    ctx.strokePath()
                }
            }
        }

        let rough = drawGrayscaleImage(width: Int(tileW), height: Int(tileH)) { ctx, size in
            ctx.setFillColor(CGColor(gray: 0.72, alpha: 1))
            ctx.fill(CGRect(origin: .zero, size: size))
            for col in -1...(pairCols * 2 + 1) {
                let x = CGFloat(col) * dx
                let yOffset: CGFloat = ((col & 1) == 0) ? 0 : dy * 0.5
                let wrapCol = ((col % (pairCols * 2)) + pairCols * 2) % (pairCols * 2)
                for row in -1...(rows + 1) {
                    let y = CGFloat(row) * dy + yOffset
                    let wrapRow = ((row % rows) + rows) % rows
                    let hash = Double(((wrapCol * 97) ^ (wrapRow * 53)) & 31) / 31.0
                    let rv = CGFloat(0.42 + hash * 0.22)
                    ctx.addPath(Self.hexPath(center: CGPoint(x: x, y: y), rx: rx - 2.4, ry: ry - 2.4))
                    ctx.setFillColor(CGColor(gray: rv, alpha: 1))
                    ctx.fillPath()
                }
            }
        }
        return (diff, normal, rough)
    }

    private static func hexPath(center: CGPoint, rx: CGFloat, ry: CGFloat) -> CGPath {
        let p = CGMutablePath()
        for k in 0..<6 {
            let a = CGFloat(k) * (.pi / 3.0)
            let pt = CGPoint(x: center.x + rx * cos(a), y: center.y + ry * sin(a))
            if k == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }

    /// 512×1024 Falcon Al-Li satin white hull with optional aft reentry soot, panel seams, normal & grayscale roughness maps.
    private static func makeFalconHullTextures(withSoot: Bool, includeNormal: Bool = true) -> (NSImage, NSImage?, NSImage) {
        let w = 512
        let h = 1024
        let seamFracs: [CGFloat] = [0.16, 0.30, 0.45, 0.62, 0.78, 0.89]

        let diff = drawImage(width: w, height: h) { ctx, size in
            let cs = CGColorSpaceCreateDeviceRGB()
            if withSoot {
                let colors: [CGColor] = [
                    CGColor(red: 0.40, green: 0.41, blue: 0.44, alpha: 1), // aft reentry kerolox soot
                    CGColor(red: 0.60, green: 0.62, blue: 0.66, alpha: 1),
                    CGColor(red: 0.75, green: 0.77, blue: 0.80, alpha: 1),
                    CGColor(red: 0.79, green: 0.81, blue: 0.84, alpha: 1)
                ]
                if let g = CGGradient(colorsSpace: cs, colors: colors as CFArray, locations: [0, 0.20, 0.56, 1]) {
                    ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: size.height), options: [])
                }
                for i in 0..<24 {
                    let x = CGFloat((i * 71) % w)
                    ctx.setFillColor(CGColor(red: 0.20, green: 0.21, blue: 0.24, alpha: 0.08))
                    ctx.fill(CGRect(x: x, y: 0, width: 7, height: size.height * 0.52))
                }
            } else {
                let colors: [CGColor] = [
                    CGColor(red: 0.73, green: 0.75, blue: 0.79, alpha: 1),
                    CGColor(red: 0.78, green: 0.80, blue: 0.84, alpha: 1)
                ]
                if let g = CGGradient(colorsSpace: cs, colors: colors as CFArray, locations: [0, 1]) {
                    ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: size.height), options: [])
                }
            }
            // Crisp panel seams
            ctx.setFillColor(CGColor(red: 0.42, green: 0.45, blue: 0.50, alpha: 0.46))
            for frac in seamFracs {
                ctx.fill(CGRect(x: 0, y: size.height * frac, width: size.width, height: 2.0))
            }
            // Black vertical avionics raceway cable channel
            ctx.setFillColor(CGColor(red: 0.11, green: 0.13, blue: 0.17, alpha: 0.98))
            ctx.fill(CGRect(x: size.width * 0.48, y: 0, width: size.width * 0.04, height: size.height))
            // Subtle vertical dark livery stripe
            ctx.setFillColor(CGColor(red: 0.16, green: 0.19, blue: 0.24, alpha: 0.84))
            ctx.fill(CGRect(x: size.width * 0.16, y: size.height * 0.34, width: size.width * 0.032, height: size.height * 0.42))
            ctx.setFillColor(CGColor(red: 0.20, green: 0.24, blue: 0.30, alpha: 0.50))
            ctx.fill(CGRect(x: size.width * 0.82, y: size.height * 0.28, width: size.width * 0.018, height: size.height * 0.48))
        }

        let normal: NSImage? = includeNormal ? drawImage(width: w, height: h) { ctx, size in
            ctx.setFillColor(CGColor(red: 0.5, green: 0.5, blue: 1.0, alpha: 1))
            ctx.fill(CGRect(origin: .zero, size: size))
            for frac in seamFracs {
                let y = size.height * frac
                ctx.setFillColor(CGColor(red: 0.5, green: 0.32, blue: 0.88, alpha: 1))
                ctx.fill(CGRect(x: 0, y: y, width: size.width, height: 1.8))
                ctx.setFillColor(CGColor(red: 0.5, green: 0.68, blue: 0.88, alpha: 1))
                ctx.fill(CGRect(x: 0, y: y + 1.8, width: size.width, height: 1.8))
            }
            ctx.setFillColor(CGColor(red: 0.25, green: 0.5, blue: 0.90, alpha: 1))
            ctx.fill(CGRect(x: size.width * 0.478, y: 0, width: 3, height: size.height))
            ctx.setFillColor(CGColor(red: 0.75, green: 0.5, blue: 0.90, alpha: 1))
            ctx.fill(CGRect(x: size.width * 0.52, y: 0, width: 3, height: size.height))
        } : nil

        // Compact 128×128 1-channel grayscale roughness map (16 KB).
        let rough = drawGrayscaleImage(width: 128, height: 128) { ctx, size in
            let cs = CGColorSpaceCreateDeviceGray()
            let colors: [CGColor] = withSoot
                ? [CGColor(gray: 0.84, alpha: 1), CGColor(gray: 0.74, alpha: 1), CGColor(gray: 0.66, alpha: 1)]
                : [CGColor(gray: 0.68, alpha: 1), CGColor(gray: 0.66, alpha: 1)]
            let locs: [CGFloat] = withSoot ? [0, 0.30, 1] : [0, 1]
            if let g = CGGradient(colorsSpace: cs, colors: colors as CFArray, locations: locs) {
                ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: size.height), options: [])
            }
            ctx.setFillColor(CGColor(gray: 0.78, alpha: 1))
            ctx.fill(CGRect(x: size.width * 0.48, y: 0, width: size.width * 0.04, height: size.height))
        }
        return (diff, normal, rough)
    }

    /// 512×512 composite fairing shell with calibrated off-white albedo, acoustic panel seams & vent ports.
    private static func makeFairingTextures() -> (NSImage, NSImage) {
        let w = 512
        let h = 512
        let seams: [CGFloat] = [0.22, 0.48, 0.74]

        let diff = drawImage(width: w, height: h) { ctx, size in
            ctx.setFillColor(CGColor(red: 0.77, green: 0.79, blue: 0.82, alpha: 1))
            ctx.fill(CGRect(origin: .zero, size: size))
            // Subtle parting edge framing
            ctx.setFillColor(CGColor(red: 0.46, green: 0.49, blue: 0.54, alpha: 0.55))
            ctx.fill(CGRect(x: 0, y: 0, width: 6, height: size.height))
            ctx.fill(CGRect(x: size.width - 6, y: 0, width: 6, height: size.height))
            // Horizontal acoustic/composite seam rings
            ctx.setFillColor(CGColor(red: 0.55, green: 0.58, blue: 0.63, alpha: 0.36))
            for f in seams {
                ctx.fill(CGRect(x: 0, y: size.height * f, width: size.width, height: 2.0))
            }
            // Faint cold-gas thruster & vent ports
            ctx.setFillColor(CGColor(red: 0.22, green: 0.25, blue: 0.30, alpha: 0.75))
            ctx.fillEllipse(in: CGRect(x: size.width * 0.49, y: size.height * 0.62, width: 8, height: 8))
            ctx.fillEllipse(in: CGRect(x: size.width * 0.49, y: size.height * 0.32, width: 6, height: 6))
        }

        let norm = drawImage(width: w, height: h) { ctx, size in
            ctx.setFillColor(CGColor(red: 0.5, green: 0.5, blue: 1.0, alpha: 1))
            ctx.fill(CGRect(origin: .zero, size: size))
            for f in seams {
                let y = size.height * f
                ctx.setFillColor(CGColor(red: 0.5, green: 0.36, blue: 0.88, alpha: 1))
                ctx.fill(CGRect(x: 0, y: y, width: size.width, height: 2.0))
                ctx.setFillColor(CGColor(red: 0.5, green: 0.64, blue: 0.88, alpha: 1))
                ctx.fill(CGRect(x: 0, y: y + 2.0, width: size.width, height: 2.0))
            }
        }
        return (diff, norm)
    }

    /// 1024×512 Dragon 2 capsule skin: off-white thermal blankets, panel seams, hatch outline, Draco ports & aft char.
    private static func makeDragonHullTextures() -> (NSImage, NSImage, NSImage) {
        let w = 1024
        let h = 512
        let diff = drawImage(width: w, height: h) { ctx, size in
            let cs = CGColorSpaceCreateDeviceRGB()
            let colors: [CGColor] = [
                CGColor(red: 0.40, green: 0.39, blue: 0.38, alpha: 1), // subtle lower reentry scorch
                CGColor(red: 0.68, green: 0.69, blue: 0.72, alpha: 1),
                CGColor(red: 0.78, green: 0.80, blue: 0.83, alpha: 1),
                CGColor(red: 0.76, green: 0.78, blue: 0.81, alpha: 1)
            ]
            if let g = CGGradient(colorsSpace: cs, colors: colors as CFArray, locations: [0, 0.14, 0.48, 1]) {
                ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: size.height), options: [])
            }
            // Panel seams & thermal blanket tile lines
            ctx.setStrokeColor(CGColor(red: 0.44, green: 0.47, blue: 0.52, alpha: 0.42))
            ctx.setLineWidth(2.0)
            for yFrac in [0.18, 0.38, 0.60, 0.80] as [CGFloat] {
                ctx.move(to: CGPoint(x: 0, y: size.height * yFrac))
                ctx.addLine(to: CGPoint(x: size.width, y: size.height * yFrac))
            }
            for xFrac in stride(from: CGFloat(0), to: 1.0, by: 0.125) {
                ctx.move(to: CGPoint(x: size.width * xFrac, y: 0))
                ctx.addLine(to: CGPoint(x: size.width * xFrac, y: size.height))
            }
            ctx.strokePath()
            // Recessed Draco RCS thruster dark dots around upper shoulder
            ctx.setFillColor(CGColor(red: 0.12, green: 0.14, blue: 0.18, alpha: 0.92))
            for k in 0..<8 {
                let cx = size.width * (0.06 + CGFloat(k) * 0.125)
                ctx.fillEllipse(in: CGRect(x: cx - 5, y: size.height * 0.73, width: 10, height: 10))
            }
        }
        let norm = drawImage(width: w, height: h) { ctx, size in
            ctx.setFillColor(CGColor(red: 0.5, green: 0.5, blue: 1.0, alpha: 1))
            ctx.fill(CGRect(origin: .zero, size: size))
            ctx.setStrokeColor(CGColor(red: 0.42, green: 0.36, blue: 0.85, alpha: 1))
            ctx.setLineWidth(3.0)
            for yFrac in [0.18, 0.38, 0.60, 0.80] as [CGFloat] {
                ctx.move(to: CGPoint(x: 0, y: size.height * yFrac))
                ctx.addLine(to: CGPoint(x: size.width, y: size.height * yFrac))
            }
            for xFrac in stride(from: CGFloat(0), to: 1.0, by: 0.125) {
                ctx.move(to: CGPoint(x: size.width * xFrac, y: 0))
                ctx.addLine(to: CGPoint(x: size.width * xFrac, y: size.height))
            }
            ctx.strokePath()
        }
        let rough = drawImage(width: 16, height: 128) { ctx, size in
            let cs = CGColorSpaceCreateDeviceGray()
            let colors: [CGColor] = [CGColor(gray: 0.86, alpha: 1), CGColor(gray: 0.68, alpha: 1)]
            if let g = CGGradient(colorsSpace: cs, colors: colors as CFArray, locations: [0, 0.35]) {
                ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: size.height), options: [])
            }
        }
        return (diff, norm, rough)
    }

    private static func makeCarbonWeaveTextures() -> (NSImage, NSImage) {
        let diff = drawImage(width: 128, height: 128) { ctx, size in
            ctx.setFillColor(CGColor(red: 0.12, green: 0.14, blue: 0.18, alpha: 1))
            ctx.fill(CGRect(origin: .zero, size: size))
            let step: CGFloat = 8
            for y in stride(from: CGFloat(0), to: size.height, by: step) {
                for x in stride(from: CGFloat(0), to: size.width, by: step) {
                    let alt = (Int(x / step) + Int(y / step)) % 2 == 0
                    ctx.setFillColor(CGColor(red: alt ? 0.21 : 0.13, green: alt ? 0.23 : 0.15, blue: alt ? 0.28 : 0.19, alpha: 1))
                    ctx.fill(CGRect(x: x + 0.5, y: y + 0.5, width: step - 1, height: step - 1))
                }
            }
        }
        let norm = drawImage(width: 128, height: 128) { ctx, size in
            ctx.setFillColor(CGColor(red: 0.5, green: 0.5, blue: 1.0, alpha: 1))
            ctx.fill(CGRect(origin: .zero, size: size))
            let step: CGFloat = 8
            for y in stride(from: CGFloat(0), to: size.height, by: step) {
                for x in stride(from: CGFloat(0), to: size.width, by: step) {
                    let alt = (Int(x / step) + Int(y / step)) % 2 == 0
                    ctx.setFillColor(CGColor(red: alt ? 0.58 : 0.42, green: alt ? 0.44 : 0.56, blue: 0.90, alpha: 1))
                    ctx.fill(CGRect(x: x + 1, y: y + 1, width: step - 2, height: step - 2))
                }
            }
        }
        return (diff, norm)
    }

    /// Vertical regenerative-cooling channel striations for rocket nozzle bells.
    private static func makeNozzleRibNormalTexture() -> NSImage {
        drawImage(width: 256, height: 256) { ctx, size in
            ctx.setFillColor(CGColor(red: 0.5, green: 0.5, blue: 1.0, alpha: 1))
            ctx.fill(CGRect(origin: .zero, size: size))
            for x in stride(from: CGFloat(0), to: size.width, by: 6) {
                ctx.setFillColor(CGColor(red: 0.36, green: 0.5, blue: 0.92, alpha: 1))
                ctx.fill(CGRect(x: x, y: 0, width: 2.5, height: size.height))
                ctx.setFillColor(CGColor(red: 0.64, green: 0.5, blue: 0.92, alpha: 1))
                ctx.fill(CGRect(x: x + 2.5, y: 0, width: 2.5, height: size.height))
            }
            for y in [size.height * 0.28, size.height * 0.56, size.height * 0.80] {
                ctx.setFillColor(CGColor(red: 0.5, green: 0.30, blue: 0.90, alpha: 1))
                ctx.fill(CGRect(x: 0, y: y, width: size.width, height: 3))
                ctx.setFillColor(CGColor(red: 0.5, green: 0.70, blue: 0.90, alpha: 1))
                ctx.fill(CGRect(x: 0, y: y + 3, width: size.width, height: 3))
            }
        }
    }

    /// Deep photovoltaic navy-blue solar cells with fine silver busbars (Dragon 2 trunk).
    private static func makeSolarArrayTextures() -> (NSImage, NSImage) {
        let w = 512
        let h = 512
        let diff = drawImage(width: w, height: h) { ctx, size in
            ctx.setFillColor(CGColor(red: 0.04, green: 0.10, blue: 0.24, alpha: 1))
            ctx.fill(CGRect(origin: .zero, size: size))
            let cw: CGFloat = 32
            let ch: CGFloat = 24
            for row in 0..<Int(size.height / ch) {
                for col in 0..<Int(size.width / cw) {
                    let shade = CGFloat(((row * 17 ^ col * 31) & 7)) * 0.008
                    ctx.setFillColor(CGColor(red: 0.04 + shade, green: 0.11 + shade * 1.4, blue: 0.27 + shade * 2.2, alpha: 1))
                    ctx.fill(CGRect(x: CGFloat(col) * cw + 1.5, y: CGFloat(row) * ch + 1.5, width: cw - 3, height: ch - 3))
                }
            }
            ctx.setStrokeColor(CGColor(red: 0.55, green: 0.68, blue: 0.88, alpha: 0.52))
            ctx.setLineWidth(1.2)
            for x in stride(from: CGFloat(0), through: size.width, by: cw) {
                ctx.move(to: CGPoint(x: x, y: 0)); ctx.addLine(to: CGPoint(x: x, y: size.height))
            }
            ctx.setStrokeColor(CGColor(red: 0.35, green: 0.50, blue: 0.72, alpha: 0.42))
            ctx.setLineWidth(0.9)
            for y in stride(from: CGFloat(0), through: size.height, by: ch) {
                ctx.move(to: CGPoint(x: 0, y: y)); ctx.addLine(to: CGPoint(x: size.width, y: y))
            }
            ctx.strokePath()
        }
        let norm = drawImage(width: w, height: h) { ctx, size in
            ctx.setFillColor(CGColor(red: 0.5, green: 0.5, blue: 1.0, alpha: 1))
            ctx.fill(CGRect(origin: .zero, size: size))
            ctx.setStrokeColor(CGColor(red: 0.36, green: 0.36, blue: 0.88, alpha: 1))
            ctx.setLineWidth(2.0)
            for x in stride(from: CGFloat(0), through: size.width, by: 32) {
                ctx.move(to: CGPoint(x: x, y: 0)); ctx.addLine(to: CGPoint(x: x, y: size.height))
            }
            for y in stride(from: CGFloat(0), through: size.height, by: 24) {
                ctx.move(to: CGPoint(x: 0, y: y)); ctx.addLine(to: CGPoint(x: size.width, y: y))
            }
            ctx.strokePath()
        }
        return (diff, norm)
    }

    /// Calibrated satin light-gray thermal radiator side of Dragon 2 trunk (never clips white).
    private static func makeRadiatorTexture() -> NSImage {
        drawImage(width: 256, height: 256) { ctx, size in
            ctx.setFillColor(CGColor(red: 0.72, green: 0.75, blue: 0.79, alpha: 1))
            ctx.fill(CGRect(origin: .zero, size: size))
            ctx.setStrokeColor(CGColor(red: 0.46, green: 0.50, blue: 0.56, alpha: 0.45))
            ctx.setLineWidth(1.5)
            for x in stride(from: CGFloat(0), through: size.width, by: 32) {
                ctx.move(to: CGPoint(x: x, y: 0)); ctx.addLine(to: CGPoint(x: x, y: size.height))
            }
            for y in stride(from: CGFloat(0), through: size.height, by: 64) {
                ctx.move(to: CGPoint(x: 0, y: y)); ctx.addLine(to: CGPoint(x: size.width, y: y))
            }
            ctx.strokePath()
        }
    }

    private static func makeFoilCrinkleNormal() -> NSImage {
        drawImage(width: 128, height: 128) { ctx, size in
            ctx.setFillColor(CGColor(red: 0.5, green: 0.5, blue: 1.0, alpha: 1))
            ctx.fill(CGRect(origin: .zero, size: size))
            let step: CGFloat = 16
            for row in 0..<8 {
                for col in 0..<8 {
                    let h1 = CGFloat(((row * 73 ^ col * 137) & 31)) / 31.0
                    let h2 = CGFloat(((row * 31 ^ col * 97) & 31)) / 31.0
                    ctx.setFillColor(CGColor(red: 0.25 + h1 * 0.5, green: 0.25 + h2 * 0.5, blue: 0.85, alpha: 1))
                    ctx.fill(CGRect(x: CGFloat(col) * step, y: CGFloat(row) * step, width: step, height: step))
                }
            }
        }
    }

    /// Sleek radial dark brushed-graphite studio turntable disc with smooth edge fade.
    private static func makeTurntableTexture() -> NSImage {
        drawImage(width: 512, height: 512) { ctx, size in
            ctx.clear(CGRect(origin: .zero, size: size))
            let center = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
            let cs = CGColorSpaceCreateDeviceRGB()
            let colors: [CGColor] = [
                CGColor(red: 0.16, green: 0.18, blue: 0.24, alpha: 0.88),
                CGColor(red: 0.10, green: 0.12, blue: 0.17, alpha: 0.62),
                CGColor(red: 0.06, green: 0.07, blue: 0.10, alpha: 0.0)
            ]
            if let g = CGGradient(colorsSpace: cs, colors: colors as CFArray, locations: [0, 0.52, 0.88]) {
                ctx.drawRadialGradient(g, startCenter: center, startRadius: 0, endCenter: center, endRadius: size.width * 0.49, options: [.drawsBeforeStartLocation])
            }
            // Concentric technical reference rings
            ctx.setStrokeColor(CGColor(red: 0.58, green: 0.70, blue: 0.90, alpha: 0.26))
            ctx.setLineWidth(1.2)
            for rad in [72, 134, 188] as [CGFloat] {
                ctx.strokeEllipse(in: CGRect(x: center.x - rad, y: center.y - rad, width: rad * 2, height: rad * 2))
            }
            // Radial degree tick marks
            ctx.setStrokeColor(CGColor(red: 0.62, green: 0.74, blue: 0.92, alpha: 0.20))
            ctx.setLineWidth(1.0)
            for k in 0..<24 {
                let a = CGFloat(k) * (.pi / 12.0)
                let inner: CGFloat = (k % 6 == 0) ? 166 : 178
                ctx.move(to: CGPoint(x: center.x + cos(a) * inner, y: center.y + sin(a) * inner))
                ctx.addLine(to: CGPoint(x: center.x + cos(a) * 188, y: center.y + sin(a) * 188))
            }
            ctx.strokePath()
        }
    }

    private static func makeStudioGridTexture() -> NSImage {
        drawImage(width: 512, height: 512) { ctx, size in
            ctx.clear(CGRect(origin: .zero, size: size))
            ctx.setStrokeColor(CGColor(red: 0.62, green: 0.72, blue: 0.90, alpha: 0.18))
            ctx.setLineWidth(1.0)
            let step: CGFloat = 32
            for p in stride(from: CGFloat(0), through: size.width, by: step) {
                ctx.move(to: CGPoint(x: p, y: 0)); ctx.addLine(to: CGPoint(x: p, y: size.height))
                ctx.move(to: CGPoint(x: 0, y: p)); ctx.addLine(to: CGPoint(x: size.width, y: p))
            }
            ctx.strokePath()
        }
    }
}

// MARK: - Part Rig & Animation Metadata

private func eulerToQuat(_ e: SIMD3<Float>) -> simd_quatf {
    let qx = simd_quatf(angle: e.x, axis: SIMD3(1, 0, 0))
    let qy = simd_quatf(angle: e.y, axis: SIMD3(0, 1, 0))
    let qz = simd_quatf(angle: e.z, axis: SIMD3(0, 0, 1))
    return qz * qy * qx
}

struct SubPartMotion {
    let node: SCNNode
    let assembledPos: SIMD3<Float>
    let assembledEuler: SIMD3<Float>
    let assembledQuat: simd_quatf
    let explodedPos: SIMD3<Float>
    let explodedEuler: SIMD3<Float>
    let explodedQuat: simd_quatf
    let assembledScale: Float
    let explodedScale: Float

    @MainActor
    init(
        node: SCNNode,
        assembledPos: SIMD3<Float>,
        assembledEuler: SIMD3<Float> = .zero,
        explodedPos: SIMD3<Float>,
        explodedEuler: SIMD3<Float> = .zero,
        assembledScale: Float = 1.0,
        explodedScale: Float = 1.0
    ) {
        self.node = node
        self.assembledPos = assembledPos
        self.assembledEuler = assembledEuler
        self.assembledQuat = eulerToQuat(assembledEuler)
        self.explodedPos = explodedPos
        self.explodedEuler = explodedEuler
        self.explodedQuat = eulerToQuat(explodedEuler)
        self.assembledScale = assembledScale
        self.explodedScale = explodedScale
    }
}

enum CalloutSide: Int {
    case left = -1
    case right = 1
}

final class RocketPartRig {
    private static let rimFragmentModifier = """
    #pragma arguments
    float uRimStrength;
    float uSelectAmount;
    float uHoverAmount;
    float uDimAmount;
    #pragma body
    float3 N = normalize(_surface.normal);
    float3 V = normalize(_surface.view);
    float ndotv = clamp(abs(dot(N, V)), 0.0, 1.0);
    float rim = pow(1.0 - ndotv, 2.75);
    float selEdge = pow(1.0 - ndotv, 1.85);
    float a = _output.color.a;
    float3 studioRim = float3(0.56, 0.72, 0.96) * (rim * uRimStrength);
    float3 selGlow = float3(0.30, 0.66, 1.0) * (selEdge * 0.78 + 0.08) * uSelectAmount;
    float3 hovGlow = float3(0.62, 0.84, 1.0) * (selEdge * 0.42 + 0.04) * uHoverAmount;
    _output.color.rgb = _output.color.rgb * mix(1.0, 0.56, uDimAmount) + (studioRim + selGlow + hovGlow) * a;
    """

    let id: String
    let label: String
    let rootNode: SCNNode
    let assembledPos: SIMD3<Float>
    let assembledEuler: SIMD3<Float>
    let assembledQuat: simd_quatf
    let assembledScale: Float
    let explodedPos: SIMD3<Float>
    let explodedEuler: SIMD3<Float>
    let explodedQuat: simd_quatf
    let explodedScale: Float
    let isolatedScale: Float
    let isolatedEuler: SIMD3<Float>
    let isolatedQuat: simd_quatf
    let arcOffset: SIMD3<Float>
    let labelOffsetY: Float
    let calloutAnchorOffset: SIMD3<Float>
    let calloutSide: CalloutSide
    let focusDistance: Float
    let subParts: [SubPartMotion]
    let highlightMaterials: [SCNMaterial]

    @MainActor
    init(
        id: String,
        label: String,
        rootNode: SCNNode,
        assembledPos: SIMD3<Float>,
        assembledEuler: SIMD3<Float> = .zero,
        assembledScale: Float = 1.0,
        explodedPos: SIMD3<Float>,
        explodedEuler: SIMD3<Float> = .zero,
        explodedScale: Float = 1.0,
        isolatedScale: Float? = nil,
        isolatedEuler: SIMD3<Float>? = nil,
        arcOffset: SIMD3<Float> = .zero,
        labelOffsetY: Float = -0.95,
        calloutAnchorOffset: SIMD3<Float> = .zero,
        calloutSide: CalloutSide = .right,
        focusDistance: Float = 6.5,
        subParts: [SubPartMotion] = []
    ) {
        self.id = id
        self.label = label
        // Flatten multi-child static parts (when subParts is empty) to collapse dozens of draw calls into 1-2 per part.
        let effectiveRoot = (subParts.isEmpty && rootNode.childNodes.count > 1 && !SpaceXRocketSceneBuilder.isBuildingLineup)
            ? rootNode.flattenedClone()
            : rootNode
        self.rootNode = effectiveRoot
        self.assembledPos = assembledPos
        self.assembledEuler = assembledEuler
        self.assembledQuat = eulerToQuat(assembledEuler)
        self.assembledScale = assembledScale
        self.explodedPos = explodedPos
        self.explodedEuler = explodedEuler
        self.explodedQuat = eulerToQuat(explodedEuler)
        self.explodedScale = explodedScale
        self.isolatedScale = isolatedScale ?? (explodedScale * 1.65)
        let isoEuler = isolatedEuler ?? explodedEuler
        self.isolatedEuler = isoEuler
        self.isolatedQuat = eulerToQuat(isoEuler)
        self.arcOffset = arcOffset
        self.labelOffsetY = labelOffsetY
        self.calloutAnchorOffset = calloutAnchorOffset
        self.calloutSide = calloutSide
        self.focusDistance = focusDistance
        self.subParts = subParts

        // Skip material cloning & rim shader injection for non-interactive lineup previews.
        if SpaceXRocketSceneBuilder.isBuildingLineup {
            self.highlightMaterials = []
            return
        }
        var materialCache: [ObjectIdentifier: SCNMaterial] = [:]
        var visitedGeometries: Set<ObjectIdentifier> = []
        var cloned: [SCNMaterial] = []
        Self.tagAndCloneMaterials(
            node: effectiveRoot,
            partID: id,
            materialCache: &materialCache,
            visitedGeometries: &visitedGeometries,
            collector: &cloned
        )
        self.highlightMaterials = cloned
    }

    private static func tagAndCloneMaterials(
        node: SCNNode,
        partID: String,
        materialCache: inout [ObjectIdentifier: SCNMaterial],
        visitedGeometries: inout Set<ObjectIdentifier>,
        collector: inout [SCNMaterial]
    ) {
        node.name = "part:\(partID)"
        if let geom = node.geometry, !geom.materials.isEmpty {
            let geomID = ObjectIdentifier(geom)
            if visitedGeometries.insert(geomID).inserted {
                let copies = geom.materials.map { mat -> SCNMaterial in
                    let matID = ObjectIdentifier(mat)
                    if let cached = materialCache[matID] {
                        return cached
                    }
                    let c = mat.copy() as! SCNMaterial
                    c.shaderModifiers = [.fragment: rimFragmentModifier]
                    c.setValue(NSNumber(value: Float(0.09)), forKey: "uRimStrength")
                    c.setValue(NSNumber(value: Float(0.0)), forKey: "uSelectAmount")
                    c.setValue(NSNumber(value: Float(0.0)), forKey: "uHoverAmount")
                    c.setValue(NSNumber(value: Float(0.0)), forKey: "uDimAmount")
                    materialCache[matID] = c
                    collector.append(c)
                    return c
                }
                geom.materials = copies
            }
        }
        for child in node.childNodes {
            tagAndCloneMaterials(
                node: child,
                partID: partID,
                materialCache: &materialCache,
                visitedGeometries: &visitedGeometries,
                collector: &collector
            )
        }
    }

    func applyVisualState(isSelected: Bool, isHovered: Bool, dimAmount: Float = 0.0) {
        let sel: Float = isSelected ? 1.0 : 0.0
        let hov: Float = (!isSelected && isHovered) ? 1.0 : 0.0
        let dim: Float = (isSelected || isHovered) ? 0.0 : dimAmount
        let rim: Float = isSelected ? 0.22 : 0.09
        for mat in highlightMaterials {
            mat.setValue(NSNumber(value: rim), forKey: "uRimStrength")
            mat.setValue(NSNumber(value: sel), forKey: "uSelectAmount")
            mat.setValue(NSNumber(value: hov), forKey: "uHoverAmount")
            mat.setValue(NSNumber(value: dim), forKey: "uDimAmount")
        }
    }
}

struct BuiltRocketScene {
    let scene: SCNScene
    let parts: [RocketPartRig]
    let stageFloorNode: SCNNode?
    let assembledCameraDist: Float
    let explodedCameraDist: Float
    let isolatedCameraDist: Float
    let defaultYaw: Float
    let defaultPitch: Float
}

// MARK: - Procedural 3D SpaceX Rocket Scene Builder

@MainActor
enum SpaceXRocketSceneBuilder {
    static var isBuildingLineup = false

    private static func buildParts(for rocket: SpaceXRocket) -> [RocketPartRig] {
        switch rocket.id {
        case .starship: buildStarshipParts(hotspots: rocket.hotspots)
        case .starshipMars: buildStarshipMarsParts(hotspots: rocket.hotspots)
        case .falcon9: buildFalcon9Parts(hotspots: rocket.hotspots)
        case .falconHeavy: buildFalconHeavyParts(hotspots: rocket.hotspots)
        case .dragon2: buildDragon2Parts(hotspots: rocket.hotspots)
        case .falcon1: buildFalcon1Parts(hotspots: rocket.hotspots)
        }
    }

    static func assembleParts(_ parts: [RocketPartRig], into parent: SCNNode) {
        for part in parts {
            part.rootNode.position = SCNVector3(part.assembledPos.x, part.assembledPos.y, part.assembledPos.z)
            part.rootNode.eulerAngles = SCNVector3(part.assembledEuler.x, part.assembledEuler.y, part.assembledEuler.z)
            part.rootNode.scale = SCNVector3(part.assembledScale, part.assembledScale, part.assembledScale)
            for sub in part.subParts {
                sub.node.position = SCNVector3(sub.assembledPos.x, sub.assembledPos.y, sub.assembledPos.z)
                sub.node.eulerAngles = SCNVector3(sub.assembledEuler.x, sub.assembledEuler.y, sub.assembledEuler.z)
                sub.node.scale = SCNVector3(sub.assembledScale, sub.assembledScale, sub.assembledScale)
            }
            parent.addChildNode(part.rootNode)
        }
    }

    /// Builds a complete interactive 3D studio scene for a single SpaceX vehicle.
    static func buildVehicleScene(for rocket: SpaceXRocket) -> BuiltRocketScene {
        let scene = makeBaseStudioScene()
        let vehicleRoot = SCNNode()
        vehicleRoot.name = "vehicleRoot"
        scene.rootNode.addChildNode(vehicleRoot)

        let parts = buildParts(for: rocket)
        let assembledDist: Float
        let explodedDist: Float
        let isolatedDist: Float
        let defaultYaw: Float
        let floorRadius: Float

        switch rocket.id {
        case .starship:
            assembledDist = 18.2; explodedDist = 17.0; isolatedDist = 5.4; defaultYaw = -0.82; floorRadius = 2.6
        case .starshipMars:
            assembledDist = 14.0; explodedDist = 15.2; isolatedDist = 5.2; defaultYaw = -0.38; floorRadius = 2.8
        case .falcon9:
            assembledDist = 17.2; explodedDist = 15.0; isolatedDist = 5.2; defaultYaw = -0.34; floorRadius = 2.2
        case .falconHeavy:
            assembledDist = 17.4; explodedDist = 15.4; isolatedDist = 5.6; defaultYaw = -0.32; floorRadius = 2.8
        case .dragon2:
            assembledDist = 10.6; explodedDist = 12.2; isolatedDist = 4.8; defaultYaw = -0.36; floorRadius = 2.8
        case .falcon1:
            assembledDist = 15.4; explodedDist = 12.6; isolatedDist = 4.8; defaultYaw = -0.34; floorRadius = 2.0
        }

        assembleParts(parts, into: vehicleRoot)

        // Subtle turntable disc & soft contact shadow plane flush beneath the assembled vehicle
        let (vMin, _) = vehicleRoot.boundingBox
        let mats = SpaceXMaterialLibrary.shared
        let floorPlane = SCNPlane(width: CGFloat(floorRadius * 2.2), height: CGFloat(floorRadius * 2.2))
        floorPlane.materials = [mats.turntableDisc]
        let stageFloorNode = SCNNode(geometry: floorPlane)
        stageFloorNode.eulerAngles = SCNVector3(-Float.pi * 0.5, 0, 0)
        stageFloorNode.position = SCNVector3(0, Float(vMin.y) - 0.015, 0)
        stageFloorNode.castsShadow = false
        scene.rootNode.addChildNode(stageFloorNode)

        return BuiltRocketScene(
            scene: scene,
            parts: parts,
            stageFloorNode: stageFloorNode,
            assembledCameraDist: assembledDist,
            explodedCameraDist: explodedDist,
            isolatedCameraDist: isolatedDist,
            defaultYaw: defaultYaw,
            defaultPitch: 0.14
        )
    }

    /// Builds a true-to-scale 3D fleet lineup placing all 6 SpaceX vehicles on a shared studio ground plane.
    static func buildScaleLineupScene() -> (scene: SCNScene, vehicleNodes: [(rocket: SpaceXRocket, node: SCNNode)]) {
        let scene = makeBaseStudioScene(shadowOrthoScale: 10.0)
        let mats = SpaceXMaterialLibrary.shared
        isBuildingLineup = true
        defer { isBuildingLineup = false }

        // Subtle studio ground plane grid at y = 0
        let floorPlane = SCNPlane(width: 24, height: 10)
        floorPlane.materials = [mats.studioFloor]
        let floorNode = SCNNode(geometry: floorPlane)
        floorNode.eulerAngles = SCNVector3(-Float.pi * 0.5, 0, 0)
        floorNode.position = SCNVector3(0, 0, 0)
        floorNode.castsShadow = false
        scene.rootNode.addChildNode(floorNode)

        // Height normalization: 124 m Starship = 9.0 scene units
        let unitsPerMeter: Float = 9.0 / 124.0
        let orderedIDs: [SpaceXRocketID] = [.dragon2, .falcon1, .starshipMars, .falcon9, .falconHeavy, .starship]
        let xPositions: [Float] = [-6.2, -4.4, -2.2, 0.2, 2.8, 5.8]

        var result: [(SpaceXRocket, SCNNode)] = []
        for (idx, rid) in orderedIDs.enumerated() {
            let rocket = SpaceXCatalog.rocket(id: rid)
            let parts = buildParts(for: rocket)
            let rawHolder = SCNNode()
            assembleParts(parts, into: rawHolder)
            let holder = rawHolder.flattenedClone()
            holder.name = "fleet:\(rid.rawValue)"

            // Compute exact assembled bounding box to scale to real-world height & sit flush at y = 0
            let (bMin, bMax) = holder.boundingBox
            let rawHeight = max(0.1, Float(bMax.y - bMin.y))
            let targetHeight = Float(rocket.heightMeters) * unitsPerMeter
            let s = targetHeight / rawHeight

            let wrapper = SCNNode()
            wrapper.name = "fleet:\(rid.rawValue)"
            holder.scale = SCNVector3(s, s, s)
            holder.position = SCNVector3(0, -Float(bMin.y) * s, 0)
            wrapper.addChildNode(holder)
            wrapper.position = SCNVector3(xPositions[idx], 0, 0)
            Self.tagFleetSubtree(wrapper, rocketID: rid.rawValue)

            scene.rootNode.addChildNode(wrapper)
            result.append((rocket, wrapper))
        }

        return (scene, result)
    }

    private static func tagFleetSubtree(_ node: SCNNode, rocketID: String) {
        node.name = "fleet:\(rocketID)"
        for c in node.childNodes { tagFleetSubtree(c, rocketID: rocketID) }
    }

    // MARK: - Studio Lighting Scene

    static func makeBaseStudioScene(shadowOrthoScale: CGFloat = 6.5) -> SCNScene {
        let scene = SCNScene()
        let mats = SpaceXMaterialLibrary.shared
        scene.background.contents = NSColor.clear
        scene.lightingEnvironment.contents = mats.studioEnvironment
        scene.lightingEnvironment.intensity = 0.68

        func addDirectional(intensity: CGFloat, color: NSColor, pos: SIMD3<Float>, castsShadow: Bool = false) {
            let light = SCNLight()
            light.type = .directional
            light.intensity = intensity
            light.color = color
            if castsShadow {
                light.castsShadow = true
                light.shadowMode = .forward
                light.shadowMapSize = CGSize(width: 2048, height: 2048)
                light.shadowRadius = 4.0
                light.shadowSampleCount = 16
                light.shadowColor = NSColor(calibratedWhite: 0, alpha: 0.42)
                light.orthographicScale = shadowOrthoScale
                light.zNear = 1.0
                light.zFar = 40.0
            }
            let node = SCNNode()
            node.light = light
            node.position = SCNVector3(pos.x, pos.y, pos.z)
            node.look(at: SCNVector3Zero)
            scene.rootNode.addChildNode(node)
        }

        // Calibrated 3-point + soft bounce rig (preserves satin white shading AND separates black ceramics/carbon)
        addDirectional(intensity: 760, color: NSColor(calibratedRed: 1.0, green: 0.98, blue: 0.95, alpha: 1), pos: SIMD3(8, 11, 10), castsShadow: true)
        addDirectional(intensity: 260, color: NSColor(calibratedRed: 0.78, green: 0.86, blue: 1.0, alpha: 1), pos: SIMD3(-9, 3, 6))
        addDirectional(intensity: 520, color: NSColor(calibratedRed: 0.84, green: 0.92, blue: 1.0, alpha: 1), pos: SIMD3(-4, 7, -11))
        addDirectional(intensity: 140, color: NSColor(calibratedRed: 0.62, green: 0.72, blue: 0.88, alpha: 1), pos: SIMD3(0, -8, 5))

        let ambient = SCNLight()
        ambient.type = .ambient
        ambient.intensity = 75
        ambient.color = NSColor(calibratedRed: 0.72, green: 0.80, blue: 0.92, alpha: 1)
        let ambNode = SCNNode()
        ambNode.light = ambient
        scene.rootNode.addChildNode(ambNode)

        return scene
    }

    private static func label(_ id: String, in hotspots: [SpaceXStageHotspot]) -> String {
        hotspots.first { $0.id == id }?.label ?? id
    }

    // MARK: - 1. Starship & Super Heavy (9 Modular 3D Subassemblies)

    private static func buildStarshipParts(hotspots: [SpaceXStageHotspot]) -> [RocketPartRig] {
        let mats = SpaceXMaterialLibrary.shared

        // Stack proportions: total height ~9.2 units (y = -4.60 .. +4.60), radius R = 0.38
        let r: Float = 0.38
        let colX: [Float] = [-3.35, 0.0, 3.35]
        let rowY: [Float] = [2.75, 0.0, -2.75]

        // 1. Nose & Payload (ogive stainless steel nosecone + windward ceramic nose tiles)
        let noseRoot = SCNNode()
        let noseMesh = makeOgiveGeometry(radius: r, height: 1.50, segments: 24, radialSegments: 40, material: mats.stainlessSteel)
        let noseNode = SCNNode(geometry: noseMesh)
        noseNode.position = SCNVector3(0, -0.75, 0)
        noseRoot.addChildNode(noseNode)
        let noseTps = SCNNode(geometry: makeOgiveShellGeometry(radius: r + 0.012, height: 1.48, startAngle: 0.04 * .pi, endAngle: 0.96 * .pi, segments: 20, radialSegments: 24, material: mats.heatShieldTiles))
        noseTps.position = SCNVector3(0, -0.74, 0)
        noseRoot.addChildNode(noseTps)
        // Subtle payload bay door seam collar + header tip cap
        let noseCollar = SCNNode(geometry: makeRingGeometry(radius: r * 1.008, tube: 0.012, material: mats.stainlessBrushedDark))
        noseCollar.position = SCNVector3(0, -0.72, 0)
        noseRoot.addChildNode(noseCollar)

        let noseRig = RocketPartRig(
            id: "ss-nose", label: label("ss-nose", in: hotspots), rootNode: noseRoot,
            assembledPos: SIMD3(0, 3.85, 0),
            explodedPos: SIMD3(colX[0], rowY[0] + 0.08, 0.1),
            explodedEuler: SIMD3(0.08, -0.22, 0),
            explodedScale: 1.32,
            isolatedScale: 2.05,
            arcOffset: SIMD3(-0.6, 0.9, 0.4),
            labelOffsetY: -1.08,
            calloutAnchorOffset: SIMD3(-0.22, -0.05, 0.0),
            calloutSide: .left,
            focusDistance: 5.8
        )

        // 2. Body Flaps (2 forward + 2 aft beveled flaps with dark TPS leading edges)
        let flapsRoot = SCNNode()
        let fwdL = makeBodyFlapNode(width: 0.40, height: 0.72, thickness: 0.055, isForward: true, side: -1)
        let fwdR = makeBodyFlapNode(width: 0.40, height: 0.72, thickness: 0.055, isForward: true, side: 1)
        let aftL = makeBodyFlapNode(width: 0.56, height: 1.15, thickness: 0.070, isForward: false, side: -1)
        let aftR = makeBodyFlapNode(width: 0.56, height: 1.15, thickness: 0.070, isForward: false, side: 1)
        flapsRoot.addChildNode(fwdL)
        flapsRoot.addChildNode(fwdR)
        flapsRoot.addChildNode(aftL)
        flapsRoot.addChildNode(aftR)

        let flapsSub: [SubPartMotion] = [
            SubPartMotion(node: fwdL, assembledPos: SIMD3(-(r * 0.74), 1.36, 0), explodedPos: SIMD3(-0.32, 0.58, 0)),
            SubPartMotion(node: fwdR, assembledPos: SIMD3(+(r * 0.74), 1.36, 0), explodedPos: SIMD3(+0.32, 0.58, 0)),
            SubPartMotion(node: aftL, assembledPos: SIMD3(-(r * 0.98), -1.04, 0), explodedPos: SIMD3(-0.36, -0.40, 0)),
            SubPartMotion(node: aftR, assembledPos: SIMD3(+(r * 0.98), -1.04, 0), explodedPos: SIMD3(+0.36, -0.40, 0))
        ]
        let flapsRig = RocketPartRig(
            id: "ss-flaps", label: label("ss-flaps", in: hotspots), rootNode: flapsRoot,
            assembledPos: SIMD3(0, 2.38, 0),
            explodedPos: SIMD3(colX[1], rowY[0] + 0.04, 0.05),
            explodedEuler: SIMD3(0.05, 0.0, 0),
            explodedScale: 1.05,
            isolatedScale: 1.72,
            arcOffset: SIMD3(0, 0.7, 0.7),
            labelOffsetY: -1.08,
            calloutAnchorOffset: SIMD3(0.54, 1.15, 0.0),
            calloutSide: .right,
            focusDistance: 7.4,
            subParts: flapsSub
        )

        // 3. Heat Shield (4 curved hexagonal ceramic TPS blanket panels wrapping windward side seamlessly)
        let tpsRoot = SCNNode()
        var tpsSub: [SubPartMotion] = []
        let panelH: Float = 1.04
        let panelAngles: [(Float, Float)] = [(-Float.pi * 0.48, 0.0), (0.0, Float.pi * 0.48)]
        let assembledPanelY: [Float] = [0.52, -0.52]
        let explodedPanelXY: [(Float, Float)] = [(-0.46, 0.56), (0.46, 0.56), (-0.46, -0.56), (0.46, -0.56)]

        for row in 0..<2 {
            for col in 0..<2 {
                let idx = row * 2 + col
                let (a0, a1) = panelAngles[col]
                let shellGeom = makeCurvedShellGeometry(
                    radius: r + 0.022,
                    height: panelH,
                    startAngle: a0 + Float.pi * 0.5,
                    endAngle: a1 + Float.pi * 0.5,
                    radialSegments: 16,
                    material: mats.heatShieldTiles
                )
                let pNode = SCNNode(geometry: shellGeom)
                tpsRoot.addChildNode(pNode)
                let ex = explodedPanelXY[idx]
                tpsSub.append(SubPartMotion(
                    node: pNode,
                    assembledPos: SIMD3(0, assembledPanelY[row], 0),
                    assembledEuler: .zero,
                    explodedPos: SIMD3(ex.0, ex.1, 0),
                    explodedEuler: SIMD3(0.08, col == 0 ? -0.45 : 0.45, 0),
                    assembledScale: 1.0,
                    explodedScale: 0.84
                ))
            }
        }
        let tpsRig = RocketPartRig(
            id: "ss-tps", label: label("ss-tps", in: hotspots), rootNode: tpsRoot,
            assembledPos: SIMD3(0, 2.02, 0),
            explodedPos: SIMD3(colX[2], rowY[0] + 0.05, 0.08),
            explodedEuler: SIMD3(0.08, -0.14, 0),
            explodedScale: 1.15,
            isolatedScale: 1.75,
            arcOffset: SIMD3(0.9, 0.5, 0.8),
            labelOffsetY: -1.08,
            calloutAnchorOffset: SIMD3(0.0, 0.15, r + 0.02),
            calloutSide: .right,
            focusDistance: 6.4,
            subParts: tpsSub
        )

        // 4. Ship Tanks (304L stainless upper + lower cryogenic barrels with split cutaway half on explode)
        let shipTankRoot = SCNNode()
        let loxBarrel = makeRingedBarrelNode(radius: r, height: 1.12, rings: 3, material: mats.stainlessSteel)
        let ch4Barrel = makeRingedBarrelNode(radius: r, height: 1.12, rings: 3, material: mats.stainlessSteel)
        // Cutaway curved half-shell showing internal cryogenic bulkhead dome
        let cutawayHalf = SCNNode(geometry: makeCurvedShellGeometry(
            radius: r * 0.96, height: 2.18,
            startAngle: -Float.pi * 0.45, endAngle: Float.pi * 0.45,
            radialSegments: 20, material: mats.stainlessBrushedDark
        ))
        let commonDome = SCNNode(geometry: SCNSphere(radius: CGFloat(r * 0.94)))
        commonDome.geometry?.materials = [mats.stainlessBrushedDark]
        commonDome.scale = SCNVector3(1, 0.48, 1)
        loxBarrel.addChildNode(commonDome)
        commonDome.position = SCNVector3(0, -0.54, 0)

        shipTankRoot.addChildNode(loxBarrel)
        shipTankRoot.addChildNode(ch4Barrel)
        shipTankRoot.addChildNode(cutawayHalf)

        let shipTankSub: [SubPartMotion] = [
            SubPartMotion(node: loxBarrel, assembledPos: SIMD3(0, 0.56, 0), explodedPos: SIMD3(-0.42, 0.56, 0)),
            SubPartMotion(node: ch4Barrel, assembledPos: SIMD3(0, -0.56, 0), explodedPos: SIMD3(-0.42, -0.56, 0)),
            SubPartMotion(node: cutawayHalf, assembledPos: SIMD3(0, 0, -0.02), explodedPos: SIMD3(0.42, 0, 0.05), explodedEuler: SIMD3(0, -0.35, 0), assembledScale: 0.98, explodedScale: 1.0)
        ]
        let shipTankRig = RocketPartRig(
            id: "ss-shiptanks", label: label("ss-shiptanks", in: hotspots), rootNode: shipTankRoot,
            assembledPos: SIMD3(0, 1.98, 0),
            explodedPos: SIMD3(colX[0], rowY[1], 0.0),
            explodedEuler: SIMD3(0.08, 0.22, 0),
            explodedScale: 0.86,
            isolatedScale: 1.50,
            arcOffset: SIMD3(-1.0, 0.1, 0.3),
            labelOffsetY: -1.16,
            calloutAnchorOffset: SIMD3(-r, -0.1, 0.0),
            calloutSide: .left,
            focusDistance: 6.6,
            subParts: shipTankSub
        )

        // 5. Ship Engines (3 large RVac + 3 sea-level Raptor nozzles)
        let shipEngRoot = SCNNode()
        var shipEngSub: [SubPartMotion] = []
        // 3 RVac nozzles (large)
        for i in 0..<3 {
            let a = Float(i) * (Float.pi * 2 / 3) + Float.pi / 6
            let bell = makeEngineBellNode(throatR: 0.048, exitR: 0.135, height: 0.34, outerMat: mats.niobiumVac, innerMat: mats.raptorInner)
            shipEngRoot.addChildNode(bell)
            let exPositions: [SIMD3<Float>] = [SIMD3(-0.44, 0.26, 0), SIMD3(0.44, 0.26, 0), SIMD3(0.0, -0.28, 0)]
            shipEngSub.append(SubPartMotion(
                node: bell,
                assembledPos: SIMD3(cos(a) * 0.20, 0, sin(a) * 0.20),
                explodedPos: exPositions[i],
                explodedEuler: SIMD3(0.18, 0, 0)
            ))
        }
        // 3 Sea-level Raptors (compact inner triangle)
        for i in 0..<3 {
            let a = Float(i) * (Float.pi * 2 / 3) + Float.pi * 0.5
            let bell = makeEngineBellNode(throatR: 0.036, exitR: 0.082, height: 0.25, outerMat: mats.raptorBell, innerMat: mats.raptorInner)
            shipEngRoot.addChildNode(bell)
            let exPositions: [SIMD3<Float>] = [SIMD3(0.0, 0.28, 0.06), SIMD3(-0.42, -0.26, 0.06), SIMD3(0.42, -0.26, 0.06)]
            shipEngSub.append(SubPartMotion(
                node: bell,
                assembledPos: SIMD3(cos(a) * 0.085, 0.03, sin(a) * 0.085),
                explodedPos: exPositions[i],
                explodedEuler: SIMD3(0.18, 0, 0)
            ))
        }
        let shipEngRig = RocketPartRig(
            id: "ss-shipeng", label: label("ss-shipeng", in: hotspots), rootNode: shipEngRoot,
            assembledPos: SIMD3(0, 0.90, 0),
            explodedPos: SIMD3(colX[1], rowY[1], 0.15),
            explodedEuler: SIMD3(0.22, 0.0, 0),
            explodedScale: 1.78,
            isolatedScale: 2.75,
            arcOffset: SIMD3(0, -0.2, 0.9),
            labelOffsetY: -0.62,
            calloutAnchorOffset: SIMD3(-0.24, 0.0, 0.0),
            calloutSide: .left,
            focusDistance: 4.5,
            subParts: shipEngSub
        )

        // 6. Hot-Stage Ring (flush between Super Heavy y=+0.42 and Ship y=+0.86 -> height 0.44)
        let hsRoot = makeHotStageRingNode(radius: r * 1.01, height: 0.44, strutPairs: 14)
        let hsRig = RocketPartRig(
            id: "ss-hotstage", label: label("ss-hotstage", in: hotspots), rootNode: hsRoot,
            assembledPos: SIMD3(0, 0.64, 0),
            explodedPos: SIMD3(colX[2], rowY[1], 0.12),
            explodedEuler: SIMD3(0.36, 0.22, 0),
            explodedScale: 2.08,
            isolatedScale: 3.15,
            arcOffset: SIMD3(0.9, 0.0, 0.7),
            labelOffsetY: -0.54,
            calloutAnchorOffset: SIMD3(r, 0.0, 0.0),
            calloutSide: .right,
            focusDistance: 4.4
        )

        // 7. Grid Fins & Catch Pins (4 real perforated steel waffle grid fins + twin Mechazilla catch lugs)
        let finsRoot = SCNNode()
        var finsSub: [SubPartMotion] = []
        let finAngles: [Float] = [Float.pi * 0.25, Float.pi * 0.75, Float.pi * 1.25, Float.pi * 1.75]
        let finGridPos: [SIMD3<Float>] = [
            SIMD3(-0.34, 0.30, 0), SIMD3(0.34, 0.30, 0),
            SIMD3(-0.34, -0.30, 0), SIMD3(0.34, -0.30, 0)
        ]
        for i in 0..<4 {
            let fin = makeGridFinNode(width: 0.36, height: 0.32, depth: 0.065, cellsX: 6, cellsY: 5, material: mats.titaniumGrid)
            finsRoot.addChildNode(fin)
            let a = finAngles[i]
            let rad = r + 0.18
            finsSub.append(SubPartMotion(
                node: fin,
                assembledPos: SIMD3(cos(a) * rad, 0, sin(a) * rad),
                assembledEuler: SIMD3(Float.pi * 0.5, -a, 0),
                explodedPos: finGridPos[i],
                explodedEuler: SIMD3(0.14, (i % 2 == 0) ? 0.18 : -0.18, (i % 2 == 0) ? 0.22 : -0.22),
                assembledScale: 1.0,
                explodedScale: 1.25
            ))
        }
        for s in [-1.0, 1.0] as [Float] {
            let lug = SCNNode(geometry: SCNCylinder(radius: 0.042, height: 0.11))
            lug.geometry?.materials = [mats.stainlessBrushedDark]
            lug.eulerAngles = SCNVector3(0, 0, Float.pi * 0.5)
            lug.position = SCNVector3(s * (r + 0.055), -0.18, 0)
            finsRoot.addChildNode(lug)
        }
        let finsRig = RocketPartRig(
            id: "ss-fins", label: label("ss-fins", in: hotspots), rootNode: finsRoot,
            assembledPos: SIMD3(0, 0.20, 0),
            explodedPos: SIMD3(colX[0], rowY[2] + 0.06, 0.15),
            explodedEuler: SIMD3(0.08, 0.08, 0),
            explodedScale: 1.56,
            isolatedScale: 2.45,
            arcOffset: SIMD3(-0.9, -0.4, 0.8),
            labelOffsetY: -0.68,
            calloutAnchorOffset: SIMD3(0.45, 0.0, 0.0),
            calloutSide: .right,
            focusDistance: 4.8,
            subParts: finsSub
        )

        // 8. Booster Tanks (Super Heavy 4 stacked stainless sections -> opens into crisp 2x2 showcase)
        let boosterRoot = SCNNode()
        var boosterSub: [SubPartMotion] = []
        let segH: Float = 1.18
        let assembledYs: [Float] = [1.77, 0.59, -0.59, -1.77]
        let explodedSegPos: [SIMD3<Float>] = [
            SIMD3(-0.46, 0.64, 0), SIMD3(0.46, 0.64, 0),
            SIMD3(-0.46, -0.64, 0), SIMD3(0.46, -0.64, 0)
        ]
        for i in 0..<4 {
            let barrel = makeRingedBarrelNode(radius: r, height: segH, rings: 3, material: mats.stainlessSteel)
            // Aerodynamic chine raceway on side of booster segments
            let chine = SCNNode(geometry: SCNBox(width: 0.075, height: CGFloat(segH * 0.96), length: 0.06, chamferRadius: 0.015))
            chine.geometry?.materials = [mats.carbonComposite]
            chine.position = SCNVector3(r + 0.02, 0, 0)
            barrel.addChildNode(chine)
            let chine2 = chine.clone()
            chine2.position = SCNVector3(-(r + 0.02), 0, 0)
            barrel.addChildNode(chine2)
            boosterRoot.addChildNode(barrel)

            boosterSub.append(SubPartMotion(
                node: barrel,
                assembledPos: SIMD3(0, assembledYs[i], 0),
                explodedPos: explodedSegPos[i],
                explodedEuler: SIMD3(0.06, i % 2 == 0 ? 0.16 : -0.16, 0)
            ))
        }
        let boosterRig = RocketPartRig(
            id: "ss-boostertanks", label: label("ss-boostertanks", in: hotspots), rootNode: boosterRoot,
            assembledPos: SIMD3(0, -1.94, 0),
            explodedPos: SIMD3(colX[1], rowY[2] + 0.04, 0.0),
            explodedEuler: SIMD3(0.06, -0.12, 0),
            explodedScale: 0.80,
            isolatedScale: 1.38,
            arcOffset: SIMD3(0, -0.5, 0.4),
            labelOffsetY: -1.35,
            calloutAnchorOffset: SIMD3(-r, -0.2, 0.0),
            calloutSide: .left,
            focusDistance: 9.8,
            subParts: boosterSub
        )

        // 9. Booster Engines (exact 33-Raptor concentric cluster: 20 outer + 10 mid + 3 center!)
        let bEngRoot = makeRaptorCluster33Node(radius: r * 0.98)
        let bEngRig = RocketPartRig(
            id: "ss-boostereng", label: label("ss-boostereng", in: hotspots), rootNode: bEngRoot,
            assembledPos: SIMD3(0, -4.40, 0),
            explodedPos: SIMD3(colX[2], rowY[2] + 0.06, 0.18),
            // Negative X tilt brings -Y (all 33 engine bells) straight toward +Z (viewer)!
            explodedEuler: SIMD3(-1.42, 0.0, 0),
            explodedScale: 2.45,
            isolatedScale: 3.70,
            isolatedEuler: SIMD3(-1.18, 0.22, 0),
            arcOffset: SIMD3(0.9, -0.8, 0.9),
            labelOffsetY: -0.46,
            calloutAnchorOffset: SIMD3(r * 0.85, -0.02, 0.0),
            calloutSide: .right,
            focusDistance: 4.5
        )

        return [noseRig, flapsRig, tpsRig, shipTankRig, shipEngRig, hsRig, finsRig, boosterRig, bEngRig]
    }

    // MARK: - 2. Starship Mars Architecture (6 Modular 3D Subassemblies)

    private static func buildStarshipMarsParts(hotspots: [SpaceXStageHotspot]) -> [RocketPartRig] {
        let mats = SpaceXMaterialLibrary.shared

        let r: Float = 0.56
        let colX: [Float] = [-3.15, 0.0, 3.15]
        let rowY: [Float] = [1.85, -1.75]

        // 1. Habitation Deck (stainless ogive + leeward +Z panoramic windows + windward -Z ceramic nose TPS)
        let habRoot = SCNNode()
        let noseNode = SCNNode(geometry: makeOgiveGeometry(radius: r, height: 2.25, segments: 24, radialSegments: 40, material: mats.stainlessSteel))
        noseNode.position = SCNVector3(0, -1.125, 0)
        habRoot.addChildNode(noseNode)
        let habTps = SCNNode(geometry: makeOgiveShellGeometry(radius: r + 0.016, height: 2.24, startAngle: -0.96 * .pi, endAngle: -0.04 * .pi, segments: 20, radialSegments: 24, material: mats.heatShieldTiles))
        habTps.position = SCNVector3(0, -1.12, 0)
        habRoot.addChildNode(habTps)

        // Panoramic arched observation window array with dark metallic frames on leeward front (+Z)
        for rowIdx in 0..<2 {
            let yPos: Float = rowIdx == 0 ? -0.18 : -0.44
            let t = (yPos + 1.125) / 2.25
            let localR = r * pow(max(0, 1 - pow(t, 1.85)), 0.52) + 0.008
            let count = rowIdx == 0 ? 5 : 7
            for k in 0..<count {
                let frac = Float(k) / Float(max(1, count - 1)) - 0.5
                let a = frac * 0.85
                let frame = SCNNode(geometry: SCNBox(width: 0.105, height: 0.16, length: 0.032, chamferRadius: 0.012))
                frame.geometry?.materials = [mats.stainlessBrushedDark]
                let win = SCNNode(geometry: SCNBox(width: 0.082, height: 0.132, length: 0.038, chamferRadius: 0.01))
                win.geometry?.materials = [mats.cabinWindow]
                frame.addChildNode(win)
                frame.position = SCNVector3(sin(a) * localR, yPos, cos(a) * localR)
                frame.eulerAngles = SCNVector3(rowIdx == 0 ? -0.24 : -0.14, a, 0)
                habRoot.addChildNode(frame)
            }
        }
        let habRig = RocketPartRig(
            id: "sm-cab", label: label("sm-cab", in: hotspots), rootNode: habRoot,
            assembledPos: SIMD3(0, 2.375, 0),
            explodedPos: SIMD3(colX[0], rowY[0], 0.1),
            explodedEuler: SIMD3(0.08, -0.24, 0),
            explodedScale: 0.95,
            isolatedScale: 1.50,
            arcOffset: SIMD3(-0.7, 0.7, 0.5),
            labelOffsetY: -1.32,
            calloutAnchorOffset: SIMD3(0.28, -0.22, 0.35),
            calloutSide: .right,
            focusDistance: 6.2
        )

        // 2. Body Flaps (2 forward + 2 aft)
        let flapsRoot = SCNNode()
        let fwdL = makeBodyFlapNode(width: 0.56, height: 1.02, thickness: 0.075, isForward: true, side: -1)
        let fwdR = makeBodyFlapNode(width: 0.56, height: 1.02, thickness: 0.075, isForward: true, side: 1)
        let aftL = makeBodyFlapNode(width: 0.78, height: 1.65, thickness: 0.095, isForward: false, side: -1)
        let aftR = makeBodyFlapNode(width: 0.78, height: 1.65, thickness: 0.095, isForward: false, side: 1)
        flapsRoot.addChildNode(fwdL); flapsRoot.addChildNode(fwdR); flapsRoot.addChildNode(aftL); flapsRoot.addChildNode(aftR)
        let flapsSub: [SubPartMotion] = [
            SubPartMotion(node: fwdL, assembledPos: SIMD3(-(r * 0.75), 1.90, 0), explodedPos: SIMD3(-0.42, 0.76, 0)),
            SubPartMotion(node: fwdR, assembledPos: SIMD3(+(r * 0.75), 1.90, 0), explodedPos: SIMD3(+0.42, 0.76, 0)),
            SubPartMotion(node: aftL, assembledPos: SIMD3(-(r * 0.98), -1.52, 0), explodedPos: SIMD3(-0.46, -0.58, 0)),
            SubPartMotion(node: aftR, assembledPos: SIMD3(+(r * 0.98), -1.52, 0), explodedPos: SIMD3(+0.46, -0.58, 0))
        ]
        let flapsRig = RocketPartRig(
            id: "sm-flaps", label: label("sm-flaps", in: hotspots), rootNode: flapsRoot,
            assembledPos: SIMD3(0, 0.25, 0),
            explodedPos: SIMD3(colX[1], rowY[0], 0.05),
            explodedScale: 0.78,
            isolatedScale: 1.32,
            arcOffset: SIMD3(0, 0.6, 0.8),
            labelOffsetY: -1.45,
            calloutAnchorOffset: SIMD3(-0.78, 1.80, 0.0),
            calloutSide: .left,
            focusDistance: 8.6,
            subParts: flapsSub
        )

        // 3. Heat Shield (4 curved hex-tile ceramic panels on windward -Z belly, opposite leeward windows)
        let tpsRoot = SCNNode()
        var tpsSub: [SubPartMotion] = []
        let angles: [(Float, Float)] = [(-Float.pi * 0.48, 0), (0, Float.pi * 0.48)]
        let ys: [Float] = [0.78, -0.78]
        let exXY: [(Float, Float)] = [(0.16, 0.62), (-0.16, 0.62), (0.16, -0.62), (-0.16, -0.62)]
        for row in 0..<2 {
            for col in 0..<2 {
                let idx = row * 2 + col
                let shell = SCNNode(geometry: makeCurvedShellGeometry(
                    radius: r + 0.024, height: 1.60,
                    startAngle: angles[col].0 - Float.pi * 0.5, endAngle: angles[col].1 - Float.pi * 0.5,
                    radialSegments: 16, material: mats.heatShieldTiles
                ))
                tpsRoot.addChildNode(shell)
                tpsSub.append(SubPartMotion(
                    node: shell,
                    assembledPos: SIMD3(0, ys[row], 0),
                    explodedPos: SIMD3(exXY[idx].0, exXY[idx].1, 0),
                    explodedEuler: SIMD3(0.06, col == 0 ? -0.28 : 0.28, 0),
                    assembledScale: 1.0,
                    explodedScale: 0.72
                ))
            }
        }
        let tpsRig = RocketPartRig(
            id: "sm-tps", label: label("sm-tps", in: hotspots), rootNode: tpsRoot,
            assembledPos: SIMD3(0, -0.35, 0),
            explodedPos: SIMD3(colX[2], rowY[0], 0.08),
            explodedEuler: SIMD3(0.10, Float.pi - 0.14, 0),
            explodedScale: 0.96,
            isolatedScale: 1.50,
            arcOffset: SIMD3(0.9, 0.4, 0.8),
            labelOffsetY: -1.32,
            calloutAnchorOffset: SIMD3(-0.20, 0.35, -(r + 0.02)),
            calloutSide: .left,
            focusDistance: 7.4,
            subParts: tpsSub
        )

        // 4. Methalox Tanks (split stainless barrels + ISRU quick-disconnect manifold on leeward lower flank)
        let tankRoot = SCNNode()
        let topTank = makeRingedBarrelNode(radius: r, height: 1.60, rings: 3, material: mats.stainlessSteel)
        let botTank = makeRingedBarrelNode(radius: r, height: 1.60, rings: 3, material: mats.stainlessSteel)
        let isruPanel = SCNNode(geometry: SCNBox(width: 0.22, height: 0.34, length: 0.055, chamferRadius: 0.015))
        isruPanel.geometry?.materials = [mats.carbonComposite]
        isruPanel.position = SCNVector3(0, -0.32, r + 0.015)
        let qdPort = SCNNode(geometry: SCNCylinder(radius: 0.032, height: 0.06))
        qdPort.geometry?.materials = [mats.dockingAccent]
        qdPort.eulerAngles = SCNVector3(Float.pi * 0.5, 0, 0)
        qdPort.position = SCNVector3(0, -0.32, r + 0.042)
        botTank.addChildNode(isruPanel); botTank.addChildNode(qdPort)
        let dome = SCNNode(geometry: SCNSphere(radius: CGFloat(r * 0.94)))
        dome.geometry?.materials = [mats.stainlessBrushedDark]
        dome.scale = SCNVector3(1, 0.46, 1)
        dome.position = SCNVector3(0, -0.78, 0)
        topTank.addChildNode(dome)
        tankRoot.addChildNode(topTank); tankRoot.addChildNode(botTank)
        let tankSub: [SubPartMotion] = [
            SubPartMotion(node: topTank, assembledPos: SIMD3(0, 0.80, 0), explodedPos: SIMD3(-0.62, 0, 0)),
            SubPartMotion(node: botTank, assembledPos: SIMD3(0, -0.80, 0), explodedPos: SIMD3(0.62, 0, 0))
        ]
        let tankRig = RocketPartRig(
            id: "sm-isru", label: label("sm-isru", in: hotspots), rootNode: tankRoot,
            assembledPos: SIMD3(0, -0.35, 0),
            explodedPos: SIMD3(colX[0], rowY[1], 0),
            explodedEuler: SIMD3(0.08, 0.20, 0),
            explodedScale: 0.86,
            isolatedScale: 1.38,
            arcOffset: SIMD3(-0.8, -0.4, 0.4),
            labelOffsetY: -1.20,
            calloutAnchorOffset: SIMD3(r, -0.1, 0.08),
            calloutSide: .right,
            focusDistance: 7.4,
            subParts: tankSub
        )

        // 5. Mars Landing Legs (6 crush-core self-leveling legs offset 30° from aft flaps so zero overlap!)
        let legsRoot = SCNNode()
        var legsSub: [SubPartMotion] = []
        for i in 0..<6 {
            let a = Float(i) * (Float.pi * 2 / 6) + Float.pi / 6
            let leg = makeLandingLegNode(length: 1.15, width: 0.14)
            legsRoot.addChildNode(leg)
            legsSub.append(SubPartMotion(
                node: leg,
                assembledPos: SIMD3(cos(a) * (r + 0.025), 0.18, sin(a) * (r + 0.025)),
                assembledEuler: SIMD3(0, -a + Float.pi * 0.5, 0),
                explodedPos: SIMD3(cos(a) * 0.92, -0.05, sin(a) * 0.92),
                explodedEuler: SIMD3(-0.48, -a + Float.pi * 0.5, 0),
                assembledScale: 0.78,
                explodedScale: 1.0
            ))
        }
        let legsRig = RocketPartRig(
            id: "sm-leg", label: label("sm-leg", in: hotspots), rootNode: legsRoot,
            assembledPos: SIMD3(0, -2.02, 0),
            explodedPos: SIMD3(colX[1], rowY[1], 0.12),
            explodedEuler: SIMD3(0.28, 0.25, 0),
            explodedScale: 0.92,
            isolatedScale: 1.48,
            arcOffset: SIMD3(0, -0.6, 0.7),
            labelOffsetY: -1.15,
            calloutAnchorOffset: SIMD3(-(r + 0.12), -0.1, 0.0),
            calloutSide: .left,
            focusDistance: 5.8,
            subParts: legsSub
        )

        // 6. Raptor + RVac Cluster (3 large RVac + 3 compact SL)
        let engRoot = SCNNode()
        var engSub: [SubPartMotion] = []
        for i in 0..<3 {
            let a = Float(i) * (Float.pi * 2 / 3) + Float.pi / 6
            let rvac = makeEngineBellNode(throatR: 0.072, exitR: 0.20, height: 0.50, outerMat: mats.niobiumVac, innerMat: mats.raptorInner)
            engRoot.addChildNode(rvac)
            engSub.append(SubPartMotion(
                node: rvac,
                assembledPos: SIMD3(cos(a) * 0.30, 0, sin(a) * 0.30),
                explodedPos: SIMD3(cos(a) * 0.44, 0, sin(a) * 0.44)
            ))
            let slA = a + Float.pi / 3
            let sl = makeEngineBellNode(throatR: 0.052, exitR: 0.12, height: 0.36, outerMat: mats.raptorBell, innerMat: mats.raptorInner)
            engRoot.addChildNode(sl)
            engSub.append(SubPartMotion(
                node: sl,
                assembledPos: SIMD3(cos(slA) * 0.13, 0.05, sin(slA) * 0.13),
                explodedPos: SIMD3(cos(slA) * 0.19, 0.08, sin(slA) * 0.19)
            ))
        }
        let engRig = RocketPartRig(
            id: "sm-eng", label: label("sm-eng", in: hotspots), rootNode: engRoot,
            assembledPos: SIMD3(0, -2.18, 0),
            explodedPos: SIMD3(colX[2], rowY[1], 0.18),
            explodedEuler: SIMD3(-1.18, 0.12, 0),
            explodedScale: 1.48,
            isolatedScale: 2.30,
            arcOffset: SIMD3(0.8, -0.7, 0.8),
            labelOffsetY: -0.75,
            calloutAnchorOffset: SIMD3(0.32, -0.1, 0.0),
            calloutSide: .right,
            focusDistance: 5.0,
            subParts: engSub
        )

        return [habRig, flapsRig, tpsRig, tankRig, legsRig, engRig]
    }

    // MARK: - 3. Falcon 9 Block 5 (6 Modular 3D Subassemblies)

    private static func buildFalcon9Parts(hotspots: [SpaceXStageHotspot]) -> [RocketPartRig] {
        let mats = SpaceXMaterialLibrary.shared

        let coreR: Float = 0.25
        let fairingR: Float = 0.35
        let colX: [Float] = [-3.15, 0.0, 3.15]
        let rowY: [Float] = [1.85, -1.80]

        // 1. Payload Fairing (two split clamshell halves that open laterally!)
        let fairRoot = SCNNode()
        let leftHalf = SCNNode(geometry: makeFairingHalfGeometry(coreR: coreR, maxR: fairingR, height: 1.72, startAngle: Float.pi * 0.5, endAngle: Float.pi * 1.5, material: mats.fairingWhite))
        let rightHalf = SCNNode(geometry: makeFairingHalfGeometry(coreR: coreR, maxR: fairingR, height: 1.72, startAngle: -Float.pi * 0.5, endAngle: Float.pi * 0.5, material: mats.fairingWhite))
        leftHalf.position = SCNVector3(0, -0.86, 0)
        rightHalf.position = SCNVector3(0, -0.86, 0)
        // Small satellite payload inside fairing revealed when clamshell splits!
        let satBus = makeSatellitePayloadNode(scale: 1.0)
        fairRoot.addChildNode(leftHalf); fairRoot.addChildNode(rightHalf); fairRoot.addChildNode(satBus)

        let fairSub: [SubPartMotion] = [
            SubPartMotion(node: leftHalf, assembledPos: SIMD3(0, -0.86, 0), explodedPos: SIMD3(-0.34, -0.86, 0), explodedEuler: SIMD3(0, 0, 0.08)),
            SubPartMotion(node: rightHalf, assembledPos: SIMD3(0, -0.86, 0), explodedPos: SIMD3(+0.34, -0.86, 0), explodedEuler: SIMD3(0, 0, -0.08)),
            SubPartMotion(node: satBus, assembledPos: SIMD3(0, -0.15, 0), explodedPos: SIMD3(0, -0.08, 0.08), assembledScale: 0.78, explodedScale: 1.0)
        ]
        let fairRig = RocketPartRig(
            id: "f9-fair", label: label("f9-fair", in: hotspots), rootNode: fairRoot,
            assembledPos: SIMD3(0, 3.44, 0),
            explodedPos: SIMD3(colX[0], rowY[0], 0.1),
            explodedEuler: SIMD3(0.10, -0.22, 0),
            explodedScale: 1.18,
            isolatedScale: 1.90,
            arcOffset: SIMD3(-0.7, 0.7, 0.5),
            labelOffsetY: -1.08,
            calloutAnchorOffset: SIMD3(-fairingR, 0.05, 0.0),
            calloutSide: .left,
            focusDistance: 6.2,
            subParts: fairSub
        )

        // 2. Upper Stage & MVac
        let s2Root = SCNNode()
        let s2Tank = makeRingedBarrelNode(radius: coreR, height: 1.32, rings: 2, material: mats.falconWhiteClean)
        s2Tank.position = SCNVector3(0, 0.22, 0)
        let mvac = makeEngineBellNode(throatR: 0.06, exitR: 0.20, height: 0.56, outerMat: mats.niobiumVac, innerMat: mats.raptorInner)
        mvac.position = SCNVector3(0, -0.68, 0)
        s2Root.addChildNode(s2Tank); s2Root.addChildNode(mvac)

        let s2Rig = RocketPartRig(
            id: "f9-s2", label: label("f9-s2", in: hotspots), rootNode: s2Root,
            assembledPos: SIMD3(0, 1.70, 0),
            explodedPos: SIMD3(colX[1], rowY[0], 0.06),
            explodedEuler: SIMD3(0.12, 0.16, 0),
            explodedScale: 1.06,
            isolatedScale: 1.85,
            arcOffset: SIMD3(0, 0.5, 0.7),
            labelOffsetY: -1.14,
            calloutAnchorOffset: SIMD3(coreR, 0.20, 0.0),
            calloutSide: .right,
            focusDistance: 5.8
        )

        // 3. Interstage & 4 Titanium Grid Fins (+ pneumatic pusher rod ring inside)
        let interRoot = SCNNode()
        let interCyl = SCNNode(geometry: SCNTube(innerRadius: CGFloat(coreR * 0.90), outerRadius: CGFloat(coreR * 1.01), height: 0.76))
        interCyl.geometry?.materials = [mats.carbonComposite, mats.carbonInterior, mats.stainlessBrushedDark, mats.stainlessBrushedDark]
        interRoot.addChildNode(interCyl)
        let pusher = SCNNode(geometry: SCNCylinder(radius: 0.032, height: 0.24))
        pusher.geometry?.materials = [mats.stainlessBrushedDark]
        pusher.position = SCNVector3(0, 0.24, 0)
        interRoot.addChildNode(pusher)
        var interSub: [SubPartMotion] = []
        let angles: [Float] = [0, Float.pi * 0.5, Float.pi, Float.pi * 1.5]
        for i in 0..<4 {
            let a = angles[i] + Float.pi * 0.25
            let fin = makeGridFinNode(width: 0.30, height: 0.24, depth: 0.045, cellsX: 5, cellsY: 5, material: mats.titaniumGrid)
            interRoot.addChildNode(fin)
            interSub.append(SubPartMotion(
                node: fin,
                assembledPos: SIMD3(cos(a) * (coreR + 0.04), -0.18, sin(a) * (coreR + 0.04)),
                assembledEuler: SIMD3(0, -a + Float.pi * 0.5, -Float.pi * 0.5),
                explodedPos: SIMD3(cos(a) * (coreR + 0.34), 0.14, sin(a) * (coreR + 0.34)),
                explodedEuler: SIMD3(Float.pi * 0.45, -a + Float.pi * 0.5, -Float.pi * 0.5),
                assembledScale: 1.0,
                explodedScale: 1.35
            ))
        }
        let interRig = RocketPartRig(
            id: "f9-fins", label: label("f9-fins", in: hotspots), rootNode: interRoot,
            assembledPos: SIMD3(0, 0.88, 0),
            explodedPos: SIMD3(colX[2], rowY[0], 0.14),
            explodedEuler: SIMD3(0.26, -0.25, 0),
            explodedScale: 1.48,
            isolatedScale: 2.38,
            arcOffset: SIMD3(0.8, 0.3, 0.8),
            labelOffsetY: -0.78,
            calloutAnchorOffset: SIMD3(-coreR, 0.0, 0.0),
            calloutSide: .left,
            focusDistance: 4.8,
            subParts: interSub
        )

        // 4. Booster Core Tanks (2 white Al-Li sections: clean upper + soot-weathered aft)
        let bTankRoot = SCNNode()
        let segTop = makeRingedBarrelNode(radius: coreR, height: 2.25, rings: 3, material: mats.falconWhiteClean)
        let segBot = makeRingedBarrelNode(radius: coreR, height: 2.25, rings: 3, material: mats.falconWhite)
        bTankRoot.addChildNode(segTop); bTankRoot.addChildNode(segBot)
        let bTankSub: [SubPartMotion] = [
            SubPartMotion(node: segTop, assembledPos: SIMD3(0, 1.125, 0), explodedPos: SIMD3(-0.36, 0, 0)),
            SubPartMotion(node: segBot, assembledPos: SIMD3(0, -1.125, 0), explodedPos: SIMD3(0.36, 0, 0))
        ]
        let bTankRig = RocketPartRig(
            id: "f9-s1", label: label("f9-s1", in: hotspots), rootNode: bTankRoot,
            assembledPos: SIMD3(0, -1.75, 0),
            explodedPos: SIMD3(colX[0], rowY[1], 0),
            explodedEuler: SIMD3(0.06, 0.22, 0),
            explodedScale: 0.90,
            isolatedScale: 1.45,
            arcOffset: SIMD3(-0.8, -0.4, 0.4),
            labelOffsetY: -1.32,
            calloutAnchorOffset: SIMD3(coreR, 0.15, 0.0),
            calloutSide: .right,
            focusDistance: 9.2,
            subParts: bTankSub
        )

        // 5. 4 Carbon-Fiber Landing Legs (stowed flush when assembled -> swing radially outward when exploded)
        let legsRoot = SCNNode()
        var legsSub: [SubPartMotion] = []
        for i in 0..<4 {
            let a = Float(i) * (Float.pi * 0.5) + Float.pi * 0.25
            let leg = makeLandingLegNode(length: 1.18, width: 0.13)
            legsRoot.addChildNode(leg)
            legsSub.append(SubPartMotion(
                node: leg,
                assembledPos: SIMD3(cos(a) * (coreR + 0.03), 0, sin(a) * (coreR + 0.03)),
                assembledEuler: SIMD3(-0.04, -a + Float.pi * 0.5, 0),
                explodedPos: SIMD3(cos(a) * 0.62, -0.10, sin(a) * 0.62),
                explodedEuler: SIMD3(-0.68, -a + Float.pi * 0.5, 0)
            ))
        }
        let legsRig = RocketPartRig(
            id: "f9-legs", label: label("f9-legs", in: hotspots), rootNode: legsRoot,
            assembledPos: SIMD3(0, -3.41, 0),
            explodedPos: SIMD3(colX[1], rowY[1], 0.12),
            explodedEuler: SIMD3(0.24, 0.24, 0),
            explodedScale: 1.05,
            isolatedScale: 1.75,
            arcOffset: SIMD3(0, -0.6, 0.7),
            labelOffsetY: -1.05,
            calloutAnchorOffset: SIMD3(-(coreR + 0.08), -0.05, 0.0),
            calloutSide: .left,
            focusDistance: 5.4,
            subParts: legsSub
        )

        // 6. 9× Merlin 1D Octaweb (flush with Stage 1 bottom at -4.00)
        let octRoot = makeOctaweb9Node(radius: coreR * 1.02)
        let octRig = RocketPartRig(
            id: "f9-eng", label: label("f9-eng", in: hotspots), rootNode: octRoot,
            assembledPos: SIMD3(0, -4.11, 0),
            explodedPos: SIMD3(colX[2], rowY[1], 0.18),
            explodedEuler: SIMD3(-1.38, 0, 0),
            explodedScale: 2.75,
            isolatedScale: 4.10,
            isolatedEuler: SIMD3(-1.16, 0.22, 0),
            arcOffset: SIMD3(0.9, -0.8, 0.9),
            labelOffsetY: -0.44,
            calloutAnchorOffset: SIMD3(coreR * 0.9, 0.0, 0.0),
            calloutSide: .right,
            focusDistance: 4.2
        )

        return [fairRig, s2Rig, interRig, bTankRig, legsRig, octRig]
    }

    // MARK: - 4. Falcon Heavy (6 Modular 3D Subassemblies)

    private static func buildFalconHeavyParts(hotspots: [SpaceXStageHotspot]) -> [RocketPartRig] {
        let mats = SpaceXMaterialLibrary.shared

        let coreR: Float = 0.24
        let fairingR: Float = 0.34
        let sideOffset: Float = 0.57
        let colX: [Float] = [-3.25, 0.0, 3.25]
        let rowY: [Float] = [1.85, -1.80]

        // 1. Payload Fairing (split clamshell + deep-space satellite payload inside)
        let fairRoot = SCNNode()
        let lh = SCNNode(geometry: makeFairingHalfGeometry(coreR: coreR, maxR: fairingR, height: 1.66, startAngle: Float.pi * 0.5, endAngle: Float.pi * 1.5, material: mats.fairingWhite))
        let rh = SCNNode(geometry: makeFairingHalfGeometry(coreR: coreR, maxR: fairingR, height: 1.66, startAngle: -Float.pi * 0.5, endAngle: Float.pi * 0.5, material: mats.fairingWhite))
        let fhSat = makeSatellitePayloadNode(scale: 0.94)
        let baseCollar = SCNNode(geometry: makeRingGeometry(radius: coreR * 1.03, tube: 0.012, material: mats.carbonComposite))
        baseCollar.position = SCNVector3(0, -0.82, 0)
        fairRoot.addChildNode(lh); fairRoot.addChildNode(rh); fairRoot.addChildNode(fhSat); fairRoot.addChildNode(baseCollar)
        let fairSub: [SubPartMotion] = [
            SubPartMotion(node: lh, assembledPos: SIMD3(0, -0.83, 0), explodedPos: SIMD3(-0.34, -0.83, 0), explodedEuler: SIMD3(0, 0, 0.08)),
            SubPartMotion(node: rh, assembledPos: SIMD3(0, -0.83, 0), explodedPos: SIMD3(+0.34, -0.83, 0), explodedEuler: SIMD3(0, 0, -0.08)),
            SubPartMotion(node: fhSat, assembledPos: SIMD3(0, -0.16, 0), explodedPos: SIMD3(0, -0.08, 0.06), assembledScale: 0.78, explodedScale: 1.0)
        ]
        let fairRig = RocketPartRig(
            id: "fh-fair", label: label("fh-fair", in: hotspots), rootNode: fairRoot,
            assembledPos: SIMD3(0, 3.24, 0),
            explodedPos: SIMD3(colX[0], rowY[0], 0.1),
            explodedEuler: SIMD3(0.08, -0.22, 0),
            explodedScale: 1.15,
            isolatedScale: 1.85,
            arcOffset: SIMD3(-0.7, 0.7, 0.5),
            labelOffsetY: -1.06,
            calloutAnchorOffset: SIMD3(-fairingR, 0.05, 0.0),
            calloutSide: .left,
            focusDistance: 6.2,
            subParts: fairSub
        )

        // 2. Upper Stage & MVac (with Falcon Heavy dark gray thermal coast-band coating!)
        let s2Root = SCNNode()
        let s2Tank = makeRingedBarrelNode(radius: coreR, height: 1.28, rings: 2, material: mats.falconWhiteClean)
        s2Tank.position = SCNVector3(0, 0.22, 0)
        let coastBand = SCNNode(geometry: SCNCylinder(radius: CGFloat(coreR * 1.006), height: 0.76))
        coastBand.geometry?.materials = [mats.falconCoastBand]
        coastBand.position = SCNVector3(0, -0.02, 0)
        let mvac = makeEngineBellNode(throatR: 0.058, exitR: 0.19, height: 0.54, outerMat: mats.niobiumVac, innerMat: mats.raptorInner)
        mvac.position = SCNVector3(0, -0.66, 0)
        s2Root.addChildNode(s2Tank); s2Root.addChildNode(coastBand); s2Root.addChildNode(mvac)
        let s2Rig = RocketPartRig(
            id: "fh-s2", label: label("fh-s2", in: hotspots), rootNode: s2Root,
            assembledPos: SIMD3(0, 1.56, 0),
            explodedPos: SIMD3(colX[1], rowY[0], 0.06),
            explodedEuler: SIMD3(0.10, 0.16, 0),
            explodedScale: 1.06,
            isolatedScale: 1.80,
            arcOffset: SIMD3(0, 0.5, 0.7),
            labelOffsetY: -1.14,
            calloutAnchorOffset: SIMD3(coreR, 0.15, 0.0),
            calloutSide: .right,
            focusDistance: 5.8
        )

        // 3. Dual Side Boosters (complete left & right F9 boosters with aerodynamic nosecones & struts)
        let sideRoot = SCNNode()
        func makeSideBooster(dir: Float) -> SCNNode {
            let n = SCNNode()
            let tank = makeRingedBarrelNode(radius: coreR, height: 4.45, rings: 4, material: mats.falconWhite)
            let nose = SCNNode(geometry: makeOgiveGeometry(radius: coreR, height: 0.72, segments: 16, radialSegments: 28, material: mats.fairingWhite))
            nose.position = SCNVector3(0, 2.225, 0)
            let collar = SCNNode(geometry: SCNCylinder(radius: CGFloat(coreR * 1.02), height: 0.34))
            collar.geometry?.materials = [mats.carbonComposite]
            collar.position = SCNVector3(0, 2.02, 0)
            // Structural separation struts facing center core (forward + twin aft tie-downs)
            let strutTop = SCNNode(geometry: SCNBox(width: 0.14, height: 0.05, length: 0.05, chamferRadius: 0.01))
            strutTop.geometry?.materials = [mats.carbonComposite]
            strutTop.position = SCNVector3(-dir * (coreR + 0.06), 1.98, 0)
            let strutBotL = SCNNode(geometry: SCNBox(width: 0.14, height: 0.045, length: 0.04, chamferRadius: 0.01))
            strutBotL.geometry?.materials = [mats.carbonComposite]
            strutBotL.position = SCNVector3(-dir * (coreR + 0.06), -1.85, 0.06)
            let strutBotR = strutBotL.clone()
            strutBotR.position = SCNVector3(-dir * (coreR + 0.06), -1.85, -0.06)
            n.addChildNode(tank); n.addChildNode(nose); n.addChildNode(collar); n.addChildNode(strutTop); n.addChildNode(strutBotL); n.addChildNode(strutBotR)
            return n
        }
        let leftB = makeSideBooster(dir: -1)
        let rightB = makeSideBooster(dir: 1)
        sideRoot.addChildNode(leftB); sideRoot.addChildNode(rightB)
        let sideSub: [SubPartMotion] = [
            SubPartMotion(node: leftB, assembledPos: SIMD3(-sideOffset, 0, 0), explodedPos: SIMD3(-0.78, 0, 0), explodedEuler: SIMD3(0, 0, 0.04)),
            SubPartMotion(node: rightB, assembledPos: SIMD3(+sideOffset, 0, 0), explodedPos: SIMD3(+0.78, 0, 0), explodedEuler: SIMD3(0, 0, -0.04))
        ]
        let sideRig = RocketPartRig(
            id: "fh-side", label: label("fh-side", in: hotspots), rootNode: sideRoot,
            assembledPos: SIMD3(0, -1.78, 0),
            explodedPos: SIMD3(colX[2], rowY[0], 0.05),
            explodedEuler: SIMD3(0.06, -0.18, 0),
            explodedScale: 0.44,
            isolatedScale: 0.86,
            arcOffset: SIMD3(1.1, 0.3, 0.6),
            labelOffsetY: -2.42,
            calloutAnchorOffset: SIMD3(sideOffset + coreR, 0.35, 0.0),
            calloutSide: .right,
            focusDistance: 10.2,
            subParts: sideSub
        )

        // 4. Center Core (reinforced tank + hollow carbon composite interstage)
        let centerRoot = SCNNode()
        let cTank = makeRingedBarrelNode(radius: coreR, height: 4.45, rings: 4, material: mats.falconWhite)
        let cInter = SCNNode(geometry: SCNTube(innerRadius: CGFloat(coreR * 0.90), outerRadius: CGFloat(coreR * 1.01), height: 0.72))
        cInter.geometry?.materials = [mats.carbonComposite, mats.carbonInterior, mats.stainlessBrushedDark, mats.stainlessBrushedDark]
        cInter.position = SCNVector3(0, 2.58, 0)
        centerRoot.addChildNode(cTank); centerRoot.addChildNode(cInter)
        let centerRig = RocketPartRig(
            id: "fh-center", label: label("fh-center", in: hotspots), rootNode: centerRoot,
            assembledPos: SIMD3(0, -1.78, 0),
            explodedPos: SIMD3(colX[0], rowY[1], 0),
            explodedEuler: SIMD3(0.06, 0.22, 0),
            explodedScale: 0.46,
            isolatedScale: 0.88,
            arcOffset: SIMD3(-0.8, -0.3, 0.4),
            labelOffsetY: -2.42,
            calloutAnchorOffset: SIMD3(-coreR * 0.2, 0.65, coreR),
            calloutSide: .left,
            focusDistance: 9.8
        )

        // 5. Recovery Hardware: ALL 12 landing legs + 12 forged titanium grid fins mounted at 45° quadrants (zero collisions!)
        let recRoot = SCNNode()
        var recSub: [SubPartMotion] = []
        let coreOffsets: [Float] = [-sideOffset, 0, sideOffset]
        let diagAngles: [Float] = [Float.pi * 0.25, Float.pi * 0.75, Float.pi * 1.25, Float.pi * 1.75]
        for (cIdx, cx) in coreOffsets.enumerated() {
            let groupX = Float(cIdx - 1) * 0.95
            let finY: Float = (cIdx == 1) ? 3.72 : 3.04 // center interstage top vs side-booster black collar
            for (qIdx, a) in diagAngles.enumerated() {
                let leg = makeLandingLegNode(length: 1.08, width: 0.105)
                recRoot.addChildNode(leg)
                let exX = groupX + cos(a) * 0.30
                let exZ = sin(a) * 0.22
                recSub.append(SubPartMotion(
                    node: leg,
                    assembledPos: SIMD3(cx + cos(a) * (coreR + 0.025), -0.68, sin(a) * (coreR + 0.025)),
                    assembledEuler: SIMD3(-0.04, -a + Float.pi * 0.5, 0),
                    explodedPos: SIMD3(exX, -0.32, exZ),
                    explodedEuler: SIMD3(-0.62, -a + Float.pi * 0.5, 0)
                ))

                let fin = makeGridFinNode(width: 0.24, height: 0.20, depth: 0.038, cellsX: 5, cellsY: 5, material: mats.titaniumGrid)
                recRoot.addChildNode(fin)
                let fRow: Float = qIdx < 2 ? 0.66 : 0.34
                let fCol: Float = (qIdx % 2 == 0) ? -0.18 : 0.18
                recSub.append(SubPartMotion(
                    node: fin,
                    assembledPos: SIMD3(cx + cos(a) * (coreR + 0.035), finY, sin(a) * (coreR + 0.035)),
                    assembledEuler: SIMD3(0, -a + Float.pi * 0.5, -Float.pi * 0.5),
                    explodedPos: SIMD3(groupX + fCol, fRow, 0.06),
                    explodedEuler: SIMD3(0.28, -0.12, -Float.pi * 0.5),
                    assembledScale: 1.0,
                    explodedScale: 1.24
                ))
            }
        }
        let recRig = RocketPartRig(
            id: "fh-recovery", label: label("fh-recovery", in: hotspots), rootNode: recRoot,
            assembledPos: SIMD3(0, -2.78, 0),
            explodedPos: SIMD3(colX[1], rowY[1], 0.12),
            explodedEuler: SIMD3(0.16, 0.15, 0),
            explodedScale: 0.84,
            isolatedScale: 1.38,
            arcOffset: SIMD3(0, -0.6, 0.8),
            labelOffsetY: -1.10,
            calloutAnchorOffset: SIMD3(-(sideOffset + coreR + 0.05), -0.68, 0.0),
            calloutSide: .left,
            focusDistance: 6.2,
            subParts: recSub
        )

        // 6. 27× Merlin 1D (3 side-by-side 9-engine Octaweb clusters flush at -4.00)
        let engRoot = SCNNode()
        var engSub: [SubPartMotion] = []
        for (idx, cx) in coreOffsets.enumerated() {
            let oct = makeOctaweb9Node(radius: coreR * 0.98)
            engRoot.addChildNode(oct)
            engSub.append(SubPartMotion(
                node: oct,
                assembledPos: SIMD3(cx, 0, 0),
                explodedPos: SIMD3(Float(idx - 1) * 0.54, 0, 0)
            ))
        }
        let engRig = RocketPartRig(
            id: "fh-eng", label: label("fh-eng", in: hotspots), rootNode: engRoot,
            assembledPos: SIMD3(0, -4.11, 0),
            explodedPos: SIMD3(colX[2], rowY[1], 0.18),
            explodedEuler: SIMD3(-1.38, 0, 0),
            explodedScale: 1.42,
            isolatedScale: 2.35,
            isolatedEuler: SIMD3(-1.16, 0.20, 0),
            arcOffset: SIMD3(0.9, -0.8, 0.9),
            labelOffsetY: -0.78,
            calloutAnchorOffset: SIMD3(sideOffset + coreR * 0.6, 0.0, 0.0),
            calloutSide: .right,
            focusDistance: 4.8,
            subParts: engSub
        )

        return [fairRig, s2Rig, sideRig, centerRig, recRig, engRig]
    }

    // MARK: - 5. Dragon 2 (4 Modular 3D Subassemblies)

    private static func buildDragon2Parts(hotspots: [SpaceXStageHotspot]) -> [RocketPartRig] {
        let mats = SpaceXMaterialLibrary.shared

        let baseR: Float = 0.98
        let colX: [Float] = [-2.55, 2.55]
        let rowY: [Float] = [1.55, -1.55]

        // 1. Hinged Nosecone & IDSS Docking Ring (clean white fairing cap hiding gold ring until exploded!)
        let noseRoot = SCNNode()
        let cap = SCNNode(geometry: makeOgiveGeometry(radius: 0.448, height: 0.56, segments: 16, radialSegments: 36, material: mats.fairingWhite))
        let sealRing = SCNNode(geometry: makeRingGeometry(radius: 0.446, tube: 0.018, material: mats.carbonComposite))
        sealRing.position = SCNVector3(0, 0.005, 0)
        let dockGroup = SCNNode()
        let dockRing = SCNNode(geometry: makeRingGeometry(radius: 0.31, tube: 0.042, material: mats.dockingAccent))
        let dockCollar = SCNNode(geometry: SCNCylinder(radius: 0.30, height: 0.14))
        dockCollar.geometry?.materials = [mats.stainlessBrushedDark]
        dockCollar.position = SCNVector3(0, -0.07, 0)
        dockGroup.addChildNode(dockRing); dockGroup.addChildNode(dockCollar)
        for pIdx in 0..<3 {
            let pa = Float(pIdx) * (Float.pi * 2 / 3)
            let petal = SCNNode(geometry: SCNBox(width: 0.10, height: 0.07, length: 0.025, chamferRadius: 0.008))
            petal.geometry?.materials = [mats.titaniumGrid]
            petal.position = SCNVector3(cos(pa) * 0.27, 0.06, sin(pa) * 0.27)
            petal.eulerAngles = SCNVector3(-0.42, -pa + Float.pi * 0.5, 0)
            dockGroup.addChildNode(petal)
        }
        noseRoot.addChildNode(cap); noseRoot.addChildNode(sealRing); noseRoot.addChildNode(dockGroup)
        let noseSub: [SubPartMotion] = [
            SubPartMotion(node: cap, assembledPos: SIMD3(0, 0.0, 0), explodedPos: SIMD3(-0.34, 0.34, 0), explodedEuler: SIMD3(0, 0, 0.95)),
            SubPartMotion(node: sealRing, assembledPos: SIMD3(0, 0.005, 0), explodedPos: SIMD3(0.06, -0.04, 0)),
            SubPartMotion(node: dockGroup, assembledPos: SIMD3(0, -0.10, 0), explodedPos: SIMD3(0.06, -0.14, 0), assembledScale: 0.88, explodedScale: 1.0)
        ]
        let noseRig = RocketPartRig(
            id: "d2-nose", label: label("d2-nose", in: hotspots), rootNode: noseRoot,
            assembledPos: SIMD3(0, 1.99, 0),
            explodedPos: SIMD3(colX[0], rowY[0], 0.15),
            explodedEuler: SIMD3(0.28, -0.22, 0),
            explodedScale: 1.42,
            isolatedScale: 2.25,
            arcOffset: SIMD3(-0.6, 0.6, 0.5),
            labelOffsetY: -0.78,
            calloutAnchorOffset: SIMD3(-0.28, 0.18, 0.0),
            calloutSide: .left,
            focusDistance: 4.8,
            subParts: noseSub
        )

        // 2. Pressurized Crew Capsule + PICA-X Heat Shield + Framed Crew Windows (flush onto trunk y = 0.0!)
        let capRoot = SCNNode()
        let hull = SCNNode(geometry: makeDragonCapsuleGeometry(bottomR: baseR, topR: 0.44, height: 1.98, material: mats.dragonHull))
        hull.position = SCNVector3(0, -0.99, 0)
        // PICA-X charcoal ablative heat shield collar (meets trunk seamlessly at y = 0.0)
        let pica = SCNNode(geometry: SCNCylinder(radius: CGFloat(baseR * 1.006), height: 0.16))
        pica.geometry?.materials = [mats.heatShieldTiles]
        pica.position = SCNVector3(0, -0.96, 0)
        // Crew windows with metallic chamfered bezels seated cleanly on the taper
        for a in [-0.36, 0.36] as [Float] {
            let bezel = SCNNode(geometry: SCNBox(width: 0.23, height: 0.16, length: 0.05, chamferRadius: 0.032))
            bezel.geometry?.materials = [mats.stainlessBrushedDark]
            let glass = SCNNode(geometry: SCNBox(width: 0.175, height: 0.108, length: 0.062, chamferRadius: 0.02))
            glass.geometry?.materials = [mats.cabinWindow]
            bezel.addChildNode(glass)
            bezel.position = SCNVector3(sin(a) * 0.74, 0.18, cos(a) * 0.74)
            bezel.eulerAngles = SCNVector3(-0.28, a, 0)
            capRoot.addChildNode(bezel)
        }
        capRoot.addChildNode(hull); capRoot.addChildNode(pica)
        let capRig = RocketPartRig(
            id: "d2-cap", label: label("d2-cap", in: hotspots), rootNode: capRoot,
            assembledPos: SIMD3(0, 1.00, 0),
            explodedPos: SIMD3(colX[1], rowY[0], 0.08),
            explodedEuler: SIMD3(0.14, -0.24, 0),
            explodedScale: 0.88,
            isolatedScale: 1.48,
            arcOffset: SIMD3(0.7, 0.4, 0.6),
            labelOffsetY: -1.16,
            calloutAnchorOffset: SIMD3(0.68, 0.20, 0.22),
            calloutSide: .right,
            focusDistance: 5.6
        )

        // 3. SuperDraco Launch Escape Pods (4 sculpted aerodynamic nacelles angled flush along capsule taper!)
        let sdRoot = SCNNode()
        var sdSub: [SubPartMotion] = []
        for i in 0..<4 {
            let a = Float(i) * (Float.pi * 0.5) + Float.pi * 0.25
            let pod = makeDragonSuperDracoPodNode()
            sdRoot.addChildNode(pod)
            sdSub.append(SubPartMotion(
                node: pod,
                assembledPos: SIMD3(cos(a) * (baseR * 0.87), 0, sin(a) * (baseR * 0.87)),
                assembledEuler: SIMD3(-0.25, -a + Float.pi * 0.5, 0),
                explodedPos: SIMD3(cos(a) * 0.92, 0, sin(a) * 0.92),
                explodedEuler: SIMD3(-0.18, -a + Float.pi * 0.5, 0)
            ))
        }
        let sdRig = RocketPartRig(
            id: "d2-sd", label: label("d2-sd", in: hotspots), rootNode: sdRoot,
            assembledPos: SIMD3(0, 0.66, 0),
            explodedPos: SIMD3(colX[0], rowY[1], 0.14),
            explodedEuler: SIMD3(0.28, 0.28, 0),
            explodedScale: 0.96,
            isolatedScale: 1.56,
            arcOffset: SIMD3(-0.7, -0.5, 0.7),
            labelOffsetY: -0.96,
            calloutAnchorOffset: SIMD3(-0.74, -0.05, 0.60),
            calloutSide: .left,
            focusDistance: 5.2,
            subParts: sdSub
        )

        // 4. Hollow Service Trunk: navy photovoltaic solar arrays + satin gray radiators + dark carbon bay + 4 aero fins
        let trunkRoot = SCNNode()
        let innerTube = SCNNode(geometry: SCNTube(innerRadius: CGFloat(baseR * 0.945), outerRadius: CGFloat(baseR * 0.992), height: 1.92))
        innerTube.geometry?.materials = [mats.carbonInterior, mats.carbonInterior, mats.stainlessBrushedDark, mats.stainlessBrushedDark]
        let solarHalf = SCNNode(geometry: makeCurvedShellGeometry(radius: baseR, height: 1.90, startAngle: 0.0, endAngle: Float.pi, radialSegments: 24, material: mats.solarPanel))
        let radHalf = SCNNode(geometry: makeCurvedShellGeometry(radius: baseR, height: 1.90, startAngle: Float.pi, endAngle: Float.pi * 2.0, radialSegments: 24, material: mats.thermalRadiator))
        let bayFloor = SCNNode(geometry: SCNCylinder(radius: CGFloat(baseR * 0.94), height: 0.06))
        bayFloor.geometry?.materials = [mats.carbonInterior]
        bayFloor.position = SCNVector3(0, -0.62, 0)
        let topCollar = SCNNode(geometry: makeRingGeometry(radius: baseR * 1.004, tube: 0.028, material: mats.stainlessBrushedDark))
        topCollar.position = SCNVector3(0, 0.94, 0)
        let botCollar = topCollar.clone()
        botCollar.position = SCNVector3(0, -0.94, 0)
        trunkRoot.addChildNode(innerTube); trunkRoot.addChildNode(solarHalf); trunkRoot.addChildNode(radHalf)
        trunkRoot.addChildNode(bayFloor); trunkRoot.addChildNode(topCollar); trunkRoot.addChildNode(botCollar)
        for i in 0..<4 {
            let a = Float(i) * (Float.pi * 0.5)
            let fin = SCNNode(geometry: SCNBox(width: 0.036, height: 1.70, length: 0.22, chamferRadius: 0.01))
            fin.geometry?.materials = [mats.thermalRadiator]
            fin.position = SCNVector3(cos(a) * (baseR + 0.095), 0, sin(a) * (baseR + 0.095))
            fin.eulerAngles = SCNVector3(0, -a + Float.pi * 0.5, 0)
            trunkRoot.addChildNode(fin)
        }
        let trunkRig = RocketPartRig(
            id: "d2-trunk", label: label("d2-trunk", in: hotspots), rootNode: trunkRoot,
            assembledPos: SIMD3(0, -0.96, 0),
            explodedPos: SIMD3(colX[1], rowY[1], 0.08),
            explodedEuler: SIMD3(0.16, 0.52, 0),
            explodedScale: 0.84,
            isolatedScale: 1.40,
            arcOffset: SIMD3(0.7, -0.6, 0.5),
            labelOffsetY: -1.16,
            calloutAnchorOffset: SIMD3(baseR + 0.12, -0.05, 0.0),
            calloutSide: .right,
            focusDistance: 5.8
        )

        return [noseRig, capRig, sdRig, trunkRig]
    }

    // MARK: - 6. Falcon 1 (4 Modular 3D Subassemblies)

    private static func buildFalcon1Parts(hotspots: [SpaceXStageHotspot]) -> [RocketPartRig] {
        let mats = SpaceXMaterialLibrary.shared

        let coreR: Float = 0.26
        let colX: [Float] = [-2.55, 2.55]
        let rowY: [Float] = [1.55, -1.55]

        // 1. Payload Fairing (authentic tapered 1.5 m clamshell relative to 1.67 m core!)
        let fairRoot = SCNNode()
        let lh = SCNNode(geometry: makeFairingHalfGeometry(coreR: coreR, maxR: coreR * 0.90, height: 1.45, startAngle: Float.pi * 0.5, endAngle: Float.pi * 1.5, material: mats.fairingWhite))
        let rh = SCNNode(geometry: makeFairingHalfGeometry(coreR: coreR, maxR: coreR * 0.90, height: 1.45, startAngle: -Float.pi * 0.5, endAngle: Float.pi * 0.5, material: mats.fairingWhite))
        fairRoot.addChildNode(lh); fairRoot.addChildNode(rh)
        let fairSub: [SubPartMotion] = [
            SubPartMotion(node: lh, assembledPos: SIMD3(0, -0.725, 0), explodedPos: SIMD3(-0.28, -0.725, 0), explodedEuler: SIMD3(0, 0, 0.08)),
            SubPartMotion(node: rh, assembledPos: SIMD3(0, -0.725, 0), explodedPos: SIMD3(+0.28, -0.725, 0), explodedEuler: SIMD3(0, 0, -0.08))
        ]
        let fairRig = RocketPartRig(
            id: "f1-fairing", label: label("f1-fairing", in: hotspots), rootNode: fairRoot,
            assembledPos: SIMD3(0, 3.165, 0),
            explodedPos: SIMD3(colX[0], rowY[0], 0.1),
            explodedEuler: SIMD3(0.10, -0.22, 0),
            explodedScale: 1.25,
            isolatedScale: 2.0,
            arcOffset: SIMD3(-0.6, 0.6, 0.4),
            labelOffsetY: -0.98,
            calloutAnchorOffset: SIMD3(-coreR * 0.9, 0.05, 0.0),
            calloutSide: .left,
            focusDistance: 5.2,
            subParts: fairSub
        )

        // 2. Stage 2 & Kestrel Engine (Al 2014 tank + niobium nozzle tucked into interstage)
        let s2Root = SCNNode()
        let s2Tank = makeRingedBarrelNode(radius: coreR, height: 1.28, rings: 2, material: mats.stainlessSteel)
        s2Tank.position = SCNVector3(0, 0.20, 0)
        let kestrel = makeEngineBellNode(throatR: 0.045, exitR: 0.145, height: 0.44, outerMat: mats.niobiumVac, innerMat: mats.raptorInner)
        kestrel.position = SCNVector3(0, -0.58, 0)
        s2Root.addChildNode(s2Tank); s2Root.addChildNode(kestrel)
        let s2Rig = RocketPartRig(
            id: "f1-s2", label: label("f1-s2", in: hotspots), rootNode: s2Root,
            assembledPos: SIMD3(0, 1.60, 0),
            explodedPos: SIMD3(colX[1], rowY[0], 0.08),
            explodedEuler: SIMD3(0.12, 0.22, 0),
            explodedScale: 1.08,
            isolatedScale: 1.75,
            arcOffset: SIMD3(0.7, 0.4, 0.6),
            labelOffsetY: -1.10,
            calloutAnchorOffset: SIMD3(coreR, 0.18, 0.0),
            calloutSide: .right,
            focusDistance: 5.2
        )

        // 3. Stage 1 Al 2219 Tank + Black Interstage Collar
        let s1Root = SCNNode()
        let s1Tank = makeRingedBarrelNode(radius: coreR, height: 3.70, rings: 4, material: mats.falconWhite)
        let inter = SCNNode(geometry: SCNCylinder(radius: CGFloat(coreR * 1.015), height: 0.56))
        inter.geometry?.materials = [mats.carbonComposite]
        inter.position = SCNVector3(0, 2.08, 0)
        s1Root.addChildNode(s1Tank); s1Root.addChildNode(inter)
        let s1Rig = RocketPartRig(
            id: "f1-s1", label: label("f1-s1", in: hotspots), rootNode: s1Root,
            assembledPos: SIMD3(0, -1.25, 0),
            explodedPos: SIMD3(colX[0], rowY[1], 0),
            explodedEuler: SIMD3(0.06, 0.24, 0),
            explodedScale: 0.55,
            isolatedScale: 1.02,
            arcOffset: SIMD3(-0.7, -0.5, 0.4),
            labelOffsetY: -2.05,
            calloutAnchorOffset: SIMD3(-coreR, 0.0, 0.0),
            calloutSide: .left,
            focusDistance: 7.8
        )

        // 4. Merlin 1C Engine + Turbopump Roll-Control Exhaust Pipe (flush at -3.10)
        let engRoot = SCNNode()
        let bell = makeEngineBellNode(throatR: 0.065, exitR: 0.175, height: 0.54, outerMat: mats.raptorBell, innerMat: mats.raptorInner)
        let exhaust = SCNNode(geometry: SCNCylinder(radius: 0.032, height: 0.42))
        exhaust.geometry?.materials = [mats.stainlessBrushedDark]
        exhaust.position = SCNVector3(0.15, 0.06, 0)
        exhaust.eulerAngles = SCNVector3(0, 0, -0.14)
        let skirt = SCNNode(geometry: SCNCylinder(radius: CGFloat(coreR * 0.96), height: 0.16))
        skirt.geometry?.materials = [mats.carbonComposite]
        skirt.position = SCNVector3(0, 0.30, 0)
        engRoot.addChildNode(bell); engRoot.addChildNode(exhaust); engRoot.addChildNode(skirt)
        let engRig = RocketPartRig(
            id: "f1-eng", label: label("f1-eng", in: hotspots), rootNode: engRoot,
            assembledPos: SIMD3(0, -3.47, 0),
            explodedPos: SIMD3(colX[1], rowY[1], 0.16),
            explodedEuler: SIMD3(0.32, -0.35, 0),
            explodedScale: 2.25,
            isolatedScale: 3.45,
            arcOffset: SIMD3(0.7, -0.6, 0.8),
            labelOffsetY: -0.52,
            calloutAnchorOffset: SIMD3(0.18, 0.0, 0.0),
            calloutSide: .right,
            focusDistance: 4.0
        )

        return [fairRig, s2Rig, s1Rig, engRig]
    }

    // MARK: - Procedural 3D Aerospace Geometry Primitives

    /// Custom right-handed lathe mesh generator with smooth analytic normals & UVs.
    static func makeLatheGeometry(
        profile: [(r: Float, y: Float)],
        startAngle: Float = 0,
        endAngle: Float = Float.pi * 2,
        radialSegments: Int = 36,
        material: SCNMaterial
    ) -> SCNGeometry {
        let rows = profile.count
        guard rows >= 2, radialSegments >= 1 else {
            let empty = SCNGeometry()
            empty.materials = [material]
            return empty
        }
        // Reverse descending profiles so normals point outward and UV V stays in [0, 1].
        let ordered = (profile[rows - 1].y >= profile[0].y) ? profile : Array(profile.reversed())
        let cols = radialSegments + 1
        var vertices: [SCNVector3] = []
        var normals: [SCNVector3] = []
        var uvs: [CGPoint] = []
        vertices.reserveCapacity(rows * cols)
        normals.reserveCapacity(rows * cols)
        uvs.reserveCapacity(rows * cols)

        let y0 = ordered[0].y
        let totalH = max(0.001, abs(ordered[rows - 1].y - y0))

        for i in 0..<rows {
            let p = ordered[i]
            let prev = ordered[max(0, i - 1)]
            let next = ordered[min(rows - 1, i + 1)]
            let dr = next.r - prev.r
            let dy = next.y - prev.y
            let v = CGFloat((p.y - y0) / totalH)

            for j in 0..<cols {
                let u = Float(j) / Float(radialSegments)
                let theta = startAngle + (endAngle - startAngle) * u
                let ct = cos(theta)
                let st = sin(theta)

                vertices.append(SCNVector3(p.r * ct, p.y, p.r * st))
                var n = SIMD3<Float>(dy * ct, -dr, dy * st)
                let len = simd_length(n)
                n = len > 1e-5 ? n / len : SIMD3(0, 1, 0)
                normals.append(SCNVector3(n.x, n.y, n.z))
                uvs.append(CGPoint(x: CGFloat(u), y: v))
            }
        }

        var indices: [UInt32] = []
        indices.reserveCapacity((rows - 1) * radialSegments * 6)
        for i in 0..<(rows - 1) {
            for j in 0..<radialSegments {
                let v00 = UInt32(i * cols + j)
                let v10 = UInt32((i + 1) * cols + j)
                let v01 = UInt32(i * cols + j + 1)
                let v11 = UInt32((i + 1) * cols + j + 1)
                indices.append(contentsOf: [v00, v10, v01, v10, v11, v01])
            }
        }

        let geom = SCNGeometry(
            sources: [
                SCNGeometrySource(vertices: vertices),
                SCNGeometrySource(normals: normals),
                SCNGeometrySource(textureCoordinates: uvs)
            ],
            elements: [SCNGeometryElement(indices: indices, primitiveType: .triangles)]
        )
        geom.materials = [material]
        return geom
    }

    static func makeOgiveGeometry(radius: Float, height: Float, segments: Int, radialSegments: Int, material: SCNMaterial) -> SCNGeometry {
        makeOgiveShellGeometry(radius: radius, height: height, startAngle: 0, endAngle: Float.pi * 2, segments: segments, radialSegments: radialSegments, material: material)
    }

    static func makeOgiveShellGeometry(radius: Float, height: Float, startAngle: Float, endAngle: Float, segments: Int, radialSegments: Int, material: SCNMaterial) -> SCNGeometry {
        var profile: [(Float, Float)] = []
        for i in 0...segments {
            let t = Float(i) / Float(segments) // 0 = base, 1 = tip
            let y = t * height
            let r = max(0.004, radius * pow(max(0, 1 - pow(t, 1.85)), 0.52))
            profile.append((r, y))
        }
        return makeLatheGeometry(profile: profile, startAngle: startAngle, endAngle: endAngle, radialSegments: radialSegments, material: material)
    }

    /// Gold-foil satellite bus with folded solar wings and dish revealed inside Falcon 9/Heavy fairings.
    private static func makeSatellitePayloadNode(scale: Float) -> SCNNode {
        let mats = SpaceXMaterialLibrary.shared
        let root = SCNNode()
        let bus = SCNNode(geometry: SCNBox(width: 0.22, height: 0.36, length: 0.22, chamferRadius: 0.02))
        bus.geometry?.materials = [mats.goldFoil]
        let adapter = SCNNode(geometry: SCNCone(topRadius: 0.11, bottomRadius: 0.16, height: 0.10))
        adapter.geometry?.materials = [mats.carbonComposite]
        adapter.position = SCNVector3(0, -0.23, 0)
        let dish = SCNNode(geometry: SCNCylinder(radius: 0.11, height: 0.025))
        dish.geometry?.materials = [mats.fairingWhite]
        dish.position = SCNVector3(0, 0.22, 0.04)
        dish.eulerAngles = SCNVector3(0.45, 0, 0)
        for s in [-1.0, 1.0] as [Float] {
            let wing = SCNNode(geometry: SCNBox(width: 0.02, height: 0.30, length: 0.16, chamferRadius: 0.005))
            wing.geometry?.materials = [mats.solarPanel]
            wing.position = SCNVector3(s * 0.13, 0, 0)
            root.addChildNode(wing)
        }
        root.addChildNode(bus); root.addChildNode(adapter); root.addChildNode(dish)
        root.scale = SCNVector3(scale, scale, scale)
        return root
    }

    /// Sculpted tapered aerodynamic SuperDraco launch-escape nacelle housing twin recessed Inconel nozzles.
    private static func makeDragonSuperDracoPodNode() -> SCNNode {
        let mats = SpaceXMaterialLibrary.shared
        let root = SCNNode()
        // Tapered teardrop fairing matching Crew Dragon's outer mold line
        let path = NSBezierPath()
        path.move(to: CGPoint(x: -0.15, y: -0.34))
        path.line(to: CGPoint(x: 0.15, y: -0.34))
        path.curve(to: CGPoint(x: 0.09, y: 0.28), controlPoint1: CGPoint(x: 0.16, y: -0.02), controlPoint2: CGPoint(x: 0.12, y: 0.18))
        path.curve(to: CGPoint(x: -0.09, y: 0.28), controlPoint1: CGPoint(x: 0.05, y: 0.38), controlPoint2: CGPoint(x: -0.05, y: 0.38))
        path.curve(to: CGPoint(x: -0.15, y: -0.34), controlPoint1: CGPoint(x: -0.12, y: 0.18), controlPoint2: CGPoint(x: -0.16, y: -0.02))
        path.close()
        let shell = SCNShape(path: path, extrusionDepth: 0.16)
        shell.chamferRadius = 0.05
        shell.materials = [mats.dragonHull, mats.carbonComposite, mats.dragonHull]
        let shellNode = SCNNode(geometry: shell)
        shellNode.position = SCNVector3(0, 0, 0.02)
        // Dark carbon aft nozzle shroud collar
        let shroud = SCNNode(geometry: SCNBox(width: 0.27, height: 0.14, length: 0.18, chamferRadius: 0.04))
        shroud.geometry?.materials = [mats.carbonComposite]
        shroud.position = SCNVector3(0, -0.30, 0.04)
        root.addChildNode(shellNode); root.addChildNode(shroud)
        for s in [-0.072, 0.072] as [Float] {
            let noz = makeEngineBellNode(throatR: 0.024, exitR: 0.052, height: 0.17, outerMat: mats.raptorBell, innerMat: mats.raptorInner)
            noz.position = SCNVector3(s, -0.37, 0.04)
            noz.eulerAngles = SCNVector3(0.24, 0, 0)
            root.addChildNode(noz)
        }
        return root
    }

    static func makeFairingHalfGeometry(
        coreR: Float,
        maxR: Float,
        height: Float,
        startAngle: Float,
        endAngle: Float,
        material: SCNMaterial
    ) -> SCNGeometry {
        var profile: [(Float, Float)] = []
        let steps = 20
        for i in 0...steps {
            let t = Float(i) / Float(steps)
            let y = t * height
            let r: Float
            if t < 0.16 {
                // Boat-tail flare from Stage 2 core diameter up to 5.2 m fairing diameter
                let f = t / 0.16
                r = coreR + (maxR - coreR) * (f * f * (3 - 2 * f))
            } else if t < 0.48 {
                r = maxR
            } else {
                let u = (t - 0.48) / 0.52
                r = max(0.006, maxR * pow(max(0, 1 - pow(u, 1.75)), 0.54))
            }
            profile.append((r, y))
        }
        return makeLatheGeometry(profile: profile, startAngle: startAngle, endAngle: endAngle, radialSegments: 22, material: material)
    }

    private static func makeDragonCapsuleGeometry(bottomR: Float, topR: Float, height: Float, material: SCNMaterial) -> SCNGeometry {
        var profile: [(Float, Float)] = []
        let steps = 18
        for i in 0...steps {
            let t = Float(i) / Float(steps)
            let y = t * height
            // Signature SpaceX Dragon 2 rounded gumdrop taper
            let curve = pow(t, 1.18)
            let r = bottomR + (topR - bottomR) * curve + sin(t * Float.pi) * 0.06
            profile.append((r, y))
        }
        return makeLatheGeometry(profile: profile, radialSegments: 36, material: material)
    }

    static func makeCurvedShellGeometry(
        radius: Float,
        height: Float,
        startAngle: Float,
        endAngle: Float,
        radialSegments: Int,
        material: SCNMaterial
    ) -> SCNGeometry {
        let profile: [(Float, Float)] = [
            (radius, -height * 0.5),
            (radius, 0),
            (radius, height * 0.5)
        ]
        return makeLatheGeometry(profile: profile, startAngle: startAngle, endAngle: endAngle, radialSegments: radialSegments, material: material)
    }

    private static func makeEngineBellGeometries(
        throatR: Float,
        exitR: Float,
        height: Float,
        outerMat: SCNMaterial,
        innerMat: SCNMaterial
    ) -> (outer: SCNGeometry, inner: SCNGeometry, collar: SCNGeometry) {
        var profile: [(Float, Float)] = []
        let steps = 12
        for i in 0...steps {
            let t = Float(i) / Float(steps) // 0 = exit lip (bottom), 1 = throat/chamber (top)
            let y = (t - 0.5) * height
            let bell = pow(1 - t, 0.58)
            let r = throatR + (exitR - throatR) * bell
            profile.append((r, y))
        }
        let outer = makeLatheGeometry(profile: profile, radialSegments: 20, material: outerMat)
        let innerProfile = profile.map { (max(0.004, $0.0 * 0.90), $0.1 - 0.004) }
        let inner = makeLatheGeometry(profile: innerProfile, radialSegments: 16, material: innerMat)
        let collar = makeRingGeometry(radius: throatR * 1.18, tube: throatR * 0.22, material: SpaceXMaterialLibrary.shared.stainlessBrushedDark)
        return (outer, inner, collar)
    }

    private static func makeEngineBellNode(
        geometries: (outer: SCNGeometry, inner: SCNGeometry, collar: SCNGeometry),
        height: Float
    ) -> SCNNode {
        let outer = SCNNode(geometry: geometries.outer)
        let inner = SCNNode(geometry: geometries.inner)
        let collar = SCNNode(geometry: geometries.collar)
        collar.position = SCNVector3(0, height * 0.42, 0)
        let root = SCNNode()
        root.addChildNode(outer)
        root.addChildNode(inner)
        root.addChildNode(collar)
        return root
    }

    /// True parabolic De Laval rocket nozzle bell with throat manifold ring & darkened interior.
    static func makeEngineBellNode(
        throatR: Float,
        exitR: Float,
        height: Float,
        outerMat: SCNMaterial,
        innerMat: SCNMaterial
    ) -> SCNNode {
        let geoms = makeEngineBellGeometries(throatR: throatR, exitR: exitR, height: height, outerMat: outerMat, innerMat: innerMat)
        return makeEngineBellNode(geometries: geoms, height: height)
    }

    static func makeRingGeometry(radius: Float, tube: Float, material: SCNMaterial) -> SCNGeometry {
        let torus = SCNTorus(ringRadius: CGFloat(radius), pipeRadius: CGFloat(tube))
        torus.ringSegmentCount = 36
        torus.pipeSegmentCount = 12
        torus.materials = [material]
        return torus
    }

    static func makeRingedBarrelNode(radius: Float, height: Float, rings: Int, material: SCNMaterial) -> SCNNode {
        let node = SCNNode()
        let cyl = SCNCylinder(radius: CGFloat(radius), height: CGFloat(height))
        cyl.radialSegmentCount = 36
        let capMat = SpaceXMaterialLibrary.shared.stainlessBrushedDark
        cyl.materials = [material, capMat, capMat]
        node.addChildNode(SCNNode(geometry: cyl))

        let flangeMat = SpaceXMaterialLibrary.shared.stainlessBrushedDark
        let topRing = SCNNode(geometry: makeRingGeometry(radius: radius * 1.004, tube: 0.009, material: flangeMat))
        topRing.position = SCNVector3(0, height * 0.5 - 0.01, 0)
        let botRing = topRing.clone()
        botRing.position = SCNVector3(0, -height * 0.5 + 0.01, 0)
        node.addChildNode(topRing); node.addChildNode(botRing)

        if rings > 1 {
            let seamGeom = makeRingGeometry(radius: radius * 1.003, tube: 0.006, material: flangeMat)
            for i in 1..<rings {
                let frac = Float(i) / Float(rings) - 0.5
                let seam = SCNNode(geometry: seamGeom)
                seam.position = SCNVector3(0, frac * height, 0)
                node.addChildNode(seam)
            }
        }
        return node.flattenedClone()
    }

    /// Starship's signature vented stainless diagonal-truss hot-stage interstage ring.
    static func makeHotStageRingNode(radius: Float, height: Float, strutPairs: Int) -> SCNNode {
        let mats = SpaceXMaterialLibrary.shared
        let root = SCNNode()

        // Top & bottom solid structural flange rings
        let flangeH: Float = height * 0.14
        let topFlange = SCNNode(geometry: SCNTube(innerRadius: CGFloat(radius * 0.90), outerRadius: CGFloat(radius), height: CGFloat(flangeH)))
        topFlange.geometry?.materials = [mats.stainlessSteel]
        topFlange.position = SCNVector3(0, height * 0.5 - flangeH * 0.5, 0)

        let botFlange = topFlange.clone()
        botFlange.position = SCNVector3(0, -height * 0.5 + flangeH * 0.5, 0)

        // Armored inner blast dome shielding Super Heavy forward tank
        let dome = SCNNode(geometry: SCNSphere(radius: CGFloat(radius * 0.89)))
        dome.geometry?.materials = [mats.stainlessBrushedDark]
        dome.scale = SCNVector3(1, 0.24, 1)
        dome.position = SCNVector3(0, -height * 0.36, 0)

        root.addChildNode(topFlange); root.addChildNode(botFlange); root.addChildNode(dome)

        // Alternating V-truss diagonal vents sharing one cylinder geometry around 360°
        let stepAngle = (Float.pi * 2) / Float(strutPairs)
        let strutR = radius * 0.955
        let yTop = height * 0.5 - flangeH * 0.6
        let yBot = -height * 0.5 + flangeH * 0.6
        let sampleLen = simd_length(SIMD3<Float>(cos(stepAngle * 0.5) * strutR - strutR, yTop - yBot, sin(stepAngle * 0.5) * strutR))
        let strutGeom = SCNCylinder(radius: 0.014, height: CGFloat(sampleLen))
        strutGeom.radialSegmentCount = 8
        strutGeom.materials = [mats.stainlessSteel]
        let up = SIMD3<Float>(0, 1, 0)

        for i in 0..<strutPairs {
            let a0 = Float(i) * stepAngle
            let aMid = a0 + stepAngle * 0.5
            let a1 = a0 + stepAngle

            let pBot0 = SIMD3<Float>(cos(a0) * strutR, yBot, sin(a0) * strutR)
            let pTopMid = SIMD3<Float>(cos(aMid) * strutR, yTop, sin(aMid) * strutR)
            let pBot1 = SIMD3<Float>(cos(a1) * strutR, yBot, sin(a1) * strutR)

            for (from, to) in [(pBot0, pTopMid), (pTopMid, pBot1)] {
                let diff = to - from
                let strut = SCNNode(geometry: strutGeom)
                strut.simdPosition = (from + to) * 0.5
                strut.simdOrientation = simd_quatf(from: up, to: simd_normalize(diff))
                root.addChildNode(strut)
            }
        }
        return root.flattenedClone()
    }

    static func makeStrutNode(from a: SIMD3<Float>, to b: SIMD3<Float>, radius: Float, material: SCNMaterial) -> SCNNode {
        let diff = b - a
        let dist = simd_length(diff)
        guard dist > 1e-5 else { return SCNNode() }
        let cyl = SCNCylinder(radius: CGFloat(radius), height: CGFloat(dist))
        cyl.radialSegmentCount = 8
        cyl.materials = [material]
        let node = SCNNode(geometry: cyl)
        let mid = (a + b) * 0.5
        node.position = SCNVector3(mid.x, mid.y, mid.z)
        let dir = diff / dist
        let up = SIMD3<Float>(0, 1, 0)
        node.simdOrientation = simd_dot(up, dir) < -0.9999
            ? simd_quatf(angle: .pi, axis: SIMD3(1, 0, 0))
            : simd_quatf(from: up, to: dir)
        return node
    }

    /// Real perforated 3D waffle-lattice titanium/steel grid fin.
    static func makeGridFinNode(width: Float, height: Float, depth: Float, cellsX: Int, cellsY: Int, material: SCNMaterial) -> SCNNode {
        let root = SCNNode()
        let barThick: Float = min(width, height) * 0.055
        let frameThick: Float = barThick * 1.45

        // Outer frame (4 sides)
        let top = SCNNode(geometry: SCNBox(width: CGFloat(width), height: CGFloat(frameThick), length: CGFloat(depth), chamferRadius: 0.004))
        top.geometry?.materials = [material]
        top.position = SCNVector3(0, height * 0.5, 0)
        let bot = top.clone()
        bot.position = SCNVector3(0, -height * 0.5, 0)

        let left = SCNNode(geometry: SCNBox(width: CGFloat(frameThick), height: CGFloat(height), length: CGFloat(depth), chamferRadius: 0.004))
        left.geometry?.materials = [material]
        left.position = SCNVector3(-width * 0.5, 0, 0)
        let right = left.clone()
        right.position = SCNVector3(width * 0.5, 0, 0)

        root.addChildNode(top); root.addChildNode(bot); root.addChildNode(left); root.addChildNode(right)

        // Internal waffle crossbars (shared geometry per axis)
        let vBarGeom = SCNBox(width: CGFloat(barThick), height: CGFloat(height), length: CGFloat(depth * 0.92), chamferRadius: 0)
        vBarGeom.materials = [material]
        for ix in 1..<cellsX {
            let x = -width * 0.5 + width * (Float(ix) / Float(cellsX))
            let bar = SCNNode(geometry: vBarGeom)
            bar.position = SCNVector3(x, 0, 0)
            root.addChildNode(bar)
        }
        let hBarGeom = SCNBox(width: CGFloat(width), height: CGFloat(barThick), length: CGFloat(depth * 0.92), chamferRadius: 0)
        hBarGeom.materials = [material]
        for iy in 1..<cellsY {
            let y = -height * 0.5 + height * (Float(iy) / Float(cellsY))
            let bar = SCNNode(geometry: hBarGeom)
            bar.position = SCNVector3(0, y, 0)
            root.addChildNode(bar)
        }

        // Cylindrical actuator mounting shaft
        let shaft = SCNNode(geometry: SCNCylinder(radius: CGFloat(depth * 0.42), height: CGFloat(width * 0.34)))
        shaft.geometry?.materials = [SpaceXMaterialLibrary.shared.stainlessBrushedDark]
        shaft.eulerAngles = SCNVector3(0, 0, Float.pi * 0.5)
        shaft.position = SCNVector3(-width * 0.62, 0, 0)
        root.addChildNode(shaft)

        return root.flattenedClone()
    }

    /// Beveled Starship aerodynamic body flap with stainless skin, TPS windward edge & hinge fairing.
    static func makeBodyFlapNode(width: Float, height: Float, thickness: Float, isForward: Bool, side: Float) -> SCNNode {
        let mats = SpaceXMaterialLibrary.shared
        let root = SCNNode()

        // Trapezoidal wing shape via NSBezierPath -> SCNShape
        let path = NSBezierPath()
        let w = CGFloat(width)
        let h = CGFloat(height)
        if side > 0 {
            path.move(to: CGPoint(x: 0, y: -h * 0.5))
            path.line(to: CGPoint(x: w, y: isForward ? -h * 0.38 : -h * 0.46))
            path.line(to: CGPoint(x: isForward ? w * 0.32 : w * 0.56, y: h * 0.5))
            path.line(to: CGPoint(x: 0, y: h * 0.5))
        } else {
            path.move(to: CGPoint(x: 0, y: -h * 0.5))
            path.line(to: CGPoint(x: 0, y: h * 0.5))
            path.line(to: CGPoint(x: isForward ? -w * 0.32 : -w * 0.56, y: h * 0.5))
            path.line(to: CGPoint(x: -w, y: isForward ? -h * 0.38 : -h * 0.46))
        }
        path.close()

        let shape = SCNShape(path: path, extrusionDepth: CGFloat(thickness))
        shape.chamferRadius = CGFloat(thickness * 0.28)
        shape.materials = [mats.stainlessSteel, mats.heatShieldTiles, mats.stainlessBrushedDark]
        let wingNode = SCNNode(geometry: shape)
        root.addChildNode(wingNode)

        // Aero hinge fairing tube along root edge
        let hinge = SCNNode(geometry: SCNCylinder(radius: CGFloat(thickness * 0.68), height: CGFloat(height * 0.94)))
        hinge.geometry?.materials = [mats.stainlessBrushedDark]
        hinge.position = SCNVector3(0, 0, 0)
        root.addChildNode(hinge)

        return root
    }

    /// Carbon-fiber landing leg fairing with telescoping hydraulic piston strut.
    static func makeLandingLegNode(length: Float, width: Float, taperedTip: Bool = false) -> SCNNode {
        let mats = SpaceXMaterialLibrary.shared
        let root = SCNNode()

        let body = SCNNode(geometry: SCNBox(width: CGFloat(width), height: CGFloat(length), length: CGFloat(width * 0.52), chamferRadius: CGFloat(width * 0.22)))
        body.geometry?.materials = [mats.carbonComposite]

        let strut = SCNNode(geometry: SCNCylinder(radius: CGFloat(width * 0.16), height: CGFloat(length * 0.72)))
        strut.geometry?.materials = [mats.stainlessSteel]
        strut.position = SCNVector3(0, length * 0.08, -width * 0.40)
        strut.eulerAngles = SCNVector3(0.06, 0, 0)

        let foot: SCNNode
        if taperedTip {
            // Sleek tapered aerodynamic fairing tip so stowed legs sit flush against Falcon boosters
            let tip = SCNCone(topRadius: CGFloat(width * 0.36), bottomRadius: CGFloat(width * 0.18), height: CGFloat(width * 0.45))
            tip.materials = [mats.carbonComposite]
            foot = SCNNode(geometry: tip)
            foot.position = SCNVector3(0, -length * 0.5 - width * 0.14, 0)
        } else {
            foot = SCNNode(geometry: SCNCylinder(radius: CGFloat(width * 0.58), height: 0.03))
            foot.geometry?.materials = [mats.titaniumGrid]
            foot.position = SCNVector3(0, -length * 0.5, 0)
        }

        root.addChildNode(body); root.addChildNode(strut); root.addChildNode(foot)
        return root
    }

    private static func rebindSingleMaterial(_ node: SCNNode, to material: SCNMaterial) {
        if let geom = node.geometry {
            geom.materials = [material]
        }
        for child in node.childNodes {
            rebindSingleMaterial(child, to: material)
        }
    }

    /// Exact Super Heavy 33-Raptor cluster: 20 outer + 10 mid + 3 center concentric rings (flattened to ~4 draw calls).
    static func makeRaptorCluster33Node(radius: Float, innerMat: SCNMaterial? = nil) -> SCNNode {
        let mats = SpaceXMaterialLibrary.shared
        let resolvedInner = innerMat ?? mats.raptorInner
        let outerHolder = SCNNode()
        let innerHolder = SCNNode()

        // Aft thermal heat-shielded thrust puck baseplate
        let puck = SCNNode(geometry: SCNCylinder(radius: CGFloat(radius * 0.98), height: 0.055))
        puck.geometry?.materials = [mats.titaniumGrid]
        puck.position = SCNVector3(0, 0.09, 0)
        outerHolder.addChildNode(puck)

        let rings: [(count: Int, radFrac: Float, phase: Float)] = [
            (20, 0.84, 0),
            (10, 0.50, Float.pi / 10),
            (3,  0.19, Float.pi / 6)
        ]

        let bellH: Float = 0.145
        let bellGeoms = makeEngineBellGeometries(throatR: 0.017, exitR: 0.038, height: bellH, outerMat: mats.raptorBell, innerMat: resolvedInner)
        for ring in rings {
            let rr = radius * ring.radFrac
            for i in 0..<ring.count {
                let a = Float(i) * (Float.pi * 2 / Float(ring.count)) + ring.phase
                let px = cos(a) * rr
                let pz = sin(a) * rr
                let outer = SCNNode(geometry: bellGeoms.outer)
                outer.position = SCNVector3(px, -0.02, pz)
                outerHolder.addChildNode(outer)
                let collar = SCNNode(geometry: bellGeoms.collar)
                collar.position = SCNVector3(px, -0.02 + bellH * 0.42, pz)
                outerHolder.addChildNode(collar)
                let inner = SCNNode(geometry: bellGeoms.inner)
                inner.position = SCNVector3(px, -0.02, pz)
                innerHolder.addChildNode(inner)
            }
        }
        let root = SCNNode()
        root.addChildNode(outerHolder.flattenedClone())
        let flatInner = innerHolder.flattenedClone()
        // Keep exact innerMat reference live so Flight 3D nozzle glow updates all 33 bells in 1 draw call.
        rebindSingleMaterial(flatInner, to: resolvedInner)
        root.addChildNode(flatInner)
        return root
    }

    /// Exact Falcon 9 Octaweb: 8 perimeter + 1 center Merlin 1D engine bells (flattened to ~4 draw calls).
    static func makeOctaweb9Node(radius: Float, innerMat: SCNMaterial? = nil) -> SCNNode {
        let mats = SpaceXMaterialLibrary.shared
        let resolvedInner = innerMat ?? mats.raptorInner
        let outerHolder = SCNNode()
        let innerHolder = SCNNode()

        let shield = SCNNode(geometry: SCNCylinder(radius: CGFloat(radius * 0.98), height: 0.06))
        shield.geometry?.materials = [mats.carbonComposite]
        shield.position = SCNVector3(0, 0.09, 0)
        outerHolder.addChildNode(shield)

        let centerGeoms = makeEngineBellGeometries(throatR: 0.022, exitR: 0.048, height: 0.17, outerMat: mats.raptorBell, innerMat: resolvedInner)
        let cOuter = SCNNode(geometry: centerGeoms.outer); cOuter.position = SCNVector3(0, -0.02, 0); outerHolder.addChildNode(cOuter)
        let cCollar = SCNNode(geometry: centerGeoms.collar); cCollar.position = SCNVector3(0, -0.02 + 0.17 * 0.42, 0); outerHolder.addChildNode(cCollar)
        let cInner = SCNNode(geometry: centerGeoms.inner); cInner.position = SCNVector3(0, -0.02, 0); innerHolder.addChildNode(cInner)

        let perimH: Float = 0.165
        let perimeterGeoms = makeEngineBellGeometries(throatR: 0.021, exitR: 0.046, height: perimH, outerMat: mats.raptorBell, innerMat: resolvedInner)
        for i in 0..<8 {
            let a = Float(i) * (Float.pi * 2 / 8)
            let px = cos(a) * radius * 0.68
            let pz = sin(a) * radius * 0.68
            let outer = SCNNode(geometry: perimeterGeoms.outer); outer.position = SCNVector3(px, -0.02, pz); outerHolder.addChildNode(outer)
            let collar = SCNNode(geometry: perimeterGeoms.collar); collar.position = SCNVector3(px, -0.02 + perimH * 0.42, pz); outerHolder.addChildNode(collar)
            let inner = SCNNode(geometry: perimeterGeoms.inner); inner.position = SCNVector3(px, -0.02, pz); innerHolder.addChildNode(inner)
        }
        let root = SCNNode()
        root.addChildNode(outerHolder.flattenedClone())
        let flatInner = innerHolder.flattenedClone()
        rebindSingleMaterial(flatInner, to: resolvedInner)
        root.addChildNode(flatInner)
        return root
    }
}
