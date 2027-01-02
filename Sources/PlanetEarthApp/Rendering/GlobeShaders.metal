#include <metal_stdlib>
using namespace metal;

constant float PI = 3.14159265359;
constant float DEG_TO_RAD = PI / 180.0;
constant float PLANE_SCALE_X = 1.92;
constant float PLANE_SCALE_Y = 0.96;

constant float ROBINSON_PLEN[19] = {
    1.0000, 0.9986, 0.9954, 0.9900, 0.9822, 0.9730, 0.9600, 0.9427, 0.9216, 0.8962,
    0.8679, 0.8350, 0.7986, 0.7597, 0.7186, 0.6732, 0.6213, 0.5722, 0.5322
};
constant float ROBINSON_PDFE[19] = {
    0.0000, 0.0620, 0.1240, 0.1860, 0.2480, 0.3100, 0.3720, 0.4340, 0.4958, 0.5571,
    0.6176, 0.6769, 0.7346, 0.7903, 0.8435, 0.8936, 0.9394, 0.9761, 1.0000
};

constant float3 COUNTRY_PALETTE[12] = {
    float3(0.95, 0.93, 0.86), // Cream
    float3(0.76, 0.90, 0.82), // Pale Mint
    float3(0.95, 0.87, 0.75), // Warm Sand
    float3(0.85, 0.82, 0.93), // Misty Lavender
    float3(0.81, 0.89, 0.74), // Soft Sage
    float3(0.95, 0.81, 0.76), // Dusty Peach
    float3(0.96, 0.92, 0.73), // Pale Butter
    float3(0.93, 0.80, 0.84), // Soft Rose
    float3(0.73, 0.87, 0.87), // Seafoam Mist
    float3(0.96, 0.85, 0.69), // Pale Apricot
    float3(0.79, 0.85, 0.95), // Light Periwinkle
    float3(0.89, 0.91, 0.85)  // Cool Alabaster
};

struct GlobeUniforms {
    float4x4 viewProj;
    float4 cameraPos;        // xyz = eye, w = timeSec
    float4 solarDir;         // xyz = unit sun direction, w = dayNightEnabled (0/1)
    float4 atmosphereColor;  // rgb = glow color, w = intensity
    float4 ringParams;       // x = innerR, y = outerR, z = hasRings, w = axialTiltRad
    float4 projectionParams; // x = fromProj, y = toProj, z = morphT, w = flatFade (0=3D, 1=flat)
    float4 azimuthalOrigin;  // x = latDeg, y = lonDeg, z = terrainBlend, w = weatherBlend
    float4 overlayFlags;     // x = timeZonesOn, y = unused, z = hasNightTex, w = hasTerrainTex
    uint4 highlightIDs;      // x = selectedID, y = hoveredID, z = quizCorrectID, w = quizWrongID
    int4 shaderStyle;        // x = style (0 tex, 1 sun, 2..8 moon), y = hoveredTZByte, z = hasCountryMask, w = isSubSphere
    float4 accentTint;       // rgb = moon/body tint, w = modelScale
    float4 modelOffset;      // xyz = translation for sub-sphere, w = axial spin deg (or solarSystemTime for belts)
    float4 cutawayParams;    // x = progress (0..1), y = unused, z = unused, w = innerCoreR
    float4 shadowCaster;     // xyz = occluder world center, w = effective radius (>0 enables eclipse shadow)
    float4 shadowStyle;      // x = penumbra softness, y = umbra darkness, z = red blood-moon tint, w = star halo mode (1=tight, 2=distant Sun) / country map mode (Earth)
};

struct InteriorUniforms {
    float4 layerColorOuterR[5]; // rgb = albedo, w = outerRadiusFraction
    float4 layerMeta[5];        // x = innerRadiusFraction, y = emissive, z = isHighlighted, w = unused
    int4 counts;                // x = layerCount, y = highlightedIndex, z = isStar, w = 0
};

struct BodyVertexIn {
    float2 latLon [[attribute(0)]];
    float2 uv [[attribute(1)]];
};

struct BodyVertexOut {
    float4 position [[position]];
    float3 worldPos;
    float3 sphereNormal;
    float2 uv;
    float3 localDir;
};

struct LineRenderParams {
    float4 color;         // rgba = line color (projected lines; ignored by worldLineVertex)
    float4 viewportStyle; // xy = drawableSizePx, z = signed halfWidthPx (<0 => round caps), w = altitudeOffset
};

struct WorldLineIn {
    float3 pos [[attribute(0)]];
    float4 color [[attribute(1)]];
};

struct WorldLineSegVert {
    float3 pos;
    float4 color;
};
static_assert(sizeof(WorldLineSegVert) == 32, "WorldLineSegVert must match Swift WorldLineVert (32)");

struct LineOut {
    float4 position [[position]];
    float4 color;
    float2 localPos [[center_no_perspective]]; // x = along segment [px], y = across segment [px]
    float4 segMeta [[flat]];                   // x = segLenPx, y = effHalfWidthPx, z = aaPx, w = capMode
};

struct CometTailOut {
    float4 position [[position]];
    float4 color;
};

struct SurfacePinInstance {
    float4 posOrLatLon;      // mode 0 (surface): x = latDeg, y = lonDeg, z = altOffset, w = fadeStart
                             // mode 1 (world3D): xyz = worldPos, w = 0
    float4 modeAlphaScale;   // x = mode (0=surface, 1=world3D), y = alphaMul, z = scaleMul, w = hasCapsuleRing (0/1)
    float4 uvRect;           // xy = uvMin, zw = uvMax; uvMax.x <= uvMin.x => analytical AA circle dot
    float4 sizeAnchor;       // xy = sizePt, zw = anchorOffsetPt (+x right, +y up)
    float4 tintHighlight;    // rgb = accent/ring color, w = highlightStrength (0..1)
};
static_assert(sizeof(SurfacePinInstance) == 80, "SurfacePinInstance must match Swift SurfacePinInstance (80)");

struct SurfacePinOut {
    float4 position [[position]];
    float2 uv;
    float2 uvStep [[flat]];     // UV delta per physical screen pixel for 2×2 area-conserving supersampling
    float2 localPx;             // pixels from quad center (used for analytical circle & highlight ring)
    float2 halfPillPx [[flat]]; // analytical pill half-extents in pixels (for crisp hover/select ring)
    float4 meta;                // x = alpha, y = highlight, z = isProceduralDot (0/1), w = dotRadiusPx or hasCapsuleRing
    float3 tint;
};

struct StarIn {
    float3 pos [[attribute(0)]];
    float4 colorSize [[attribute(1)]]; // rgb = spectral color, w = pointSize
    float phase [[attribute(2)]];
};

struct StarOut {
    float4 position [[position]];
    float pointSize [[point_size]];
    float4 color;
};

// MARK: - Projection Helpers

static float2 robinsonPLEN_PDFE(float absLatDeg) {
    float s = clamp(absLatDeg, 0.0, 90.0) / 5.0;
    int i0 = min(17, int(floor(s)));
    float t = s - float(i0);
    return float2(
        mix(ROBINSON_PLEN[i0], ROBINSON_PLEN[i0 + 1], t),
        mix(ROBINSON_PDFE[i0], ROBINSON_PDFE[i0 + 1], t)
    );
}

static float3 rotateYVec(float3 v, float rad) {
    float s, c;
    s = sincos(rad, c);
    return float3(v.x * c + v.z * s, v.y, -v.x * s + v.z * c);
}

static float3 latLonToSphere(float latDeg, float lonDeg) {
    float sl, cl, sn, cn;
    sl = sincos(latDeg * DEG_TO_RAD, cl);
    sn = sincos(lonDeg * DEG_TO_RAD, cn);
    return float3(cl * sn, sl, cl * cn);
}

static float solveMollweide(float phi) {
    float absPhi = abs(phi);
    if (absPhi >= PI * 0.5 - 1e-6) return phi < 0.0 ? -PI * 0.5 : PI * 0.5;
    float sgn = phi < 0.0 ? -1.0 : 1.0;
    float target = PI * sin(absPhi);
    if (absPhi > 1.45) {
        float rhs = PI - target;
        float u = pow(max(0.0, 0.75 * rhs), 1.0 / 3.0);
        for (int i = 0; i < 6; i++) {
            float s2, c2;
            s2 = sincos(2.0 * u, c2);
            float denom = 2.0 - 2.0 * c2;
            if (denom < 1e-6) break;
            float delta = (2.0 * u - s2 - rhs) / denom;
            u -= delta;
            if (abs(delta) < 1e-6) break;
        }
        return sgn * clamp(PI * 0.5 - u, 0.0, PI * 0.5);
    }
    float theta = absPhi;
    for (int i = 0; i < 6; i++) {
        float s2, c2;
        s2 = sincos(2.0 * theta, c2);
        float denom = 2.0 + 2.0 * c2;
        if (abs(denom) < 1e-5) break;
        float delta = (2.0 * theta + s2 - target) / denom;
        theta -= delta;
        if (abs(delta) < 1e-6) break;
    }
    return sgn * clamp(theta, 0.0, PI * 0.5);
}

