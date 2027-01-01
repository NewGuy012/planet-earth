import Foundation
import AppKit
import SceneKit
import simd

// MARK: - Reusable Procedural Particle Sprites & Custom GPU Shader Modifiers

@MainActor
enum SpaceXFlightFX {
    /// Cached soft Gaussian radial sprite shared by steam, RCS, dust, and plasma spark emitters.
    static let softCloudSprite: NSImage = {
        SpaceXMaterialLibrary.drawImage(width: 128, height: 128) { ctx, size in
            let cs = CGColorSpaceCreateDeviceRGB()
            let colors: [CGColor] = [
                CGColor(red: 1, green: 1, blue: 1, alpha: 0.95),
                CGColor(red: 1, green: 1, blue: 1, alpha: 0.48),
                CGColor(red: 1, green: 1, blue: 1, alpha: 0.12),
                CGColor(red: 1, green: 1, blue: 1, alpha: 0.0)
            ]
            if let grad = CGGradient(colorsSpace: cs, colors: colors as CFArray, locations: [0, 0.30, 0.65, 1]) {
                let c = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
                ctx.drawRadialGradient(grad, startCenter: c, startRadius: 0, endCenter: c, endRadius: size.width * 0.5, options: [])
            }
        }
    }()

    static let sparkSprite: NSImage = {
        SpaceXMaterialLibrary.drawImage(width: 64, height: 64) { ctx, size in
            let cs = CGColorSpaceCreateDeviceRGB()
            let colors: [CGColor] = [
                CGColor(red: 1.0, green: 0.96, blue: 0.85, alpha: 1.0),
                CGColor(red: 1.0, green: 0.55, blue: 0.18, alpha: 0.72),
                CGColor(red: 1.0, green: 0.22, blue: 0.05, alpha: 0.0)
            ]
            if let grad = CGGradient(colorsSpace: cs, colors: colors as CFArray, locations: [0, 0.28, 1]) {
                let c = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
                ctx.drawRadialGradient(grad, startCenter: c, startRadius: 0, endCenter: c, endRadius: size.width * 0.5, options: [])
            }
        }
    }()

    /// Feathered radial alpha fade modifier so 3D pads & terrain dissolve cleanly into the background schematic.
    static let featheredGroundFragmentShader = """
    #pragma arguments
    float u_fadeInner;
    float u_fadeOuter;
    float u_opacity;
    #pragma transparent
    #pragma body
    float2 centered = (_surface.diffuseTexcoord - float2(0.5)) * 2.0;
    float r = length(centered);
    float fade = 1.0 - smoothstep(u_fadeInner, u_fadeOuter, r);
    _output.color.a *= fade * u_opacity;
    """

    static let planetLimbFragmentShader = """
    #pragma arguments
    float3 u_limbColor;
    float u_intensity;
    #pragma transparent
    #pragma body
    float ndv = abs(dot(normalize(_surface.normal), normalize(_surface.view)));
    float fres = pow(1.0 - ndv, 3.0);
    _output.color.rgb = u_limbColor * (fres * 2.1 * u_intensity);
    _output.color.a = clamp(fres * 1.15 * u_intensity, 0.0, 1.0);
    """

    private static let plumeGeometryShader = """
    #pragma arguments
    float u_throttle;
    float u_vacuum;
    float u_lengthScale;
    #pragma body
    float d = clamp(1.0 - _geometry.texcoords[0].y, 0.0, 1.0);
    float flutter = sin(scn_frame.time * 48.0 - d * 22.0 + _geometry.position.x * 9.0) * 0.035 * d;
    float vacFlare = 1.0 + u_vacuum * (pow(d, 0.85) * 1.85);
    float radial = (vacFlare + flutter) * mix(0.65, 1.0, u_throttle);
    _geometry.position.xz *= radial;
    _geometry.position.y *= max(0.05, u_throttle * u_lengthScale * mix(1.0, 1.48, u_vacuum));
    """

