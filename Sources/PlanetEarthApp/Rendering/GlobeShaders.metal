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

struct GlobeUniforms {
    float4x4 viewProj;
    float4 cameraPos;        // xyz = eye, w = timeSec
    float4 solarDir;         // xyz = unit sun direction, w = dayNightEnabled (0/1)
    float4 atmosphereColor;  // rgb = glow color, w = intensity
    float4 ringParams;       // x = innerR, y = outerR, z = hasRings, w = axialTiltRad
    float4 projectionParams; // x = fromProj, y = toProj, z = morphT, w = flatFade (0=3D, 1=flat)
    float4 azimuthalOrigin;  // x = latDeg, y = lonDeg, z = terrainBlend, w = weatherBlend
    float4 overlayFlags;     // x = timeZonesOn, y = bordersAlpha, z = hasNightTex, w = hasTerrainTex
    uint4 highlightIDs;      // x = selectedID, y = hoveredID, z = quizCorrectID, w = quizWrongID
    int4 shaderStyle;        // x = style (0 tex, 1 sun, 2..8 moon), y = hoveredTZByte, z = hasCountryMask, w = isSubSphere
    float4 accentTint;       // rgb = moon/body tint, w = modelScale
    float4 modelOffset;      // xyz = translation for sub-sphere, w = axial spin deg (or solarSystemTime for belts)
    float4 cutawayParams;    // x = progress (0..1), y = highlightedLayerIdx, z = layerCount, w = innerCoreR
    float4 shadowCaster;     // xyz = occluder world center, w = effective radius (>0 enables eclipse shadow)
    float4 shadowStyle;      // x = penumbra softness, y = umbra darkness, z = red blood-moon tint, w = unused
};