static float3 projectSingle(float latDeg, float lonDeg, int projID, float2 azOriginDeg, float radius, float spinDeg) {
    if (projID == 0) {
        return latLonToSphere(latDeg, lonDeg + spinDeg) * radius;
    }
    float phi = latDeg * DEG_TO_RAD;
    float lam = lonDeg * DEG_TO_RAD;
    float zLift = radius - 1.0;

    if (projID == 1) { // Mercator
        float cPhi = clamp(latDeg, -85.0, 85.0) * DEG_TO_RAD;
        float yNorm = clamp(log(tan(PI * 0.25 + cPhi * 0.5)) / PI, -1.05, 1.05);
        return float3((lam / PI) * 1.52, yNorm * 1.52, zLift);
    }
    if (projID == 2) { // Robinson
        float2 pp = robinsonPLEN_PDFE(abs(latDeg));
        float sgn = latDeg >= 0.0 ? 1.0 : -1.0;
        return float3((lam / PI) * pp.x * PLANE_SCALE_X, sgn * pp.y * PLANE_SCALE_Y * 1.02, zLift);
    }
    if (projID == 3) { // Mollweide (Equal-Area)
        float theta = solveMollweide(phi);
        float st, ct;
        st = sincos(theta, ct);
        return float3((lam / PI) * ct * PLANE_SCALE_X, st * PLANE_SCALE_Y, zLift);
    }
    if (projID == 4) { // Equirectangular
        return float3((lam / PI) * PLANE_SCALE_X, (phi / (PI * 0.5)) * PLANE_SCALE_Y, zLift);
    }
    // 5 = Azimuthal Equidistant centered on azOriginDeg
    float sp0, cp0, sp, cp, sd, cd;
    sp0 = sincos(azOriginDeg.x * DEG_TO_RAD, cp0);
    sp = sincos(phi, cp);
    sd = sincos(lam - azOriginDeg.y * DEG_TO_RAD, cd);
    float cosC = clamp(sp0 * sp + cp0 * cp * cd, -1.0, 1.0);
    float c = acos(cosC);
    if (c < 1e-4) return float3(0.0, 0.0, zLift);
    float tx = cp * sd;
    float ty = cp0 * sp - sp0 * cp * cd;
    float len = length(float2(tx, ty));
    if (len < 1e-5) {
        return float3(0.0, c > PI * 0.5 ? -1.28 : 0.0, zLift);
    }
    float r = (c / PI) * 1.28;
    return float3(tx / len * r, ty / len * r, zLift);
}

static float3 projectMorphed(float latDeg, float lonDeg, constant GlobeUniforms& u, float radius) {
    int fromP = int(u.projectionParams.x + 0.5);
    int toP = int(u.projectionParams.y + 0.5);
    float t = clamp(u.projectionParams.z, 0.0, 1.0);
    if (u.shaderStyle.w == 1) {
        return latLonToSphere(latDeg, lonDeg + u.modelOffset.w) * u.accentTint.w + u.modelOffset.xyz;
    }
    float spinDeg = u.modelOffset.w;
    if (fromP == toP || t >= 0.999) {
        return projectSingle(latDeg, lonDeg, toP, u.azimuthalOrigin.xy, radius, spinDeg);
    }
    float3 a = projectSingle(latDeg, lonDeg, fromP, u.azimuthalOrigin.xy, radius, spinDeg);
    float3 b = projectSingle(latDeg, lonDeg, toP, u.azimuthalOrigin.xy, radius, spinDeg);
    return mix(a, b, t);
}

// MARK: - Procedural 3D Noise for Solar Plasma & Moons

static float hash31(float3 p) {
    p = fract(p * 0.1031);
    p += dot(p, p.yzx + 33.33);
    return fract((p.x + p.y) * p.z);
}

static float noise3(float3 p) {
    float3 i = floor(p);
    float3 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float n000 = hash31(i + float3(0,0,0));
    float n100 = hash31(i + float3(1,0,0));
    float n010 = hash31(i + float3(0,1,0));
    float n110 = hash31(i + float3(1,1,0));
    float n001 = hash31(i + float3(0,0,1));
    float n101 = hash31(i + float3(1,0,1));
    float n011 = hash31(i + float3(0,1,1));
    float n111 = hash31(i + float3(1,1,1));
    return mix(
        mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
        mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y),
        f.z
    );
}

static float fbm(float3 p) {
    float val = 0.0;
    float amp = 0.5;
    for (int i = 0; i < 4; i++) {
        val += amp * noise3(p);
        p = p * 2.08 + float3(1.7, 9.2, 4.1);
        amp *= 0.5;
    }
    return val;
}

// MARK: - Body Surface Shaders

static float4 gaussian4Weights(float t) {
    // sigma = 0.50: preserves isolated 1×1 islands (peak 0.62 > 0.50) and keeps straight edges centered at 0.50.
    constexpr float k = -2.0; // -0.5 / (0.50 * 0.50)
    float4 d = float4(-1.0 - t, -t, 1.0 - t, 2.0 - t);
    float4 w = exp(k * d * d);
    return w / (w.x + w.y + w.z + w.w);
}

static uint pickHighlightID(uint4 ids, uint id00, uint id10, uint id01, uint id11) {
    // Priority: quizCorrect (.z) > quizWrong (.w) > selected (.x) > hovered (.y)
    uint ordered[4] = { ids.z, ids.w, ids.x, ids.y };
    for (int k = 0; k < 4; k++) {
        uint candidate = ordered[k];
        if (candidate != 0 && (id00 == candidate || id10 == candidate || id01 == candidate || id11 == candidate)) {
            return candidate;
        }
    }
    return 0;
}

static float3 countryPaletteColor(uint cid) {
    if (cid == 0) return float3(0.42, 0.72, 0.87); // Soft cartographic ocean blue
    return COUNTRY_PALETTE[(cid * 73u + 19u) % 12u];
}

static float4 timeZoneTintPremul(uint tzByte, int hoveredTZByte) {
    if (tzByte < 80 || tzByte > 184) return float4(0.0);
    int quarters = int(tzByte) - 128;
    int hourIdx = int(floor(float(quarters) / 4.0));
    float parity = float(abs(hourIdx) % 3) / 2.0;
    float3 tzColor = mix(float3(0.18, 0.58, 0.95), float3(0.45, 0.82, 0.96), parity);
    float tintAmt = (quarters % 4 != 0) ? 0.24 : 0.14; // Half/quarter-hour zones slightly brighter
    if (int(tzByte) == hoveredTZByte) {
        float hoverA = 0.32;
        float outA = tintAmt + hoverA * (1.0 - tintAmt);
        float3 premul = tzColor * tintAmt * (1.0 - hoverA) + float3(0.32, 0.92, 1.0) * hoverA;
        return float4(premul, outA);
    }
    return float4(tzColor * tintAmt, tintAmt);
}

vertex BodyVertexOut bodyVertex(BodyVertexIn in [[stage_in]], constant GlobeUniforms& u [[buffer(1)]]) {
    BodyVertexOut out;
    if (u.shaderStyle.w == 3) {
        // Polar Azimuthal Equidistant mesh: latLon.x = rho [0..1], uv = (sin(az), cos(az)), cut at exact antipode
        float rho = in.latLon.x;
        float sa = in.uv.x;
        float ca = in.uv.y;
        float phi0 = u.azimuthalOrigin.x * DEG_TO_RAD;
        float lam0 = u.azimuthalOrigin.y * DEG_TO_RAD;
        float cp0 = cos(phi0), sp0 = sin(phi0);
        float cl0 = cos(lam0), sl0 = sin(lam0);
        float3 O = float3(cp0 * sl0, sp0, cp0 * cl0);
        float3 E = float3(cl0, 0.0, -sl0);
        float3 N = float3(-sp0 * sl0, cp0, -sp0 * cl0);
        float c = rho * PI;
        float3 localDir = cos(c) * O + sin(c) * (sa * E + ca * N);
        float3 sphereDir = rotateYVec(localDir, u.modelOffset.w * DEG_TO_RAD * (1.0 - u.projectionParams.w));
        float3 azPos = float3(rho * sa * 1.28, rho * ca * 1.28, 0.0);
        float3 pos = mix(sphereDir, azPos, u.projectionParams.w);
        out.position = u.viewProj * float4(pos, 1.0);
        out.worldPos = pos;
        out.sphereNormal = sphereDir;
        out.localDir = localDir;
        out.uv = float2(0.0);
        return out;
    }
    float3 localDir = latLonToSphere(in.latLon.x, in.latLon.y);
    float spinAmt = (u.shaderStyle.w == 1) ? u.modelOffset.w : u.modelOffset.w * (1.0 - u.projectionParams.w);
    float3 sphereDir = rotateYVec(localDir, spinAmt * DEG_TO_RAD);
    int fromP = int(u.projectionParams.x + 0.5);
    int toP = int(u.projectionParams.y + 0.5);
    float3 pos;
    if (u.shaderStyle.w == 1) {
        pos = sphereDir * u.accentTint.w + u.modelOffset.xyz;
    } else if (fromP == 0 && toP == 0) {
        pos = sphereDir;
    } else {
        pos = projectMorphed(in.latLon.x, in.latLon.y, u, 1.0);
    }
    out.position = u.viewProj * float4(pos, 1.0);
    out.worldPos = pos;
    out.sphereNormal = sphereDir;
    out.localDir = localDir;
    out.uv = in.uv;
    return out;
}

static bool isInsideCutawayOctant(float3 localDir, float progress) {
    if (localDir.y <= 0.0 || localDir.z <= -0.001 || localDir.x <= -0.001) return false;
    float lx = max(0.0, localDir.x);
    float lz = max(0.0, localDir.z);
    if (lx + lz < 1e-6) return false;
    return atan2(lx, lz) < progress * (PI * 0.5);
}

static uint4 gatherMaskIDs(texture2d<float> tex, sampler s, float2 coord) {
    return uint4(round(tex.gather(s, coord) * 255.0));
}