    private static let plumeFragmentShader = """
    #pragma arguments
    float u_throttle;
    float u_vacuum;
    float u_propellant; // 0 = methalox (violet-blue), 1 = kerolox (amber-orange)
    float u_core;       // 1 = hot inner Mach core, 0 = outer expanding sheath
    #pragma transparent
    #pragma body
    float2 uv = _surface.diffuseTexcoord;
    float d = clamp(1.0 - uv.y, 0.0, 1.0);
    float ndv = abs(dot(normalize(_surface.normal), normalize(_surface.view)));
    float softEdge = pow(ndv, mix(1.35, 2.2, u_core));

    // Mach shock diamonds crisp at sea level, diffused into smooth glow in vacuum
    float freq = mix(18.0, 9.0, u_vacuum);
    float wave = pow(max(0.0, sin((d * freq - scn_frame.time * 26.0) * 1.5)), 4.0);
    float diamond = wave * (1.0 - d * 0.85) * (1.0 - u_vacuum * 0.72) * (0.45 + 0.85 * u_core);

    float turb = 0.85 + 0.15 * sin(uv.x * 25.0 + scn_frame.time * 34.0 - d * 18.0);
    float axialFade = smoothstep(0.0, 0.055, d) * pow(1.0 - d, mix(1.25, 1.85, u_core));

    // Methalox: incandescent white-cyan -> electric blue -> violet-pink outer plume
    float3 mCore = float3(1.0, 0.96, 1.0);
    float3 mMid  = float3(0.45, 0.72, 1.0);
    float3 mTail = float3(0.62, 0.34, 0.96);
    float3 methalox = mix(mix(mCore, mMid, smoothstep(0.04, 0.34, d)), mTail, smoothstep(0.28, 0.88, d));

    // Kerolox: brilliant white-yellow -> golden amber -> rich smoky orange tail
    float3 kCore = float3(1.0, 0.95, 0.80);
    float3 kMid  = float3(1.0, 0.62, 0.18);
    float3 kTail = float3(0.95, 0.28, 0.06);
    float3 kerolox = mix(mix(kCore, kMid, smoothstep(0.05, 0.30, d)), kTail, smoothstep(0.25, 0.88, d));

    float3 col = mix(methalox, kerolox, u_propellant);
    float bright = (mix(1.35, 2.35, u_core) + diamond * 1.65) * turb;
    float alpha = axialFade * softEdge * u_throttle * mix(0.68, 0.96, u_core);

    _output.color = float4(col * bright, clamp(alpha, 0.0, 1.0));
    """

    private static let plasmaFragmentShader = """
    #pragma arguments
    float u_plasma;
    float u_heatBias;
    #pragma transparent
    #pragma body
    float2 uv = _surface.diffuseTexcoord;
    float ndv = abs(dot(normalize(_surface.normal), normalize(_surface.view)));
    float streak1 = sin(uv.y * 28.0 + scn_frame.time * 22.0 + sin(uv.x * 16.0) * 1.5);
    float streak2 = cos(uv.x * 22.0 - scn_frame.time * 18.0 + uv.y * 14.0);
    float turb = 0.58 + 0.42 * (streak1 * 0.5 + streak2 * 0.5);

    // Hot white-yellow stagnation ridge fading to orange and ionized magenta wake
    float ridge = smoothstep(0.15, 0.92, sin(uv.x * 3.14159));
    float3 hot = float3(1.0, 0.94, 0.72);
    float3 mid = float3(1.0, 0.44, 0.10);
    float3 wake = float3(0.92, 0.18, 0.45);
    float3 col = mix(wake, mix(mid, hot, ridge * 0.85), clamp(turb + u_heatBias * 0.25, 0.0, 1.0));

    float edgeFade = smoothstep(0.0, 0.22, uv.x) * smoothstep(1.0, 0.78, uv.x) * smoothstep(0.0, 0.16, uv.y) * smoothstep(1.0, 0.78, uv.y);
    float alpha = u_plasma * edgeFade * (0.45 + 0.55 * (1.0 - ndv * 0.45)) * (0.65 + 0.45 * turb);
    _output.color = float4(col * 2.15, clamp(alpha, 0.0, 0.92));
    """

