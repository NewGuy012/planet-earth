import Foundation
import AppKit
import SceneKit
import simd
import AtlasCore

// MARK: - Lineup Item Descriptor (shared between Rocket Fleet & Engine Compare lineups)

struct StudioLineupItem {
    let id: String
    let label: String
    let subtext: String
    let node: SCNNode
}

// MARK: - Engine-Specific Procedural PBR Materials

@MainActor
final class SpaceXEngineMaterials {
    static let shared = SpaceXEngineMaterials()

    let raptor3Bell: SCNMaterial
    let raptor2Bell: SCNMaterial
    let raptor1Bell: SCNMaterial
    let inconelSatin: SCNMaterial
    let inconelDark: SCNMaterial
    let copperChamber: SCNMaterial
    let merlinBell: SCNMaterial
    let mvacSkirt: SCNMaterial
    let mvacInnerEmber: SCNMaterial
    let ablativeChamber: SCNMaterial
    let niobiumBright: SCNMaterial
    let redLineAccent: SCNMaterial
    let silverPlumbing: SCNMaterial
    let bellInteriorDark: SCNMaterial

    private init() {
        let baseMats = SpaceXMaterialLibrary.shared
        let ribNormal = baseMats.raptorBell.normal.contents

        raptor3Bell = Self.makeNozzleMaterial(
            baseRGB: (0.12, 0.13, 0.15),
            heatBandRGB: (0.16, 0.17, 0.20),
            stencil: "1",
            metalness: 0.78,
            roughness: 0.36,
            ribNormal: ribNormal
        )
        raptor2Bell = Self.makeNozzleMaterial(
            baseRGB: (0.37, 0.41, 0.38),
            heatBandRGB: (0.31, 0.34, 0.33),
            stencil: "569",
            metalness: 0.64,
            roughness: 0.48,
            ribNormal: ribNormal
        )
        raptor1Bell = Self.makeNozzleMaterial(
            baseRGB: (0.33, 0.30, 0.23),
            heatBandRGB: (0.24, 0.22, 0.18),
            stencil: nil,
            metalness: 0.76,
            roughness: 0.38,
            ribNormal: ribNormal
        )

        inconelSatin = SpaceXMaterialLibrary.pbrMaterial(
            diffuse: NSColor(calibratedRed: 0.44, green: 0.46, blue: 0.50, alpha: 1),
            metalness: 0.88,
            roughness: 0.32,
            doubleSided: true
        )
        inconelDark = SpaceXMaterialLibrary.pbrMaterial(
            diffuse: NSColor(calibratedRed: 0.18, green: 0.19, blue: 0.22, alpha: 1),
            metalness: 0.84,
            roughness: 0.38,
            doubleSided: true
        )
        copperChamber = SpaceXMaterialLibrary.pbrMaterial(
            diffuse: NSColor(calibratedRed: 0.64, green: 0.44, blue: 0.32, alpha: 1),
            metalness: 0.90,
            roughness: 0.26,
            doubleSided: true
        )
        merlinBell = Self.makeNozzleMaterial(
            baseRGB: (0.34, 0.37, 0.42),
            heatBandRGB: (0.26, 0.28, 0.33),
            stencil: nil,
            metalness: 0.86,
            roughness: 0.28,
            ribNormal: ribNormal
        )
        mvacSkirt = Self.makeNozzleMaterial(
            baseRGB: (0.19, 0.20, 0.24),
            heatBandRGB: (0.28, 0.23, 0.22),
            stencil: nil,
            metalness: 0.85,
            roughness: 0.30,
            ribNormal: ribNormal
        )
        mvacInnerEmber = SpaceXMaterialLibrary.pbrMaterial(
            diffuse: NSColor(calibratedRed: 0.14, green: 0.11, blue: 0.12, alpha: 1),
            metalness: 0.68,
            roughness: 0.46,
            doubleSided: true
        )
        mvacInnerEmber.emission.contents = NSColor(calibratedRed: 0.24, green: 0.06, blue: 0.02, alpha: 1)

        ablativeChamber = SpaceXMaterialLibrary.pbrMaterial(
            diffuse: NSColor(calibratedRed: 0.16, green: 0.14, blue: 0.13, alpha: 1),
            metalness: 0.12,
            roughness: 0.78,
            doubleSided: true
        )
        niobiumBright = Self.makeNozzleMaterial(
            baseRGB: (0.50, 0.52, 0.57),
            heatBandRGB: (0.42, 0.44, 0.49),
            stencil: nil,
            metalness: 0.88,
            roughness: 0.24,
            ribNormal: ribNormal
        )
        redLineAccent = SpaceXMaterialLibrary.pbrMaterial(
            diffuse: NSColor(calibratedRed: 0.78, green: 0.20, blue: 0.16, alpha: 1),
            metalness: 0.22,
            roughness: 0.42,
            doubleSided: true
        )
        silverPlumbing = SpaceXMaterialLibrary.pbrMaterial(
            diffuse: NSColor(calibratedRed: 0.74, green: 0.77, blue: 0.82, alpha: 1),
            metalness: 0.94,
            roughness: 0.20,
            doubleSided: true
        )
        bellInteriorDark = SpaceXMaterialLibrary.pbrMaterial(
            diffuse: NSColor(calibratedRed: 0.06, green: 0.07, blue: 0.09, alpha: 1),
            metalness: 0.65,
            roughness: 0.48,
            doubleSided: true
        )
    }

    private static func makeNozzleMaterial(
        baseRGB: (CGFloat, CGFloat, CGFloat),
        heatBandRGB: (CGFloat, CGFloat, CGFloat),
        stencil: String?,
        metalness: CGFloat,
        roughness: CGFloat,
        ribNormal: Any?
    ) -> SCNMaterial {
        let tex = SpaceXMaterialLibrary.drawImage(width: 512, height: 256) { ctx, size in
            let cs = CGColorSpaceCreateDeviceRGB()
            let colors: [CGColor] = [
                CGColor(red: baseRGB.0 * 0.82, green: baseRGB.1 * 0.82, blue: baseRGB.2 * 0.84, alpha: 1),
                CGColor(red: baseRGB.0, green: baseRGB.1, blue: baseRGB.2, alpha: 1),
                CGColor(red: heatBandRGB.0, green: heatBandRGB.1, blue: heatBandRGB.2, alpha: 1),
                CGColor(red: baseRGB.0 * 0.88, green: baseRGB.1 * 0.88, blue: baseRGB.2 * 0.90, alpha: 1)
            ]
            if let grad = CGGradient(colorsSpace: cs, colors: colors as CFArray, locations: [0, 0.35, 0.74, 1]) {
                ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: size.height), options: [])
            }
            // Fine vertical regenerative cooling micro-channels
            ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.055))
            ctx.setLineWidth(1.0)
            for x in stride(from: CGFloat(0), to: size.width, by: 4) {
                ctx.move(to: CGPoint(x: x, y: 0))
                ctx.addLine(to: CGPoint(x: x, y: size.height))
            }
            ctx.strokePath()

            // Subtle circumferential weld seams
            ctx.setStrokeColor(CGColor(red: 0, green: 0, blue: 0, alpha: 0.22))
            ctx.setLineWidth(2.0)
            for frac in [0.14, 0.48, 0.78] as [CGFloat] {
                let y = size.height * frac
                ctx.move(to: CGPoint(x: 0, y: y))
                ctx.addLine(to: CGPoint(x: size.width, y: y))
            }
            ctx.strokePath()

            // Authentic SpaceX white stencil marking centered on the front (+Z -> u = 0.25) face of the lathe bell.
            // Lathe theta sweeps +X -> +Z -> -X as u increases, so mirror X and flip Y to match v=0 bottom / v=1 top.
            if let stencil {
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.monospacedSystemFont(ofSize: 44, weight: .heavy),
                    .foregroundColor: NSColor(calibratedWhite: 0.96, alpha: 0.90)
                ]
                let str = NSAttributedString(string: stencil, attributes: attrs)
                let strSize = str.size()
                ctx.saveGState()
                ctx.translateBy(x: size.width * 0.25, y: size.height * 0.56)
                ctx.scaleBy(x: -1.0, y: -1.0)
                str.draw(at: CGPoint(x: -strSize.width * 0.5, y: -strSize.height * 0.5))
                ctx.restoreGState()
            }
        }
        let mat = SpaceXMaterialLibrary.pbrMaterial(diffuse: tex, metalness: metalness, roughness: roughness, doubleSided: true)
        if let ribNormal {
            mat.normal.contents = ribNormal
            mat.normal.intensity = 0.42
        }
        mat.diffuse.mipFilter = .linear
        return mat
    }
}