fragment float4 bodyFragment(
    BodyVertexOut in [[stage_in]],
    constant GlobeUniforms& u [[buffer(1)]],
    texture2d<float> dayTex [[texture(0)]],
    texture2d<float> nightTex [[texture(1)]],
    texture2d<float> terrainTex [[texture(2)]],
    texture2d<float> countryMaskTex [[texture(3)]],
    texture2d<float> tzMaskTex [[texture(4)]],
    texture2d<float> weatherPrecipTex [[texture(5)]],
    texture2d<float> weatherGridTex [[texture(6)]]
) {
    constexpr sampler linearWrap(coord::normalized, s_address::repeat, t_address::clamp_to_edge, filter::linear, mip_filter::linear, max_anisotropy(8));
    constexpr sampler trilinearWrap(coord::normalized, s_address::repeat, t_address::clamp_to_edge, filter::linear, mip_filter::linear);
    constexpr sampler linearClamp(coord::normalized, address::clamp_to_edge, filter::linear, mip_filter::linear);
    constexpr sampler maskWrapXClampY(coord::normalized, s_address::repeat, t_address::clamp_to_edge, filter::nearest);
    bool countryMapOn = (u.shaderStyle.z == 1 && u.shaderStyle.x == 0 && u.shadowStyle.w > 0.5);

    float time = u.cameraPos.w;
    float3 N = normalize(in.sphereNormal);
    float3 V = normalize(u.cameraPos.xyz - in.worldPos);
    float3 L = normalize(u.solarDir.xyz);
    float flatFade = u.projectionParams.w;
    int style = u.shaderStyle.x;

    // Compute per-fragment UV and wrapped mipmap derivatives in uniform control flow for seamless ±180° sampling
    float2 uv = in.uv;
    if (u.shaderStyle.w == 3) {
        float3 d = normalize(in.localDir);
        float latRad = asin(clamp(d.y, -1.0, 1.0));
        float lonRad = (d.x * d.x + d.z * d.z > 1e-10) ? atan2(d.x, d.z) : 0.0;
        uv = float2(lonRad / (2.0 * PI) + 0.5, 0.5 - latRad / PI);
    }
    float2 duvdx = dfdx(uv);
    float2 duvdy = dfdy(uv);
    if (u.shaderStyle.w == 3) {
        duvdx.x = fract(duvdx.x + 0.5) - 0.5;
        duvdy.x = fract(duvdy.x + 0.5) - 0.5;
    }

    // Animated octant cutaway discard on primary 3D body
    if (u.cutawayParams.x > 0.005 && flatFade < 0.05 && u.shaderStyle.w == 0) {
        if (isInsideCutawayOctant(in.localDir, u.cutawayParams.x)) discard_fragment();
    }

    // 1. Living Solar Plasma Shader for the Sun
    if (style == 1) {
        float2 uv1 = float2(in.uv.x + time * 0.008, in.uv.y);
        float2 uv2 = float2(in.uv.x - time * 0.005, in.uv.y + sin(time * 0.05) * 0.004);
        float3 baseTex = dayTex.sample(linearWrap, uv1).rgb;
        float3 baseTex2 = dayTex.sample(linearWrap, uv2).rgb;
        float gran = fbm(in.localDir * 8.0 + float3(time * 0.08, 0, time * 0.05));
        float3 col = mix(baseTex, baseTex2, 0.35) * (0.85 + 0.45 * gran);
        float ndv = clamp(dot(N, V), 0.0, 1.0);
        float limb = pow(1.0 - ndv, 2.2);
        col += float3(1.0, 0.42, 0.08) * limb * 0.65;
        if (u.shadowStyle.w > 1.5) {
            float core = pow(ndv, 1.15);
            col = mix(col * 1.35, float3(1.0, 0.97, 0.88), core * 0.72);
            col += float3(1.0, 0.72, 0.28) * pow(1.0 - ndv, 1.8) * 0.45;
            return float4(clamp(col, 0.0, 1.0), 1.0);
        }
        return float4(clamp(col * 1.25, 0.0, 1.6), 1.0);
    }

    // Hoist shared country mask 2×2 gather (and lazy 4×4 gather + Gaussian weights on borders) to eliminate redundant fetches.
    bool hasHighlights = (u.shaderStyle.z == 1 && (u.highlightIDs.x | u.highlightIDs.y | u.highlightIDs.z | u.highlightIDs.w) != 0);
    bool cmLoaded = false;
    bool cm4x4Loaded = false;
    bool cmAllSame = false;
    float2 cmSize = float2(1.0);
    float2 invCmSize = float2(1.0);
    float2 cmI = float2(0.0);
    float2 cmF = float2(0.0);
    uint4 cmCenter = uint4(0); // w=(0,0), z=(1,0), x=(0,1), y=(1,1)
    uint4 cmTL = uint4(0), cmTR = uint4(0), cmBL = uint4(0), cmBR = uint4(0);
    float4 cmWx = float4(0.0), cmWy = float4(0.0);

    float3 albedo;
    if (countryMapOn) {
        cmSize = float2(countryMaskTex.get_width(), countryMaskTex.get_height());
        invCmSize = 1.0 / cmSize;
        float2 p = uv * cmSize - 0.5;
        cmI = floor(p);
        cmF = p - cmI;
        cmCenter = gatherMaskIDs(countryMaskTex, maskWrapXClampY, (cmI + 1.0) * invCmSize);
        cmLoaded = true;
        cmAllSame = (cmCenter.x == cmCenter.w && cmCenter.y == cmCenter.w && cmCenter.z == cmCenter.w);
        if (cmAllSame) {
            albedo = countryPaletteColor(cmCenter.w);
        } else {
            cmTL = gatherMaskIDs(countryMaskTex, maskWrapXClampY, cmI * invCmSize);
            cmTR = gatherMaskIDs(countryMaskTex, maskWrapXClampY, (cmI + float2(2.0, 0.0)) * invCmSize);
            cmBL = gatherMaskIDs(countryMaskTex, maskWrapXClampY, (cmI + float2(0.0, 2.0)) * invCmSize);
            cmBR = gatherMaskIDs(countryMaskTex, maskWrapXClampY, (cmI + float2(2.0, 2.0)) * invCmSize);
            cmWx = gaussian4Weights(cmF.x);
            cmWy = gaussian4Weights(cmF.y);
            cm4x4Loaded = true;
            float3 r0 = (countryPaletteColor(cmTL.w) * cmWx.x + countryPaletteColor(cmTL.z) * cmWx.y + countryPaletteColor(cmTR.w) * cmWx.z + countryPaletteColor(cmTR.z) * cmWx.w) * cmWy.x;
            float3 r1 = (countryPaletteColor(cmTL.x) * cmWx.x + countryPaletteColor(cmTL.y) * cmWx.y + countryPaletteColor(cmTR.x) * cmWx.z + countryPaletteColor(cmTR.y) * cmWx.w) * cmWy.y;
            float3 r2 = (countryPaletteColor(cmBL.w) * cmWx.x + countryPaletteColor(cmBL.z) * cmWx.y + countryPaletteColor(cmBR.w) * cmWx.z + countryPaletteColor(cmBR.z) * cmWx.w) * cmWy.z;
            float3 r3 = (countryPaletteColor(cmBL.x) * cmWx.x + countryPaletteColor(cmBL.y) * cmWx.y + countryPaletteColor(cmBR.x) * cmWx.z + countryPaletteColor(cmBR.y) * cmWx.w) * cmWy.w;
            albedo = r0 + r1 + r2 + r3;
        }
    } else if (style == 0) {
        albedo = dayTex.sample(linearWrap, uv, gradient2d(duvdx, duvdy)).rgb;
    } else if (style == 2) { // Io
        float n1 = fbm(in.localDir * 6.5);
        float n2 = fbm(in.localDir * 14.0 + 3.0);
        albedo = mix(float3(0.86, 0.72, 0.18), float3(0.96, 0.88, 0.38), n1);
        albedo = mix(albedo, float3(0.55, 0.24, 0.08), smoothstep(0.62, 0.82, n2));
        albedo = mix(albedo, float3(0.08, 0.07, 0.06), smoothstep(0.78, 0.90, noise3(in.localDir * 18.0)));
    } else if (style == 3) { // Europa
        float n1 = fbm(in.localDir * 5.0);
        float ridge = abs(sin((in.localDir.x * 16.0 + n1 * 4.5)) * cos((in.localDir.y * 12.0 - n1 * 3.8)));
        float crack = smoothstep(0.08, 0.0, ridge);
        albedo = mix(float3(0.84, 0.82, 0.76), float3(0.94, 0.93, 0.90), n1);
        albedo = mix(albedo, float3(0.54, 0.34, 0.22), crack * 0.75);
    } else if (style == 4) { // Ganymede
        float n1 = fbm(in.localDir * 4.2);
        float grooves = 0.5 + 0.5 * sin(in.localDir.y * 32.0 + n1 * 7.0);
        albedo = mix(float3(0.36, 0.32, 0.28), float3(0.68, 0.65, 0.60), smoothstep(0.38, 0.68, n1));
        albedo *= 0.88 + 0.18 * grooves;
    } else if (style == 5) { // Callisto
        float n1 = fbm(in.localDir * 6.0);
        float flecks = smoothstep(0.72, 0.88, noise3(in.localDir * 24.0));
        albedo = mix(float3(0.24, 0.21, 0.18), float3(0.42, 0.38, 0.33), n1) + flecks * 0.35;
    } else if (style == 6) { // Titan
        float band = fbm(float3(in.localDir.x * 2.0, in.localDir.y * 8.0, in.localDir.z * 2.0));
        albedo = mix(float3(0.76, 0.52, 0.20), float3(0.92, 0.70, 0.32), band);
    } else if (style == 7) { // Enceladus
        float n1 = fbm(in.localDir * 6.0);
        float southMask = smoothstep(-0.55, -0.82, in.localDir.y);
        float stripes = smoothstep(0.14, 0.0, abs(sin(in.localDir.x * 22.0 + n1 * 4.0)));
        albedo = mix(float3(0.84, 0.89, 0.94), float3(0.96, 0.98, 1.0), n1);
        albedo = mix(albedo, float3(0.32, 0.64, 0.96), southMask * stripes * 0.85);
    } else if (style == 9) { // Procedural Pluto with Tombaugh Regio heart & Cthulhu Macula
        float n1 = fbm(in.localDir * 5.2);
        float n2 = fbm(in.localDir * 11.0 + 4.3);
        float latDeg = (0.5 - uv.y) * 180.0;
        float lonDeg = (uv.x - 0.5) * 360.0;
        // Warm pale tan/ochre nitrogen & methane plains
        albedo = mix(float3(0.68, 0.56, 0.46), float3(0.86, 0.77, 0.68), n1);
        // Dark reddish-brown Cthulhu Macula equatorial band
        float dLonBand = lonDeg + 72.0;
        float cthulhu = smoothstep(55.0, 18.0, abs(dLonBand)) * smoothstep(22.0, 6.0, abs(latDeg + 4.0));
        albedo = mix(albedo, float3(0.28, 0.16, 0.12) * (0.8 + 0.35 * n2), cthulhu * 0.85);
        // Heart-shaped Tombaugh Regio (Sputnik Planitia) centered near (lat 18°, lon 15°)
        float hx = (lonDeg - 15.0) / 18.0;
        float hy = (latDeg - 14.0) / 16.5;
        float a = hx * hx + hy * hy - 1.0;
        float heartVal = a * a * a - hx * hx * hy * hy * hy;
        float heartMask = smoothstep(0.18, -0.08, heartVal);
        float3 leftLobe = float3(0.95, 0.92, 0.86);
        float3 rightLobe = float3(0.88, 0.82, 0.74);
        float3 heartCol = mix(leftLobe, rightLobe, smoothstep(-0.3, 0.4, hx)) * (0.94 + 0.08 * n2);
        albedo = mix(albedo, heartCol, heartMask * 0.94);
    } else { // Procedural Rocky Moon
        float n1 = fbm(in.localDir * 5.8);
        float craters = smoothstep(0.68, 0.86, noise3(in.localDir * 16.0));
        albedo = u.accentTint.rgb * (0.58 + 0.52 * n1) * (1.0 - 0.32 * craters);
    }

    // Terrain overlay + subtle relief shading
    float terrainBlend = u.azimuthalOrigin.z;
    float reliefShade = 1.0;
    if (!countryMapOn && terrainBlend > 0.01 && u.overlayFlags.w > 0.5) {
        float3 terrCol = terrainTex.sample(linearWrap, uv, gradient2d(duvdx, duvdy)).rgb;
        float tx = terrainTex.sample(trilinearWrap, uv + float2(0.0008, 0.0), gradient2d(duvdx, duvdy)).g;
        float ty = terrainTex.sample(trilinearWrap, uv + float2(0.0, 0.0014), gradient2d(duvdx, duvdy)).g;
        float t0 = terrCol.g;
        float bump = ((t0 - tx) + (t0 - ty)) * 4.2;
        reliefShade = clamp(1.0 + bump * terrainBlend, 0.72, 1.32);
        albedo = mix(albedo, terrCol, terrainBlend * 0.88);
    }

    // Day/Night Terminator Lighting
    float dayNightOn = u.solarDir.w;
    float ndl = dot(N, L);
    float lightFactor = mix(1.0, smoothstep(-0.18, 0.24, ndl), dayNightOn);
    // Keep subtle ambient glow on night side so Earth continents stay readable without washing out city lights
    float ambient = dayNightOn > 0.5 ? (countryMapOn ? 0.34 : (u.shaderStyle.x == 0 ? 0.065 : 0.06)) : 1.0;
    float3 lit = albedo * reliefShade * mix(ambient, countryMapOn ? 1.0 : 1.08, lightFactor);

    // Subtle twilight scattering along dusk/dawn terminator band
    if (!countryMapOn && dayNightOn > 0.5) {
        float tw = ndl * (1.0 / 0.13);
        float twilight = exp(-(tw * tw)) * (1.0 - flatFade * 0.35);
        lit += u.atmosphereColor.rgb * float3(1.15, 0.68, 0.42) * twilight * 0.18 * u.atmosphereColor.w;
    }

    // Earth night city lights (VIIRS Black Marble) — skip 4K fetch on sunlit hemisphere
    if (!countryMapOn && u.overlayFlags.z > 0.5 && dayNightOn > 0.5) {
        float nightMask = smoothstep(0.14, -0.22, ndl);
        if (nightMask > 0.001) {
            float3 cityLights = nightTex.sample(linearWrap, uv, gradient2d(duvdx, duvdy)).rgb;
            lit += cityLights * float3(1.08, 0.90, 0.68) * nightMask * 1.15;
        }
    }

    // Subtle specular ocean glint on Earth in 3D view (bilinear coastline blend via shared gather)
    if (!countryMapOn && u.shaderStyle.z == 1 && flatFade < 0.8 && ndl > 0.0) {
        float3 hVec = L + V;
        float hLen = length(hVec);
        if (hLen > 1e-4) {
            float3 H = hVec / hLen;
            float spec = pow(max(dot(N, H), 0.0), 42.0) * lightFactor * (1.0 - flatFade);
            if (spec > 0.001) {
                if (!cmLoaded) {
                    cmSize = float2(countryMaskTex.get_width(), countryMaskTex.get_height());
                    invCmSize = 1.0 / cmSize;
                    float2 mp = uv * cmSize - 0.5;
                    cmI = floor(mp);
                    cmF = mp - cmI;
                    cmCenter = gatherMaskIDs(countryMaskTex, maskWrapXClampY, (cmI + 1.0) * invCmSize);
                    cmLoaded = true;
                    cmAllSame = (cmCenter.x == cmCenter.w && cmCenter.y == cmCenter.w && cmCenter.z == cmCenter.w);
                }
                float o00 = cmCenter.w == 0 ? 1.0 : 0.0;
                float o10 = cmCenter.z == 0 ? 1.0 : 0.0;
                float o01 = cmCenter.x == 0 ? 1.0 : 0.0;
                float o11 = cmCenter.y == 0 ? 1.0 : 0.0;
                float oceanFrac = mix(mix(o00, o10, cmF.x), mix(o01, o11, cmF.x), cmF.y);
                lit += float3(0.45, 0.72, 1.0) * spec * 0.24 * oceanFrac;
            }
        }
    }

    // Analytical Eclipse & Planetary Alignment Shadow Casting (Umbra, Penumbra & Blood-Moon Scattering)
    if (u.shadowCaster.w > 0.001 && style != 1) {
        float3 toSun = L;
        float3 toCaster = u.shadowCaster.xyz - in.worldPos;
        float proj = dot(toCaster, toSun);
        if (proj > 0.0) {
            float perpDist = length(toCaster - toSun * proj);
            float r = u.shadowCaster.w;
            float penumbra = r * max(0.05, u.shadowStyle.x);
            float umbra = 1.0 - smoothstep(r * 0.58, r + penumbra, perpDist);
            float core = 1.0 - smoothstep(r * 0.28, r * 0.94, perpDist);
            float sunFacing = smoothstep(-0.18, 0.22, ndl);
            lit *= mix(1.0, 1.0 - u.shadowStyle.y, umbra * sunFacing);
            if (u.shadowStyle.z > 0.01) {
                float3 bloodCol = albedo * float3(1.22, 0.25, 0.07) * 0.58;
                lit = mix(lit, bloodCol, core * u.shadowStyle.z * sunFacing);
            } else if (!countryMapOn && u.overlayFlags.z > 0.5 && dayNightOn > 0.5 && core * sunFacing > 0.001) {
                float3 cityLights = nightTex.sample(linearWrap, uv, gradient2d(duvdx, duvdy)).rgb;
                lit += cityLights * float3(1.08, 0.90, 0.68) * core * sunFacing * 0.65;
            }
        }
    }

    // Earth Weather Overlay (Open-Meteo temp/cloud grid + NASA IMERG precipitation PNG)
    float weatherBlend = u.azimuthalOrigin.w;
    if (weatherBlend > 0.01 && u.shaderStyle.z == 1) {
        float4 gridSample = weatherGridTex.sample(linearWrap, uv);
        float tempNorm = gridSample.r;
        float cloudNorm = gridSample.g;
        float3 coldCol = float3(0.20, 0.55, 1.0);
        float3 mildCol = float3(0.25, 0.85, 0.65);
        float3 hotCol = float3(1.0, 0.45, 0.20);
        float3 tempTint = tempNorm < 0.5
            ? mix(coldCol, mildCol, tempNorm * 2.0)
            : mix(mildCol, hotCol, (tempNorm - 0.5) * 2.0);
        // Subtle atmospheric temperature veil
        lit = mix(lit, tempTint, weatherBlend * 0.14);
        // Soft cloud shimmer modulated by gentle fBM texture
        float wisp = fbm(in.localDir * 7.5 + float3(time * 0.015, 0, 0));
        float cloudAlpha = smoothstep(0.22, 0.90, cloudNorm * 0.85 + wisp * 0.35) * weatherBlend * 0.45;
        lit = mix(lit, float3(0.95, 0.97, 1.0) * mix(0.35, 1.0, lightFactor), cloudAlpha);
        // NASA IMERG precipitation rate bands (premultiplied RGBA -> Porter-Duff over)
        float4 precip = weatherPrecipTex.sample(linearWrap, uv, gradient2d(duvdx, duvdy));
        float pw = weatherBlend * 0.82;
        lit = lit * (1.0 - precip.a * pw) + precip.rgb * (1.15 * pw);
    }

    // Political Time Zones Overlay (Earth — smooth 4×4 Gaussian mask blending via 1..4 gather ops)
    if (u.overlayFlags.x > 0.5 && u.shaderStyle.z == 1) {
        float2 tzSize = float2(tzMaskTex.get_width(), tzMaskTex.get_height());
        float2 invTzSize = 1.0 / tzSize;
        float2 tp = uv * tzSize - 0.5;
        float2 ti = floor(tp);
        float2 tf = tp - ti;
        uint4 tzC = gatherMaskIDs(tzMaskTex, maskWrapXClampY, (ti + 1.0) * invTzSize);
        float4 tzPremul;
        if (tzC.x == tzC.w && tzC.y == tzC.w && tzC.z == tzC.w) {
            tzPremul = timeZoneTintPremul(tzC.w, u.shaderStyle.y);
        } else {
            uint4 tzTL = gatherMaskIDs(tzMaskTex, maskWrapXClampY, ti * invTzSize);
            uint4 tzTR = gatherMaskIDs(tzMaskTex, maskWrapXClampY, (ti + float2(2.0, 0.0)) * invTzSize);
            uint4 tzBL = gatherMaskIDs(tzMaskTex, maskWrapXClampY, (ti + float2(0.0, 2.0)) * invTzSize);
            uint4 tzBR = gatherMaskIDs(tzMaskTex, maskWrapXClampY, (ti + float2(2.0, 2.0)) * invTzSize);
            float4 wx = gaussian4Weights(tf.x);
            float4 wy = gaussian4Weights(tf.y);
            float4 r0 = (timeZoneTintPremul(tzTL.w, u.shaderStyle.y) * wx.x + timeZoneTintPremul(tzTL.z, u.shaderStyle.y) * wx.y + timeZoneTintPremul(tzTR.w, u.shaderStyle.y) * wx.z + timeZoneTintPremul(tzTR.z, u.shaderStyle.y) * wx.w) * wy.x;
            float4 r1 = (timeZoneTintPremul(tzTL.x, u.shaderStyle.y) * wx.x + timeZoneTintPremul(tzTL.y, u.shaderStyle.y) * wx.y + timeZoneTintPremul(tzTR.x, u.shaderStyle.y) * wx.z + timeZoneTintPremul(tzTR.y, u.shaderStyle.y) * wx.w) * wy.y;
            float4 r2 = (timeZoneTintPremul(tzBL.w, u.shaderStyle.y) * wx.x + timeZoneTintPremul(tzBL.z, u.shaderStyle.y) * wx.y + timeZoneTintPremul(tzBR.w, u.shaderStyle.y) * wx.z + timeZoneTintPremul(tzBR.z, u.shaderStyle.y) * wx.w) * wy.z;
            float4 r3 = (timeZoneTintPremul(tzBL.x, u.shaderStyle.y) * wx.x + timeZoneTintPremul(tzBL.y, u.shaderStyle.y) * wx.y + timeZoneTintPremul(tzBR.x, u.shaderStyle.y) * wx.z + timeZoneTintPremul(tzBR.y, u.shaderStyle.y) * wx.w) * wy.w;
            tzPremul = r0 + r1 + r2 + r3;
        }
        lit = lit * (1.0 - tzPremul.a) + tzPremul.rgb;
    }

    // Country Selection / Hover / Quiz Highlighting (reusing hoisted country mask gathers & Gaussian weights)
    if (hasHighlights) {
        if (!cmLoaded) {
            cmSize = float2(countryMaskTex.get_width(), countryMaskTex.get_height());
            invCmSize = 1.0 / cmSize;
            float2 p = uv * cmSize - 0.5;
            cmI = floor(p);
            cmF = p - cmI;
            cmCenter = gatherMaskIDs(countryMaskTex, maskWrapXClampY, (cmI + 1.0) * invCmSize);
            cmAllSame = (cmCenter.x == cmCenter.w && cmCenter.y == cmCenter.w && cmCenter.z == cmCenter.w);
        }

        uint targetID = pickHighlightID(u.highlightIDs, cmCenter.w, cmCenter.z, cmCenter.x, cmCenter.y);
        float cov = 0.0;
        if (targetID != 0) {
            if (cmAllSame) {
                cov = 1.0;
            } else {
                if (!cm4x4Loaded) {
                    cmTL = gatherMaskIDs(countryMaskTex, maskWrapXClampY, cmI * invCmSize);
                    cmTR = gatherMaskIDs(countryMaskTex, maskWrapXClampY, (cmI + float2(2.0, 0.0)) * invCmSize);
                    cmBL = gatherMaskIDs(countryMaskTex, maskWrapXClampY, (cmI + float2(0.0, 2.0)) * invCmSize);
                    cmBR = gatherMaskIDs(countryMaskTex, maskWrapXClampY, (cmI + float2(2.0, 2.0)) * invCmSize);
                    cmWx = gaussian4Weights(cmF.x);
                    cmWy = gaussian4Weights(cmF.y);
                }
                float r0 = dot(float4(cmTL.w == targetID, cmTL.z == targetID, cmTR.w == targetID, cmTR.z == targetID), cmWx) * cmWy.x;
                float r1 = dot(float4(cmTL.x == targetID, cmTL.y == targetID, cmTR.x == targetID, cmTR.y == targetID), cmWx) * cmWy.y;
                float r2 = dot(float4(cmBL.w == targetID, cmBL.z == targetID, cmBR.w == targetID, cmBR.z == targetID), cmWx) * cmWy.z;
                float r3 = dot(float4(cmBL.x == targetID, cmBL.y == targetID, cmBR.x == targetID, cmBR.y == targetID), cmWx) * cmWy.w;
                cov = r0 + r1 + r2 + r3;
            }
        }

        // Compute quad derivatives outside the targetID branch so fwidth stays in uniform control flow.
        float fw = max(fwidth(cov), 0.001);
        if (targetID != 0) {
            float fillMask = smoothstep(0.5 - fw, 0.5 + fw, cov);
            float edgeW = min(max(fw * 1.15, 0.05), 0.38);
            float edgeMask = 1.0 - smoothstep(0.0, edgeW, abs(cov - 0.5));

            float3 col;
            float fillAlpha;
            float edgeAlpha;
            if (targetID == u.highlightIDs.z) {
                col = float3(0.18, 0.90, 0.56); fillAlpha = 0.44; edgeAlpha = 0.95;
            } else if (targetID == u.highlightIDs.w) {
                col = float3(1.0, 0.32, 0.34); fillAlpha = 0.44; edgeAlpha = 0.95;
            } else if (targetID == u.highlightIDs.x) {
                col = float3(0.24, 0.72, 1.0); fillAlpha = 0.34; edgeAlpha = 0.95;
            } else {
                col = countryMapOn ? float3(0.14, 0.48, 0.92) : float3(0.86, 0.94, 1.0);
                fillAlpha = countryMapOn ? 0.18 : 0.16;
                edgeAlpha = countryMapOn ? 0.88 : 0.78;
            }
            lit = mix(lit, col, max(fillMask * fillAlpha, edgeMask * edgeAlpha));
        }
    }

    // Subtle atmospheric horizon scatter on 3D globe limb
    if (flatFade < 0.99 && u.atmosphereColor.w > 0.01) {
        float ndv = clamp(dot(N, V), 0.0, 1.0);
        float rim = pow(1.0 - ndv, 3.2) * (1.0 - flatFade);
        float sunSide = dayNightOn > 0.5 ? smoothstep(-0.35, 0.55, ndl) : 1.0;
        lit += u.atmosphereColor.rgb * rim * (0.28 + 0.55 * sunSide) * u.atmosphereColor.w * (countryMapOn ? 0.22 : 1.0);
    }

    return float4(lit, 1.0);
}

