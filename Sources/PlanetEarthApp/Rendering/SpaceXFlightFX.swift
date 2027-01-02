import Foundation
import AppKit
import SceneKit
import simd

// MARK: - Reusable Procedural Particle Sprites & Custom GPU Shader Modifiers

@MainActor
enum SpaceXFlightFX {
    /// 1×1 opaque white texture bound to diffuse on shader-modifier materials so SceneKit always populates `_surface.diffuseTexcoord`.
    private static let unitWhiteTexture: NSImage = SpaceXMaterialLibrary.drawImage(width: 2, height: 2) { ctx, size in
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        ctx.fill(CGRect(origin: .zero, size: size))
    }

    /// Cached soft Gaussian radial sprite shared by steam, RCS, and dust emitters.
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
                CGColor(red: 1.0, green: 0.58, blue: 0.20, alpha: 0.68),
                CGColor(red: 1.0, green: 0.24, blue: 0.06, alpha: 0.0)
            ]
            if let grad = CGGradient(colorsSpace: cs, colors: colors as CFArray, locations: [0, 0.26, 1]) {
                let c = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
                ctx.drawRadialGradient(grad, startCenter: c, startRadius: 0, endCenter: c, endRadius: size.width * 0.5, options: [])
            }
        }
    }()

    /// Feathered radial alpha fade modifier (premultiplied) so 3D pads & terrain dissolve cleanly into the backdrop.
    static let featheredGroundFragmentShader = """
    #pragma arguments
    float u_fadeInner;
    float u_fadeOuter;
    float u_opacity;
    #pragma transparent
    #pragma body
    float2 centered = (_surface.diffuseTexcoord - float2(0.5)) * 2.0;
    float r = length(centered);
    float factor = (1.0 - smoothstep(u_fadeInner, u_fadeOuter, r)) * u_opacity;
    _output.color.rgb *= factor;
    _output.color.a *= factor;
    """

    static let planetLimbFragmentShader = """
    #pragma arguments
    float3 u_limbColor;
    float u_intensity;
    #pragma transparent
    #pragma body
    // Back-face shell (r = 1.032 R): abs(dot(N, V)) is 0 at the outer rim and peaks at sqrt(1 - 1/1.032^2) at the planet horizon.
    float ndv = abs(dot(normalize(_surface.normal), normalize(_surface.view)));
    float t = clamp(ndv / 0.24709, 0.0, 1.0);
    float fres = pow(t, 2.6);
    float a = clamp(fres * 1.05 * u_intensity, 0.0, 1.0);
    _output.color = float4(u_limbColor * (fres * 1.75 * u_intensity), a);
    """

    /// Subtle windward stagnation gradient for ceramic TPS tiles during hypersonic heating.
    static let tpsHeatFragmentShader = """
    #pragma arguments
    float u_heat;
    #pragma body
    if (u_heat > 0.01) {
        float2 uv = clamp(_surface.diffuseTexcoord, 0.0, 1.0);
        float center = pow(max(0.0, sin(uv.x * 3.14159265)), 1.3);
        float noseBias = 0.68 + 0.32 * smoothstep(0.30, 0.95, uv.y);
        float heat = u_heat * (0.28 + 0.72 * center * noseBias);
        float3 glow = mix(float3(0.95, 0.20, 0.04), float3(1.15, 0.56, 0.14), clamp(heat, 0.0, 1.0));
        _output.color.rgb += glow * heat * 0.95;
    }
    """

    private static let plumeGeometryShader = """
    #pragma arguments
    float u_throttle;
    float u_vacuum;
    float u_lengthScale;
    float u_radiusScale;
    float u_groundClip;
    #pragma body
    float d = clamp(1.0 - _geometry.texcoords[0].y, 0.0, 1.0);
    float flutter = sin(scn_frame.time * 46.0 - d * 24.0 + _geometry.position.x * 11.0) * 0.026 * d;
    float vacFlare = 1.0 + u_vacuum * (pow(d, 0.90) * 1.95);
    float targetLen = max(0.05, u_throttle * u_lengthScale * mix(1.0, 1.44, u_vacuum));
    float rawY = _geometry.position.y * targetLen;
    float clipLim = max(0.14, u_groundClip);
    float over = max(0.0, (-rawY) - clipLim);
    float clampedY = (over > 0.0) ? (-clipLim + 0.05 * exp(-over * 1.2)) : rawY;
    float splash = 1.0 + min(1.45, over * 0.42) * smoothstep(0.35, 1.0, (-clampedY) / clipLim);
    float radial = (vacFlare + flutter) * u_radiusScale * mix(0.76, 1.0, u_throttle) * splash;
    _geometry.position.xz *= radial;
    _geometry.position.y = clampedY;
    """

    private static let plumeFragmentShader = """
    #pragma arguments
    float u_throttle;
    float u_vacuum;
    float u_propellant; // 0 = methalox (cyan-violet), 1 = kerolox (golden-amber)
    float u_core;       // 1 = hot inner Mach core, 0 = outer expanding sheath
    float u_impaction;  // 0 = free-stream, 0..1 = ground impingement glow boost
    #pragma transparent
    #pragma body
    float2 uv = _surface.diffuseTexcoord;
    float d = clamp(1.0 - uv.y, 0.0, 1.0);
    float ndv = clamp(abs(dot(normalize(_surface.normal), normalize(_surface.view))), 0.0, 1.0);
    float softEdge = pow(ndv, mix(1.85, 2.55, u_core));

    // Crisp sea-level Mach shock diamonds diffusing smoothly into wide translucent vacuum plume
    float freq = mix(22.0, 8.0, u_vacuum);
    float shockNode = pow(max(0.0, sin((d * freq - scn_frame.time * 28.0) * 1.5708)), 6.0);
    float diamond = shockNode * (1.0 - d * 0.82) * (1.0 - u_vacuum * 0.86) * mix(0.28, 1.25, u_core);

    // Integer multiple of 2*pi along uv.x avoids any seam on closed lathes
    float turb = 0.87 + 0.13 * sin(uv.x * 25.132741 + scn_frame.time * 34.0 - d * 18.0);
    float axialFade = smoothstep(0.0, 0.045, d) * pow(1.0 - d, mix(1.55, 2.15, u_core));

    // Methalox: inner core white-cyan -> electric blue; outer sheath stays saturated cyan-blue -> violet (never grey)
    float3 mCore = mix(float3(0.38, 0.72, 1.0), float3(0.96, 0.98, 1.0), u_core);
    float3 mMid  = float3(0.32, 0.66, 1.0);
    float3 mTail = float3(0.62, 0.26, 0.96);
    float3 methalox = mix(mix(mCore, mMid, smoothstep(0.04, 0.28, d)), mTail, smoothstep(0.24, 0.86, d));
    methalox = mix(methalox, float3(1.0, 0.96, 1.0), clamp(diamond * 0.78, 0.0, 0.88));

    // Kerolox: inner core hot white-gold; outer sheath stays saturated golden amber -> rich burnt orange (never grey)
    float3 kCore = mix(float3(1.0, 0.66, 0.16), float3(1.0, 0.96, 0.82), u_core);
    float3 kMid  = float3(1.0, 0.56, 0.12);
    float3 kTail = float3(0.94, 0.24, 0.04);
    float3 kerolox = mix(mix(kCore, kMid, smoothstep(0.04, 0.28, d)), kTail, smoothstep(0.22, 0.86, d));
    kerolox = mix(kerolox, float3(1.0, 0.94, 0.76), clamp(diamond * 0.68, 0.0, 0.82));

    float3 col = mix(methalox, kerolox, u_propellant);
    float vacDim = mix(1.0, 0.78, u_vacuum);
    float impGlow = u_impaction * 0.24 * smoothstep(0.25, 0.88, d);
    float bright = (mix(1.05, 1.52, u_core) + diamond * 1.25 + impGlow) * turb * vacDim;
    float alpha = clamp(axialFade * softEdge * u_throttle * mix(0.62, 0.94, u_core) * mix(1.0, 0.74, u_vacuum), 0.0, 0.96);

    // Premultiply RGB by alpha for SceneKit Metal additive/transparent compositing
    _output.color = float4(col * bright * alpha, alpha);
    """

    private static let hotStageVentFragmentShader = """
    #pragma arguments
    float u_intensity;
    #pragma transparent
    #pragma body
    float2 uv = _surface.diffuseTexcoord;
    float radialOut = clamp(uv.y, 0.0, 1.0);
    float ndv = clamp(abs(dot(normalize(_surface.normal), normalize(_surface.view))), 0.0, 1.0);
    // 14 radial exhaust jets aligned with the 14 diagonal truss bays (28*pi = 14*2*pi)
    float jets = 0.64 + 0.36 * pow(0.5 + 0.5 * sin(uv.x * 87.964594), 2.0);
    float pulse = 0.88 + 0.12 * sin(scn_frame.time * 44.0 - radialOut * 16.0);
    float fade = smoothstep(0.0, 0.10, radialOut) * pow(1.0 - radialOut, 1.65) * pow(ndv, 0.85);
    float3 inner = float3(1.0, 0.96, 1.0);
    float3 mid   = float3(0.52, 0.78, 1.0);
    float3 outer = float3(0.70, 0.36, 0.98);
    float3 col = mix(mix(inner, mid, smoothstep(0.05, 0.40, radialOut)), outer, smoothstep(0.35, 0.92, radialOut));
    float alpha = clamp(u_intensity * fade * jets * pulse * 0.88, 0.0, 0.92);
    _output.color = float4(col * (1.45 * alpha), alpha);
    """

    private static let plasmaFragmentShader = """
    #pragma arguments
    float u_plasma;
    float u_heatBias;
    float u_wrapMode; // 0 = open windward belly+nose shell, 1 = 360° axisymmetric aft bow-shock
    float u_layer;    // 0 = inner bow-shock core, 1 = outer ionized wake
    #pragma transparent
    #pragma body
    float2 uv = clamp(_surface.diffuseTexcoord, 0.0, 1.0);
    float ndv = clamp(abs(dot(normalize(_surface.normal), normalize(_surface.view))), 0.0, 1.0);

    float s1 = sin(uv.y * 26.0 - scn_frame.time * 24.0 + sin(uv.x * 18.849556) * 1.35);
    float s2 = cos(uv.x * 25.132741 + scn_frame.time * 16.0 - uv.y * 16.0);
    float turb = 0.62 + 0.38 * (s1 * 0.55 + s2 * 0.45);

    float ridge;
    float envFade;
    if (u_wrapMode > 0.5) {
        // 360° aft bow-shock: stagnation peak on blunt aft cap (uv.y = 0), streaming up into wake (uv.y = 1)
        ridge = pow(max(0.0, 1.0 - uv.y), 1.45);
        float capFade = smoothstep(0.0, 0.04, uv.y);
        float wakeFade = pow(max(0.0, 1.0 - uv.y), mix(1.15, 1.65, u_layer));
        float fres = pow(ndv, mix(0.95, 1.40, u_layer));
        envFade = capFade * wakeFade * fres;
    } else {
        // Windward belly + ogive nose: hottest along stagnation centerline (uv.x = 0.5) & nose (uv.y -> 0.85)
        float centerWeight = max(0.0, sin(uv.x * 3.14159265));
        ridge = pow(centerWeight, 1.15) * (0.76 + 0.24 * smoothstep(0.30, 0.92, uv.y));
        float flankFade = smoothstep(0.0, 0.16, uv.x) * smoothstep(1.0, 0.84, uv.x);
        float endFade = smoothstep(0.0, 0.10, uv.y) * smoothstep(1.0, 0.88, uv.y);
        float fres = pow(ndv, mix(0.65, 1.15, u_layer));
        envFade = flankFade * endFade * (0.36 + 0.64 * fres);
    }

    float3 hot  = float3(1.0, 0.90, 0.62);
    float3 mid  = float3(1.0, 0.40, 0.08);
    float3 wake = float3(0.96, 0.16, 0.46);
    float tempMix = clamp(ridge * 0.82 + turb * 0.26 + u_heatBias * 0.18 - u_layer * 0.40, 0.0, 1.0);
    float3 col = mix(wake, mix(mid, hot, smoothstep(0.42, 0.92, tempMix)), smoothstep(0.10, 0.72, tempMix));

    float bright = mix(1.85, 1.32, u_layer) * (0.80 + 0.30 * turb);
    float alpha = clamp(u_plasma * envFade * mix(0.90, 0.62, u_layer) * (0.78 + 0.22 * turb), 0.0, 0.90);

    _output.color = float4(col * bright * alpha, alpha);
    """

    private static let transonicVaporFragmentShader = """
    #pragma arguments
    float u_intensity;
    #pragma transparent
    #pragma body
    float2 uv = clamp(_surface.diffuseTexcoord, 0.0, 1.0);
    float ndv = clamp(abs(dot(normalize(_surface.normal), normalize(_surface.view))), 0.0, 1.0);
    float axial = smoothstep(0.0, 0.28, uv.y) * smoothstep(1.0, 0.42, uv.y);
    float fres = pow(max(0.0, 1.0 - ndv), 0.85) * smoothstep(0.02, 0.35, ndv);
    float shimmer = 0.86 + 0.14 * sin(uv.x * 25.132741 + scn_frame.time * 18.0);
    float alpha = clamp(u_intensity * axial * (0.28 + 0.72 * fres) * shimmer * 0.42, 0.0, 0.44);
    _output.color = float4(float3(0.90, 0.95, 1.0) * alpha, alpha);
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
        ps.particleSize = 0.26
        ps.particleSizeVariation = 0.10
        ps.particleColor = NSColor(calibratedRed: 0.90, green: 0.95, blue: 1.0, alpha: 0.54)
        ps.blendMode = .additive
        ps.isLightingEnabled = false
        ps.loops = true
        return ps
    }

    static func makeReentrySparksSystem(direction: SCNVector3 = SCNVector3(0, 1, 0)) -> SCNParticleSystem {
        let ps = SCNParticleSystem()
        ps.particleImage = sparkSprite
        ps.birthRate = 0
        ps.particleLifeSpan = 0.44
        ps.particleLifeSpanVariation = 0.16
        ps.particleVelocity = 8.8
        ps.particleVelocityVariation = 2.6
        ps.spreadingAngle = 18
        ps.emittingDirection = direction
        ps.particleSize = 0.082
        ps.particleSizeVariation = 0.042
        ps.particleColor = NSColor(calibratedRed: 1.0, green: 0.58, blue: 0.22, alpha: 0.85)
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

    // MARK: - Plume, Hot-Stage Vent & Plasma Material Factories

    static func makePlumeRig(radius: Float, length: Float, isMethalox: Bool) -> PlumeEffectRig {
        let root = SCNNode()
        root.name = "plumeRig"

        // Smooth 20-segment outer expanding plume sheath (y = -length .. 0, exit at y = 0)
        let segments = 20
        var outerProfile: [(Float, Float)] = []
        var innerProfile: [(Float, Float)] = []
        outerProfile.reserveCapacity(segments + 1)
        innerProfile.reserveCapacity(segments + 1)

        for i in 0...segments {
            let v = Float(i) / Float(segments) // 0 = tail tip, 1 = nozzle exit
            let d = 1.0 - v
            let yOuter = -length * d
            let swell = 0.90 + 0.30 * sin(pow(d, 0.55) * Float.pi)
            let taper = pow(max(0.0, v), 0.48)
            let rOuter = max(0.001, radius * swell * taper)
            outerProfile.append((rOuter, yOuter))

            let yInner = -length * 0.76 * d
            let innerSwell = 0.70 + 0.14 * sin(pow(d, 0.65) * Float.pi)
            let innerTaper = pow(max(0.0, v), 0.62)
            let rInner = max(0.001, radius * innerSwell * innerTaper)
            innerProfile.append((rInner, yInner))
        }

        let outerMat = makePlumeMaterial(isMethalox: isMethalox, isCore: false)
        let outerNode = SCNNode(geometry: SpaceXRocketSceneBuilder.makeLatheGeometry(profile: outerProfile, radialSegments: 28, material: outerMat))
        outerNode.renderingOrder = 12
        outerNode.castsShadow = false

        let innerMat = makePlumeMaterial(isMethalox: isMethalox, isCore: true)
        let innerNode = SCNNode(geometry: SpaceXRocketSceneBuilder.makeLatheGeometry(profile: innerProfile, radialSegments: 24, material: innerMat))
        innerNode.renderingOrder = 14
        innerNode.castsShadow = false

        // Calibrated local omni plume glow illuminating aft skirt, fins, pad & tower without harsh white clipping
        let light = SCNLight()
        light.type = .omni
        light.intensity = 0
        light.attenuationStartDistance = 0.8
        light.attenuationEndDistance = 8.5
        light.color = isMethalox
            ? NSColor(calibratedRed: 0.58, green: 0.74, blue: 1.0, alpha: 1.0)
            : NSColor(calibratedRed: 1.0, green: 0.64, blue: 0.24, alpha: 1.0)
        let lightNode = SCNNode()
        lightNode.light = light
        lightNode.position = SCNVector3(0, -0.22, 0)

        root.addChildNode(outerNode)
        root.addChildNode(innerNode)
        root.addChildNode(lightNode)
        root.isHidden = true

        return PlumeEffectRig(root: root, outerMat: outerMat, innerMat: innerMat, light: light, baseLength: length, isMethalox: isMethalox)
    }

    private static func makePlumeMaterial(isMethalox: Bool, isCore: Bool) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = unitWhiteTexture
        m.isDoubleSided = false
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
        m.setValue(NSNumber(value: 1.0), forKey: "u_radiusScale")
        m.setValue(NSNumber(value: 100.0), forKey: "u_groundClip")
        m.setValue(NSNumber(value: isMethalox ? 0.0 : 1.0), forKey: "u_propellant")
        m.setValue(NSNumber(value: isCore ? 1.0 : 0.0), forKey: "u_core")
        m.setValue(NSNumber(value: 0.0), forKey: "u_impaction")
        return m
    }

    /// Radial exhaust vent bloom firing outward through Starship's 14-bay hot-stage truss ring.
    static func makeHotStageVentRig(radius: Float, height: Float) -> HotStageVentEffectRig {
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = unitWhiteTexture
        m.isDoubleSided = true
        m.blendMode = .add
        m.writesToDepthBuffer = false
        m.readsFromDepthBuffer = true
        m.shaderModifiers = [.fragment: hotStageVentFragmentShader]
        m.setValue(NSNumber(value: 0.0), forKey: "u_intensity")

        let root = SCNNode()
        // Smooth radial flare skirt from truss vents (v = 0) outward (v = 1); mirrored in Y for twin vents
        var profile: [(Float, Float)] = []
        let steps = 12
        for i in 0...steps {
            let t = Float(i) / Float(steps)
            let r = radius * (0.98 + t * 1.65)
            let y = height * 0.06 + t * (height * 0.72)
            profile.append((r, y))
        }
        let geom = SpaceXRocketSceneBuilder.makeLatheGeometry(profile: profile, radialSegments: 32, material: m)
        let upperSkirt = SCNNode(geometry: geom)
        upperSkirt.renderingOrder = 15
        upperSkirt.castsShadow = false
        let lowerSkirt = SCNNode(geometry: geom)
        lowerSkirt.scale = SCNVector3(1, -1, 1)
        lowerSkirt.renderingOrder = 15
        lowerSkirt.castsShadow = false
        root.addChildNode(upperSkirt)
        root.addChildNode(lowerSkirt)

        let light = SCNLight()
        light.type = .omni
        light.intensity = 0
        light.attenuationStartDistance = 0.4
        light.attenuationEndDistance = 8.0
        light.color = NSColor(calibratedRed: 0.65, green: 0.80, blue: 1.0, alpha: 1.0)
        let lightNode = SCNNode()
        lightNode.light = light
        root.addChildNode(lightNode)
        root.isHidden = true

        return HotStageVentEffectRig(root: root, material: m, light: light)
    }

    /// Creates a feathered translucent Prandtl-Glauert transonic condensation collar.
    static func makeTransonicVaporMaterial() -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = unitWhiteTexture
        m.isDoubleSided = true
        m.blendMode = .alpha
        m.writesToDepthBuffer = false
        m.readsFromDepthBuffer = true
        m.shaderModifiers = [.fragment: transonicVaporFragmentShader]
        m.setValue(NSNumber(value: 0.0), forKey: "u_intensity")
        return m
    }

    /// Creates a unified, seamless windward plasma bow-shock sheath wrapping Starship's combined barrel + ogive nose.
    static func makeBellyPlasmaRig(radius: Float, barrelHeight: Float, noseHeight: Float) -> PlasmaEffectRig {
        let innerMat = makePlasmaMaterial(isAxisymmetric: false, layer: 0.0)
        let outerMat = makePlasmaMaterial(isAxisymmetric: false, layer: 1.0)
        let root = SCNNode()

        func makeUnifiedWindwardShell(radialOffset: Float, startAngle: Float, endAngle: Float, material: SCNMaterial) -> SCNNode {
            var profile: [(Float, Float)] = []
            let barrelSteps = 12
            let noseSteps = 18
            let yBottom = -barrelHeight * 0.5
            let yShoulder = barrelHeight * 0.5
            let rBase = radius + radialOffset

            for i in 0..<barrelSteps {
                let t = Float(i) / Float(barrelSteps)
                profile.append((rBase, yBottom + barrelHeight * t))
            }
            for i in 0...noseSteps {
                let nt = Float(i) / Float(noseSteps)
                let y = yShoulder + nt * (noseHeight + radialOffset * 0.35)
                let ogiveR = radius * pow(max(0, 1 - pow(nt, 1.85)), 0.52)
                let r = max(0.012, ogiveR + radialOffset * (1.0 - 0.55 * nt))
                profile.append((r, y))
            }
            let node = SCNNode(geometry: SpaceXRocketSceneBuilder.makeLatheGeometry(
                profile: profile,
                startAngle: startAngle,
                endAngle: endAngle,
                radialSegments: 28,
                material: material
            ))
            node.castsShadow = false
            return node
        }

        let innerShell = makeUnifiedWindwardShell(radialOffset: 0.11, startAngle: Float.pi * 0.03, endAngle: Float.pi * 0.97, material: innerMat)
        innerShell.renderingOrder = 15
        root.addChildNode(innerShell)

        let outerShell = makeUnifiedWindwardShell(radialOffset: 0.28, startAngle: Float.pi * 0.0, endAngle: Float.pi * 1.0, material: outerMat)
        outerShell.renderingOrder = 16
        root.addChildNode(outerShell)

        // Sparks stream backward (-Y) and leeward (-Z) along the Mars belly-flop slipstream
        let sparks = makeReentrySparksSystem(direction: SCNVector3(0, -0.75, -0.66))
        let sparkNode = SCNNode()
        sparkNode.position = SCNVector3(0, barrelHeight * 0.15, radius + 0.10)
        sparkNode.addParticleSystem(sparks)
        root.addChildNode(sparkNode)

        let light = SCNLight()
        light.type = .omni
        light.intensity = 0
        light.attenuationStartDistance = 0.7
        light.attenuationEndDistance = 13.0
        light.color = NSColor(calibratedRed: 1.0, green: 0.46, blue: 0.14, alpha: 1.0)
        let lightNode = SCNNode()
        lightNode.light = light
        lightNode.position = SCNVector3(0, 0.3, radius + 0.95)
        root.addChildNode(lightNode)
        root.isHidden = true

        return PlasmaEffectRig(root: root, materials: [innerMat, outerMat], sparks: sparks, light: light)
    }

    /// Smooth 20-segment detached parabolic bow-shock dome for tail-first booster atmospheric entry.
    static func makeAftEntryPlasmaRig(radius: Float) -> PlasmaEffectRig {
        let innerMat = makePlasmaMaterial(isAxisymmetric: true, layer: 0.0)
        let outerMat = makePlasmaMaterial(isAxisymmetric: true, layer: 1.0)
        let root = SCNNode()

        func makeBowProfile(scaleR: Float, yStart: Float, height: Float) -> [(Float, Float)] {
            var p: [(Float, Float)] = []
            let steps = 20
            for i in 0...steps {
                let t = Float(i) / Float(steps) // 0 = blunt stagnation apex below engines, 1 = trailing skirt wake
                let y = yStart + t * height
                let r = radius * scaleR * (0.04 + 1.24 * pow(t, 0.38))
                p.append((r, y))
            }
            return p
        }

        let innerBow = SCNNode(geometry: SpaceXRocketSceneBuilder.makeLatheGeometry(
            profile: makeBowProfile(scaleR: 1.08, yStart: -0.44, height: 1.50),
            radialSegments: 32,
            material: innerMat
        ))
        innerBow.renderingOrder = 15
        innerBow.castsShadow = false
        root.addChildNode(innerBow)

        let outerBow = SCNNode(geometry: SpaceXRocketSceneBuilder.makeLatheGeometry(
            profile: makeBowProfile(scaleR: 1.26, yStart: -0.54, height: 1.82),
            radialSegments: 28,
            material: outerMat
        ))
        outerBow.renderingOrder = 16
        outerBow.castsShadow = false
        root.addChildNode(outerBow)

        let sparks = makeReentrySparksSystem(direction: SCNVector3(0, 1, 0))
        let sparkNode = SCNNode()
        sparkNode.position = SCNVector3(0, -0.18, 0)
        sparkNode.addParticleSystem(sparks)
        root.addChildNode(sparkNode)

        let light = SCNLight()
        light.type = .omni
        light.intensity = 0
        light.attenuationStartDistance = 0.7
        light.attenuationEndDistance = 11.0
        light.color = NSColor(calibratedRed: 1.0, green: 0.48, blue: 0.16, alpha: 1.0)
        let lightNode = SCNNode()
        lightNode.light = light
        lightNode.position = SCNVector3(0, -0.55, 0.65)
        root.addChildNode(lightNode)
        root.isHidden = true

        return PlasmaEffectRig(root: root, materials: [innerMat, outerMat], sparks: sparks, light: light)
    }

    private static func makePlasmaMaterial(isAxisymmetric: Bool, layer: Float) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = unitWhiteTexture
        m.isDoubleSided = !isAxisymmetric
        m.blendMode = .add
        m.writesToDepthBuffer = false
        m.readsFromDepthBuffer = true
        m.shaderModifiers = [.fragment: plasmaFragmentShader]
        m.setValue(NSNumber(value: 0.0), forKey: "u_plasma")
        m.setValue(NSNumber(value: 0.0), forKey: "u_heatBias")
        m.setValue(NSNumber(value: isAxisymmetric ? 1.0 : 0.0), forKey: "u_wrapMode")
        m.setValue(NSNumber(value: layer), forKey: "u_layer")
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
    private let baseLength: Float
    private let isMethalox: Bool
    private var lastThrottle: Float = -1
    private var lastVacuum: Float = -1
    private var lastLengthScale: Float = -1
    private var lastRadiusScale: Float = -1
    private var lastGroundClip: Float = -1
    private var lastImpaction: Float = -1
    private var lastLightIntensity: CGFloat = -1

    init(root: SCNNode, outerMat: SCNMaterial, innerMat: SCNMaterial, light: SCNLight, baseLength: Float, isMethalox: Bool) {
        self.root = root
        self.outerMat = outerMat
        self.innerMat = innerMat
        self.light = light
        self.baseLength = baseLength
        self.isMethalox = isMethalox
    }

    func update(
        throttle: Float,
        vacuum: Float,
        lengthScale: Float = 1.0,
        radiusScale: Float = 1.0,
        groundClip: Float = 100.0,
        time: Double
    ) {
        let clamped = max(0, min(1, throttle))
        let visible = clamped > 0.02 && lengthScale > 0.01
        if root.isHidden == visible { root.isHidden = !visible }
        guard visible else {
            if lastLightIntensity != 0 {
                light.intensity = 0
                lastLightIntensity = 0
            }
            return
        }
        let flicker = Float(0.93 + 0.07 * sin(time * 52.0) + 0.04 * cos(time * 83.0))
        let nominalLen = baseLength * clamped * lengthScale * (1.0 + 0.44 * vacuum)
        let impaction = max(0.0, min(1.0, (nominalLen - groundClip) / max(0.5, nominalLen)))
        func setIfChanged(_ key: String, _ val: Float, _ last: inout Float) {
            guard abs(val - last) > 0.0005 else { return }
            last = val
            let num = NSNumber(value: val)
            outerMat.setValue(num, forKey: key)
            innerMat.setValue(num, forKey: key)
        }
        setIfChanged("u_throttle", clamped, &lastThrottle)
        setIfChanged("u_vacuum", vacuum, &lastVacuum)
        setIfChanged("u_lengthScale", lengthScale, &lastLengthScale)
        setIfChanged("u_radiusScale", radiusScale, &lastRadiusScale)
        setIfChanged("u_groundClip", groundClip, &lastGroundClip)
        setIfChanged("u_impaction", impaction, &lastImpaction)
        let scaleFactor = min(1.0, 0.45 + 0.55 * radiusScale)
        let groundDamp = 1.0 - 0.35 * impaction
        let nextLight = CGFloat(clamped * flicker * scaleFactor * groundDamp * (isMethalox ? 960 : 1040))
        if abs(nextLight - lastLightIntensity) > 1.0 {
            light.intensity = nextLight
            lastLightIntensity = nextLight
        }
    }
}

@MainActor
final class HotStageVentEffectRig {
    let root: SCNNode
    private let material: SCNMaterial
    private let light: SCNLight
    private var lastIntensity: Float = -1
    private var lastLightIntensity: CGFloat = -1

    init(root: SCNNode, material: SCNMaterial, light: SCNLight) {
        self.root = root
        self.material = material
        self.light = light
    }

    func update(intensity: Float, time: Double) {
        let clamped = max(0, min(1, intensity))
        let visible = clamped > 0.02
        if root.isHidden == visible { root.isHidden = !visible }
        guard visible else {
            if lastLightIntensity != 0 {
                light.intensity = 0
                lastLightIntensity = 0
            }
            return
        }
        let flicker = Float(0.90 + 0.10 * sin(time * 60.0))
        let effective = clamped * flicker
        if abs(effective - lastIntensity) > 0.001 {
            lastIntensity = effective
            material.setValue(NSNumber(value: effective), forKey: "u_intensity")
        }
        let nextLight = CGFloat(effective * 1250)
        if abs(nextLight - lastLightIntensity) > 1.0 {
            light.intensity = nextLight
            lastLightIntensity = nextLight
        }
    }
}

@MainActor
final class PlasmaEffectRig {
    let root: SCNNode
    private let materials: [SCNMaterial]
    private let sparks: SCNParticleSystem
    private let light: SCNLight
    private var lastIntensity: Float = -1
    private var lastHeatBias: Float = -1
    private var lastLightIntensity: CGFloat = -1
    private var lastSparkRate: CGFloat = -1

    init(root: SCNNode, materials: [SCNMaterial], sparks: SCNParticleSystem, light: SCNLight) {
        self.root = root
        self.materials = materials
        self.sparks = sparks
        self.light = light
    }

    func update(intensity: Float, heatBias: Float = 0.0, time: Double) {
        let clamped = max(0, min(1, intensity))
        let visible = clamped > 0.02
        if root.isHidden == visible { root.isHidden = !visible }
        let nextSparks: CGFloat = visible ? CGFloat(clamped * 115.0) : 0
        if abs(nextSparks - lastSparkRate) > 0.5 {
            sparks.birthRate = nextSparks
            lastSparkRate = nextSparks
        }
        guard visible else {
            if lastLightIntensity != 0 {
                light.intensity = 0
                lastLightIntensity = 0
            }
            return
        }
        if abs(clamped - lastIntensity) > 0.0005 {
            lastIntensity = clamped
            let num = NSNumber(value: clamped)
            for m in materials { m.setValue(num, forKey: "u_plasma") }
        }
        if abs(heatBias - lastHeatBias) > 0.0005 {
            lastHeatBias = heatBias
            let num = NSNumber(value: heatBias)
            for m in materials { m.setValue(num, forKey: "u_heatBias") }
        }
        let flicker = Float(0.91 + 0.09 * sin(time * 38.0))
        let nextLight = CGFloat(clamped * flicker * 920)
        if abs(nextLight - lastLightIntensity) > 1.0 {
            light.intensity = nextLight
            lastLightIntensity = nextLight
        }
    }
}