    private static let transonicVaporFragmentShader = """
    #pragma arguments
    float u_intensity;
    #pragma transparent
    #pragma body
    float2 uv = _surface.diffuseTexcoord;
    float ndv = abs(dot(normalize(_surface.normal), normalize(_surface.view)));
    float axial = smoothstep(0.0, 0.28, uv.y) * smoothstep(1.0, 0.42, uv.y);
    float fres = pow(1.0 - ndv, 0.85) * smoothstep(0.02, 0.35, ndv);
    float shimmer = 0.86 + 0.14 * sin(uv.x * 24.0 + scn_frame.time * 18.0);
    float alpha = u_intensity * axial * (0.28 + 0.72 * fres) * shimmer * 0.44;
    _output.color = float4(0.90, 0.95, 1.0, clamp(alpha, 0.0, 0.46));
    """

    // MARK: - Particle Systems

    static func makePadSteamSystem(scale: CGFloat = 1.0) -> SCNParticleSystem {
        let ps = SCNParticleSystem()
        ps.particleImage = softCloudSprite
        ps.emitterShape = SCNCylinder(radius: 1.65 * scale, height: 0.12)
        ps.birthLocation = .volume
        ps.birthDirection = .random
        ps.birthRate = 0
        ps.particleLifeSpan = 0.95
        ps.particleLifeSpanVariation = 0.35
        ps.particleVelocity = 3.2 * scale
        ps.particleVelocityVariation = 1.4 * scale
        ps.spreadingAngle = 86
        ps.emittingDirection = SCNVector3(0, 0.08, 0)
        ps.particleSize = 0.52 * scale
        ps.particleSizeVariation = 0.24 * scale
        ps.particleColor = NSColor(calibratedRed: 0.92, green: 0.94, blue: 0.98, alpha: 0.22)
        ps.acceleration = SCNVector3(0, 0.18, 0)
        ps.blendMode = .alpha
        ps.isLightingEnabled = false
        ps.loops = true
        return ps
    }

    static func makeRCSJetSystem() -> SCNParticleSystem {
        let ps = SCNParticleSystem()
        ps.particleImage = softCloudSprite
        ps.birthRate = 0
        ps.particleLifeSpan = 0.42
        ps.particleLifeSpanVariation = 0.15
        ps.particleVelocity = 3.8
        ps.particleVelocityVariation = 0.9
        ps.spreadingAngle = 14
        ps.particleSize = 0.28
        ps.particleSizeVariation = 0.12
        ps.particleColor = NSColor(calibratedRed: 0.90, green: 0.95, blue: 1.0, alpha: 0.58)
        ps.blendMode = .additive
        ps.isLightingEnabled = false
        ps.loops = true
        return ps
    }

    static func makeReentrySparksSystem() -> SCNParticleSystem {
        let ps = SCNParticleSystem()
        ps.particleImage = sparkSprite
        ps.birthRate = 0
        ps.particleLifeSpan = 0.55
        ps.particleLifeSpanVariation = 0.22
        ps.particleVelocity = 9.5
        ps.particleVelocityVariation = 3.0
        ps.spreadingAngle = 22
        ps.emittingDirection = SCNVector3(0, 1, 0)
        ps.particleSize = 0.18
        ps.particleSizeVariation = 0.10
        ps.particleColor = NSColor(calibratedRed: 1.0, green: 0.58, blue: 0.22, alpha: 0.92)
        ps.blendMode = .additive
        ps.isLightingEnabled = false
        ps.loops = true
        return ps
    }

    static func makeMarsDustSystem(isEarthConcrete: Bool = false) -> SCNParticleSystem {
        let ps = SCNParticleSystem()
        ps.particleImage = softCloudSprite
        ps.emitterShape = SCNCylinder(radius: 1.25, height: 0.16)
        ps.birthLocation = .surface
        ps.birthDirection = .surfaceNormal
        ps.birthRate = 0
        ps.particleLifeSpan = 2.1
        ps.particleLifeSpanVariation = 0.8
        ps.particleVelocity = isEarthConcrete ? 3.8 : 4.4
        ps.particleVelocityVariation = 1.6
        ps.spreadingAngle = 68
        ps.emittingDirection = SCNVector3(0, 0.28, 0)
        ps.particleSize = isEarthConcrete ? 1.15 : 1.38
        ps.particleSizeVariation = 0.55
        ps.particleColor = isEarthConcrete
            ? NSColor(calibratedRed: 0.84, green: 0.84, blue: 0.86, alpha: 0.42)
            : NSColor(calibratedRed: 0.78, green: 0.46, blue: 0.28, alpha: 0.52)
        ps.acceleration = SCNVector3(0, isEarthConcrete ? 0.35 : -0.45, 0)
        ps.blendMode = .alpha
        ps.isLightingEnabled = false
        ps.loops = true
        return ps
    }