// MARK: - Atmosphere Fresnel Halo / Solar Corona

static float atmosphereHaloScale(constant GlobeUniforms& u) {
    if (u.shaderStyle.x == 1) {
        if (u.shadowStyle.w > 1.5) return 3.4;
        return (u.shadowStyle.w > 0.5) ? 1.032 : 1.19;
    }
    return 1.048;
}

struct AtmosphereOut {
    float4 position [[position]];
    float3 worldPos;
    float3 sphereNormal;
};

vertex AtmosphereOut atmosphereVertex(BodyVertexIn in [[stage_in]], constant GlobeUniforms& u [[buffer(1)]]) {
    AtmosphereOut out;
    float haloScale = atmosphereHaloScale(u);
    float bodyScale = (u.shaderStyle.w == 1) ? u.accentTint.w : 1.0;
    float3 bodyCenter = (u.shaderStyle.w == 1) ? u.modelOffset.xyz : float3(0.0);
    float3 dir = latLonToSphere(in.latLon.x, in.latLon.y);
    float3 pos = dir * (haloScale * bodyScale) + bodyCenter;
    out.position = u.viewProj * float4(pos, 1.0);
    out.worldPos = pos;
    out.sphereNormal = dir;
    return out;
}

fragment float4 atmosphereFragment(AtmosphereOut in [[stage_in]], constant GlobeUniforms& u [[buffer(1)]]) {
    float flatFade = u.projectionParams.w;
    if (flatFade > 0.95 || u.atmosphereColor.w <= 0.01) discard_fragment();

    float3 N = normalize(in.sphereNormal);
    float3 V = normalize(u.cameraPos.xyz - in.worldPos);
    float ndv = dot(N, V);
    // Back faces only: -ndv is 0 at the outer shell rim and peaks at sqrt(1 - 1/haloScale^2) at the planet limb.
    float haloScale = atmosphereHaloScale(u);
    if (u.shaderStyle.x == 1 && u.shadowStyle.w > 1.5) {
        // Exact perspective radial distance from Sun center in units of Sun radius: [1.0 .. haloScale]
        float radial = sqrt(max(0.0, 1.0 - ndv * ndv)) * haloScale;
        float distOut = max(0.0, radial - 1.0);
        float uNorm = clamp(distOut / max(0.001, haloScale - 1.0), 0.0, 1.0);
        float edgeFade = (1.0 - uNorm) * (1.0 - uNorm);
        float inner = exp(-distOut * 5.2);
        float mid = exp(-distOut * 1.95) * smoothstep(1.0, 0.72, uNorm);
        float outer = exp(-distOut * 0.85) * edgeFade;
        float fade = u.atmosphereColor.w * (1.0 - flatFade);
        float3 col = (float3(1.0, 0.95, 0.82) * inner * 0.95
                    + float3(1.0, 0.70, 0.28) * mid * 0.48
                    + u.atmosphereColor.rgb * outer * 0.16) * fade;
        return float4(col, clamp((inner * 0.85 + mid * 0.40 + outer * 0.14) * fade, 0.0, 1.0));
    }
    float limbMax = sqrt(max(0.0001, 1.0 - 1.0 / (haloScale * haloScale)));
    float t = clamp(-ndv / limbMax, 0.0, 1.0);
    float glow = pow(t, u.shaderStyle.x == 1 ? 2.4 : 2.8);
    float sunMod = 1.0;
    if (u.shaderStyle.x != 1 && u.solarDir.w >= 0.5) {
        sunMod = mix(0.28, 1.0, smoothstep(-0.35, 0.45, dot(N, normalize(u.solarDir.xyz))));
    }
    float alpha = glow * u.atmosphereColor.w * (1.0 - flatFade) * sunMod * (u.shaderStyle.x == 1 ? 0.92 : 0.78);
    return float4(u.atmosphereColor.rgb * alpha, alpha);
}