struct InteriorUniforms {
    float4 layerColorOuterR[5]; // rgb = albedo, w = outerRadiusFraction
    float4 layerMeta[5];        // x = innerRadiusFraction, y = emissive, z = isHighlighted, w = seed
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

struct LineVertexIn {
    float2 latLon [[attribute(0)]];
};

struct WorldLineIn {
    float3 pos [[attribute(0)]];
    float4 color [[attribute(1)]];
};

struct LineOut {
    float4 position [[position]];
    float4 color;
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

static float lerpRobinsonPLEN(float absLatDeg) {
    float s = clamp(absLatDeg, 0.0, 90.0) / 5.0;
    int i0 = min(17, int(floor(s)));
    float t = s - float(i0);
    return mix(ROBINSON_PLEN[i0], ROBINSON_PLEN[i0 + 1], t);
}

static float lerpRobinsonPDFE(float absLatDeg) {
    float s = clamp(absLatDeg, 0.0, 90.0) / 5.0;
    int i0 = min(17, int(floor(s)));
    float t = s - float(i0);
    return mix(ROBINSON_PDFE[i0], ROBINSON_PDFE[i0 + 1], t);
}

static float3 latLonToSphere(float latDeg, float lonDeg) {
    float lat = latDeg * DEG_TO_RAD;
    float lon = lonDeg * DEG_TO_RAD;
    float cl = cos(lat);
    return float3(cl * sin(lon), sin(lat), cl * cos(lon));
}

static float solveMollweide(float phi) {
    float target = PI * sin(phi);
    float theta = phi;
    for (int i = 0; i < 6; i++) {
        float denom = 2.0 + 2.0 * cos(2.0 * theta);
        if (abs(denom) < 1e-5) break;
        theta -= (2.0 * theta + sin(2.0 * theta) - target) / denom;
    }
    return clamp(theta, -PI * 0.5, PI * 0.5);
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
        float plen = lerpRobinsonPLEN(abs(latDeg));
        float pdfe = lerpRobinsonPDFE(abs(latDeg));
        float sgn = latDeg >= 0.0 ? 1.0 : -1.0;
        return float3((lam / PI) * plen * PLANE_SCALE_X, sgn * pdfe * PLANE_SCALE_Y * 1.02, zLift);
    }
    if (projID == 3) { // Mollweide (Equal-Area)
        float theta = solveMollweide(phi);
        return float3((lam / PI) * cos(theta) * PLANE_SCALE_X, sin(theta) * PLANE_SCALE_Y, zLift);
    }
    if (projID == 4) { // Equirectangular
        return float3((lam / PI) * PLANE_SCALE_X, (phi / (PI * 0.5)) * PLANE_SCALE_Y, zLift);
    }
    // 5 = Azimuthal Equidistant centered on azOriginDeg
    float phi0 = azOriginDeg.x * DEG_TO_RAD;
    float lam0 = azOriginDeg.y * DEG_TO_RAD;
    float dLam = lam - lam0;
    float cosC = clamp(sin(phi0) * sin(phi) + cos(phi0) * cos(phi) * cos(dLam), -1.0, 1.0);
    float c = acos(cosC);
    if (c < 1e-4) return float3(0.0, 0.0, zLift);
    float k = (c / sin(c)) / PI;
    float x = k * cos(phi) * sin(dLam) * 1.28;
    float y = k * (cos(phi0) * sin(phi) - sin(phi0) * cos(phi) * cos(dLam)) * 1.28;
    return float3(x, y, zLift);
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

vertex BodyVertexOut bodyVertex(BodyVertexIn in [[stage_in]], constant GlobeUniforms& u [[buffer(1)]]) {
    BodyVertexOut out;
    float spinAmt = (u.shaderStyle.w == 1) ? u.modelOffset.w : u.modelOffset.w * (1.0 - u.projectionParams.w);
    float3 sphereDir = latLonToSphere(in.latLon.x, in.latLon.y + spinAmt);
    float3 pos = projectMorphed(in.latLon.x, in.latLon.y, u, 1.0);
    out.position = u.viewProj * float4(pos, 1.0);
    out.worldPos = pos;
    out.sphereNormal = sphereDir;
    out.localDir = latLonToSphere(in.latLon.x, in.latLon.y);
    out.uv = in.uv;
    return out;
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
    constexpr sampler linearWrap(coord::normalized, address::repeat, filter::linear);
    constexpr sampler linearClamp(coord::normalized, address::clamp_to_edge, filter::linear);
    constexpr sampler nearestClamp(coord::normalized, address::clamp_to_edge, filter::nearest);

    float time = u.cameraPos.w;
    float3 N = normalize(in.sphereNormal);
    float3 V = normalize(u.cameraPos.xyz - in.worldPos);
    float3 L = normalize(u.solarDir.xyz);
    float flatFade = u.projectionParams.w;
    int style = u.shaderStyle.x;

    // Animated octant cutaway discard on primary 3D body
    if (u.cutawayParams.x > 0.005 && flatFade < 0.05 && u.shaderStyle.w == 0) {
        float cutAngle = u.cutawayParams.x * (PI * 0.5);
        if (in.localDir.y > 0.0 && in.localDir.z > -0.001 && in.localDir.x > -0.001) {
            float phi = atan2(max(0.0, in.localDir.x), max(0.0, in.localDir.z));
            if (phi < cutAngle) discard_fragment();
        }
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
        return float4(clamp(col * 1.25, 0.0, 1.6), 1.0);
    }

    float3 albedo;
    if (style == 0) {
        albedo = dayTex.sample(linearWrap, in.uv).rgb;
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
        float latDeg = asin(clamp(in.localDir.y, -1.0, 1.0)) * (180.0 / PI);
        float lonDeg = atan2(in.localDir.x, in.localDir.z) * (180.0 / PI);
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
    if (terrainBlend > 0.01 && u.overlayFlags.w > 0.5) {
        float3 terrCol = terrainTex.sample(linearWrap, in.uv).rgb;
        float tx = terrainTex.sample(linearWrap, in.uv + float2(0.0008, 0.0)).g;
        float ty = terrainTex.sample(linearWrap, in.uv + float2(0.0, 0.0014)).g;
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
    float ambient = dayNightOn > 0.5 ? (u.shaderStyle.x == 0 ? 0.065 : 0.06) : 1.0;
    float3 lit = albedo * reliefShade * mix(ambient, 1.08, lightFactor);

    // Subtle twilight scattering along dusk/dawn terminator band
    if (dayNightOn > 0.5) {
        float twilight = exp(-pow(ndl / 0.13, 2.0)) * (1.0 - flatFade * 0.35);
        lit += u.atmosphereColor.rgb * float3(1.15, 0.68, 0.42) * twilight * 0.18 * u.atmosphereColor.w;
    }

    // Earth night city lights (VIIRS Black Marble)
    if (u.overlayFlags.z > 0.5 && dayNightOn > 0.5) {
        float nightMask = smoothstep(0.14, -0.22, ndl);
        float3 cityLights = nightTex.sample(linearWrap, in.uv).rgb;
        lit += cityLights * float3(1.08, 0.90, 0.68) * nightMask * 1.15;
    }

    // Subtle specular ocean glint on Earth in 3D view
    if (u.shaderStyle.z == 1 && flatFade < 0.8) {
        float cidRaw = countryMaskTex.sample(nearestClamp, in.uv).r;
        if (cidRaw < 0.001 && ndl > 0.0) { // Ocean
            float3 hVec = L + V;
            float hLen = length(hVec);
            if (hLen > 1e-4) {
                float3 H = hVec / hLen;
                float spec = pow(max(dot(N, H), 0.0), 42.0) * lightFactor * (1.0 - flatFade);
                lit += float3(0.45, 0.72, 1.0) * spec * 0.24;
            }
        }
    }

    // Analytical Eclipse & Planetary Alignment Shadow Casting (Umbra, Penumbra & Blood-Moon Scattering)
    if (u.shadowCaster.w > 0.001 && style != 1) {
        float3 toSun = normalize(-in.worldPos);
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
            } else if (u.overlayFlags.z > 0.5 && dayNightOn > 0.5) {
                float3 cityLights = nightTex.sample(linearWrap, in.uv).rgb;
                lit += cityLights * float3(1.08, 0.90, 0.68) * core * sunFacing * 0.65;
            }
        }
    }

    // Earth Weather Overlay (Open-Meteo temp/cloud grid + NASA IMERG precipitation PNG)
    float weatherBlend = u.azimuthalOrigin.w;
    if (weatherBlend > 0.01 && u.shaderStyle.z == 1) {
        float4 gridSample = weatherGridTex.sample(linearClamp, in.uv);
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
        // NASA IMERG precipitation rate bands
        float4 precip = weatherPrecipTex.sample(linearWrap, in.uv);
        lit = mix(lit, precip.rgb * 1.15, precip.a * weatherBlend * 0.82);
    }

    // Political Time Zones Overlay (Earth)
    if (u.overlayFlags.x > 0.5 && u.shaderStyle.z == 1) {
        uint tzByte = uint(round(tzMaskTex.sample(nearestClamp, in.uv).r * 255.0));
        if (tzByte >= 80 && tzByte <= 184) {
            int quarters = int(tzByte) - 128;
            int hourIdx = int(floor(float(quarters) / 4.0));
            float parity = float(abs(hourIdx) % 3) / 2.0;
            float3 tzColor = mix(float3(0.18, 0.58, 0.95), float3(0.45, 0.82, 0.96), parity);
            float tintAmt = (quarters % 4 != 0) ? 0.24 : 0.14; // Half/quarter-hour zones slightly brighter
            lit = mix(lit, tzColor, tintAmt);
            if (int(tzByte) == u.shaderStyle.y) {
                lit = mix(lit, float3(0.32, 0.92, 1.0), 0.32);
            }
        }
    }

    // Country Selection / Hover / Quiz Highlighting (exact mask ID lookup + edge glow)
    if (u.shaderStyle.z == 1) {
        uint cid = uint(round(countryMaskTex.sample(nearestClamp, in.uv).r * 255.0));
        if (cid > 0) {
            bool isSel = (cid == u.highlightIDs.x);
            bool isHov = (cid == u.highlightIDs.y);
            bool isOk  = (cid == u.highlightIDs.z);
            bool isBad = (cid == u.highlightIDs.w);
            if (isSel || isHov || isOk || isBad) {
                float2 eps = float2(1.0 / 4096.0, 1.0 / 2048.0);
                uint n1 = uint(round(countryMaskTex.sample(nearestClamp, in.uv + float2(eps.x, 0)).r * 255.0));
                uint n2 = uint(round(countryMaskTex.sample(nearestClamp, in.uv - float2(eps.x, 0)).r * 255.0));
                uint n3 = uint(round(countryMaskTex.sample(nearestClamp, in.uv + float2(0, eps.y)).r * 255.0));
                uint n4 = uint(round(countryMaskTex.sample(nearestClamp, in.uv - float2(0, eps.y)).r * 255.0));
                bool isEdge = (n1 != cid || n2 != cid || n3 != cid || n4 != cid);

                if (isOk) {
                    lit = mix(lit, float3(0.18, 0.90, 0.56), isEdge ? 0.95 : 0.44);
                } else if (isBad) {
                    lit = mix(lit, float3(1.0, 0.32, 0.34), isEdge ? 0.95 : 0.44);
                } else if (isSel) {
                    lit = mix(lit, float3(0.24, 0.72, 1.0), isEdge ? 0.95 : 0.34);
                } else if (isHov) {
                    lit = mix(lit, float3(0.86, 0.94, 1.0), isEdge ? 0.78 : 0.16);
                }
            }
        }
    }

    // Subtle atmospheric horizon scatter on 3D globe limb
    if (flatFade < 0.99 && u.atmosphereColor.w > 0.01) {
        float ndv = clamp(dot(N, V), 0.0, 1.0);
        float rim = pow(1.0 - ndv, 3.2) * (1.0 - flatFade);
        float sunSide = dayNightOn > 0.5 ? smoothstep(-0.35, 0.55, ndl) : 1.0;
        lit += u.atmosphereColor.rgb * rim * (0.28 + 0.55 * sunSide) * u.atmosphereColor.w;
    }

    return float4(lit, 1.0);
}

// MARK: - Atmosphere Fresnel Halo / Solar Corona

vertex BodyVertexOut atmosphereVertex(BodyVertexIn in [[stage_in]], constant GlobeUniforms& u [[buffer(1)]]) {
    BodyVertexOut out;
    float sunHalo = (u.shadowStyle.w > 0.5) ? 1.032 : 1.19;
    float haloScale = (u.shaderStyle.x == 1) ? sunHalo : 1.048;
    float bodyScale = (u.shaderStyle.w == 1) ? u.accentTint.w : 1.0;
    float3 bodyCenter = (u.shaderStyle.w == 1) ? u.modelOffset.xyz : float3(0.0);
    float3 dir = latLonToSphere(in.latLon.x, in.latLon.y);
    float3 pos = dir * (haloScale * bodyScale) + bodyCenter;
    out.position = u.viewProj * float4(pos, 1.0);
    out.worldPos = pos;
    out.sphereNormal = dir;
    out.localDir = dir;
    out.uv = in.uv;
    return out;
}

fragment float4 atmosphereFragment(BodyVertexOut in [[stage_in]], constant GlobeUniforms& u [[buffer(1)]]) {
    float flatFade = u.projectionParams.w;
    if (flatFade > 0.95 || u.atmosphereColor.w <= 0.01) discard_fragment();

    float3 N = normalize(in.sphereNormal);
    float3 V = normalize(u.cameraPos.xyz - in.worldPos);
    float ndv = dot(N, V);
    // Back-face soft limb halo glow around planet
    float edge = clamp(1.0 - abs(ndv), 0.0, 1.0);
    float glow = pow(edge, u.shaderStyle.x == 1 ? 2.4 : 4.2);
    float3 L = normalize(u.solarDir.xyz);
    float sunMod = (u.shaderStyle.x == 1 || u.solarDir.w < 0.5) ? 1.0 : mix(0.28, 1.0, smoothstep(-0.35, 0.45, dot(N, L)));
    float alpha = glow * u.atmosphereColor.w * (1.0 - flatFade) * sunMod * (u.shaderStyle.x == 1 ? 0.92 : 0.62);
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

// MARK: - Projected Vector Polylines (Borders, Time Zones, Flight Routes, Area Polygon)

vertex LineOut projectedLineVertex(
    LineVertexIn in [[stage_in]],
    constant GlobeUniforms& u [[buffer(1)]],
    constant float4& lineColorAndAlt [[buffer(2)]]
) {
    LineOut out;
    float3 pos = projectMorphed(in.latLon.x, in.latLon.y, u, 1.0 + lineColorAndAlt.w);
    // In flat projections push slightly toward viewer to prevent z-fighting
    if (u.projectionParams.w > 0.5) {
        pos.z = lineColorAndAlt.w + 0.002;
    }
    out.position = u.viewProj * float4(pos, 1.0);
    out.color = float4(lineColorAndAlt.rgb, u.overlayFlags.y);
    return out;
}

fragment float4 lineFragment(LineOut in [[stage_in]]) {
    return in.color;
}

// MARK: - World 3D Lines (Constellations, Orbit Rings, SpaceX Launch Arcs)

vertex LineOut worldLineVertex(WorldLineIn in [[stage_in]], constant GlobeUniforms& u [[buffer(1)]]) {
    LineOut out;
    float3 p = in.pos;
    if (u.shaderStyle.w == 2) {
        float r = u.modelOffset.w * DEG_TO_RAD;
        float c = cos(r);
        float s = sin(r);
        p = float3(p.x * c + p.z * s, p.y, -p.x * s + p.z * c);
    }
    out.position = u.viewProj * float4(p, 1.0);
    out.color = in.color;
    return out;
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

static float3 rotateYVec(float3 v, float rad) {
    float c = cos(rad);
    float s = sin(rad);
    return float3(v.x * c + v.z * s, v.y, -v.x * s + v.z * c);
}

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

vertex LineOut cometTailVertex(WorldLineIn in [[stage_in]], constant GlobeUniforms& u [[buffer(1)]]) {
    LineOut out;
    out.position = u.viewProj * float4(in.pos, 1.0);
    out.color = in.color;
    return out;
}

fragment float4 cometTailFragment(LineOut in [[stage_in]]) {
    return in.color;
}
