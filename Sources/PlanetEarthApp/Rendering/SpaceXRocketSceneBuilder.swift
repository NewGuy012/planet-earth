import Foundation
import AppKit
import SceneKit
import simd
import AtlasCore

// MARK: - Procedural PBR Materials & Studio Softbox Environment

@MainActor
final class SpaceXMaterialLibrary {
    static let shared = SpaceXMaterialLibrary()

    let studioEnvironment: NSImage
    let stainlessSteel: SCNMaterial
    let stainlessBrushedDark: SCNMaterial
    let heatShieldTiles: SCNMaterial
    let falconWhite: SCNMaterial
    let fairingWhite: SCNMaterial
    let carbonComposite: SCNMaterial
    let titaniumGrid: SCNMaterial
    let raptorBell: SCNMaterial
    let raptorInner: SCNMaterial
    let niobiumVac: SCNMaterial
    let solarPanel: SCNMaterial
    let cabinWindow: SCNMaterial
    let dockingAccent: SCNMaterial
    let studioFloor: SCNMaterial

    private init() {
        studioEnvironment = Self.makeStudioEnvironmentMap()

        let (steelDiff, steelNormal, steelRough) = Self.makeStainlessTextures()
        stainlessSteel = Self.pbrMaterial(
            diffuse: steelDiff,
            metalness: 0.90,
            roughness: 1.0,
            doubleSided: true
        )
        stainlessSteel.normal.contents = steelNormal
        stainlessSteel.normal.intensity = 0.55
        stainlessSteel.roughness.contents = steelRough
        stainlessSteel.diffuse.mipFilter = .linear
        stainlessSteel.normal.mipFilter = .linear
        stainlessSteel.roughness.mipFilter = .linear

        stainlessBrushedDark = Self.pbrMaterial(
            diffuse: NSColor(calibratedRed: 0.48, green: 0.52, blue: 0.60, alpha: 1),
            metalness: 0.88,
            roughness: 0.27,
            doubleSided: true
        )

        let (hexDiff, hexBump, hexRough) = Self.makeHexTileTextures()
        heatShieldTiles = Self.pbrMaterial(
            diffuse: hexDiff,
            metalness: 0.16,
            roughness: 1.0,
            doubleSided: true
        )
        heatShieldTiles.normal.contents = hexBump
        heatShieldTiles.normal.intensity = 1.15
        heatShieldTiles.roughness.contents = hexRough
        heatShieldTiles.diffuse.mipFilter = .linear
        heatShieldTiles.normal.mipFilter = .linear

        let (falconDiff, falconNormal) = Self.makeFalconHullTextures()
        falconWhite = Self.pbrMaterial(
            diffuse: falconDiff,
            metalness: 0.08,
            roughness: 0.36,
            doubleSided: false
        )
        falconWhite.normal.contents = falconNormal
        falconWhite.normal.intensity = 0.45
        falconWhite.diffuse.mipFilter = .linear

        fairingWhite = Self.pbrMaterial(
            diffuse: NSColor(calibratedRed: 0.78, green: 0.80, blue: 0.84, alpha: 1),
            metalness: 0.08,
            roughness: 0.36,
            doubleSided: true
        )

        carbonComposite = Self.pbrMaterial(
            diffuse: Self.makeCarbonWeaveTexture(),
            metalness: 0.26,
            roughness: 0.44,
            doubleSided: true
        )
        carbonComposite.diffuse.contentsTransform = SCNMatrix4MakeScale(4.5, 4.5, 1)

        titaniumGrid = Self.pbrMaterial(
            diffuse: NSColor(calibratedRed: 0.31, green: 0.35, blue: 0.41, alpha: 1),
            metalness: 0.84,
            roughness: 0.32,
            doubleSided: true
        )

        raptorBell = Self.pbrMaterial(
            diffuse: NSColor(calibratedRed: 0.20, green: 0.26, blue: 0.39, alpha: 1),
            metalness: 0.88,
            roughness: 0.22,
            doubleSided: true
        )
        raptorBell.emission.contents = NSColor(calibratedRed: 0.02, green: 0.04, blue: 0.09, alpha: 1)

        raptorInner = Self.pbrMaterial(
            diffuse: NSColor(calibratedRed: 0.12, green: 0.17, blue: 0.28, alpha: 1),
            metalness: 0.75,
            roughness: 0.38,
            doubleSided: true
        )

        niobiumVac = Self.pbrMaterial(
            diffuse: NSColor(calibratedRed: 0.28, green: 0.30, blue: 0.36, alpha: 1),
            metalness: 0.86,
            roughness: 0.27,
            doubleSided: true
        )

        solarPanel = Self.pbrMaterial(
            diffuse: Self.makeSolarPanelTexture(),
            metalness: 0.48,
            roughness: 0.18,
            doubleSided: false
        )

        cabinWindow = Self.pbrMaterial(
            diffuse: NSColor(calibratedRed: 0.06, green: 0.12, blue: 0.22, alpha: 1),
            metalness: 0.30,
            roughness: 0.06,
            doubleSided: false
        )
        cabinWindow.emission.contents = NSColor(calibratedRed: 0.08, green: 0.18, blue: 0.32, alpha: 1)

        dockingAccent = Self.pbrMaterial(
            diffuse: NSColor(calibratedRed: 0.76, green: 0.68, blue: 0.48, alpha: 1),
            metalness: 0.82,
            roughness: 0.28,
            doubleSided: true
        )

        studioFloor = Self.pbrMaterial(
            diffuse: Self.makeStudioGridTexture(),
            metalness: 0.12,
            roughness: 0.78,
            doubleSided: false
        )
        studioFloor.transparency = 0.65
    }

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
        )!
        NSGraphicsContext.saveGraphicsState()
        let gctx = NSGraphicsContext(bitmapImageRep: rep)!
        NSGraphicsContext.current = gctx
        body(gctx.cgContext, size)
        NSGraphicsContext.restoreGraphicsState()
        let img = NSImage(size: size)
        img.addRepresentation(rep)
        return img
    }

    /// High-resolution 1024×512 studio softbox equirectangular IBL map with crisp cylindrical steel reflections.
    private static func makeStudioEnvironmentMap() -> NSImage {
        drawImage(width: 1024, height: 512) { ctx, size in
            let w = size.width
            let h = size.height
            let cs = CGColorSpaceCreateDeviceRGB()

            // Base vertical gradient (cool zenith -> bright atmospheric horizon -> dark ground bounce)
            let bgColors: [CGColor] = [
                CGColor(red: 0.16, green: 0.21, blue: 0.30, alpha: 1),
                CGColor(red: 0.34, green: 0.41, blue: 0.52, alpha: 1),
                CGColor(red: 0.48, green: 0.54, blue: 0.64, alpha: 1),
                CGColor(red: 0.16, green: 0.19, blue: 0.26, alpha: 1),
                CGColor(red: 0.07, green: 0.09, blue: 0.13, alpha: 1)
            ]
            if let grad = CGGradient(colorsSpace: cs, colors: bgColors as CFArray, locations: [0, 0.36, 0.49, 0.56, 1]) {
                ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: 0), options: [])
            }

            // Crisp horizon reflection band for curved polished steel & chrome bells
            let horizonBand: [CGColor] = [
                CGColor(red: 0.90, green: 0.95, blue: 1.0, alpha: 0),
                CGColor(red: 0.95, green: 0.98, blue: 1.0, alpha: 0.42),
                CGColor(red: 1.0, green: 0.96, blue: 0.90, alpha: 0)
            ]
            if let hg = CGGradient(colorsSpace: cs, colors: horizonBand as CFArray, locations: [0, 0.5, 1]) {
                ctx.drawLinearGradient(hg, start: CGPoint(x: 0, y: h * 0.44), end: CGPoint(x: 0, y: h * 0.56), options: [])
            }

            // Overhead diffused softbox
            let topBox = CGRect(x: w * 0.10, y: h * 0.72, width: w * 0.80, height: h * 0.22)
            ctx.setFillColor(CGColor(red: 0.96, green: 0.98, blue: 1.0, alpha: 0.90))
            ctx.fill(topBox)

            // Warm solar key softbox + cool vertical rim strip lights
            let strips: [(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)] = [
                (0.15, 0.085, 0.98, 1.00, 0.96, 0.90),
                (0.32, 0.032, 0.60, 0.85, 0.93, 1.00),
                (0.47, 0.055, 0.78, 0.92, 0.96, 1.00),
                (0.75, 0.110, 0.96, 0.88, 0.94, 1.00),
                (0.91, 0.045, 0.65, 0.98, 0.94, 0.88)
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

        let roughness = drawImage(width: w, height: h) { ctx, size in
            ctx.setFillColor(CGColor(gray: 0.24, alpha: 1))
            ctx.fill(CGRect(origin: .zero, size: size))
            for i in 0..<ringCount {
                let y = CGFloat(i) * ringH
                let rVal: CGFloat = 0.20 + CGFloat((i * 13) % 7) * 0.018
                ctx.setFillColor(CGColor(gray: rVal, alpha: 1))
                ctx.fill(CGRect(x: 0, y: y, width: size.width, height: ringH))
                // Weld seams slightly rougher than rolled sheets
                ctx.setFillColor(CGColor(gray: 0.44, alpha: 1))
                ctx.fill(CGRect(x: 0, y: y, width: size.width, height: 6.0))
            }
        }

        return (diffuse, normal, roughness)
    }

    /// 1024×1024 crisp hexagonal ceramic TPS tile diffuse, normal & roughness textures.
    private static func makeHexTileTextures() -> (NSImage, NSImage, NSImage) {
        let r: CGFloat = 28.0
        let dx = r * 1.5
        let dy = r * sqrt(3.0)

        let diff = drawImage(width: 1024, height: 1024) { ctx, size in
            ctx.setFillColor(CGColor(red: 0.035, green: 0.04, blue: 0.055, alpha: 1))
            ctx.fill(CGRect(origin: .zero, size: size))
            var col = 0
            var x: CGFloat = -r
            while x < size.width + r * 2 {
                let yOffset: CGFloat = (col % 2 == 0) ? 0 : dy * 0.5
                var row = 0
                var y: CGFloat = -dy + yOffset
                while y < size.height + dy {
                    let hash = Double(((col * 73) ^ (row * 137)) & 63) / 63.0
                    let tone = CGFloat(0.095 + hash * 0.07)
                    let hex = Self.hexPath(center: CGPoint(x: x, y: y), radius: r - 2.6)
                    ctx.addPath(hex)
                    ctx.setFillColor(CGColor(red: tone, green: tone * 1.03, blue: tone * 1.12, alpha: 1))
                    ctx.fillPath()
                    ctx.addPath(hex)
                    ctx.setStrokeColor(CGColor(red: 0.28, green: 0.31, blue: 0.38, alpha: 0.32))
                    ctx.setLineWidth(1.2)
                    ctx.strokePath()
                    y += dy
                    row += 1
                }
                x += dx
                col += 1
            }
        }

        let normal = drawImage(width: 1024, height: 1024) { ctx, size in
            ctx.setFillColor(CGColor(red: 0.5, green: 0.5, blue: 1.0, alpha: 1))
            ctx.fill(CGRect(origin: .zero, size: size))
            var col = 0
            var x: CGFloat = -r
            while x < size.width + r * 2 {
                let yOffset: CGFloat = (col % 2 == 0) ? 0 : dy * 0.5
                var y: CGFloat = -dy + yOffset
                while y < size.height + dy {
                    let hex = Self.hexPath(center: CGPoint(x: x, y: y), radius: r - 2.0)
                    ctx.addPath(hex)
                    ctx.setStrokeColor(CGColor(red: 0.28, green: 0.28, blue: 0.65, alpha: 1))
                    ctx.setLineWidth(3.6)
                    ctx.strokePath()
                    y += dy
                }
                x += dx
                col += 1
            }
        }

        let rough = drawImage(width: 1024, height: 1024) { ctx, size in
            ctx.setFillColor(CGColor(gray: 0.72, alpha: 1))
            ctx.fill(CGRect(origin: .zero, size: size))
            var col = 0
            var x: CGFloat = -r
            while x < size.width + r * 2 {
                let yOffset: CGFloat = (col % 2 == 0) ? 0 : dy * 0.5
                var row = 0
                var y: CGFloat = -dy + yOffset
                while y < size.height + dy {
                    let hash = Double(((col * 97) ^ (row * 53)) & 31) / 31.0
                    let rv = CGFloat(0.42 + hash * 0.22)
                    ctx.addPath(Self.hexPath(center: CGPoint(x: x, y: y), radius: r - 2.6))
                    ctx.setFillColor(CGColor(gray: rv, alpha: 1))
                    ctx.fillPath()
                    y += dy
                    row += 1
                }
                x += dx
                col += 1
            }
        }
        return (diff, normal, rough)
    }

    private static func hexPath(center: CGPoint, radius: CGFloat) -> CGPath {
        let p = CGMutablePath()
        for k in 0..<6 {
            let a = CGFloat(k) * (.pi / 3.0)
            let pt = CGPoint(x: center.x + radius * cos(a), y: center.y + radius * sin(a))
            if k == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }

    /// 1024×2048 Falcon Al-Li satin white hull with realistic soot weathering, panel seams & normal map.
    private static func makeFalconHullTextures() -> (NSImage, NSImage) {
        let w = 1024
        let h = 2048
        let seamFracs: [CGFloat] = [0.16, 0.30, 0.45, 0.62, 0.78, 0.89]

        let diff = drawImage(width: w, height: h) { ctx, size in
            let cs = CGColorSpaceCreateDeviceRGB()
            let colors: [CGColor] = [
                CGColor(red: 0.46, green: 0.47, blue: 0.50, alpha: 1), // aft reentry kerolox soot
                CGColor(red: 0.66, green: 0.68, blue: 0.72, alpha: 1),
                CGColor(red: 0.81, green: 0.83, blue: 0.86, alpha: 1),
                CGColor(red: 0.85, green: 0.87, blue: 0.90, alpha: 1)
            ]
            if let g = CGGradient(colorsSpace: cs, colors: colors as CFArray, locations: [0, 0.18, 0.55, 1]) {
                ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: size.height), options: [])
            }
            // Subtle longitudinal reentry streak weathering
            for i in 0..<18 {
                let x = CGFloat((i * 71) % w)
                ctx.setFillColor(CGColor(red: 0.25, green: 0.26, blue: 0.29, alpha: 0.06))
                ctx.fill(CGRect(x: x, y: 0, width: 16, height: size.height * 0.48))
            }
            // Crisp panel seams
            ctx.setFillColor(CGColor(red: 0.46, green: 0.49, blue: 0.54, alpha: 0.42))
            for frac in seamFracs {
                ctx.fill(CGRect(x: 0, y: size.height * frac, width: size.width, height: 3.5))
            }
            // Black vertical avionics raceway cable channel
            ctx.setFillColor(CGColor(red: 0.12, green: 0.14, blue: 0.18, alpha: 0.96))
            ctx.fill(CGRect(x: size.width * 0.48, y: 0, width: size.width * 0.04, height: size.height))
            // SpaceX vertical dark livery stripe
            ctx.setFillColor(CGColor(red: 0.16, green: 0.19, blue: 0.24, alpha: 0.84))
            ctx.fill(CGRect(x: size.width * 0.16, y: size.height * 0.34, width: size.width * 0.032, height: size.height * 0.42))
        }

        let normal = drawImage(width: w, height: h) { ctx, size in
            ctx.setFillColor(CGColor(red: 0.5, green: 0.5, blue: 1.0, alpha: 1))
            ctx.fill(CGRect(origin: .zero, size: size))
            for frac in seamFracs {
                let y = size.height * frac
                ctx.setFillColor(CGColor(red: 0.5, green: 0.34, blue: 0.88, alpha: 1))
                ctx.fill(CGRect(x: 0, y: y, width: size.width, height: 2.5))
                ctx.setFillColor(CGColor(red: 0.5, green: 0.66, blue: 0.88, alpha: 1))
                ctx.fill(CGRect(x: 0, y: y + 2.5, width: size.width, height: 2.5))
            }
            // Slight raised bevel for avionics raceway
            ctx.setFillColor(CGColor(red: 0.28, green: 0.5, blue: 0.90, alpha: 1))
            ctx.fill(CGRect(x: size.width * 0.478, y: 0, width: 4, height: size.height))
            ctx.setFillColor(CGColor(red: 0.72, green: 0.5, blue: 0.90, alpha: 1))
            ctx.fill(CGRect(x: size.width * 0.52, y: 0, width: 4, height: size.height))
        }
        return (diff, normal)
    }

    private static func makeCarbonWeaveTexture() -> NSImage {
        drawImage(width: 64, height: 64) { ctx, size in
            ctx.setFillColor(CGColor(red: 0.13, green: 0.15, blue: 0.19, alpha: 1))
            ctx.fill(CGRect(origin: .zero, size: size))
            let step: CGFloat = 8
            for y in stride(from: CGFloat(0), to: size.height, by: step) {
                for x in stride(from: CGFloat(0), to: size.width, by: step) {
                    let alt = (Int(x / step) + Int(y / step)) % 2 == 0
                    ctx.setFillColor(CGColor(red: alt ? 0.19 : 0.15, green: alt ? 0.21 : 0.17, blue: alt ? 0.26 : 0.21, alpha: 1))
                    ctx.fill(CGRect(x: x + 0.5, y: y + 0.5, width: step - 1, height: step - 1))
                }
            }
        }
    }

    private static func makeSolarPanelTexture() -> NSImage {
        drawImage(width: 256, height: 256) { ctx, size in
            ctx.setFillColor(CGColor(red: 0.07, green: 0.15, blue: 0.32, alpha: 1))
            ctx.fill(CGRect(origin: .zero, size: size))
            // White thermal radiator half + blue solar array half (accurate to Dragon 2 trunk)
            ctx.setFillColor(CGColor(red: 0.91, green: 0.92, blue: 0.95, alpha: 1))
            ctx.fill(CGRect(x: size.width * 0.52, y: 0, width: size.width * 0.48, height: size.height))
            ctx.setStrokeColor(CGColor(red: 0.45, green: 0.65, blue: 0.92, alpha: 0.48))
            ctx.setLineWidth(1.0)
            for x in stride(from: CGFloat(0), through: size.width * 0.52, by: 16) {
                ctx.move(to: CGPoint(x: x, y: 0)); ctx.addLine(to: CGPoint(x: x, y: size.height))
            }
            for y in stride(from: CGFloat(0), through: size.height, by: 12) {
                ctx.move(to: CGPoint(x: 0, y: y)); ctx.addLine(to: CGPoint(x: size.width * 0.52, y: y))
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

struct SubPartMotion {
    let node: SCNNode
    let assembledPos: SIMD3<Float>
    let assembledEuler: SIMD3<Float>
    let explodedPos: SIMD3<Float>
    let explodedEuler: SIMD3<Float>
    let assembledScale: Float
    let explodedScale: Float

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
        self.explodedPos = explodedPos
        self.explodedEuler = explodedEuler
        self.assembledScale = assembledScale
        self.explodedScale = explodedScale
    }
}

final class RocketPartRig {
    let id: String
    let label: String
    let rootNode: SCNNode
    let assembledPos: SIMD3<Float>
    let assembledEuler: SIMD3<Float>
    let assembledScale: Float
    let explodedPos: SIMD3<Float>
    let explodedEuler: SIMD3<Float>
    let explodedScale: Float
    let isolatedScale: Float
    let isolatedEuler: SIMD3<Float>
    let arcOffset: SIMD3<Float>
    let labelOffsetY: Float
    let subParts: [SubPartMotion]
    let highlightMaterials: [(material: SCNMaterial, baseEmission: Any?)]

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
        subParts: [SubPartMotion] = []
    ) {
        self.id = id
        self.label = label
        self.rootNode = rootNode
        self.assembledPos = assembledPos
        self.assembledEuler = assembledEuler
        self.assembledScale = assembledScale
        self.explodedPos = explodedPos
        self.explodedEuler = explodedEuler
        self.explodedScale = explodedScale
        self.isolatedScale = isolatedScale ?? (explodedScale * 1.65)
        self.isolatedEuler = isolatedEuler ?? explodedEuler
        self.arcOffset = arcOffset
        self.labelOffsetY = labelOffsetY
        self.subParts = subParts

        // Tag entire subtree with partID and clone materials so selection/hover highlighting is isolated per part
        var cloned: [(material: SCNMaterial, baseEmission: Any?)] = []
        Self.tagAndCloneMaterials(node: rootNode, partID: id, collector: &cloned)
        self.highlightMaterials = cloned
    }

    private static func tagAndCloneMaterials(
        node: SCNNode,
        partID: String,
        collector: inout [(material: SCNMaterial, baseEmission: Any?)]
    ) {
        node.name = "part:\(partID)"
        if let geom = node.geometry, !geom.materials.isEmpty {
            let copies = geom.materials.map { mat -> SCNMaterial in
                let c = mat.copy() as! SCNMaterial
                collector.append((material: c, baseEmission: c.emission.contents))
                return c
            }
            geom.materials = copies
        }
        for child in node.childNodes {
            tagAndCloneMaterials(node: child, partID: partID, collector: &collector)
        }
    }

    func applyVisualState(isSelected: Bool, isHovered: Bool) {
        let overrideTint: NSColor?
        if isSelected {
            overrideTint = NSColor(calibratedRed: 0.16, green: 0.34, blue: 0.62, alpha: 1)
        } else if isHovered {
            overrideTint = NSColor(calibratedRed: 0.10, green: 0.16, blue: 0.28, alpha: 1)
        } else {
            overrideTint = nil
        }
        for entry in highlightMaterials {
            entry.material.emission.contents = overrideTint ?? entry.baseEmission ?? NSColor.black
        }
    }
}

struct BuiltRocketScene {
    let scene: SCNScene
    let parts: [RocketPartRig]
    let assembledCameraDist: Float
    let explodedCameraDist: Float
    let isolatedCameraDist: Float
    let defaultYaw: Float
    let defaultPitch: Float
}

// MARK: - Procedural 3D SpaceX Rocket Scene Builder

@MainActor
enum SpaceXRocketSceneBuilder {

    /// Builds a complete interactive 3D studio scene for a single SpaceX vehicle.
    static func buildVehicleScene(for rocket: SpaceXRocket) -> BuiltRocketScene {
        let scene = makeBaseStudioScene()
        let vehicleRoot = SCNNode()
        vehicleRoot.name = "vehicleRoot"
        scene.rootNode.addChildNode(vehicleRoot)

        let parts: [RocketPartRig]
        let assembledDist: Float
        let explodedDist: Float
        let isolatedDist: Float

        switch rocket.id {
        case .starship:
            parts = buildStarshipParts(hotspots: rocket.hotspots)
            assembledDist = 17.6
            explodedDist = 16.8
            isolatedDist = 5.4
        case .starshipMars:
            parts = buildStarshipMarsParts(hotspots: rocket.hotspots)
            assembledDist = 13.8
            explodedDist = 15.0
            isolatedDist = 5.2
        case .falcon9:
            parts = buildFalcon9Parts(hotspots: rocket.hotspots)
            assembledDist = 16.8
            explodedDist = 14.8
            isolatedDist = 5.2
        case .falconHeavy:
            parts = buildFalconHeavyParts(hotspots: rocket.hotspots)
            assembledDist = 17.2
            explodedDist = 15.2
            isolatedDist = 5.6
        case .dragon2:
            parts = buildDragon2Parts(hotspots: rocket.hotspots)
            assembledDist = 11.2
            explodedDist = 12.2
            isolatedDist = 4.8
        case .falcon1:
            parts = buildFalcon1Parts(hotspots: rocket.hotspots)
            assembledDist = 15.0
            explodedDist = 12.4
            isolatedDist = 4.8
        }

        for part in parts {
            vehicleRoot.addChildNode(part.rootNode)
        }

        return BuiltRocketScene(
            scene: scene,
            parts: parts,
            assembledCameraDist: assembledDist,
            explodedCameraDist: explodedDist,
            isolatedCameraDist: isolatedDist,
            defaultYaw: -0.34,
            defaultPitch: 0.14
        )
    }

    /// Builds a true-to-scale 3D fleet lineup placing all 6 SpaceX vehicles on a shared studio ground plane.
    static func buildScaleLineupScene() -> (scene: SCNScene, vehicleNodes: [(rocket: SpaceXRocket, node: SCNNode)]) {
        let scene = makeBaseStudioScene()
        let mats = SpaceXMaterialLibrary.shared

        // Subtle studio ground plane grid at y = 0
        let floorPlane = SCNPlane(width: 24, height: 10)
        floorPlane.materials = [mats.studioFloor]
        let floorNode = SCNNode(geometry: floorPlane)
        floorNode.eulerAngles = SCNVector3(-Float.pi * 0.5, 0, 0)
        floorNode.position = SCNVector3(0, 0, 0)
        scene.rootNode.addChildNode(floorNode)

        // Height normalization: 123 m Starship = 9.0 scene units -> 0.07317 units/meter
        let unitsPerMeter: Float = 9.0 / 123.0
        let orderedIDs: [SpaceXRocketID] = [.dragon2, .falcon1, .starshipMars, .falcon9, .falconHeavy, .starship]
        let xPositions: [Float] = [-6.2, -4.4, -2.2, 0.2, 2.8, 5.8]

        var result: [(SpaceXRocket, SCNNode)] = []
        for (idx, rid) in orderedIDs.enumerated() {
            let rocket = SpaceXCatalog.rocket(id: rid)
            let built = buildVehicleScene(for: rocket)
            let holder = SCNNode()
            holder.name = "fleet:\(rid.rawValue)"

            // Place all parts at their exact assembled positions
            for part in built.parts {
                part.rootNode.position = SCNVector3(part.assembledPos.x, part.assembledPos.y, part.assembledPos.z)
                part.rootNode.eulerAngles = SCNVector3(part.assembledEuler.x, part.assembledEuler.y, part.assembledEuler.z)
                part.rootNode.scale = SCNVector3(part.assembledScale, part.assembledScale, part.assembledScale)
                for sub in part.subParts {
                    sub.node.position = SCNVector3(sub.assembledPos.x, sub.assembledPos.y, sub.assembledPos.z)
                    sub.node.eulerAngles = SCNVector3(sub.assembledEuler.x, sub.assembledEuler.y, sub.assembledEuler.z)
                    sub.node.scale = SCNVector3(sub.assembledScale, sub.assembledScale, sub.assembledScale)
                }
                holder.addChildNode(part.rootNode)
            }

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

    private static func makeBaseStudioScene() -> SCNScene {
        let scene = SCNScene()
        let mats = SpaceXMaterialLibrary.shared
        scene.background.contents = NSColor.clear
        scene.lightingEnvironment.contents = mats.studioEnvironment
        scene.lightingEnvironment.intensity = 1.15

        func addDirectional(intensity: CGFloat, color: NSColor, pos: SIMD3<Float>) {
            let light = SCNLight()
            light.type = .directional
            light.intensity = intensity
            light.color = color
            let node = SCNNode()
            node.light = light
            node.position = SCNVector3(pos.x, pos.y, pos.z)
            node.look(at: SCNVector3Zero)
            scene.rootNode.addChildNode(node)
        }

        // Studio 3-point + under-bounce rig (balanced so satin white & dark ceramics both show crisp 3D form)
        addDirectional(intensity: 960, color: NSColor(calibratedRed: 1.0, green: 0.99, blue: 0.97, alpha: 1), pos: SIMD3(7, 10, 11))
        addDirectional(intensity: 500, color: NSColor(calibratedRed: 0.85, green: 0.91, blue: 1.0, alpha: 1), pos: SIMD3(-9, 4, 7))
        addDirectional(intensity: 880, color: NSColor(calibratedRed: 0.88, green: 0.94, blue: 1.0, alpha: 1), pos: SIMD3(-3, 7, -11))
        addDirectional(intensity: 340, color: NSColor(calibratedRed: 0.65, green: 0.78, blue: 0.96, alpha: 1), pos: SIMD3(0, -8, 7))

        let ambient = SCNLight()
        ambient.type = .ambient
        ambient.intensity = 180
        ambient.color = NSColor(calibratedRed: 0.75, green: 0.82, blue: 0.92, alpha: 1)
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

        // 1. Nose & Payload (ogive stainless steel nosecone, height 1.50, y = +3.10 .. +4.60)
        let noseRoot = SCNNode()
        let noseMesh = makeOgiveGeometry(radius: r, height: 1.50, segments: 24, radialSegments: 40, material: mats.stainlessSteel)
        let noseNode = SCNNode(geometry: noseMesh)
        noseNode.position = SCNVector3(0, -0.75, 0)
        noseRoot.addChildNode(noseNode)
        // Subtle payload bay door seam collar + header tip cap
        let noseCollar = SCNNode(geometry: makeRingGeometry(radius: r * 1.006, tube: 0.012, material: mats.stainlessBrushedDark))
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
            labelOffsetY: -1.08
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
            assembledPos: SIMD3(0, 0.80, 0),
            explodedPos: SIMD3(colX[1], rowY[1], 0.15),
            explodedEuler: SIMD3(0.22, 0.0, 0),
            explodedScale: 1.78,
            isolatedScale: 2.75,
            arcOffset: SIMD3(0, -0.2, 0.9),
            labelOffsetY: -0.62,
            subParts: shipEngSub
        )

        // 6. Hot-Stage Ring (iconic vented stainless diagonal-truss interstage)
        let hsRoot = makeHotStageRingNode(radius: r * 1.01, height: 0.34, strutPairs: 14)
        let hsRig = RocketPartRig(
            id: "ss-hotstage", label: label("ss-hotstage", in: hotspots), rootNode: hsRoot,
            assembledPos: SIMD3(0, 0.62, 0),
            explodedPos: SIMD3(colX[2], rowY[1], 0.12),
            explodedEuler: SIMD3(0.36, 0.22, 0),
            explodedScale: 2.08,
            isolatedScale: 3.15,
            arcOffset: SIMD3(0.9, 0.0, 0.7),
            labelOffsetY: -0.54
        )

        // 7. Grid Fins (4 real perforated titanium/steel waffle grid fins)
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
        let finsRig = RocketPartRig(
            id: "ss-fins", label: label("ss-fins", in: hotspots), rootNode: finsRoot,
            assembledPos: SIMD3(0, 0.22, 0),
            explodedPos: SIMD3(colX[0], rowY[2] + 0.06, 0.15),
            explodedEuler: SIMD3(0.08, 0.08, 0),
            explodedScale: 1.56,
            isolatedScale: 2.45,
            arcOffset: SIMD3(-0.9, -0.4, 0.8),
            labelOffsetY: -0.68,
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
            labelOffsetY: -0.46
        )

        return [noseRig, flapsRig, tpsRig, shipTankRig, shipEngRig, hsRig, finsRig, boosterRig, bEngRig]
    }

    // MARK: - 2. Starship Mars Architecture (6 Modular 3D Subassemblies)

    private static func buildStarshipMarsParts(hotspots: [SpaceXStageHotspot]) -> [RocketPartRig] {
        let mats = SpaceXMaterialLibrary.shared

        let r: Float = 0.56
        let colX: [Float] = [-3.15, 0.0, 3.15]
        let rowY: [Float] = [1.85, -1.75]

        // 1. Habitation Deck (stainless ogive + panoramic crew observation windows)
        let habRoot = SCNNode()
        let noseNode = SCNNode(geometry: makeOgiveGeometry(radius: r, height: 2.25, segments: 24, radialSegments: 40, material: mats.stainlessSteel))
        noseNode.position = SCNVector3(0, -1.125, 0)
        habRoot.addChildNode(noseNode)

        // Panoramic arched observation window array on leeward front (+Z)
        for rowIdx in 0..<2 {
            let yPos: Float = rowIdx == 0 ? -0.18 : -0.44
            let localR = r * (rowIdx == 0 ? 0.78 : 0.90)
            let count = rowIdx == 0 ? 5 : 7
            for k in 0..<count {
                let frac = Float(k) / Float(max(1, count - 1)) - 0.5
                let a = frac * 0.85
                let win = SCNNode(geometry: SCNBox(width: 0.085, height: 0.14, length: 0.03, chamferRadius: 0.01))
                win.geometry?.materials = [mats.cabinWindow]
                win.position = SCNVector3(sin(a) * localR, yPos, cos(a) * localR)
                win.eulerAngles = SCNVector3(rowIdx == 0 ? -0.24 : -0.14, a, 0)
                habRoot.addChildNode(win)
            }
        }
        let habRig = RocketPartRig(
            id: "sm-cab", label: label("sm-cab", in: hotspots), rootNode: habRoot,
            assembledPos: SIMD3(0, 2.38, 0),
            explodedPos: SIMD3(colX[0], rowY[0], 0.1),
            explodedEuler: SIMD3(0.08, -0.24, 0),
            explodedScale: 0.95,
            isolatedScale: 1.50,
            arcOffset: SIMD3(-0.7, 0.7, 0.5),
            labelOffsetY: -1.32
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
            subParts: flapsSub
        )

        // 3. Heat Shield (4 curved hex-tile ceramic panels)
        let tpsRoot = SCNNode()
        var tpsSub: [SubPartMotion] = []
        let angles: [(Float, Float)] = [(-Float.pi * 0.45, 0), (0, Float.pi * 0.45)]
        let ys: [Float] = [0.78, -0.78]
        let exXY: [(Float, Float)] = [(-0.56, 0.56), (0.56, 0.56), (-0.56, -0.56), (0.56, -0.56)]
        for row in 0..<2 {
            for col in 0..<2 {
                let idx = row * 2 + col
                let shell = SCNNode(geometry: makeCurvedShellGeometry(
                    radius: r + 0.028, height: 1.44,
                    startAngle: angles[col].0 + Float.pi * 0.5, endAngle: angles[col].1 + Float.pi * 0.5,
                    radialSegments: 16, material: mats.heatShieldTiles
                ))
                tpsRoot.addChildNode(shell)
                tpsSub.append(SubPartMotion(
                    node: shell,
                    assembledPos: SIMD3(0, ys[row], 0),
                    explodedPos: SIMD3(exXY[idx].0, exXY[idx].1, 0),
                    explodedEuler: SIMD3(0.08, col == 0 ? 0.3 : -0.3, 0),
                    assembledScale: 1.0,
                    explodedScale: 0.72
                ))
            }
        }
        let tpsRig = RocketPartRig(
            id: "sm-tps", label: label("sm-tps", in: hotspots), rootNode: tpsRoot,
            assembledPos: SIMD3(0, -0.35, 0),
            explodedPos: SIMD3(colX[2], rowY[0], 0.08),
            explodedEuler: SIMD3(0.10, -0.18, 0),
            explodedScale: 0.96,
            isolatedScale: 1.50,
            arcOffset: SIMD3(0.9, 0.4, 0.8),
            labelOffsetY: -1.32,
            subParts: tpsSub
        )

        // 4. Methalox Tanks (split stainless barrels + ISRU quick-disconnect manifold)
        let tankRoot = SCNNode()
        let topTank = makeRingedBarrelNode(radius: r, height: 1.60, rings: 3, material: mats.stainlessSteel)
        let botTank = makeRingedBarrelNode(radius: r, height: 1.60, rings: 3, material: mats.stainlessSteel)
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
            subParts: tankSub
        )

        // 5. Mars Landing Legs (6 crush-core self-leveling legs arrayed radially)
        let legsRoot = SCNNode()
        var legsSub: [SubPartMotion] = []
        for i in 0..<6 {
            let a = Float(i) * (Float.pi * 2 / 6)
            let leg = makeLandingLegNode(length: 1.15, width: 0.14)
            legsRoot.addChildNode(leg)
            legsSub.append(SubPartMotion(
                node: leg,
                assembledPos: SIMD3(cos(a) * (r + 0.04), 0, sin(a) * (r + 0.04)),
                assembledEuler: SIMD3(0, -a + Float.pi * 0.5, 0.18),
                explodedPos: SIMD3(cos(a) * 0.92, -0.05, sin(a) * 0.92),
                explodedEuler: SIMD3(0, -a + Float.pi * 0.5, 0.52)
            ))
        }
        let legsRig = RocketPartRig(
            id: "sm-leg", label: label("sm-leg", in: hotspots), rootNode: legsRoot,
            assembledPos: SIMD3(0, -2.05, 0),
            explodedPos: SIMD3(colX[1], rowY[1], 0.12),
            explodedEuler: SIMD3(0.28, 0.25, 0),
            explodedScale: 0.92,
            isolatedScale: 1.48,
            arcOffset: SIMD3(0, -0.6, 0.7),
            labelOffsetY: -1.15,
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
            assembledPos: SIMD3(0, -2.35, 0),
            explodedPos: SIMD3(colX[2], rowY[1], 0.18),
            explodedEuler: SIMD3(-1.18, 0.12, 0),
            explodedScale: 1.48,
            isolatedScale: 2.30,
            arcOffset: SIMD3(0.8, -0.7, 0.8),
            labelOffsetY: -0.75,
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
        // Small payload satellite core inside fairing revealed when clamshell splits!
        let satBus = SCNNode(geometry: SCNBox(width: 0.24, height: 0.42, length: 0.24, chamferRadius: 0.02))
        satBus.geometry?.materials = [mats.dockingAccent]
        fairRoot.addChildNode(leftHalf); fairRoot.addChildNode(rightHalf); fairRoot.addChildNode(satBus)

        let fairSub: [SubPartMotion] = [
            SubPartMotion(node: leftHalf, assembledPos: SIMD3(0, -0.86, 0), explodedPos: SIMD3(-0.34, -0.86, 0), explodedEuler: SIMD3(0, 0, 0.08)),
            SubPartMotion(node: rightHalf, assembledPos: SIMD3(0, -0.86, 0), explodedPos: SIMD3(+0.34, -0.86, 0), explodedEuler: SIMD3(0, 0, -0.08)),
            SubPartMotion(node: satBus, assembledPos: SIMD3(0, -0.15, 0), explodedPos: SIMD3(0, -0.10, 0.08), assembledScale: 0.85, explodedScale: 1.0)
        ]
        let fairRig = RocketPartRig(
            id: "f9-fair", label: label("f9-fair", in: hotspots), rootNode: fairRoot,
            assembledPos: SIMD3(0, 3.36, 0),
            explodedPos: SIMD3(colX[0], rowY[0], 0.1),
            explodedEuler: SIMD3(0.10, -0.22, 0),
            explodedScale: 1.18,
            isolatedScale: 1.90,
            arcOffset: SIMD3(-0.7, 0.7, 0.5),
            labelOffsetY: -1.08,
            subParts: fairSub
        )

        // 2. Upper Stage & MVac
        let s2Root = SCNNode()
        let s2Tank = makeRingedBarrelNode(radius: coreR, height: 1.32, rings: 2, material: mats.falconWhite)
        s2Tank.position = SCNVector3(0, 0.22, 0)
        let mvac = makeEngineBellNode(throatR: 0.06, exitR: 0.20, height: 0.56, outerMat: mats.niobiumVac, innerMat: mats.raptorInner)
        mvac.position = SCNVector3(0, -0.68, 0)
        s2Root.addChildNode(s2Tank); s2Root.addChildNode(mvac)

        let s2Rig = RocketPartRig(
            id: "f9-s2", label: label("f9-s2", in: hotspots), rootNode: s2Root,
            assembledPos: SIMD3(0, 1.64, 0),
            explodedPos: SIMD3(colX[1], rowY[0], 0.06),
            explodedEuler: SIMD3(0.12, 0.16, 0),
            explodedScale: 1.06,
            isolatedScale: 1.85,
            arcOffset: SIMD3(0, 0.5, 0.7),
            labelOffsetY: -1.14
        )

        // 3. Interstage & 4 Titanium Grid Fins
        let interRoot = SCNNode()
        let interCyl = SCNNode(geometry: SCNCylinder(radius: CGFloat(coreR * 1.01), height: 0.76))
        interCyl.geometry?.materials = [mats.carbonComposite]
        interRoot.addChildNode(interCyl)
        var interSub: [SubPartMotion] = []
        let angles: [Float] = [0, Float.pi * 0.5, Float.pi, Float.pi * 1.5]
        for i in 0..<4 {
            let a = angles[i] + Float.pi * 0.25
            let fin = makeGridFinNode(width: 0.24, height: 0.30, depth: 0.045, cellsX: 5, cellsY: 5, material: mats.titaniumGrid)
            interRoot.addChildNode(fin)
            interSub.append(SubPartMotion(
                node: fin,
                assembledPos: SIMD3(cos(a) * (coreR + 0.04), -0.18, sin(a) * (coreR + 0.04)),
                assembledEuler: SIMD3(0, -a + Float.pi * 0.5, 0),
                explodedPos: SIMD3(cos(a) * (coreR + 0.34), 0.14, sin(a) * (coreR + 0.34)),
                explodedEuler: SIMD3(Float.pi * 0.45, -a + Float.pi * 0.5, 0),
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
            subParts: interSub
        )

        // 4. Booster Core Tanks (2 white Al-Li sections splitting side-by-side)
        let bTankRoot = SCNNode()
        let segTop = makeRingedBarrelNode(radius: coreR, height: 2.25, rings: 3, material: mats.falconWhite)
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
            subParts: bTankSub
        )

        // 5. 4 Carbon-Fiber Landing Legs (stowed flush when assembled -> deployed outward when exploded!)
        let legsRoot = SCNNode()
        var legsSub: [SubPartMotion] = []
        for i in 0..<4 {
            let a = Float(i) * (Float.pi * 0.5) + Float.pi * 0.25
            let leg = makeLandingLegNode(length: 1.18, width: 0.13)
            legsRoot.addChildNode(leg)
            legsSub.append(SubPartMotion(
                node: leg,
                assembledPos: SIMD3(cos(a) * (coreR + 0.03), 0, sin(a) * (coreR + 0.03)),
                assembledEuler: SIMD3(0, -a + Float.pi * 0.5, 0.06),
                explodedPos: SIMD3(cos(a) * 0.62, -0.10, sin(a) * 0.62),
                explodedEuler: SIMD3(0, -a + Float.pi * 0.5, 0.72)
            ))
        }
        let legsRig = RocketPartRig(
            id: "f9-legs", label: label("f9-legs", in: hotspots), rootNode: legsRoot,
            assembledPos: SIMD3(0, -3.45, 0),
            explodedPos: SIMD3(colX[1], rowY[1], 0.12),
            explodedEuler: SIMD3(0.24, 0.24, 0),
            explodedScale: 1.05,
            isolatedScale: 1.75,
            arcOffset: SIMD3(0, -0.6, 0.7),
            labelOffsetY: -1.05,
            subParts: legsSub
        )

        // 6. 9× Merlin 1D Octaweb (negative X tilt brings all 9 Merlin bells straight toward viewer!)
        let octRoot = makeOctaweb9Node(radius: coreR * 1.02)
        let octRig = RocketPartRig(
            id: "f9-eng", label: label("f9-eng", in: hotspots), rootNode: octRoot,
            assembledPos: SIMD3(0, -4.18, 0),
            explodedPos: SIMD3(colX[2], rowY[1], 0.18),
            explodedEuler: SIMD3(-1.38, 0, 0),
            explodedScale: 2.75,
            isolatedScale: 4.10,
            isolatedEuler: SIMD3(-1.16, 0.22, 0),
            arcOffset: SIMD3(0.9, -0.8, 0.9),
            labelOffsetY: -0.44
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

        // 1. Payload Fairing (split clamshell)
        let fairRoot = SCNNode()
        let lh = SCNNode(geometry: makeFairingHalfGeometry(coreR: coreR, maxR: fairingR, height: 1.66, startAngle: Float.pi * 0.5, endAngle: Float.pi * 1.5, material: mats.fairingWhite))
        let rh = SCNNode(geometry: makeFairingHalfGeometry(coreR: coreR, maxR: fairingR, height: 1.66, startAngle: -Float.pi * 0.5, endAngle: Float.pi * 0.5, material: mats.fairingWhite))
        fairRoot.addChildNode(lh); fairRoot.addChildNode(rh)
        let fairSub: [SubPartMotion] = [
            SubPartMotion(node: lh, assembledPos: SIMD3(0, -0.83, 0), explodedPos: SIMD3(-0.32, -0.83, 0), explodedEuler: SIMD3(0, 0, 0.08)),
            SubPartMotion(node: rh, assembledPos: SIMD3(0, -0.83, 0), explodedPos: SIMD3(+0.32, -0.83, 0), explodedEuler: SIMD3(0, 0, -0.08))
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
            subParts: fairSub
        )

        // 2. Upper Stage & MVac
        let s2Root = SCNNode()
        let s2Tank = makeRingedBarrelNode(radius: coreR, height: 1.28, rings: 2, material: mats.falconWhite)
        s2Tank.position = SCNVector3(0, 0.22, 0)
        let mvac = makeEngineBellNode(throatR: 0.058, exitR: 0.19, height: 0.54, outerMat: mats.niobiumVac, innerMat: mats.raptorInner)
        mvac.position = SCNVector3(0, -0.66, 0)
        s2Root.addChildNode(s2Tank); s2Root.addChildNode(mvac)
        let s2Rig = RocketPartRig(
            id: "fh-s2", label: label("fh-s2", in: hotspots), rootNode: s2Root,
            assembledPos: SIMD3(0, 1.56, 0),
            explodedPos: SIMD3(colX[1], rowY[0], 0.06),
            explodedEuler: SIMD3(0.10, 0.16, 0),
            explodedScale: 1.06,
            isolatedScale: 1.80,
            arcOffset: SIMD3(0, 0.5, 0.7),
            labelOffsetY: -1.14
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
            // Structural separation struts facing center core
            let strutTop = SCNNode(geometry: SCNBox(width: 0.14, height: 0.05, length: 0.05, chamferRadius: 0.01))
            strutTop.geometry?.materials = [mats.carbonComposite]
            strutTop.position = SCNVector3(-dir * (coreR + 0.06), 1.85, 0)
            let strutBot = strutTop.clone()
            strutBot.position = SCNVector3(-dir * (coreR + 0.06), -1.85, 0)
            n.addChildNode(tank); n.addChildNode(nose); n.addChildNode(collar); n.addChildNode(strutTop); n.addChildNode(strutBot)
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
            subParts: sideSub
        )

        // 4. Center Core (reinforced tank + black composite interstage)
        let centerRoot = SCNNode()
        let cTank = makeRingedBarrelNode(radius: coreR, height: 4.45, rings: 4, material: mats.falconWhite)
        let cInter = SCNNode(geometry: SCNCylinder(radius: CGFloat(coreR * 1.01), height: 0.72))
        cInter.geometry?.materials = [mats.carbonComposite]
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
            labelOffsetY: -2.42
        )

        // 5. Recovery Hardware (grid fins + landing legs across cores)
        let recRoot = SCNNode()
        var recSub: [SubPartMotion] = []
        let coreOffsets: [Float] = [-sideOffset, 0, sideOffset]
        for (cIdx, cx) in coreOffsets.enumerated() {
            for legIdx in 0..<2 {
                let sign: Float = legIdx == 0 ? -1 : 1
                let leg = makeLandingLegNode(length: 1.08, width: 0.12)
                recRoot.addChildNode(leg)
                let exX = Float(cIdx - 1) * 0.56 + sign * 0.16
                recSub.append(SubPartMotion(
                    node: leg,
                    assembledPos: SIMD3(cx + sign * (coreR + 0.02), -0.62, sign * 0.05),
                    assembledEuler: SIMD3(0, sign > 0 ? 0 : Float.pi, 0.06),
                    explodedPos: SIMD3(exX, -0.32, 0),
                    explodedEuler: SIMD3(0, sign > 0 ? 0 : Float.pi, 0.58)
                ))
            }
            let fin = makeGridFinNode(width: 0.22, height: 0.26, depth: 0.04, cellsX: 5, cellsY: 5, material: mats.titaniumGrid)
            recRoot.addChildNode(fin)
            recSub.append(SubPartMotion(
                node: fin,
                assembledPos: SIMD3(cx, 2.75, coreR + 0.04),
                explodedPos: SIMD3(Float(cIdx - 1) * 0.62, 0.62, 0.05),
                explodedEuler: SIMD3(0.18, 0.15, 0),
                assembledScale: 1.0,
                explodedScale: 1.38
            ))
        }
        let recRig = RocketPartRig(
            id: "fh-recovery", label: label("fh-recovery", in: hotspots), rootNode: recRoot,
            assembledPos: SIMD3(0, -2.78, 0),
            explodedPos: SIMD3(colX[1], rowY[1], 0.12),
            explodedEuler: SIMD3(0.16, 0.15, 0),
            explodedScale: 0.96,
            isolatedScale: 1.56,
            arcOffset: SIMD3(0, -0.6, 0.8),
            labelOffsetY: -1.10,
            subParts: recSub
        )

        // 6. 27× Merlin 1D (3 side-by-side 9-engine Octaweb clusters -> tilts face-on!)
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
            assembledPos: SIMD3(0, -4.16, 0),
            explodedPos: SIMD3(colX[2], rowY[1], 0.18),
            explodedEuler: SIMD3(-1.38, 0, 0),
            explodedScale: 1.42,
            isolatedScale: 2.35,
            isolatedEuler: SIMD3(-1.16, 0.20, 0),
            arcOffset: SIMD3(0.9, -0.8, 0.9),
            labelOffsetY: -0.78,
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

        // 1. Hinged Nosecone & IDSA Docking Ring
        let noseRoot = SCNNode()
        let cap = SCNNode(geometry: makeOgiveGeometry(radius: 0.44, height: 0.54, segments: 14, radialSegments: 32, material: mats.fairingWhite))
        let dockRing = SCNNode(geometry: makeRingGeometry(radius: 0.36, tube: 0.055, material: mats.dockingAccent))
        let dockCollar = SCNNode(geometry: SCNCylinder(radius: 0.34, height: 0.16))
        dockCollar.geometry?.materials = [mats.stainlessBrushedDark]
        noseRoot.addChildNode(cap); noseRoot.addChildNode(dockRing); noseRoot.addChildNode(dockCollar)
        let noseSub: [SubPartMotion] = [
            SubPartMotion(node: cap, assembledPos: SIMD3(0, 0.04, 0), explodedPos: SIMD3(-0.34, 0.32, 0), explodedEuler: SIMD3(0, 0, 0.95)),
            SubPartMotion(node: dockRing, assembledPos: SIMD3(0, 0.02, 0), explodedPos: SIMD3(0.08, -0.14, 0)),
            SubPartMotion(node: dockCollar, assembledPos: SIMD3(0, -0.06, 0), explodedPos: SIMD3(0.08, -0.22, 0))
        ]
        let noseRig = RocketPartRig(
            id: "d2-nose", label: label("d2-nose", in: hotspots), rootNode: noseRoot,
            assembledPos: SIMD3(0, 2.26, 0),
            explodedPos: SIMD3(colX[0], rowY[0], 0.15),
            explodedEuler: SIMD3(0.28, -0.22, 0),
            explodedScale: 1.42,
            isolatedScale: 2.25,
            arcOffset: SIMD3(-0.6, 0.6, 0.5),
            labelOffsetY: -0.78,
            subParts: noseSub
        )

        // 2. Pressurized Crew Capsule + PICA-X Heat Shield + Crew Windows
        let capRoot = SCNNode()
        let hull = SCNNode(geometry: makeDragonCapsuleGeometry(bottomR: baseR, topR: 0.44, height: 1.98, material: mats.fairingWhite))
        hull.position = SCNVector3(0, -0.99, 0)
        // PICA-X charcoal heat shield base
        let pica = SCNNode(geometry: SCNCylinder(radius: CGFloat(baseR * 1.005), height: 0.20))
        pica.geometry?.materials = [mats.heatShieldTiles]
        pica.position = SCNVector3(0, -0.96, 0)
        // Crew windows & hatch accent (mounted cleanly proud of the capsule taper)
        for a in [-0.36, 0.36] as [Float] {
            let win = SCNNode(geometry: SCNBox(width: 0.20, height: 0.13, length: 0.06, chamferRadius: 0.03))
            win.geometry?.materials = [mats.cabinWindow]
            win.position = SCNVector3(sin(a) * 0.76, 0.14, cos(a) * 0.76)
            win.eulerAngles = SCNVector3(-0.27, a, 0)
            capRoot.addChildNode(win)
        }
        capRoot.addChildNode(hull); capRoot.addChildNode(pica)
        let capRig = RocketPartRig(
            id: "d2-cap", label: label("d2-cap", in: hotspots), rootNode: capRoot,
            assembledPos: SIMD3(0, 1.24, 0),
            explodedPos: SIMD3(colX[1], rowY[0], 0.08),
            explodedEuler: SIMD3(0.14, -0.24, 0),
            explodedScale: 0.88,
            isolatedScale: 1.48,
            arcOffset: SIMD3(0.7, 0.4, 0.6),
            labelOffsetY: -1.16
        )

        // 3. SuperDraco Launch Escape Pods (4 paired thruster nacelles = 8 engines)
        let sdRoot = SCNNode()
        var sdSub: [SubPartMotion] = []
        for i in 0..<4 {
            let a = Float(i) * (Float.pi * 0.5) + Float.pi * 0.25
            let pod = SCNNode()
            let fairing = SCNNode(geometry: SCNBox(width: 0.28, height: 0.62, length: 0.18, chamferRadius: 0.06))
            fairing.geometry?.materials = [mats.carbonComposite]
            pod.addChildNode(fairing)
            for s in [-0.075, 0.075] as [Float] {
                let noz = makeEngineBellNode(throatR: 0.024, exitR: 0.052, height: 0.16, outerMat: mats.raptorBell, innerMat: mats.raptorInner)
                noz.position = SCNVector3(s, -0.34, 0.04)
                noz.eulerAngles = SCNVector3(0.22, 0, 0)
                pod.addChildNode(noz)
            }
            sdRoot.addChildNode(pod)
            sdSub.append(SubPartMotion(
                node: pod,
                assembledPos: SIMD3(cos(a) * (baseR * 0.90), 0, sin(a) * (baseR * 0.90)),
                assembledEuler: SIMD3(0.24, -a + Float.pi * 0.5, 0),
                explodedPos: SIMD3(cos(a) * 0.92, 0, sin(a) * 0.92),
                explodedEuler: SIMD3(0.18, -a + Float.pi * 0.5, 0)
            ))
        }
        let sdRig = RocketPartRig(
            id: "d2-sd", label: label("d2-sd", in: hotspots), rootNode: sdRoot,
            assembledPos: SIMD3(0, 0.80, 0),
            explodedPos: SIMD3(colX[0], rowY[1], 0.14),
            explodedEuler: SIMD3(0.28, 0.28, 0),
            explodedScale: 0.96,
            isolatedScale: 1.56,
            arcOffset: SIMD3(-0.7, -0.5, 0.7),
            labelOffsetY: -0.96,
            subParts: sdSub
        )

        // 4. Service Trunk & Wrapped Solar Arrays + 4 Aero Fins
        let trunkRoot = SCNNode()
        let trunkCyl = SCNNode(geometry: SCNCylinder(radius: CGFloat(baseR), height: 1.92))
        trunkCyl.geometry?.materials = [mats.solarPanel]
        let topCollar = SCNNode(geometry: makeRingGeometry(radius: baseR * 1.005, tube: 0.032, material: mats.stainlessBrushedDark))
        topCollar.position = SCNVector3(0, 0.95, 0)
        trunkRoot.addChildNode(trunkCyl); trunkRoot.addChildNode(topCollar)
        for i in 0..<4 {
            let a = Float(i) * (Float.pi * 0.5)
            let fin = SCNNode(geometry: SCNBox(width: 0.04, height: 1.72, length: 0.22, chamferRadius: 0.01))
            fin.geometry?.materials = [mats.fairingWhite]
            fin.position = SCNVector3(cos(a) * (baseR + 0.09), 0, sin(a) * (baseR + 0.09))
            fin.eulerAngles = SCNVector3(0, -a + Float.pi * 0.5, 0)
            trunkRoot.addChildNode(fin)
        }
        let trunkRig = RocketPartRig(
            id: "d2-trunk", label: label("d2-trunk", in: hotspots), rootNode: trunkRoot,
            assembledPos: SIMD3(0, -1.04, 0),
            explodedPos: SIMD3(colX[1], rowY[1], 0.08),
            explodedEuler: SIMD3(0.16, 0.52, 0),
            explodedScale: 0.84,
            isolatedScale: 1.40,
            arcOffset: SIMD3(0.7, -0.6, 0.5),
            labelOffsetY: -1.16
        )

        return [noseRig, capRig, sdRig, trunkRig]
    }

    // MARK: - 6. Falcon 1 (4 Modular 3D Subassemblies)

    private static func buildFalcon1Parts(hotspots: [SpaceXStageHotspot]) -> [RocketPartRig] {
        let mats = SpaceXMaterialLibrary.shared

        let coreR: Float = 0.26
        let colX: [Float] = [-2.55, 2.55]
        let rowY: [Float] = [1.55, -1.55]

        // 1. Payload Fairing (split 1.5m clamshell)
        let fairRoot = SCNNode()
        let lh = SCNNode(geometry: makeFairingHalfGeometry(coreR: coreR, maxR: coreR * 1.12, height: 1.45, startAngle: Float.pi * 0.5, endAngle: Float.pi * 1.5, material: mats.fairingWhite))
        let rh = SCNNode(geometry: makeFairingHalfGeometry(coreR: coreR, maxR: coreR * 1.12, height: 1.45, startAngle: -Float.pi * 0.5, endAngle: Float.pi * 0.5, material: mats.fairingWhite))
        fairRoot.addChildNode(lh); fairRoot.addChildNode(rh)
        let fairSub: [SubPartMotion] = [
            SubPartMotion(node: lh, assembledPos: SIMD3(0, -0.725, 0), explodedPos: SIMD3(-0.28, -0.725, 0), explodedEuler: SIMD3(0, 0, 0.08)),
            SubPartMotion(node: rh, assembledPos: SIMD3(0, -0.725, 0), explodedPos: SIMD3(+0.28, -0.725, 0), explodedEuler: SIMD3(0, 0, -0.08))
        ]
        let fairRig = RocketPartRig(
            id: "f1-fairing", label: label("f1-fairing", in: hotspots), rootNode: fairRoot,
            assembledPos: SIMD3(0, 3.10, 0),
            explodedPos: SIMD3(colX[0], rowY[0], 0.1),
            explodedEuler: SIMD3(0.10, -0.22, 0),
            explodedScale: 1.25,
            isolatedScale: 2.0,
            arcOffset: SIMD3(-0.6, 0.6, 0.4),
            labelOffsetY: -0.98,
            subParts: fairSub
        )

        // 2. Stage 2 & Kestrel Engine
        let s2Root = SCNNode()
        let s2Tank = makeRingedBarrelNode(radius: coreR, height: 1.28, rings: 2, material: mats.stainlessSteel)
        s2Tank.position = SCNVector3(0, 0.20, 0)
        let kestrel = makeEngineBellNode(throatR: 0.045, exitR: 0.145, height: 0.44, outerMat: mats.niobiumVac, innerMat: mats.raptorInner)
        kestrel.position = SCNVector3(0, -0.62, 0)
        s2Root.addChildNode(s2Tank); s2Root.addChildNode(kestrel)
        let s2Rig = RocketPartRig(
            id: "f1-s2", label: label("f1-s2", in: hotspots), rootNode: s2Root,
            assembledPos: SIMD3(0, 1.56, 0),
            explodedPos: SIMD3(colX[1], rowY[0], 0.08),
            explodedEuler: SIMD3(0.12, 0.22, 0),
            explodedScale: 1.08,
            isolatedScale: 1.75,
            arcOffset: SIMD3(0.7, 0.4, 0.6),
            labelOffsetY: -1.10
        )

        // 3. Stage 1 Al-Li Tank + Black Interstage Collar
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
            labelOffsetY: -2.05
        )

        // 4. Merlin 1C Engine + Turbopump Roll-Control Exhaust Pipe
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
            assembledPos: SIMD3(0, -3.45, 0),
            explodedPos: SIMD3(colX[1], rowY[1], 0.16),
            explodedEuler: SIMD3(0.32, -0.35, 0),
            explodedScale: 2.25,
            isolatedScale: 3.45,
            arcOffset: SIMD3(0.7, -0.6, 0.8),
            labelOffsetY: -0.52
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
        let cols = radialSegments + 1
        var vertices: [SCNVector3] = []
        var normals: [SCNVector3] = []
        var uvs: [CGPoint] = []
        vertices.reserveCapacity(rows * cols)
        normals.reserveCapacity(rows * cols)
        uvs.reserveCapacity(rows * cols)

        let totalH = max(0.001, (profile.last?.y ?? 1) - (profile.first?.y ?? 0))
        let y0 = profile.first?.y ?? 0

        for i in 0..<rows {
            let p = profile[i]
            let prev = profile[max(0, i - 1)]
            let next = profile[min(rows - 1, i + 1)]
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
        var profile: [(Float, Float)] = []
        for i in 0...segments {
            let t = Float(i) / Float(segments) // 0 = base, 1 = tip
            let y = t * height
            // Smooth tangent-ogive aerospace curve
            let r = max(0.004, radius * pow(max(0, 1 - pow(t, 1.85)), 0.52))
            profile.append((r, y))
        }
        return makeLatheGeometry(profile: profile, radialSegments: radialSegments, material: material)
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

    /// True parabolic De Laval rocket nozzle bell with throat manifold ring & darkened interior.
    static func makeEngineBellNode(
        throatR: Float,
        exitR: Float,
        height: Float,
        outerMat: SCNMaterial,
        innerMat: SCNMaterial
    ) -> SCNNode {
        var profile: [(Float, Float)] = []
        let steps = 12
        for i in 0...steps {
            let t = Float(i) / Float(steps) // 0 = exit lip (bottom), 1 = throat/chamber (top)
            let y = (t - 0.5) * height
            let bell = pow(1 - t, 0.58)
            let r = throatR + (exitR - throatR) * bell
            profile.append((r, y))
        }
        let outer = SCNNode(geometry: makeLatheGeometry(profile: profile, radialSegments: 20, material: outerMat))

        // Slightly inset dark interior cone for hollow bell depth
        let innerProfile = profile.map { (max(0.004, $0.0 * 0.90), $0.1 - 0.004) }
        let inner = SCNNode(geometry: makeLatheGeometry(profile: innerProfile, radialSegments: 16, material: innerMat))

        // Regenerative cooling manifold collar ring around throat
        let collar = SCNNode(geometry: makeRingGeometry(radius: throatR * 1.18, tube: throatR * 0.22, material: SpaceXMaterialLibrary.shared.stainlessBrushedDark))
        collar.position = SCNVector3(0, height * 0.42, 0)

        let root = SCNNode()
        root.addChildNode(outer)
        root.addChildNode(inner)
        root.addChildNode(collar)
        return root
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
            for i in 1..<rings {
                let frac = Float(i) / Float(rings) - 0.5
                let seam = SCNNode(geometry: makeRingGeometry(radius: radius * 1.003, tube: 0.006, material: flangeMat))
                seam.position = SCNVector3(0, frac * height, 0)
                node.addChildNode(seam)
            }
        }
        return node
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

        // Alternating V-truss diagonal vents around full 360° circumference
        let stepAngle = (Float.pi * 2) / Float(strutPairs)
        let strutR = radius * 0.955
        let yTop = height * 0.5 - flangeH * 0.6
        let yBot = -height * 0.5 + flangeH * 0.6

        for i in 0..<strutPairs {
            let a0 = Float(i) * stepAngle
            let aMid = a0 + stepAngle * 0.5
            let a1 = a0 + stepAngle

            let pBot0 = SIMD3<Float>(cos(a0) * strutR, yBot, sin(a0) * strutR)
            let pTopMid = SIMD3<Float>(cos(aMid) * strutR, yTop, sin(aMid) * strutR)
            let pBot1 = SIMD3<Float>(cos(a1) * strutR, yBot, sin(a1) * strutR)

            root.addChildNode(makeStrutNode(from: pBot0, to: pTopMid, radius: 0.014, material: mats.stainlessSteel))
            root.addChildNode(makeStrutNode(from: pTopMid, to: pBot1, radius: 0.014, material: mats.stainlessSteel))
        }
        return root
    }

    static func makeStrutNode(from a: SIMD3<Float>, to b: SIMD3<Float>, radius: Float, material: SCNMaterial) -> SCNNode {
        let diff = b - a
        let dist = simd_length(diff)
        let cyl = SCNCylinder(radius: CGFloat(radius), height: CGFloat(dist))
        cyl.radialSegmentCount = 8
        cyl.materials = [material]
        let node = SCNNode(geometry: cyl)
        let mid = (a + b) * 0.5
        node.position = SCNVector3(mid.x, mid.y, mid.z)
        let dir = simd_normalize(diff)
        let up = SIMD3<Float>(0, 1, 0)
        let quat = simd_quatf(from: up, to: dir)
        node.simdOrientation = quat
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

        // Internal waffle crossbars
        for ix in 1..<cellsX {
            let x = -width * 0.5 + width * (Float(ix) / Float(cellsX))
            let bar = SCNNode(geometry: SCNBox(width: CGFloat(barThick), height: CGFloat(height), length: CGFloat(depth * 0.92), chamferRadius: 0))
            bar.geometry?.materials = [material]
            bar.position = SCNVector3(x, 0, 0)
            root.addChildNode(bar)
        }
        for iy in 1..<cellsY {
            let y = -height * 0.5 + height * (Float(iy) / Float(cellsY))
            let bar = SCNNode(geometry: SCNBox(width: CGFloat(width), height: CGFloat(barThick), length: CGFloat(depth * 0.92), chamferRadius: 0))
            bar.geometry?.materials = [material]
            bar.position = SCNVector3(0, y, 0)
            root.addChildNode(bar)
        }

        // Cylindrical actuator mounting shaft
        let shaft = SCNNode(geometry: SCNCylinder(radius: CGFloat(depth * 0.42), height: CGFloat(width * 0.34)))
        shaft.geometry?.materials = [SpaceXMaterialLibrary.shared.stainlessBrushedDark]
        shaft.eulerAngles = SCNVector3(0, 0, Float.pi * 0.5)
        shaft.position = SCNVector3(-width * 0.62, 0, 0)
        root.addChildNode(shaft)

        return root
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
    static func makeLandingLegNode(length: Float, width: Float) -> SCNNode {
        let mats = SpaceXMaterialLibrary.shared
        let root = SCNNode()

        let body = SCNNode(geometry: SCNBox(width: CGFloat(width), height: CGFloat(length), length: CGFloat(width * 0.52), chamferRadius: CGFloat(width * 0.22)))
        body.geometry?.materials = [mats.carbonComposite]

        let strut = SCNNode(geometry: SCNCylinder(radius: CGFloat(width * 0.16), height: CGFloat(length * 0.72)))
        strut.geometry?.materials = [mats.stainlessSteel]
        strut.position = SCNVector3(0, length * 0.08, -width * 0.36)
        strut.eulerAngles = SCNVector3(0.18, 0, 0)

        let foot = SCNNode(geometry: SCNCylinder(radius: CGFloat(width * 0.58), height: 0.03))
        foot.geometry?.materials = [mats.titaniumGrid]
        foot.position = SCNVector3(0, -length * 0.5, 0)

        root.addChildNode(body); root.addChildNode(strut); root.addChildNode(foot)
        return root
    }

    /// Exact Super Heavy 33-Raptor cluster: 20 outer + 10 mid + 3 center concentric rings.
    static func makeRaptorCluster33Node(radius: Float) -> SCNNode {
        let mats = SpaceXMaterialLibrary.shared
        let root = SCNNode()

        // Aft thermal heat-shielded thrust puck baseplate
        let puck = SCNNode(geometry: SCNCylinder(radius: CGFloat(radius * 0.98), height: 0.055))
        puck.geometry?.materials = [mats.titaniumGrid]
        puck.position = SCNVector3(0, 0.09, 0)
        root.addChildNode(puck)

        let rings: [(count: Int, radFrac: Float, phase: Float)] = [
            (20, 0.84, 0),
            (10, 0.50, Float.pi / 10),
            (3,  0.19, Float.pi / 6)
        ]

        for ring in rings {
            let rr = radius * ring.radFrac
            for i in 0..<ring.count {
                let a = Float(i) * (Float.pi * 2 / Float(ring.count)) + ring.phase
                let bell = makeEngineBellNode(throatR: 0.017, exitR: 0.038, height: 0.145, outerMat: mats.raptorBell, innerMat: mats.raptorInner)
                bell.position = SCNVector3(cos(a) * rr, -0.02, sin(a) * rr)
                root.addChildNode(bell)
            }
        }
        return root
    }

    /// Exact Falcon 9 Octaweb: 8 perimeter + 1 center Merlin 1D engine bells.
    static func makeOctaweb9Node(radius: Float) -> SCNNode {
        let mats = SpaceXMaterialLibrary.shared
        let root = SCNNode()

        let shield = SCNNode(geometry: SCNCylinder(radius: CGFloat(radius * 0.98), height: 0.06))
        shield.geometry?.materials = [mats.carbonComposite]
        shield.position = SCNVector3(0, 0.09, 0)
        root.addChildNode(shield)

        let center = makeEngineBellNode(throatR: 0.022, exitR: 0.048, height: 0.17, outerMat: mats.raptorBell, innerMat: mats.raptorInner)
        center.position = SCNVector3(0, -0.02, 0)
        root.addChildNode(center)

        for i in 0..<8 {
            let a = Float(i) * (Float.pi * 2 / 8)
            let bell = makeEngineBellNode(throatR: 0.021, exitR: 0.046, height: 0.165, outerMat: mats.raptorBell, innerMat: mats.raptorInner)
            bell.position = SCNVector3(cos(a) * radius * 0.68, -0.02, sin(a) * radius * 0.68)
            root.addChildNode(bell)
        }
        return root
    }
}