    // MARK: - Plume & Plasma Material Factories

    static func makePlumeRig(radius: Float, length: Float, isMethalox: Bool) -> PlumeEffectRig {
        let root = SCNNode()
        root.name = "plumeRig"

        // Outer expanding plume sheath (y = -length .. 0, exit at y = 0)
        let outerProfile: [(Float, Float)] = [
            (radius * 0.10, -length),
            (radius * 0.88, -length * 0.58),
            (radius * 1.12, -length * 0.24),
            (radius * 0.94, 0.0)
        ]
        let outerMat = makePlumeMaterial(isMethalox: isMethalox, isCore: false)
        let outerNode = SCNNode(geometry: SpaceXRocketSceneBuilder.makeLatheGeometry(profile: outerProfile, radialSegments: 24, material: outerMat))
        outerNode.renderingOrder = 12
        outerNode.castsShadow = false

        // Bright inner Mach-diamond core
        let innerProfile: [(Float, Float)] = [
            (radius * 0.06, -length * 0.78),
            (radius * 0.46, -length * 0.42),
            (radius * 0.68, -length * 0.16),
            (radius * 0.72, 0.0)
        ]
        let innerMat = makePlumeMaterial(isMethalox: isMethalox, isCore: true)
        let innerNode = SCNNode(geometry: SpaceXRocketSceneBuilder.makeLatheGeometry(profile: innerProfile, radialSegments: 20, material: innerMat))
        innerNode.renderingOrder = 14
        innerNode.castsShadow = false

        // Local omni dynamic plume glow illuminating aft skirt, fins, pad & tower!
        let light = SCNLight()
        light.type = .omni
        light.intensity = 0
        light.attenuationStartDistance = 0.6
        light.attenuationEndDistance = 12.0
        light.color = isMethalox
            ? NSColor(calibratedRed: 0.62, green: 0.76, blue: 1.0, alpha: 1.0)
            : NSColor(calibratedRed: 1.0, green: 0.68, blue: 0.28, alpha: 1.0)
        let lightNode = SCNNode()
        lightNode.light = light
        lightNode.position = SCNVector3(0, -0.45, 0)

        root.addChildNode(outerNode)
        root.addChildNode(innerNode)
        root.addChildNode(lightNode)
        root.isHidden = true

        return PlumeEffectRig(root: root, outerMat: outerMat, innerMat: innerMat, light: light, isMethalox: isMethalox)
    }