// MARK: - 3D Planetary Rings (Saturn & Uranus)

struct RingIn {
    float2 posXZ [[attribute(0)]];
};

struct RingOut {
    float4 position [[position]];
    float3 worldPos;
    float radiusNorm;
};

vertex RingOut ringVertex(RingIn in [[stage_in]], constant GlobeUniforms& u [[buffer(1)]]) {
    RingOut out;
    float r = mix(u.ringParams.x, u.ringParams.y, in.posXZ.y);
    float angle = in.posXZ.x;
    float3 p = float3(cos(angle) * r, 0.0, sin(angle) * r);
    // Tilt rings slightly using axial tilt (Saturn gentle dramatic angle, Uranus nearly vertical)
    float tilt = u.ringParams.w;
    float ct = cos(tilt);
    float st = sin(tilt);
    p = float3(p.x * ct - p.y * st, p.x * st + p.y * ct, p.z);
    if (u.shaderStyle.w == 1) {
        p = p * u.accentTint.w + u.modelOffset.xyz;
    }
    out.position = u.viewProj * float4(p, 1.0);
    out.worldPos = p;
    out.radiusNorm = in.posXZ.y;
    return out;
}

fragment float4 ringFragment(RingOut in [[stage_in]], constant GlobeUniforms& u [[buffer(1)]]) {
    float flatFade = u.projectionParams.w;
    if (flatFade > 0.95 || u.ringParams.z < 0.5) discard_fragment();

    float t = in.radiusNorm;
    // Fine icy bands + Cassini Division gap
    float bands = 0.72 + 0.28 * sin(t * 95.0) * cos(t * 27.0);
    float cassini = 1.0 - smoothstep(0.025, 0.0, abs(t - 0.62)) * 0.88;
    float encke = 1.0 - smoothstep(0.008, 0.0, abs(t - 0.86)) * 0.65;
    float fadeEdges = smoothstep(0.0, 0.06, t) * smoothstep(1.0, 0.92, t);
    float alpha = bands * cassini * encke * fadeEdges * 0.68 * (1.0 - flatFade);

    // Real planetary shadow cast across the back of the rings
    float3 relPos = (u.shaderStyle.w == 1)
        ? (in.worldPos - u.modelOffset.xyz) / max(u.accentTint.w, 1e-4)
        : in.worldPos;
    float3 L = normalize(u.solarDir.xyz);
    float proj = dot(relPos, L);
    float shadow = 1.0;
    if (proj < 0.0 && u.solarDir.w > 0.5) {
        float3 closest = relPos - L * proj;
        shadow = smoothstep(0.94, 1.06, length(closest));
        shadow = mix(0.18, 1.0, shadow);
    }

    float3 col = u.atmosphereColor.rgb * shadow * (0.78 + 0.25 * sin(t * 42.0));
    return float4(col, alpha);
}