// MARK: - Procedural 3D SpaceX Engine Scene Builder

@MainActor
enum SpaceXEngineSceneBuilder {

    static func buildEngineScene(for engine: SpaceXEngine) -> BuiltRocketScene {
        let scene = SpaceXRocketSceneBuilder.makeBaseStudioScene()
        let root = SCNNode()
        root.name = "engineRoot"
        scene.rootNode.addChildNode(root)

        let parts = buildParts(for: engine)
        SpaceXRocketSceneBuilder.assembleParts(parts, into: root)

        let (vMin, _) = root.boundingBox
        let mats = SpaceXMaterialLibrary.shared
        let floorRadius: Float = (engine.id == .raptorVac || engine.id == .merlinVac) ? 2.5 : 2.1
        let floorPlane = SCNPlane(width: CGFloat(floorRadius * 2.2), height: CGFloat(floorRadius * 2.2))
        floorPlane.materials = [mats.turntableDisc]
        let stageFloorNode = SCNNode(geometry: floorPlane)
        stageFloorNode.eulerAngles = SCNVector3(-Float.pi * 0.5, 0, 0)
        stageFloorNode.position = SCNVector3(0, Float(vMin.y) - 0.03, 0)
        stageFloorNode.castsShadow = false
        scene.rootNode.addChildNode(stageFloorNode)

        let (assembledDist, explodedDist, isolatedDist, defaultYaw): (Float, Float, Float, Float) = switch engine.id {
        case .raptor3:    (9.4, 11.4, 4.4, -0.32)
        case .raptorVac:  (10.8, 12.6, 4.8, -0.30)
        case .merlin1D:   (9.6, 11.4, 4.4, -0.44)
        case .merlinVac:  (10.8, 12.6, 4.8, -0.42)
        case .kestrel:    (9.2, 10.8, 4.2, -0.36)
        case .superDraco: (8.8, 10.6, 4.2, -0.48)
        case .draco:      (8.4, 10.2, 4.0, -0.36)
        case .methoxRCS:  (8.8, 10.6, 4.2, -0.40)
        }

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

    /// Builds either the iconic Raptor 1 / 2 / 3 side-by-side evolution showcase or the 1:1 All-Engines scale lineup.
    static func buildCompareScene(mode: SpaceXEngineCompareMode) -> (scene: SCNScene, items: [StudioLineupItem], cameraDist: Float, focusY: Float) {
        let scene = SpaceXRocketSceneBuilder.makeBaseStudioScene()
        let baseMats = SpaceXMaterialLibrary.shared

        let floorWidth: CGFloat = mode == .raptorEvolution ? 14 : 24
        let floorPlane = SCNPlane(width: floorWidth, height: 10)
        floorPlane.materials = [baseMats.studioFloor]
        let floorNode = SCNNode(geometry: floorPlane)
        floorNode.eulerAngles = SCNVector3(-Float.pi * 0.5, 0, 0)
        floorNode.position = SCNVector3(0, 0, 0)
        scene.rootNode.addChildNode(floorNode)

        switch mode {
        case .raptorEvolution:
            let specs: [(gen: Int, label: String, sub: String, x: Float, height: Float)] = [
                (1, "Raptor 1", "185 tf · 2,080 kg", -3.2, 3.65),
                (2, "Raptor 2", "230 tf · 1,630 kg",  0.0, 3.45),
                (3, "Raptor 3", "250–280 tf · 1,525 kg", 3.2, 3.25)
            ]
            var items: [StudioLineupItem] = []
            for spec in specs {
                let rawNode: SCNNode
                if spec.gen == 3 {
                    let holder = SCNNode()
                    SpaceXRocketSceneBuilder.assembleParts(buildRaptor3Parts(hotspots: SpaceXEngineCatalog.engine(id: .raptor3).hotspots), into: holder)
                    rawNode = holder
                } else {
                    rawNode = buildLegacyRaptorNode(generation: spec.gen)
                }
                let wrapper = normalizeForLineup(node: rawNode, targetHeight: spec.height, xPos: spec.x, tagID: SpaceXEngineID.raptor3.rawValue)
                scene.rootNode.addChildNode(wrapper)
                items.append(StudioLineupItem(id: SpaceXEngineID.raptor3.rawValue, label: spec.label, subtext: spec.sub, node: wrapper))
            }
            return (scene, items, 11.4, 1.75)

        case .fleetScale:
            // True physical height scale: RVac (4.3 m) = 5.4 scene units -> 1.256 units/m
            let unitsPerMeter: Float = 5.4 / 4.3
            let ordered: [SpaceXEngineID] = [.draco, .superDraco, .methoxRCS, .kestrel, .merlin1D, .raptor3, .merlinVac, .raptorVac]
            let xs: [Float] = [-7.6, -6.2, -4.6, -2.8, -0.8, 1.5, 4.2, 7.2]
            var items: [StudioLineupItem] = []
            for (idx, eid) in ordered.enumerated() {
                let eng = SpaceXEngineCatalog.engine(id: eid)
                let holder = SCNNode()
                SpaceXRocketSceneBuilder.assembleParts(buildParts(for: eng), into: holder)
                let targetH = max(0.55, Float(eng.heightMeters) * unitsPerMeter)
                let wrapper = normalizeForLineup(node: holder, targetHeight: targetH, xPos: xs[idx], tagID: eid.rawValue)
                scene.rootNode.addChildNode(wrapper)
                items.append(StudioLineupItem(
                    id: eid.rawValue,
                    label: eng.shortName,
                    subtext: String(format: "%.1f m · %@", eng.heightMeters, eng.thrust.components(separatedBy: " (").first ?? eng.thrust),
                    node: wrapper
                ))
            }
            return (scene, items, 18.8, 2.3)
        }
    }

    private static func normalizeForLineup(node: SCNNode, targetHeight: Float, xPos: Float, tagID: String) -> SCNNode {
        let (bMin, bMax) = node.boundingBox
        let rawH = max(0.1, Float(bMax.y - bMin.y))
        let s = targetHeight / rawH
        let wrapper = SCNNode()
        node.scale = SCNVector3(s, s, s)
        node.position = SCNVector3(0, -Float(bMin.y) * s, 0)
        wrapper.addChildNode(node)
        wrapper.position = SCNVector3(xPos, 0, 0)
        tagSubtree(wrapper, name: "lineup:\(tagID)")
        return wrapper
    }

    private static func tagSubtree(_ node: SCNNode, name: String) {
        node.name = name
        for c in node.childNodes { tagSubtree(c, name: name) }
    }

    private static func label(_ id: String, in hotspots: [SpaceXStageHotspot]) -> String {
        hotspots.first { $0.id == id }?.label ?? id
    }

    private static func buildParts(for engine: SpaceXEngine) -> [RocketPartRig] {
        switch engine.id {
        case .raptor3:    buildRaptor3Parts(hotspots: engine.hotspots)
        case .raptorVac:  buildRaptorVacParts(hotspots: engine.hotspots)
        case .merlin1D:   buildMerlin1DParts(hotspots: engine.hotspots)
        case .merlinVac:  buildMerlinVacParts(hotspots: engine.hotspots)
        case .kestrel:    buildKestrelParts(hotspots: engine.hotspots)
        case .superDraco: buildSuperDracoParts(hotspots: engine.hotspots)
        case .draco:      buildDracoParts(hotspots: engine.hotspots)
        case .methoxRCS:  buildMethoxRCSParts(hotspots: engine.hotspots)
        }
    }

    // MARK: - 1. Raptor 3 (Sleek Shieldless 350-Bar FFSC Methalox)

    private static func buildRaptor3Parts(hotspots: [SpaceXStageHotspot]) -> [RocketPartRig] {
        let m = SpaceXEngineMaterials.shared
        let base = SpaceXMaterialLibrary.shared

        // Part 1: Top Gimbal Yoke & Coaxial Propellant Inlets
        let gimbalNode = SCNNode()
        let topCollar = SCNNode(geometry: SCNCylinder(radius: 0.24, height: 0.36))
        topCollar.geometry?.materials = [m.inconelDark]
        topCollar.position = SCNVector3(0, 0.22, 0)
        gimbalNode.addChildNode(topCollar)
        let yokeCap = SCNNode(geometry: SCNCylinder(radius: 0.16, height: 0.28))
        yokeCap.geometry?.materials = [m.inconelSatin]
        yokeCap.position = SCNVector3(0, 0.50, 0)
        gimbalNode.addChildNode(yokeCap)
        gimbalNode.addChildNode(makeBoltedFlange(radius: 0.29, height: 0.06, bolts: 14, y: 0.04, mat: m.inconelSatin))
        gimbalNode.addChildNode(makeBoltedFlange(radius: 0.23, height: 0.05, bolts: 10, y: 0.40, mat: base.stainlessSteel))
        // Twin compact electric TVC gimbal struts
        gimbalNode.addChildNode(SpaceXRocketSceneBuilder.makeStrutNode(from: SIMD3(0.24, 0.44, 0.18), to: SIMD3(0.42, -0.02, 0.24), radius: 0.032, material: m.silverPlumbing))
        gimbalNode.addChildNode(SpaceXRocketSceneBuilder.makeStrutNode(from: SIMD3(-0.24, 0.44, 0.18), to: SIMD3(-0.42, -0.02, 0.24), radius: 0.032, material: m.silverPlumbing))

        // Part 2: Dual Full-Flow Preburners (LOX-rich axial + CH4-rich side)
        let preburnNode = SCNNode()
        let oxPre = SCNNode(geometry: SCNCylinder(radius: 0.25, height: 0.48))
        oxPre.geometry?.materials = [m.inconelDark]
        oxPre.position = SCNVector3(-0.08, 0.05, 0)
        preburnNode.addChildNode(oxPre)
        let ch4Pre = SCNNode(geometry: SCNCylinder(radius: 0.18, height: 0.42))
        ch4Pre.geometry?.materials = [m.inconelSatin]
        ch4Pre.position = SCNVector3(0.28, -0.02, 0.06)
        preburnNode.addChildNode(ch4Pre)
        // Compact welded injector bosses (Raptor 3 signature clean bolted-free look)
        for i in 0..<6 {
            let a = Float(i) * (.pi / 3)
            let boss = SCNNode(geometry: SCNCylinder(radius: 0.045, height: 0.14))
            boss.geometry?.materials = [m.inconelSatin]
            boss.position = SCNVector3(-0.08 + cos(a) * 0.24, 0.12, sin(a) * 0.24)
            preburnNode.addChildNode(boss)
        }
        preburnNode.addChildNode(makeBoltedFlange(radius: 0.34, height: 0.07, bolts: 16, y: -0.22, mat: m.inconelDark))

        // Part 3: Dual Integrated Turbopumps + Signature Sweeping Raptor 3 Side Downcomer
        let pumpNode = SCNNode()
        let centralCore = SCNNode(geometry: SCNCylinder(radius: 0.24, height: 0.44))
        centralCore.geometry?.materials = [m.inconelDark]
        centralCore.position = SCNVector3(0, -0.02, 0)
        pumpNode.addChildNode(centralCore)
        let loxVolute = makeTurbopumpVolute(radius: 0.34, height: 0.28, mat: m.inconelDark, accent: m.inconelSatin)
        loxVolute.position = SCNVector3(-0.10, 0.14, 0.02)
        pumpNode.addChildNode(loxVolute)
        let ch4Volute = makeTurbopumpVolute(radius: 0.26, height: 0.24, mat: m.inconelSatin, accent: m.inconelDark)
        ch4Volute.position = SCNVector3(0.32, 0.14, 0.08)
        pumpNode.addChildNode(ch4Volute)
        // Signature Raptor 3 sweeping dark curved CH4 transfer downcomer (iconic right-hand curve in SpaceX photo)
        pumpNode.addChildNode(makeCurvedPipe(
            points: [
                SIMD3(0.44, 0.18, 0.06),
                SIMD3(0.60, 0.02, 0.10),
                SIMD3(0.60, -0.24, 0.12),
                SIMD3(0.46, -0.46, 0.10),
                SIMD3(0.28, -0.54, 0.08)
            ],
            radius: 0.082,
            material: m.inconelDark
        ))
        // Opposite integrated compact hot-gas manifold elbow
        pumpNode.addChildNode(makeCurvedPipe(
            points: [
                SIMD3(-0.34, 0.14, 0.0),
                SIMD3(-0.44, -0.08, 0.04),
                SIMD3(-0.30, -0.28, 0.06)
            ],
            radius: 0.068,
            material: m.inconelDark
        ))

        // Part 4: 350-Bar Integrated Combustion Chamber & Throat
        let chamberNode = SCNNode()
        let chamberProfile: [(Float, Float)] = [
            (0.32, -0.42),
            (0.28, -0.22),
            (0.42,  0.04),
            (0.46,  0.24),
            (0.44,  0.42)
        ]
        let chamberOuter = SCNNode(geometry: SpaceXRocketSceneBuilder.makeLatheGeometry(profile: chamberProfile, radialSegments: 40, material: m.inconelDark))
        chamberNode.addChildNode(chamberOuter)
        // Internal copper-alloy liner accent visible on explode/isolate
        let liner = SCNNode(geometry: SCNCylinder(radius: 0.34, height: 0.42))
        liner.geometry?.materials = [m.copperChamber]
        liner.position = SCNVector3(0, 0.16, 0)
        chamberNode.addChildNode(liner)
        chamberNode.addChildNode(makeBoltedFlange(radius: 0.49, height: 0.08, bolts: 20, y: 0.38, mat: m.inconelSatin))
        chamberNode.addChildNode(SCNNode(geometry: SpaceXRocketSceneBuilder.makeRingGeometry(radius: 0.33, tube: 0.042, material: m.inconelDark)))

        // Part 5: Shieldless Regenerative Parabolic Bell Nozzle (with white stencil "1")
        let nozzleNode = makeDetailedBellNode(
            throatR: 0.32,
            exitR: 1.06,
            height: 1.72,
            outerMat: m.raptor3Bell,
            innerMat: m.bellInteriorDark,
            hoopFractions: [0.10, 0.86],
            hoopMat: m.inconelDark
        )

        return [
            RocketPartRig(
                id: "r3-gimbal", label: label("r3-gimbal", in: hotspots), rootNode: gimbalNode,
                assembledPos: SIMD3(0, 1.44, 0), explodedPos: SIMD3(0, 2.75, 0),
                calloutAnchorOffset: SIMD3(-0.24, 0.30, 0), calloutSide: .left, focusDistance: 4.4
            ),
            RocketPartRig(
                id: "r3-preburn", label: label("r3-preburn", in: hotspots), rootNode: preburnNode,
                assembledPos: SIMD3(0, 1.14, 0), explodedPos: SIMD3(0, 1.85, 0),
                calloutAnchorOffset: SIMD3(0.32, 0.04, 0), calloutSide: .right, focusDistance: 4.6
            ),
            RocketPartRig(
                id: "r3-pumps", label: label("r3-pumps", in: hotspots), rootNode: pumpNode,
                assembledPos: SIMD3(0, 0.72, 0), explodedPos: SIMD3(0, 0.88, 0),
                calloutAnchorOffset: SIMD3(0.58, -0.06, 0), calloutSide: .right, focusDistance: 4.8
            ),
            RocketPartRig(
                id: "r3-chamber", label: label("r3-chamber", in: hotspots), rootNode: chamberNode,
                assembledPos: SIMD3(0, 0.24, 0), explodedPos: SIMD3(0, -0.18, 0),
                calloutAnchorOffset: SIMD3(-0.46, 0.08, 0), calloutSide: .left, focusDistance: 4.6
            ),
            RocketPartRig(
                id: "r3-nozzle", label: label("r3-nozzle", in: hotspots), rootNode: nozzleNode,
                assembledPos: SIMD3(0, -0.98, 0), explodedPos: SIMD3(0, -1.78, 0),
                calloutAnchorOffset: SIMD3(0.84, -0.18, 0), calloutSide: .right, focusDistance: 5.4
            )
        ]
    }

    // MARK: - Legacy Raptor 1 & Raptor 2 Builders (for the 3D Raptor 1–2–3 Evolution Lineup)

    private static func buildLegacyRaptorNode(generation: Int) -> SCNNode {
        let m = SpaceXEngineMaterials.shared
        let base = SpaceXMaterialLibrary.shared
        let root = SCNNode()

        let bellMat = (generation == 1) ? m.raptor1Bell : m.raptor2Bell
        let bell = makeDetailedBellNode(
            throatR: 0.34,
            exitR: 1.06,
            height: 1.72,
            outerMat: bellMat,
            innerMat: m.bellInteriorDark,
            hoopFractions: generation == 1 ? [0.10, 0.52, 0.84] : [0.10, 0.78],
            hoopMat: generation == 1 ? base.stainlessBrushedDark : m.inconelSatin
        )
        bell.position = SCNVector3(0, -0.98, 0)
        root.addChildNode(bell)

        // Core chamber & powerhead
        let core = SCNNode(geometry: SCNCylinder(radius: 0.38, height: 1.35))
        core.geometry?.materials = [generation == 1 ? base.stainlessBrushedDark : m.inconelSatin]
        core.position = SCNVector3(0, 0.56, 0)
        root.addChildNode(core)

        let topCap = SCNNode(geometry: SCNCylinder(radius: 0.22, height: 0.42))
        topCap.geometry?.materials = [generation == 1 ? m.silverPlumbing : base.stainlessSteel]
        topCap.position = SCNVector3(0, 1.46, 0)
        root.addChildNode(topCap)

        if generation == 1 {
            // Raptor 1 signature dense external stainless plumbing, flanges, and sensor bundles
            root.addChildNode(makeBoltedFlange(radius: 0.64, height: 0.08, bolts: 20, y: 1.32, mat: m.silverPlumbing))
            root.addChildNode(makeBoltedFlange(radius: 0.56, height: 0.07, bolts: 16, y: 0.74, mat: m.silverPlumbing))
            root.addChildNode(makeBoltedFlange(radius: 0.50, height: 0.07, bolts: 16, y: 0.20, mat: base.stainlessSteel))
            for i in 0..<12 {
                let a = Float(i) * (Float.pi * 2 / 12)
                let r1: Float = 0.48 + Float(i % 3) * 0.09
                let r2: Float = 0.42 + Float((i + 1) % 3) * 0.11
                let pipe = makeCurvedPipe(
                    points: [
                        SIMD3(cos(a) * r1, 1.28, sin(a) * r1),
                        SIMD3(cos(a + 0.35) * (r2 + 0.08), 0.80, sin(a + 0.35) * (r2 + 0.08)),
                        SIMD3(cos(a + 0.55) * r1, 0.32, sin(a + 0.55) * r1),
                        SIMD3(cos(a + 0.20) * 0.38, -0.08, sin(a + 0.20) * 0.38)
                    ],
                    radius: (i % 3 == 0) ? 0.055 : 0.026,
                    material: (i % 2 == 0) ? m.silverPlumbing : base.stainlessSteel
                )
                root.addChildNode(pipe)
            }
            // Protruding angled external sensor & bleed manifolds
            root.addChildNode(SpaceXRocketSceneBuilder.makeStrutNode(from: SIMD3(0.42, 1.05, 0.22), to: SIMD3(0.68, 1.54, 0.18), radius: 0.032, material: m.silverPlumbing))
            root.addChildNode(SpaceXRocketSceneBuilder.makeStrutNode(from: SIMD3(-0.46, 0.86, 0.16), to: SIMD3(-0.72, 1.18, 0.26), radius: 0.028, material: m.silverPlumbing))
        } else {
            // Raptor 2 streamlined upper plumbing with signature red instrumentation harness & side downcomer
            let redCap = SCNNode(geometry: SCNCylinder(radius: 0.23, height: 0.06))
            redCap.geometry?.materials = [m.redLineAccent]
            redCap.position = SCNVector3(0, 1.66, 0)
            root.addChildNode(redCap)

            let controlBox = SCNNode(geometry: SCNBox(width: 0.28, height: 0.34, length: 0.18, chamferRadius: 0.03))
            controlBox.geometry?.materials = [base.stainlessSteel]
            controlBox.position = SCNVector3(-0.02, 0.72, 0.44)
            root.addChildNode(controlBox)

            // Signature red cryo-harness arcs wrapping powerhead
            for side: Float in [-1, 1] {
                root.addChildNode(makeCurvedPipe(
                    points: [
                        SIMD3(side * 0.16, 1.18, 0.34),
                        SIMD3(side * 0.52, 0.94, 0.26),
                        SIMD3(side * 0.54, 0.52, 0.22),
                        SIMD3(side * 0.28, 0.30, 0.32)
                    ],
                    radius: 0.028,
                    material: m.redLineAccent
                ))
            }
            // Diagonal metallic transfer pipe on right
            root.addChildNode(makeCurvedPipe(
                points: [
                    SIMD3(0.46, 0.86, 0.14),
                    SIMD3(0.62, 0.48, 0.18),
                    SIMD3(0.36, 0.06, 0.22)
                ],
                radius: 0.072,
                material: m.silverPlumbing
            ))
        }
        return root
    }

    // MARK: - 2. Raptor Vacuum (RVac — 2.3 m Actively Cooled Vacuum Bell)

    private static func buildRaptorVacParts(hotspots: [SpaceXStageHotspot]) -> [RocketPartRig] {
        let m = SpaceXEngineMaterials.shared
        let base = SpaceXMaterialLibrary.shared

        // Fixed perimeter mount
        let mountNode = SCNNode()
        let ring = SCNNode(geometry: SCNTube(innerRadius: 0.34, outerRadius: 0.48, height: 0.24))
        ring.geometry?.materials = [m.inconelSatin]
        mountNode.addChildNode(ring)
        mountNode.addChildNode(makeBoltedFlange(radius: 0.52, height: 0.06, bolts: 18, y: 0.12, mat: base.stainlessSteel))

        // Compact shared Raptor 3 powerhead
        let powerhead = SCNNode()
        let body = SCNNode(geometry: SCNCylinder(radius: 0.30, height: 0.68))
        body.geometry?.materials = [m.inconelDark]
        powerhead.addChildNode(body)
        let pump = makeTurbopumpVolute(radius: 0.24, height: 0.22, mat: m.inconelSatin, accent: m.inconelDark)
        pump.position = SCNVector3(0.30, -0.06, 0.06)
        powerhead.addChildNode(pump)
        powerhead.addChildNode(makeCurvedPipe(
            points: [SIMD3(0.42, -0.04, 0.06), SIMD3(0.56, -0.34, 0.10), SIMD3(0.34, -0.62, 0.06)],
            radius: 0.066,
            material: m.inconelDark
        ))

        // High-pressure throat & chamber
        let chamber = SCNNode()
        let profile: [(Float, Float)] = [(0.30, -0.44), (0.24, -0.26), (0.36, 0.04), (0.38, 0.32)]
        chamber.addChildNode(SCNNode(geometry: SpaceXRocketSceneBuilder.makeLatheGeometry(profile: profile, radialSegments: 40, material: m.inconelDark)))
        chamber.addChildNode(makeBoltedFlange(radius: 0.42, height: 0.06, bolts: 16, y: 0.30, mat: m.inconelSatin))

        // Towering 2.3 m actively cooled stainless regenerative vacuum bell with stiffening rings
        let vacBell = makeDetailedBellNode(
            throatR: 0.30,
            exitR: 1.56,
            height: 2.75,
            outerMat: base.stainlessSteel,
            innerMat: m.bellInteriorDark,
            hoopFractions: [0.08, 0.24, 0.42, 0.60, 0.78, 0.90],
            hoopMat: m.inconelDark
        )

        return [
            RocketPartRig(
                id: "rv-mount", label: label("rv-mount", in: hotspots), rootNode: mountNode,
                assembledPos: SIMD3(0, 2.08, 0), explodedPos: SIMD3(0, 3.05, 0),
                calloutAnchorOffset: SIMD3(-0.46, 0.04, 0), calloutSide: .left, focusDistance: 5.0
            ),
            RocketPartRig(
                id: "rv-powerhead", label: label("rv-powerhead", in: hotspots), rootNode: powerhead,
                assembledPos: SIMD3(0, 1.58, 0), explodedPos: SIMD3(0, 2.15, 0),
                calloutAnchorOffset: SIMD3(0.46, 0.0, 0), calloutSide: .right, focusDistance: 5.0
            ),
            RocketPartRig(
                id: "rv-chamber", label: label("rv-chamber", in: hotspots), rootNode: chamber,
                assembledPos: SIMD3(0, 0.92, 0), explodedPos: SIMD3(0, 1.05, 0),
                calloutAnchorOffset: SIMD3(-0.38, 0.0, 0), calloutSide: .left, focusDistance: 5.0
            ),
            RocketPartRig(
                id: "rv-bell", label: label("rv-bell", in: hotspots), rootNode: vacBell,
                assembledPos: SIMD3(0, -0.82, 0), explodedPos: SIMD3(0, -1.35, 0),
                calloutAnchorOffset: SIMD3(1.22, -0.20, 0), calloutSide: .right, focusDistance: 6.4
            )
        ]
    }

    // MARK: - 3. Merlin 1D (Kerolox Gas-Generator + Side GG Exhaust Stub)

    private static func buildMerlin1DParts(hotspots: [SpaceXStageHotspot]) -> [RocketPartRig] {
        let m = SpaceXEngineMaterials.shared
        let base = SpaceXMaterialLibrary.shared

        // Gimbal & dual hydraulic RP-1 TVC actuators
        let tvcNode = SCNNode()
        let yoke = SCNNode(geometry: SCNCylinder(radius: 0.22, height: 0.44))
        yoke.geometry?.materials = [m.inconelSatin]
        yoke.position = SCNVector3(0, 0.20, 0)
        tvcNode.addChildNode(yoke)
        let neck = SCNNode(geometry: SCNCylinder(radius: 0.26, height: 0.24))
        neck.geometry?.materials = [m.inconelDark]
        neck.position = SCNVector3(0, -0.08, 0)
        tvcNode.addChildNode(neck)
        tvcNode.addChildNode(makeBoltedFlange(radius: 0.32, height: 0.06, bolts: 14, y: 0.02, mat: base.stainlessSteel))
        for side: Float in [-1, 1] {
            let act = SpaceXRocketSceneBuilder.makeStrutNode(
                from: SIMD3(side * 0.24, 0.36, 0.14),
                to: SIMD3(side * 0.42, -0.26, 0.18),
                radius: 0.036,
                material: m.silverPlumbing
            )
            tvcNode.addChildNode(act)
            let sleeve = SpaceXRocketSceneBuilder.makeStrutNode(
                from: SIMD3(side * 0.28, 0.26, 0.15),
                to: SIMD3(side * 0.38, -0.08, 0.17),
                radius: 0.056,
                material: m.inconelDark
            )
            tvcNode.addChildNode(sleeve)
        }

        // Single-shaft turbopump + fuel-rich gas generator sphere
        let ggNode = SCNNode()
        let pumpBody = makeTurbopumpVolute(radius: 0.30, height: 0.44, mat: m.inconelSatin, accent: base.stainlessBrushedDark)
        pumpBody.position = SCNVector3(0.42, 0.08, 0.04)
        ggNode.addChildNode(pumpBody)
        let ggSphere = SCNNode(geometry: SCNSphere(radius: 0.19))
        ggSphere.geometry?.materials = [m.inconelDark]
        ggSphere.position = SCNVector3(0.32, 0.40, 0.18)
        ggNode.addChildNode(ggSphere)
        // LOX & RP-1 transfer ducts into main pintle chamber
        ggNode.addChildNode(makeCurvedPipe(
            points: [SIMD3(0.30, 0.08, 0.04), SIMD3(0.12, 0.18, 0.06), SIMD3(0, 0.06, 0)],
            radius: 0.075,
            material: m.silverPlumbing
        ))
        ggNode.addChildNode(makeCurvedPipe(
            points: [SIMD3(0.42, -0.10, 0.02), SIMD3(0.32, -0.34, 0.12), SIMD3(0.12, -0.44, 0.10)],
            radius: 0.062,
            material: base.stainlessSteel
        ))

        // Coaxial pintle combustion chamber
        let chamberNode = SCNNode()
        let profile: [(Float, Float)] = [(0.27, -0.38), (0.24, -0.18), (0.39, 0.14), (0.38, 0.36)]
        chamberNode.addChildNode(SCNNode(geometry: SpaceXRocketSceneBuilder.makeLatheGeometry(profile: profile, radialSegments: 40, material: m.merlinBell)))
        let pintleCap = SCNNode(geometry: SCNCylinder(radius: 0.32, height: 0.14))
        pintleCap.geometry?.materials = [m.copperChamber]
        pintleCap.position = SCNVector3(0, 0.40, 0)
        chamberNode.addChildNode(pintleCap)
        chamberNode.addChildNode(makeBoltedFlange(radius: 0.43, height: 0.06, bolts: 16, y: 0.34, mat: m.inconelSatin))

        // Regenerative bell + unmistakable side gas-generator exhaust stub pipe!
        let nozzleNode = makeDetailedBellNode(
            throatR: 0.27,
            exitR: 0.86,
            height: 1.72,
            outerMat: m.merlinBell,
            innerMat: m.bellInteriorDark,
            hoopFractions: [0.10, 0.34, 0.58, 0.80],
            hoopMat: m.inconelSatin
        )
        // Iconic Merlin 1D side gas-generator exhaust pipe running continuously from turbopump outlet down beside the bell
        let ggExhaust = makeCurvedPipe(
            points: [
                SIMD3(0.46, 1.76, 0.06),
                SIMD3(0.68, 1.30, 0.10),
                SIMD3(0.74, 0.42, 0.10),
                SIMD3(0.84, -0.58, 0.10)
            ],
            radius: 0.102,
            material: m.inconelDark
        )
        nozzleNode.addChildNode(ggExhaust)
        let ggLip = SCNNode(geometry: SpaceXRocketSceneBuilder.makeRingGeometry(radius: 0.112, tube: 0.018, material: m.inconelSatin))
        ggLip.position = SCNVector3(0.84, -0.58, 0.10)
        nozzleNode.addChildNode(ggLip)

        return [
            RocketPartRig(
                id: "m1d-tvc", label: label("m1d-tvc", in: hotspots), rootNode: tvcNode,
                assembledPos: SIMD3(0, 1.04, 0), explodedPos: SIMD3(0, 2.38, 0),
                calloutAnchorOffset: SIMD3(-0.40, 0.12, 0), calloutSide: .left, focusDistance: 4.5
            ),
            RocketPartRig(
                id: "m1d-gg", label: label("m1d-gg", in: hotspots), rootNode: ggNode,
                assembledPos: SIMD3(0, 0.90, 0), explodedPos: SIMD3(0.32, 1.35, 0),
                calloutAnchorOffset: SIMD3(0.64, 0.16, 0), calloutSide: .right, focusDistance: 4.6
            ),
            RocketPartRig(
                id: "m1d-chamber", label: label("m1d-chamber", in: hotspots), rootNode: chamberNode,
                assembledPos: SIMD3(0, 0.42, 0), explodedPos: SIMD3(0, 0.12, 0),
                calloutAnchorOffset: SIMD3(-0.40, 0.04, 0), calloutSide: .left, focusDistance: 4.4
            ),
            RocketPartRig(
                id: "m1d-nozzle", label: label("m1d-nozzle", in: hotspots), rootNode: nozzleNode,
                assembledPos: SIMD3(0, -0.82, 0), explodedPos: SIMD3(0, -1.55, 0),
                calloutAnchorOffset: SIMD3(0.86, -0.26, 0), calloutSide: .right, focusDistance: 5.2
            )
        ]
    }

    // MARK: - 4. Merlin Vacuum (MVac — 165:1 Niobium Radiative Skirt + Film-Cool Manifold)

    private static func buildMerlinVacParts(hotspots: [SpaceXStageHotspot]) -> [RocketPartRig] {
        let m = SpaceXEngineMaterials.shared
        let base = SpaceXMaterialLibrary.shared

        // Upper stage gimbal mount
        let mountNode = SCNNode()
        let hub = SCNNode(geometry: SCNCylinder(radius: 0.24, height: 0.36))
        hub.geometry?.materials = [m.inconelSatin]
        mountNode.addChildNode(hub)
        let mountBase = SCNNode(geometry: SCNCylinder(radius: 0.32, height: 0.12))
        mountBase.geometry?.materials = [m.inconelDark]
        mountBase.position = SCNVector3(0, -0.18, 0)
        mountNode.addChildNode(mountBase)
        for side: Float in [-1, 1] {
            mountNode.addChildNode(SpaceXRocketSceneBuilder.makeStrutNode(
                from: SIMD3(side * 0.22, 0.16, 0.14),
                to: SIMD3(side * 0.40, -0.30, 0.16),
                radius: 0.036,
                material: m.silverPlumbing
            ))
        }

        // Merlin turbopump + signature toroidal gas-generator film-cool diffuser duct
        let ggNode = SCNNode()
        let pump = makeTurbopumpVolute(radius: 0.26, height: 0.36, mat: m.inconelSatin, accent: m.inconelDark)
        pump.position = SCNVector3(0.42, 0.16, 0.06)
        ggNode.addChildNode(pump)
        // Curved GG exhaust pipe routing cleanly into toroidal film-cool collar
        ggNode.addChildNode(makeCurvedPipe(
            points: [SIMD3(0.48, -0.02, 0.08), SIMD3(0.64, -0.34, 0.10), SIMD3(0.54, -0.66, 0.06)],
            radius: 0.082,
            material: m.inconelDark
        ))
        let diffuserRing = SCNNode(geometry: SpaceXRocketSceneBuilder.makeRingGeometry(radius: 0.50, tube: 0.082, material: m.inconelSatin))
        diffuserRing.position = SCNVector3(0, -0.66, 0)
        ggNode.addChildNode(diffuserRing)

        // Cooled upper chamber & throat
        let chamberNode = SCNNode()
        let profile: [(Float, Float)] = [(0.44, -0.44), (0.24, -0.18), (0.35, 0.08), (0.34, 0.36)]
        chamberNode.addChildNode(SCNNode(geometry: SpaceXRocketSceneBuilder.makeLatheGeometry(profile: profile, radialSegments: 40, material: m.merlinBell)))
        chamberNode.addChildNode(makeBoltedFlange(radius: 0.46, height: 0.06, bolts: 16, y: -0.42, mat: base.stainlessSteel))

        // Massive 2.5 m radiatively cooled niobium-alloy vacuum extension skirt
        let skirtNode = makeDetailedBellNode(
            throatR: 0.44,
            exitR: 1.62,
            height: 2.52,
            outerMat: m.mvacSkirt,
            innerMat: m.mvacInnerEmber,
            hoopFractions: [0.06, 0.24, 0.44, 0.64, 0.84],
            hoopMat: m.inconelSatin
        )

        return [
            RocketPartRig(
                id: "mv-mount", label: label("mv-mount", in: hotspots), rootNode: mountNode,
                assembledPos: SIMD3(0, 1.78, 0), explodedPos: SIMD3(0, 2.95, 0),
                calloutAnchorOffset: SIMD3(-0.38, 0.0, 0), calloutSide: .left, focusDistance: 4.8
            ),
            RocketPartRig(
                id: "mv-gg", label: label("mv-gg", in: hotspots), rootNode: ggNode,
                assembledPos: SIMD3(0, 1.48, 0), explodedPos: SIMD3(0.26, 1.92, 0),
                calloutAnchorOffset: SIMD3(0.60, -0.18, 0), calloutSide: .right, focusDistance: 5.0
            ),
            RocketPartRig(
                id: "mv-chamber", label: label("mv-chamber", in: hotspots), rootNode: chamberNode,
                assembledPos: SIMD3(0, 1.24, 0), explodedPos: SIMD3(0, 0.96, 0),
                calloutAnchorOffset: SIMD3(-0.38, 0.0, 0), calloutSide: .left, focusDistance: 4.8
            ),
            RocketPartRig(
                id: "mv-skirt", label: label("mv-skirt", in: hotspots), rootNode: skirtNode,
                assembledPos: SIMD3(0, -0.44, 0), explodedPos: SIMD3(0, -1.28, 0),
                calloutAnchorOffset: SIMD3(1.26, -0.22, 0), calloutSide: .right, focusDistance: 6.4
            )
        ]
    }

    // MARK: - 5. Kestrel (Falcon 1 Historical Pressure-Fed Ablative + Niobium)

    private static func buildKestrelParts(hotspots: [SpaceXStageHotspot]) -> [RocketPartRig] {
        let m = SpaceXEngineMaterials.shared
        let base = SpaceXMaterialLibrary.shared

        // Pressure-fed feed manifold & dual propellant valves (NO turbopump!)
        let feedNode = SCNNode()
        let dome = SCNNode(geometry: SCNSphere(radius: 0.30))
        dome.geometry?.materials = [base.stainlessSteel]
        dome.scale = SCNVector3(1, 0.65, 1)
        feedNode.addChildNode(dome)
        for side: Float in [-1, 1] {
            let valve = SCNNode(geometry: SCNCylinder(radius: 0.10, height: 0.28))
            valve.geometry?.materials = [m.inconelSatin]
            valve.position = SCNVector3(side * 0.28, 0.16, 0.06)
            feedNode.addChildNode(valve)
            feedNode.addChildNode(makeCurvedPipe(
                points: [SIMD3(side * 0.28, 0.30, 0.06), SIMD3(side * 0.16, 0.44, 0.02), SIMD3(side * 0.10, 0.56, 0)],
                radius: 0.044,
                material: m.silverPlumbing
            ))
        }
        // Titanium helium heat exchanger coil wrapped cleanly at top
        let hxCoil = SCNNode(geometry: SpaceXRocketSceneBuilder.makeRingGeometry(radius: 0.34, tube: 0.026, material: base.dockingAccent))
        hxCoil.position = SCNVector3(0, -0.02, 0)
        feedNode.addChildNode(hxCoil)

        // Matte charcoal-brown ablatively cooled carbon-phenolic chamber & throat
        let chamberNode = SCNNode()
        let chProfile: [(Float, Float)] = [(0.28, -0.40), (0.22, -0.22), (0.37, 0.10), (0.36, 0.38)]
        chamberNode.addChildNode(SCNNode(geometry: SpaceXRocketSceneBuilder.makeLatheGeometry(profile: chProfile, radialSegments: 36, material: m.ablativeChamber)))
        chamberNode.addChildNode(makeBoltedFlange(radius: 0.40, height: 0.06, bolts: 14, y: 0.36, mat: m.inconelSatin))
        chamberNode.addChildNode(makeBoltedFlange(radius: 0.32, height: 0.05, bolts: 12, y: -0.38, mat: m.niobiumBright))

        // Bright radiatively cooled niobium-alloy vacuum extension nozzle
        let nozzleNode = makeDetailedBellNode(
            throatR: 0.28,
            exitR: 1.02,
            height: 1.72,
            outerMat: m.niobiumBright,
            innerMat: m.mvacInnerEmber,
            hoopFractions: [0.08, 0.48],
            hoopMat: base.stainlessBrushedDark
        )

        // Dual slender electromechanical TVC actuators
        let tvcNode = SCNNode()
        for side: Float in [-1, 1] {
            let rod = SpaceXRocketSceneBuilder.makeStrutNode(
                from: SIMD3(side * 0.42, 0.42, 0.12),
                to: SIMD3(side * 0.54, -0.36, 0.16),
                radius: 0.028,
                material: m.silverPlumbing
            )
            tvcNode.addChildNode(rod)
            let motor = SCNNode(geometry: SCNCylinder(radius: 0.065, height: 0.22))
            motor.geometry?.materials = [m.inconelDark]
            motor.position = SCNVector3(side * 0.44, 0.30, 0.13)
            motor.eulerAngles = SCNVector3(0, 0, side * 0.14)
            tvcNode.addChildNode(motor)
        }

        return [
            RocketPartRig(
                id: "ks-feed", label: label("ks-feed", in: hotspots), rootNode: feedNode,
                assembledPos: SIMD3(0, 1.32, 0), explodedPos: SIMD3(0, 2.25, 0),
                calloutAnchorOffset: SIMD3(-0.34, 0.16, 0), calloutSide: .left, focusDistance: 4.2
            ),
            RocketPartRig(
                id: "ks-chamber", label: label("ks-chamber", in: hotspots), rootNode: chamberNode,
                assembledPos: SIMD3(0, 0.72, 0), explodedPos: SIMD3(0, 0.85, 0),
                calloutAnchorOffset: SIMD3(-0.38, 0.0, 0), calloutSide: .left, focusDistance: 4.2
            ),
            RocketPartRig(
                id: "ks-tvc", label: label("ks-tvc", in: hotspots), rootNode: tvcNode,
                assembledPos: SIMD3(0, 0.82, 0), explodedPos: SIMD3(0.55, 0.82, 0),
                calloutAnchorOffset: SIMD3(0.54, 0.04, 0), calloutSide: .right, focusDistance: 4.4
            ),
            RocketPartRig(
                id: "ks-nozzle", label: label("ks-nozzle", in: hotspots), rootNode: nozzleNode,
                assembledPos: SIMD3(0, -0.56, 0), explodedPos: SIMD3(0, -1.32, 0),
                calloutAnchorOffset: SIMD3(0.76, -0.20, 0), calloutSide: .right, focusDistance: 4.8
            )
        ]
    }

    // MARK: - 6. SuperDraco (Twin 3D-Printed DMLS Inconel Abort Pod)

    private static func buildSuperDracoParts(hotspots: [SpaceXStageHotspot]) -> [RocketPartRig] {
        let m = SpaceXEngineMaterials.shared
        let base = SpaceXMaterialLibrary.shared

        // Dual-redundancy hypergolic high-pressure valve manifold
        let valveNode = SCNNode()
        let block = SCNNode(geometry: SCNBox(width: 1.02, height: 0.30, length: 0.42, chamferRadius: 0.06))
        block.geometry?.materials = [m.inconelDark]
        valveNode.addChildNode(block)
        for side: Float in [-0.34, 0.34] {
            let cap = SCNNode(geometry: SCNCylinder(radius: 0.14, height: 0.24))
            cap.geometry?.materials = [m.silverPlumbing]
            cap.position = SCNVector3(side, 0.22, 0)
            valveNode.addChildNode(cap)
            valveNode.addChildNode(makeCurvedPipe(
                points: [SIMD3(side, 0.34, 0), SIMD3(side * 0.72, 0.56, -0.06), SIMD3(side * 0.45, 0.68, -0.10)],
                radius: 0.046,
                material: m.silverPlumbing
            ))
        }

        // Twin 3D-printed DMLS Inconel combustion chambers
        let chamberNode = SCNNode()
        for side: Float in [-0.38, 0.38] {
            let ch = SCNNode(geometry: SCNCylinder(radius: 0.26, height: 0.64))
            ch.geometry?.materials = [m.inconelSatin]
            ch.position = SCNVector3(side, 0, 0)
            chamberNode.addChildNode(ch)
            // Organic additive-manufactured external regen ribs
            for ry: Float in [-0.18, 0.0, 0.18] {
                let rib = SCNNode(geometry: SpaceXRocketSceneBuilder.makeRingGeometry(radius: 0.275, tube: 0.022, material: m.inconelDark))
                rib.position = SCNVector3(side, ry, 0)
                chamberNode.addChildNode(rib)
            }
        }
        // Structural bridge joining twin DMLS chambers
        let bridge = SCNNode(geometry: SCNBox(width: 0.56, height: 0.36, length: 0.28, chamferRadius: 0.06))
        bridge.geometry?.materials = [m.inconelSatin]
        chamberNode.addChildNode(bridge)

        // Twin canted stubby regen bells (authentic 15° Crew Dragon escape cant) with seamless throat joints
        let nozzleNode = SCNNode()
        for side: Float in [-0.38, 0.38] {
            let joint = SCNNode(geometry: SCNSphere(radius: 0.22))
            joint.geometry?.materials = [m.inconelDark]
            joint.position = SCNVector3(side, 0.38, 0.0)
            nozzleNode.addChildNode(joint)

            let bell = makeDetailedBellNode(
                throatR: 0.19,
                exitR: 0.44,
                height: 0.86,
                outerMat: m.inconelSatin,
                innerMat: m.bellInteriorDark,
                hoopFractions: [0.10, 0.78],
                hoopMat: m.inconelDark
            )
            bell.position = SCNVector3(side, -0.02, 0.10)
            bell.eulerAngles = SCNVector3(0.24, 0, 0)
            nozzleNode.addChildNode(bell)
        }

        // Aerodynamic cutaway Crew Dragon sidewall nacelle shroud
        let nacelleNode = SCNNode()
        let backShell = SCNNode(geometry: SCNBox(width: 1.56, height: 1.98, length: 0.30, chamferRadius: 0.14))
        backShell.geometry?.materials = [base.dragonHull]
        backShell.position = SCNVector3(0, 0.14, -0.44)
        nacelleNode.addChildNode(backShell)
        for side: Float in [-0.74, 0.74] {
            let cheek = SCNNode(geometry: SCNBox(width: 0.14, height: 1.82, length: 0.64, chamferRadius: 0.06))
            cheek.geometry?.materials = [base.carbonComposite]
            cheek.position = SCNVector3(side, 0.08, -0.18)
            nacelleNode.addChildNode(cheek)
        }

        return [
            RocketPartRig(
                id: "sd-valves", label: label("sd-valves", in: hotspots), rootNode: valveNode,
                assembledPos: SIMD3(0, 0.74, 0), explodedPos: SIMD3(0, 1.82, 0),
                calloutAnchorOffset: SIMD3(-0.52, 0.08, 0), calloutSide: .left, focusDistance: 4.2
            ),
            RocketPartRig(
                id: "sd-chamber", label: label("sd-chamber", in: hotspots), rootNode: chamberNode,
                assembledPos: SIMD3(0, 0.28, 0), explodedPos: SIMD3(0, 0.42, 0.28),
                calloutAnchorOffset: SIMD3(0.62, 0.0, 0), calloutSide: .right, focusDistance: 4.2
            ),
            RocketPartRig(
                id: "sd-nozzle", label: label("sd-nozzle", in: hotspots), rootNode: nozzleNode,
                assembledPos: SIMD3(0, -0.34, 0.02), explodedPos: SIMD3(0, -1.08, 0.34),
                calloutAnchorOffset: SIMD3(0.76, -0.12, 0.16), calloutSide: .right, focusDistance: 4.4
            ),
            RocketPartRig(
                id: "sd-nacelle", label: label("sd-nacelle", in: hotspots), rootNode: nacelleNode,
                assembledPos: SIMD3(0, 0.10, 0), explodedPos: SIMD3(0, 0.10, -1.05),
                calloutAnchorOffset: SIMD3(-0.78, -0.14, -0.25), calloutSide: .left, focusDistance: 4.8
            )
        ]
    }

    // MARK: - 7. Draco (400 N Precision Hypergolic Orbital RCS Thruster)

    private static func buildDracoParts(hotspots: [SpaceXStageHotspot]) -> [RocketPartRig] {
        let m = SpaceXEngineMaterials.shared
        let base = SpaceXMaterialLibrary.shared

        // Twin fast-acting cylindrical solenoid valves + gold MLI thermal wrap accent
        let valveNode = SCNNode()
        let basePlate = SCNNode(geometry: SCNCylinder(radius: 0.42, height: 0.14))
        basePlate.geometry?.materials = [m.inconelDark]
        valveNode.addChildNode(basePlate)
        for side: Float in [-0.20, 0.20] {
            let sol = SCNNode(geometry: SCNCylinder(radius: 0.13, height: 0.46))
            sol.geometry?.materials = [base.goldFoil]
            sol.position = SCNVector3(side, 0.30, 0)
            valveNode.addChildNode(sol)
            let cap = SCNNode(geometry: SCNCylinder(radius: 0.08, height: 0.12))
            cap.geometry?.materials = [m.silverPlumbing]
            cap.position = SCNVector3(side, 0.56, 0)
            valveNode.addChildNode(cap)
        }

        // Compact refractory hypergolic reaction chamber
        let chamberNode = SCNNode()
        let chProfile: [(Float, Float)] = [(0.24, -0.36), (0.20, -0.24), (0.35, 0.04), (0.34, 0.32)]
        chamberNode.addChildNode(SCNNode(geometry: SpaceXRocketSceneBuilder.makeLatheGeometry(profile: chProfile, radialSegments: 36, material: m.inconelSatin)))
        chamberNode.addChildNode(makeBoltedFlange(radius: 0.40, height: 0.06, bolts: 12, y: 0.30, mat: m.silverPlumbing))

        // Slim high-expansion radiative vacuum cone
        let nozzleNode = makeDetailedBellNode(
            throatR: 0.24,
            exitR: 0.84,
            height: 1.48,
            outerMat: m.niobiumBright,
            innerMat: m.mvacInnerEmber,
            hoopFractions: [0.08, 0.72],
            hoopMat: m.inconelDark
        )

        return [
            RocketPartRig(
                id: "dr-valves", label: label("dr-valves", in: hotspots), rootNode: valveNode,
                assembledPos: SIMD3(0, 0.90, 0), explodedPos: SIMD3(0, 1.92, 0),
                calloutAnchorOffset: SIMD3(-0.34, 0.24, 0), calloutSide: .left, focusDistance: 4.0
            ),
            RocketPartRig(
                id: "dr-chamber", label: label("dr-chamber", in: hotspots), rootNode: chamberNode,
                assembledPos: SIMD3(0, 0.54, 0), explodedPos: SIMD3(0, 0.58, 0),
                calloutAnchorOffset: SIMD3(0.36, 0.0, 0), calloutSide: .right, focusDistance: 4.0
            ),
            RocketPartRig(
                id: "dr-nozzle", label: label("dr-nozzle", in: hotspots), rootNode: nozzleNode,
                assembledPos: SIMD3(0, -0.56, 0), explodedPos: SIMD3(0, -1.24, 0),
                calloutAnchorOffset: SIMD3(0.68, -0.18, 0), calloutSide: .right, focusDistance: 4.4
            )
        ]
    }

    // MARK: - 8. Methox RCS (Starship / HLS Autogenous Gaseous Methalox Pod)

    private static func buildMethoxRCSParts(hotspots: [SpaceXStageHotspot]) -> [RocketPartRig] {
        let m = SpaceXEngineMaterials.shared
        let base = SpaceXMaterialLibrary.shared

        // Autogenous gaseous CH4 / O2 manifold block + braided flex hoses
        let manifoldNode = SCNNode()
        let block = SCNNode(geometry: SCNBox(width: 1.18, height: 0.34, length: 0.52, chamferRadius: 0.07))
        block.geometry?.materials = [base.stainlessSteel]
        manifoldNode.addChildNode(block)
        for side: Float in [-0.36, 0.36] {
            manifoldNode.addChildNode(makeCurvedPipe(
                points: [SIMD3(side, 0.16, 0), SIMD3(side * 1.18, 0.44, -0.12), SIMD3(side * 0.74, 0.70, -0.18)],
                radius: 0.056,
                material: m.silverPlumbing
            ))
            let collar = SCNNode(geometry: SpaceXRocketSceneBuilder.makeRingGeometry(radius: 0.085, tube: 0.022, material: m.inconelDark))
            collar.position = SCNVector3(side, 0.18, 0)
            manifoldNode.addChildNode(collar)
        }

        // Spark-torch igniter & gas-gas mixing combustor
        let igniterNode = SCNNode()
        let drum = SCNNode(geometry: SCNCylinder(radius: 0.44, height: 0.48))
        drum.geometry?.materials = [m.inconelDark]
        igniterNode.addChildNode(drum)
        let sparkPlug = SCNNode(geometry: SCNCylinder(radius: 0.11, height: 0.28))
        sparkPlug.geometry?.materials = [base.dockingAccent]
        sparkPlug.position = SCNVector3(0, 0.04, 0.44)
        sparkPlug.eulerAngles = SCNVector3(Float.pi * 0.5, 0, 0)
        igniterNode.addChildNode(sparkPlug)
        igniterNode.addChildNode(makeBoltedFlange(radius: 0.50, height: 0.06, bolts: 16, y: 0.22, mat: m.inconelSatin))

        // Triple angled HLS high-mounted vacuum hot-gas thruster nozzle cluster with throat collars
        let nozzleNode = SCNNode()
        let configs: [(x: Float, tiltZ: Float, tiltX: Float)] = [
            (-0.42, -0.20, 0.16),
            ( 0.00,  0.00, 0.20),
            ( 0.42,  0.20, 0.16)
        ]
        for cfg in configs {
            let neck = SpaceXRocketSceneBuilder.makeStrutNode(
                from: SIMD3(cfg.x * 0.55, 0.46, 0.0),
                to: SIMD3(cfg.x * 0.88, 0.20, 0.06),
                radius: 0.13,
                material: m.inconelDark
            )
            nozzleNode.addChildNode(neck)
            let bell = makeDetailedBellNode(
                throatR: 0.14,
                exitR: 0.36,
                height: 0.96,
                outerMat: m.inconelDark,
                innerMat: m.bellInteriorDark,
                hoopFractions: [0.10, 0.72],
                hoopMat: m.inconelSatin
            )
            bell.position = SCNVector3(cfg.x, -0.18, 0.12)
            bell.eulerAngles = SCNVector3(cfg.tiltX, 0, cfg.tiltZ)
            nozzleNode.addChildNode(bell)
        }

        return [
            RocketPartRig(
                id: "mr-manifold", label: label("mr-manifold", in: hotspots), rootNode: manifoldNode,
                assembledPos: SIMD3(0, 0.82, 0), explodedPos: SIMD3(0, 1.88, 0),
                calloutAnchorOffset: SIMD3(-0.58, 0.08, 0), calloutSide: .left, focusDistance: 4.2
            ),
            RocketPartRig(
                id: "mr-igniter", label: label("mr-igniter", in: hotspots), rootNode: igniterNode,
                assembledPos: SIMD3(0, 0.44, 0), explodedPos: SIMD3(0, 0.48, 0),
                calloutAnchorOffset: SIMD3(0.46, 0.0, 0.12), calloutSide: .right, focusDistance: 4.2
            ),
            RocketPartRig(
                id: "mr-nozzles", label: label("mr-nozzles", in: hotspots), rootNode: nozzleNode,
                assembledPos: SIMD3(0, -0.22, 0), explodedPos: SIMD3(0, -1.16, 0.18),
                calloutAnchorOffset: SIMD3(0.74, -0.14, 0.18), calloutSide: .right, focusDistance: 4.6
            )
        ]
    }

    // MARK: - Mechanical Geometry Primitives

    private static func makeDetailedBellNode(
        throatR: Float,
        exitR: Float,
        height: Float,
        outerMat: SCNMaterial,
        innerMat: SCNMaterial,
        hoopFractions: [Float],
        hoopMat: SCNMaterial
    ) -> SCNNode {
        let steps = 24
        var profile: [(Float, Float)] = []
        profile.reserveCapacity(steps + 1)
        for i in 0...steps {
            let t = Float(i) / Float(steps) // 0 = exit lip (bottom), 1 = throat (top)
            let y = (t - 0.5) * height
            let bell = pow(1.0 - t, 0.60)
            let r = throatR + (exitR - throatR) * bell
            profile.append((r, y))
        }
        let outer = SCNNode(geometry: SpaceXRocketSceneBuilder.makeLatheGeometry(profile: profile, radialSegments: 48, material: outerMat))
        let innerProfile = profile.map { (max(0.02, $0.0 * 0.92), $0.1 - 0.008) }
        let inner = SCNNode(geometry: SpaceXRocketSceneBuilder.makeLatheGeometry(profile: innerProfile, radialSegments: 36, material: innerMat))

        let root = SCNNode()
        root.addChildNode(outer)
        root.addChildNode(inner)

        // Exit lip rim & circumferential stiffening hoops
        let exitRim = SCNNode(geometry: SpaceXRocketSceneBuilder.makeRingGeometry(radius: exitR * 0.99, tube: max(0.016, exitR * 0.022), material: hoopMat))
        exitRim.position = SCNVector3(0, -height * 0.5, 0)
        root.addChildNode(exitRim)

        for frac in hoopFractions {
            let y = (frac - 0.5) * height
            let r = throatR + (exitR - throatR) * pow(1.0 - frac, 0.60)
            let hoop = SCNNode(geometry: SpaceXRocketSceneBuilder.makeRingGeometry(radius: r * 1.008, tube: max(0.014, r * 0.024), material: hoopMat))
            hoop.position = SCNVector3(0, y, 0)
            root.addChildNode(hoop)
        }
        return root
    }

    private static func makeBoltedFlange(radius: Float, height: Float, bolts: Int, y: Float, mat: SCNMaterial) -> SCNNode {
        let root = SCNNode()
        let disc = SCNNode(geometry: SCNCylinder(radius: CGFloat(radius), height: CGFloat(height)))
        disc.geometry?.materials = [mat]
        root.addChildNode(disc)

        let boltGeom = SCNCylinder(radius: CGFloat(max(0.012, radius * 0.042)), height: CGFloat(height * 1.55))
        boltGeom.radialSegmentCount = 6
        boltGeom.materials = [SpaceXEngineMaterials.shared.silverPlumbing]
        let boltR = radius * 0.86
        for i in 0..<bolts {
            let a = Float(i) * (Float.pi * 2 / Float(bolts))
            let b = SCNNode(geometry: boltGeom)
            b.position = SCNVector3(cos(a) * boltR, 0, sin(a) * boltR)
            root.addChildNode(b)
        }
        root.position = SCNVector3(0, y, 0)
        return root
    }

    private static func makeTurbopumpVolute(radius: Float, height: Float, mat: SCNMaterial, accent: SCNMaterial) -> SCNNode {
        let root = SCNNode()
        let casing = SCNNode(geometry: SCNCylinder(radius: CGFloat(radius), height: CGFloat(height)))
        casing.geometry?.materials = [mat]
        root.addChildNode(casing)
        let scroll = SCNNode(geometry: SpaceXRocketSceneBuilder.makeRingGeometry(radius: radius * 0.92, tube: height * 0.34, material: accent))
        root.addChildNode(scroll)
        let cap = SCNNode(geometry: SCNCylinder(radius: CGFloat(radius * 0.56), height: CGFloat(height * 1.38)))
        cap.geometry?.materials = [accent]
        root.addChildNode(cap)
        return root
    }

    private static func makeCurvedPipe(points: [SIMD3<Float>], radius: Float, material: SCNMaterial) -> SCNNode {
        let root = SCNNode()
        guard points.count >= 2 else { return root }
        let jointGeom = SCNSphere(radius: CGFloat(radius * 1.04))
        jointGeom.segmentCount = 14
        jointGeom.materials = [material]
        for i in 0..<(points.count - 1) {
            root.addChildNode(SpaceXRocketSceneBuilder.makeStrutNode(from: points[i], to: points[i + 1], radius: radius, material: material))
            if i > 0 {
                let joint = SCNNode(geometry: jointGeom)
                joint.position = SCNVector3(points[i].x, points[i].y, points[i].z)
                root.addChildNode(joint)
            }
        }
        return root
    }
}