    private static func makePlumeMaterial(isMethalox: Bool, isCore: Bool) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.isDoubleSided = true
        m.blendMode = .add
        m.writesToDepthBuffer = false
        m.readsFromDepthBuffer = true
        m.shaderModifiers = [
            .geometry: plumeGeometryShader,
            .fragment: plumeFragmentShader
        ]
        m.setValue(NSNumber(value: 0.0), forKey: "u_throttle")
        m.setValue(NSNumber(value: 0.0), forKey: "u_vacuum")
        m.setValue(NSNumber(value: 1.0), forKey: "u_lengthScale")
        m.setValue(NSNumber(value: isMethalox ? 0.0 : 1.0), forKey: "u_propellant")
        m.setValue(NSNumber(value: isCore ? 1.0 : 0.0), forKey: "u_core")
        return m
    }

    /// Creates a feathered translucent Prandtl-Glauert transonic condensation collar.
    static func makeTransonicVaporMaterial() -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.isDoubleSided = true
        m.blendMode = .alpha
        m.writesToDepthBuffer = false
        m.readsFromDepthBuffer = true
        m.shaderModifiers = [.fragment: transonicVaporFragmentShader]
        m.setValue(NSNumber(value: 0.0), forKey: "u_intensity")
        return m
    }

    /// Creates a contoured windward plasma bow-shock rig wrapping either Starship's belly (with optional nose cap) or a booster aft skirt.
    static func makeBellyPlasmaRig(radius: Float, height: Float, noseHeight: Float = 0, noseY: Float = 0) -> PlasmaEffectRig {
        let mat = makePlasmaMaterial()
        let root = SCNNode()
        let shell = SCNNode(geometry: SpaceXRocketSceneBuilder.makeCurvedShellGeometry(
            radius: radius + 0.09,
            height: height,
            startAngle: Float.pi * 0.06,
            endAngle: Float.pi * 0.94,
            radialSegments: 24,
            material: mat
        ))
        shell.renderingOrder = 15
        shell.castsShadow = false
        root.addChildNode(shell)

        // Outer ionized wake layer slightly offset for atmospheric depth
        let outerShell = SCNNode(geometry: SpaceXRocketSceneBuilder.makeCurvedShellGeometry(
            radius: radius + 0.24,
            height: height * 1.12,
            startAngle: Float.pi * 0.02,
            endAngle: Float.pi * 0.98,
            radialSegments: 24,
            material: mat
        ))
        outerShell.renderingOrder = 16
        outerShell.castsShadow = false
        root.addChildNode(outerShell)

        if noseHeight > 0 {
            let noseCap = SCNNode(geometry: SpaceXRocketSceneBuilder.makeOgiveShellGeometry(
                radius: radius + 0.10,
                height: noseHeight,
                startAngle: Float.pi * 0.04,
                endAngle: Float.pi * 0.96,
                segments: 20,
                radialSegments: 22,
                material: mat
            ))
            noseCap.position = SCNVector3(0, noseY, 0)
            noseCap.renderingOrder = 15
            noseCap.castsShadow = false
            root.addChildNode(noseCap)
        }

        let sparks = makeReentrySparksSystem()
        let sparkNode = SCNNode()
        sparkNode.position = SCNVector3(0, -height * 0.15, radius + 0.12)
        sparkNode.eulerAngles = SCNVector3(0.25, 0, 0)
        sparkNode.addParticleSystem(sparks)
        root.addChildNode(sparkNode)

        let light = SCNLight()
        light.type = .omni
        light.intensity = 0
        light.attenuationStartDistance = 0.5
        light.attenuationEndDistance = 14.0
        light.color = NSColor(calibratedRed: 1.0, green: 0.48, blue: 0.16, alpha: 1.0)
        let lightNode = SCNNode()
        lightNode.light = light
        lightNode.position = SCNVector3(0, 0, radius + 0.8)
        root.addChildNode(lightNode)
        root.isHidden = true

        return PlasmaEffectRig(root: root, material: mat, sparks: sparks, light: light)
    }

    static func makeAftEntryPlasmaRig(radius: Float) -> PlasmaEffectRig {
        let mat = makePlasmaMaterial()
        let root = SCNNode()
        let profile: [(Float, Float)] = [
            (radius * 0.05, -0.58),
            (radius * 1.18, -0.22),
            (radius * 1.62, 0.45),
            (radius * 1.85, 1.35)
        ]
        let bow = SCNNode(geometry: SpaceXRocketSceneBuilder.makeLatheGeometry(profile: profile, radialSegments: 28, material: mat))
        bow.renderingOrder = 15
        bow.castsShadow = false
        root.addChildNode(bow)

        let sparks = makeReentrySparksSystem()
        let sparkNode = SCNNode()
        sparkNode.position = SCNVector3(0, -0.2, 0)
        sparkNode.addParticleSystem(sparks)
        root.addChildNode(sparkNode)

        let light = SCNLight()
        light.type = .omni
        light.intensity = 0
        light.attenuationStartDistance = 0.5
        light.attenuationEndDistance = 12.0
        light.color = NSColor(calibratedRed: 1.0, green: 0.50, blue: 0.18, alpha: 1.0)
        let lightNode = SCNNode()
        lightNode.light = light
        lightNode.position = SCNVector3(0, -0.6, 0.6)
        root.addChildNode(lightNode)
        root.isHidden = true

        return PlasmaEffectRig(root: root, material: mat, sparks: sparks, light: light)
    }

    private static func makePlasmaMaterial() -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.isDoubleSided = true
        m.blendMode = .add
        m.writesToDepthBuffer = false
        m.readsFromDepthBuffer = true
        m.shaderModifiers = [.fragment: plasmaFragmentShader]
        m.setValue(NSNumber(value: 0.0), forKey: "u_plasma")
        m.setValue(NSNumber(value: 0.0), forKey: "u_heatBias")
        return m
    }

    static func makeFeatheredGroundMaterial(diffuse: Any, fadeInner: Float = 0.42, fadeOuter: Float = 0.96, roughness: CGFloat = 0.85) -> SCNMaterial {
        let m = SpaceXMaterialLibrary.pbrMaterial(diffuse: diffuse, metalness: 0.05, roughness: roughness, doubleSided: false)
        m.shaderModifiers = [.fragment: featheredGroundFragmentShader]
        m.setValue(NSNumber(value: fadeInner), forKey: "u_fadeInner")
        m.setValue(NSNumber(value: fadeOuter), forKey: "u_fadeOuter")
        m.setValue(NSNumber(value: 1.0), forKey: "u_opacity")
        m.writesToDepthBuffer = true
        return m
    }
}