// MARK: - Analytical Anti-Aliased Screen-Space Line Quads

static LineOut degenerateLineOut() {
    LineOut out;
    out.position = float4(0.0, 0.0, -2.0, 1.0);
    out.color = float4(0.0);
    out.localPos = float2(0.0);
    out.segMeta = float4(0.0);
    return out;
}

static LineOut expandAASegment(
    uint vid,
    float4 c0,
    float4 c1,
    float4 col0,
    float4 col1,
    constant LineRenderParams& lp
) {
    // Clip segment against Metal near plane (z >= 0) so behind-camera vertices never invert or explode quads.
    if ((c0.z < 0.0 && c1.z < 0.0) || (c0.w <= 1e-5 && c1.w <= 1e-5)) {
        return degenerateLineOut();
    }
    if (c0.z < 0.0) {
        float t = -c0.z / max(1e-6, c1.z - c0.z);
        c0 = mix(c0, c1, t);
        col0 = mix(col0, col1, t);
    } else if (c1.z < 0.0) {
        float t = -c1.z / max(1e-6, c0.z - c1.z);
        c1 = mix(c1, c0, t);
        col1 = mix(col1, col0, t);
    }
    if (c0.w <= 1e-5 || c1.w <= 1e-5) {
        return degenerateLineOut();
    }

    float2 vp = max(lp.viewportStyle.xy, float2(1.0));
    float2 p0 = (c0.xy / c0.w) * 0.5 * vp;
    float2 p1 = (c1.xy / c1.w) * 0.5 * vp;
    float2 delta = p1 - p0;
    float segLen = length(delta);
    if (segLen < 1e-4) {
        return degenerateLineOut();
    }

    float2 dir = delta / segLen;
    float2 perp = float2(-dir.y, dir.x);

    float hw = max(abs(lp.viewportStyle.z), 0.05);
    float alphaScale = min(1.0, hw / 0.5);
    float effHW = max(hw, 0.5);
    float aa = min(0.65, effHW * 0.95);
    float padW = effHW + aa;
    float capMode = (lp.viewportStyle.z < 0.0) ? 1.0 : 0.0;
    float capExt = (capMode > 0.5) ? padW : 0.0;

    // 4-vertex triangleStrip: 0=(p0,-), 1=(p1,-), 2=(p0,+), 3=(p1,+)
    bool isEnd1 = (vid & 1u) != 0u;
    float side = (vid >= 2u) ? 1.0 : -1.0;
    float alongSign = isEnd1 ? 1.0 : -1.0;

    float4 baseClip = isEnd1 ? c1 : c0;
    float4 baseCol = isEnd1 ? col1 : col0;
    float2 pxOffset = perp * (side * padW) + dir * (alongSign * capExt);
    float2 ndcOffset = pxOffset / (0.5 * vp);

    LineOut out;
    out.position = float4(baseClip.xy + ndcOffset * baseClip.w, baseClip.z, baseClip.w);
    out.color = float4(baseCol.rgb, baseCol.a * alphaScale);
    out.localPos = float2((isEnd1 ? segLen : 0.0) + alongSign * capExt, side * padW);
    out.segMeta = float4(segLen, effHW, aa, capMode);
    return out;
}

// MARK: - Projected Vector Polylines (Borders, Time Zones, Flight Routes, Area Polygon)

vertex LineOut projectedLineVertex(
    uint vid [[vertex_id]],
    uint iid [[instance_id]],
    device const float2* latLons [[buffer(0)]],
    constant GlobeUniforms& u [[buffer(1)]],
    constant LineRenderParams& lp [[buffer(2)]]
) {
    float2 ll0 = latLons[iid * 2];
    float2 ll1 = latLons[iid * 2 + 1];
    int fromP = int(u.projectionParams.x + 0.5);
    int toP = int(u.projectionParams.y + 0.5);
    if ((fromP >= 1 && fromP <= 4) || (toP >= 1 && toP <= 4)) {
        if (abs(ll1.y - ll0.y) > 180.0) {
            return degenerateLineOut();
        }
    }
    float r = 1.0 + lp.viewportStyle.w;
    float3 pos0 = projectMorphed(ll0.x, ll0.y, u, r);
    float3 pos1 = projectMorphed(ll1.x, ll1.y, u, r);
    if ((fromP == 5 || toP == 5) && u.projectionParams.w > 0.05) {
        if (length(pos1.xy - pos0.xy) > 0.35) {
            return degenerateLineOut();
        }
    }

    // Dynamic horizon culling in 3D globe mode rejects far-hemisphere border/timezone segments cleanly.
    if (u.projectionParams.w < 0.05 && u.cutawayParams.x < 0.005) {
        float camDist = max(1.01, length(u.cameraPos.xyz));
        float3 eyeDir = u.cameraPos.xyz / camDist;
        float horizonDot = (1.0 / camDist) - 0.12;
        if (dot(pos0, eyeDir) < horizonDot && dot(pos1, eyeDir) < horizonDot) {
            return degenerateLineOut();
        }
    }

    // In flat projections push slightly toward viewer to prevent z-fighting
    if (u.projectionParams.w > 0.5) {
        pos0.z = lp.viewportStyle.w + 0.002;
        pos1.z = lp.viewportStyle.w + 0.002;
    }
    float4 col = lp.color;
    return expandAASegment(vid, u.viewProj * float4(pos0, 1.0), u.viewProj * float4(pos1, 1.0), col, col, lp);
}

fragment float4 lineFragment(LineOut in [[stage_in]]) {
    float segLen = in.segMeta.x;
    float effHW = in.segMeta.y;
    float aa = in.segMeta.z;
    float dist;
    if (in.segMeta.w > 0.5) {
        float clampedX = clamp(in.localPos.x, 0.0, segLen);
        dist = length(float2(in.localPos.x - clampedX, in.localPos.y));
    } else {
        dist = abs(in.localPos.y);
    }
    float cov = 1.0 - smoothstep(effHW - aa, effHW + aa, dist);
    return float4(in.color.rgb, in.color.a * cov);
}

// MARK: - World 3D Lines (Constellations, Orbit Rings, SpaceX Launch Arcs)

vertex LineOut worldLineVertex(
    uint vid [[vertex_id]],
    uint iid [[instance_id]],
    device const WorldLineSegVert* verts [[buffer(0)]],
    constant GlobeUniforms& u [[buffer(1)]],
    constant LineRenderParams& lp [[buffer(2)]]
) {
    WorldLineSegVert v0 = verts[iid * 2];
    WorldLineSegVert v1 = verts[iid * 2 + 1];
    float3 p0 = v0.pos;
    float3 p1 = v1.pos;
    if (u.shaderStyle.w == 2) {
        float r = u.modelOffset.w * DEG_TO_RAD;
        p0 = rotateYVec(p0, r);
        p1 = rotateYVec(p1, r);
    }
    return expandAASegment(vid, u.viewProj * float4(p0, 1.0), u.viewProj * float4(p1, 1.0), v0.color, v1.color, lp);
}

// MARK: - Celestial Starfield Point Sprites

vertex StarOut starVertex(StarIn in [[stage_in]], constant GlobeUniforms& u [[buffer(1)]]) {
    StarOut out;
    out.position = u.viewProj * float4(in.pos, 1.0);
    float twinkle = 0.84 + 0.16 * sin(u.cameraPos.w * 1.9 + in.phase);
    out.pointSize = in.colorSize.w * twinkle;
    out.color = float4(in.colorSize.rgb * twinkle, 0.95);
    return out;
}

fragment float4 starFragment(StarOut in [[stage_in]], float2 pointCoord [[point_coord]]) {
    float d = length(pointCoord - float2(0.5)) * 2.0;
    if (d > 1.0) discard_fragment();
    float alpha = pow(1.0 - d, 2.2) * in.color.a;
    return float4(in.color.rgb, alpha);
}

// MARK: - Planetary Interior Cutaway Faces

struct CutawayIn {
    float3 localPos [[attribute(0)]];
    float3 localNormal [[attribute(1)]];
    float planeTag [[attribute(2)]]; // 0 = equatorial floor, 1 = meridian wall, 2 = sweeping wall
};

struct CutawayOut {
    float4 position [[position]];
    float3 localPos;
    float3 worldPos;
    float3 worldNormal;
};

vertex CutawayOut cutawayFaceVertex(CutawayIn in [[stage_in]], constant GlobeUniforms& u [[buffer(1)]]) {
    CutawayOut out;
    float cutAngle = clamp(u.cutawayParams.x, 0.0, 1.0) * (PI * 0.5);
    float3 p = in.localPos;
    float3 n = in.localNormal;

    if (in.planeTag < 0.5) {
        // Equatorial floor encoded as (r, 0, thetaFrac) -> sweep cleanly across [0, cutAngle]
        float r = p.x;
        float theta = p.z * cutAngle;
        p = float3(r * sin(theta), 0.0, r * cos(theta));
        n = float3(0.0, 1.0, 0.0);
    } else if (in.planeTag > 1.5) {
        // Sweeping vertical wall rotates from +Z toward +X by cutAngle
        p = rotateYVec(p, cutAngle);
        n = rotateYVec(float3(-1.0, 0.0, 0.0), cutAngle);
    }

    float spinRad = u.modelOffset.w * DEG_TO_RAD * (1.0 - u.projectionParams.w);
    float3 worldP = rotateYVec(p, spinRad);
    float3 worldN = normalize(rotateYVec(n, spinRad));
    out.position = u.viewProj * float4(worldP, 1.0);
    out.localPos = p;
    out.worldPos = worldP;
    out.worldNormal = worldN;
    return out;
}

fragment float4 cutawayFaceFragment(
    CutawayOut in [[stage_in]],
    constant GlobeUniforms& u [[buffer(1)]],
    constant InteriorUniforms& interior [[buffer(3)]]
) {
    float r = length(in.localPos);
    if (r < u.cutawayParams.w * 0.985 || r > 0.999) discard_fragment();

    int count = clamp(interior.counts.x, 1, 5);
    int hitIdx = 0;
    for (int i = 0; i < count; i++) {
        if (r <= interior.layerColorOuterR[i].w) {
            hitIdx = i;
            break;
        }
        hitIdx = i;
    }

    float3 baseCol = interior.layerColorOuterR[hitIdx].rgb;
    float outerR = interior.layerColorOuterR[hitIdx].w;
    float innerR = interior.layerMeta[hitIdx].x;
    float emissive = interior.layerMeta[hitIdx].y;
    bool isHighlighted = (interior.layerMeta[hitIdx].z > 0.5);
    bool anyHighlighted = (interior.counts.y >= 0);

    // Subtle convection / mineral texture grain inside cutaway walls
    float time = u.cameraPos.w;
    float grain = fbm(in.localPos * 9.5 + float3(0.0, emissive > 0.2 ? time * 0.08 : 0.0, 0.0));
    float seam = smoothstep(0.014, 0.0, abs(r - outerR)) + smoothstep(0.014, 0.0, abs(r - innerR));
    float3 col = baseCol * (0.80 + 0.34 * grain);
    col = mix(col, col * 0.42, clamp(seam * 0.65, 0.0, 0.65));

    // Gentle solar/hemispheric shading so all three interior planes read distinctly
    float3 N = normalize(in.worldNormal);
    float3 L = normalize(u.solarDir.xyz);
    float3 V = normalize(u.cameraPos.xyz - in.worldPos);
    float ndl = abs(dot(N, L)) * 0.5 + 0.5;
    float ndv = abs(dot(N, V));
    float shade = (interior.counts.z == 1) ? 1.15 : mix(0.68, 1.12, ndl * 0.72 + ndv * 0.28);
    col = col * shade + baseCol * emissive * 0.55;

    if (anyHighlighted) {
        if (isHighlighted) {
            float pulse = 0.85 + 0.15 * sin(time * 4.5);
            col = mix(col, float3(0.45, 0.92, 1.0), 0.22 * pulse) * (1.28 * pulse);
        } else {
            col *= 0.58;
        }
    }
    return float4(clamp(col, 0.0, 1.4), 1.0);
}

// MARK: - Orrery Habitable Zone Band

struct ZoneOut {
    float4 position [[position]];
    float radiusNorm;
};

vertex ZoneOut solarZoneVertex(RingIn in [[stage_in]], constant GlobeUniforms& u [[buffer(1)]]) {
    ZoneOut out;
    float r = mix(u.ringParams.x, u.ringParams.y, in.posXZ.y);
    float angle = in.posXZ.x;
    float3 p = float3(cos(angle) * r, -0.02, sin(angle) * r);
    out.position = u.viewProj * float4(p, 1.0);
    out.radiusNorm = in.posXZ.y;
    return out;
}

fragment float4 solarZoneFragment(ZoneOut in [[stage_in]], constant GlobeUniforms& u [[buffer(1)]]) {
    float edgeFade = smoothstep(0.0, 0.16, in.radiusNorm) * smoothstep(1.0, 0.84, in.radiusNorm);
    float rim = smoothstep(0.08, 0.0, in.radiusNorm) + smoothstep(0.92, 1.0, in.radiusNorm);
    float alpha = (edgeFade * u.atmosphereColor.w) + rim * u.atmosphereColor.w * 0.55;
    return float4(u.atmosphereColor.rgb, clamp(alpha, 0.0, 0.55));
}

// MARK: - GPU Animated Asteroid & Kuiper Belt Particle Sprites

struct BeltIn {
    float4 orbitParams [[attribute(0)]]; // x = radius, y = baseAngleRad, z = yOffset, w = angularSpeed
    float4 colorSize [[attribute(1)]];   // rgb = tint, w = pointSize
};

struct BeltOut {
    float4 position [[position]];
    float pointSize [[point_size]];
    float4 color;
};