// MARK: - Live Effect Rig Handles

@MainActor
final class PlumeEffectRig {
    let root: SCNNode
    private let outerMat: SCNMaterial
    private let innerMat: SCNMaterial
    private let light: SCNLight
    private let isMethalox: Bool

    init(root: SCNNode, outerMat: SCNMaterial, innerMat: SCNMaterial, light: SCNLight, isMethalox: Bool) {
        self.root = root
        self.outerMat = outerMat
        self.innerMat = innerMat
        self.light = light
        self.isMethalox = isMethalox
    }

    func update(throttle: Float, vacuum: Float, lengthScale: Float = 1.0, time: Double) {
        let clamped = max(0, min(1, throttle))
        let visible = clamped > 0.02
        root.isHidden = !visible
        guard visible else {
            light.intensity = 0
            return
        }
        let flicker = Float(0.92 + 0.08 * sin(time * 52.0) + 0.05 * cos(time * 83.0))
        outerMat.setValue(NSNumber(value: clamped), forKey: "u_throttle")
        outerMat.setValue(NSNumber(value: vacuum), forKey: "u_vacuum")
        outerMat.setValue(NSNumber(value: lengthScale), forKey: "u_lengthScale")
        innerMat.setValue(NSNumber(value: clamped), forKey: "u_throttle")
        innerMat.setValue(NSNumber(value: vacuum), forKey: "u_vacuum")
        innerMat.setValue(NSNumber(value: lengthScale), forKey: "u_lengthScale")
        light.intensity = CGFloat(clamped * flicker * (isMethalox ? 1900 : 2100))
    }
}

@MainActor
final class PlasmaEffectRig {
    let root: SCNNode
    private let material: SCNMaterial
    private let sparks: SCNParticleSystem
    private let light: SCNLight

    init(root: SCNNode, material: SCNMaterial, sparks: SCNParticleSystem, light: SCNLight) {
        self.root = root
        self.material = material
        self.sparks = sparks
        self.light = light
    }

    func update(intensity: Float, heatBias: Float = 0.0, time: Double) {
        let clamped = max(0, min(1, intensity))
        let visible = clamped > 0.02
        root.isHidden = !visible
        sparks.birthRate = visible ? CGFloat(clamped * 140.0) : 0
        guard visible else {
            light.intensity = 0
            return
        }
        let flicker = Float(0.90 + 0.12 * sin(time * 38.0))
        material.setValue(NSNumber(value: clamped), forKey: "u_plasma")
        material.setValue(NSNumber(value: heatBias), forKey: "u_heatBias")
        light.intensity = CGFloat(clamped * flicker * 2600)
    }
}