vertex BeltOut beltVertex(BeltIn in [[stage_in]], constant GlobeUniforms& u [[buffer(1)]]) {
    BeltOut out;
    float t = u.modelOffset.w;
    float angle = in.orbitParams.y + t * in.orbitParams.w;
    float r = in.orbitParams.x;
    float3 p = float3(cos(angle) * r, in.orbitParams.z, sin(angle) * r);
    out.position = u.viewProj * float4(p, 1.0);
    float dist = max(6.0, length(u.cameraPos.xyz - p));
    out.pointSize = clamp(in.colorSize.w * (24.0 / dist), 1.4, 5.5);
    out.color = float4(in.colorSize.rgb, 0.72);
    return out;
}

fragment float4 beltFragment(BeltOut in [[stage_in]], float2 pointCoord [[point_coord]]) {
    float d = length(pointCoord - float2(0.5)) * 2.0;
    if (d > 1.0) discard_fragment();
    float alpha = smoothstep(1.0, 0.15, d) * in.color.a;
    return float4(in.color.rgb, alpha);
}

// MARK: - Comet Dual-Tail Soft Additive Shader

vertex CometTailOut cometTailVertex(WorldLineIn in [[stage_in]], constant GlobeUniforms& u [[buffer(1)]]) {
    CometTailOut out;
    out.position = u.viewProj * float4(in.pos, 1.0);
    out.color = in.color;
    return out;
}

fragment float4 cometTailFragment(CometTailOut in [[stage_in]]) {
    return in.color;
}

// MARK: - GPU Instanced Billboards (Landmarks, Microstates, Pads, Moons, Missions, Constellations, Orrery)

static SurfacePinOut degeneratePinOut() {
    SurfacePinOut out;
    out.position = float4(0.0, 0.0, -2.0, 1.0);
    out.uv = float2(0.0);
    out.uvStep = float2(0.0);
    out.localPx = float2(0.0);
    out.halfPillPx = float2(1.0);
    out.meta = float4(0.0);
    out.tint = float3(0.0);
    return out;
}

vertex SurfacePinOut surfacePinVertex(
    uint vid [[vertex_id]],
    uint iid [[instance_id]],
    device const SurfacePinInstance* pins [[buffer(0)]],
    constant GlobeUniforms& u [[buffer(1)]],
    constant float4& pinViewport [[buffer(2)]] // xy = drawableSizePx, z = backingScale, w = spritePadPt
) {
    SurfacePinInstance inst = pins[iid];
    bool isWorldMode = (inst.modeAlphaScale.x > 0.5);
    float alpha = inst.modeAlphaScale.y;
    float scaleMul = inst.modeAlphaScale.z;
    if (alpha <= 0.004) return degeneratePinOut();

    float3 worldPos;
    if (isWorldMode) {
        worldPos = inst.posOrLatLon.xyz;
    } else {
        float latDeg = inst.posOrLatLon.x;
        float lonDeg = inst.posOrLatLon.y;
        float altOffset = inst.posOrLatLon.z;
        float fadeStart = inst.posOrLatLon.w;
        worldPos = projectMorphed(latDeg, lonDeg, u, 1.0 + altOffset);
        if (u.projectionParams.w > 0.5) {
            worldPos.z = max(0.004, altOffset + 0.0025);
        }

        // Exact view-vector horizon fade (dot(N, V) == 0 at true geometric limb for any zoom distance)
        if (u.projectionParams.w < 0.99) {
            float wLen = length(worldPos);
            float3 worldDir = wLen > 1e-4 ? (worldPos / wLen) : float3(0.0, 0.0, 1.0);
            float3 toEye = u.cameraPos.xyz - worldPos;
            float toEyeLen = length(toEye);
            float3 viewDir = toEyeLen > 1e-4 ? (toEye / toEyeLen) : float3(0.0, 0.0, 1.0);
            float ndv = dot(worldDir, viewDir);
            float horizonFade = smoothstep(fadeStart, fadeStart + 0.14, ndv);
            alpha *= mix(horizonFade, 1.0, u.projectionParams.w);
        }

        // Hide surface pins falling inside the animated interior cutaway octant
        if (u.cutawayParams.x > 0.005 && u.projectionParams.w < 0.05) {
            float3 localDir = normalize(latLonToSphere(latDeg, lonDeg));
            if (isInsideCutawayOctant(localDir, u.cutawayParams.x)) alpha = 0.0;
        }
    }
    if (alpha <= 0.004) return degeneratePinOut();

    float4 clip = u.viewProj * float4(worldPos, 1.0);
    if (clip.w <= 0.05) return degeneratePinOut();
    float3 ndc = clip.xyz / clip.w;
    if (abs(ndc.x) > 1.35 || abs(ndc.y) > 1.35 || ndc.z < 0.0 || ndc.z > 1.0) {
        return degeneratePinOut();
    }

    constexpr float2 quadCorners[4] = {
        float2(-0.5, -0.5), float2( 0.5, -0.5),
        float2(-0.5,  0.5), float2( 0.5,  0.5)
    };
    float2 corner = quadCorners[vid];
    float2 vp = max(pinViewport.xy, float2(1.0));
    float backing = max(pinViewport.z, 1.0);
    float2 sizePx = inst.sizeAnchor.xy * (backing * scaleMul);
    float2 anchorPx = inst.sizeAnchor.zw * (backing * scaleMul);
    float2 localPx = corner * sizePx;
    float2 ndcOffset = (localPx + anchorPx) / (0.5 * vp);

    bool isDot = (inst.uvRect.z <= inst.uvRect.x);
    float padPx = pinViewport.w * (backing * scaleMul);
    SurfacePinOut out;
    out.position = float4(clip.xy + ndcOffset * clip.w, clip.z, clip.w);
    out.uv = isDot
        ? float2(0.0)
        : float2(corner.x < 0.0 ? inst.uvRect.x : inst.uvRect.z,
                 corner.y > 0.0 ? inst.uvRect.y : inst.uvRect.w);
    out.uvStep = isDot
        ? float2(0.0)
        : float2(inst.uvRect.z - inst.uvRect.x, inst.uvRect.w - inst.uvRect.y) / max(sizePx, float2(1.0));
    out.localPx = localPx;
    out.halfPillPx = max(float2(1.0), 0.5 * sizePx - float2(padPx));
    out.meta = float4(
        alpha,
        inst.tintHighlight.w,
        isDot ? 1.0 : 0.0,
        isDot ? (inst.uvRect.w * backing * scaleMul) : inst.modeAlphaScale.w
    );
    out.tint = inst.tintHighlight.rgb;
    return out;
}

fragment float4 surfacePinFragment(
    SurfacePinOut in [[stage_in]],
    texture2d<float> pinAtlas [[texture(0)]],
    constant float4& pinViewport [[buffer(2)]]
) {
    float alpha = in.meta.x;
    float highlight = in.meta.y;
    bool isDot = (in.meta.z > 0.5);

    if (isDot) {
        float r = in.meta.w;
        float d = length(in.localPx) - r;
        float cov = 1.0 - smoothstep(-0.65, 0.65, d);
        float3 col = in.tint;
        if (highlight > 0.005) {
            float backing = max(pinViewport.z, 1.0);
            float ring = smoothstep(1.05 * backing, 0.20 * backing, abs(d - 1.3 * backing)) * highlight;
            col = mix(col, float3(1.0), 0.30 * highlight);
            float a = clamp(max(cov * 0.88, ring * 0.90), 0.0, 1.0) * alpha;
            return float4(col * a, a);
        }
        float a = cov * 0.86 * alpha;
        return float4(col * a, a);
    }

    // 2×2 area-conserving box integration over the 2×-oversampled atlas eliminates subpixel text/border shimmer
    constexpr sampler pinSampler(address::clamp_to_edge, filter::linear, mip_filter::none);
    float2 duv = in.uvStep * 0.25;
    float4 c = 0.25 * (
        pinAtlas.sample(pinSampler, in.uv + float2(-duv.x, -duv.y), level(0)) +
        pinAtlas.sample(pinSampler, in.uv + float2( duv.x, -duv.y), level(0)) +
        pinAtlas.sample(pinSampler, in.uv + float2(-duv.x,  duv.y), level(0)) +
        pinAtlas.sample(pinSampler, in.uv + float2( duv.x,  duv.y), level(0))
    );
    if (highlight > 0.005) {
        if (in.meta.w > 0.5) {
            // Crisp analytical capsule rim on hovered/selected pills (zero subpixel shimmer)
            float backing = max(pinViewport.z, 1.0);
            float r = min(in.halfPillPx.x, in.halfPillPx.y);
            float2 q = abs(in.localPx) - float2(max(0.0, in.halfPillPx.x - r), max(0.0, in.halfPillPx.y - r));
            float sd = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
            float ring = smoothstep(0.95 * backing, 0.20 * backing, abs(sd));
            float3 lift = mix(in.tint, float3(1.0), 0.35);
            c.rgb += lift * (c.a * 0.14 * highlight);
            float ringA = ring * 0.90 * highlight;
            float3 ringRGB = lift * ringA;
            c = float4(ringRGB + c.rgb * (1.0 - ringA), ringA + c.a * (1.0 - ringA));
        } else {
            // Text-only highlight (e.g. hovered/selected constellation label)
            float boostA = min(1.0, c.a * (1.0 + 0.95 * highlight));
            float3 tinted = mix(c.rgb, in.tint * boostA, 0.75 * highlight);
            c = float4(tinted, boostA);
        }
    }
    return c * alpha;
}
