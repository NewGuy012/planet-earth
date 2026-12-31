import Foundation
import Metal
import MetalKit
import CoreGraphics
import ImageIO
import simd
import AtlasCore

// Must match GlobeShaders.metal byte-for-byte
struct GlobeUniforms {
    var viewProj: simd_float4x4 = matrix_identity_float4x4
    var cameraPos: SIMD4<Float> = .zero
    var solarDir: SIMD4<Float> = SIMD4(0, 0, 1, 1)
    var atmosphereColor: SIMD4<Float> = SIMD4(0.28, 0.64, 1.0, 1.0)
    var ringParams: SIMD4<Float> = .zero
    var projectionParams: SIMD4<Float> = .zero
    var azimuthalOrigin: SIMD4<Float> = SIMD4(90, 0, 0, 0)
    var overlayFlags: SIMD4<Float> = SIMD4(0, 0.55, 0, 0)
    var highlightIDs: SIMD4<UInt32> = .zero
    var shaderStyle: SIMD4<Int32> = .zero
    var accentTint: SIMD4<Float> = SIMD4(0.8, 0.8, 0.8, 1.0)
    var modelOffset: SIMD4<Float> = SIMD4(0, 0, 0, 1)
}

public struct ProjectedMarker: Identifiable, Sendable {
    public let id: String
    public let label: String
    public let screenPoint: CGPoint
    public let kind: Kind

    public enum Kind: Equatable, Sendable {
        case microstate(Country)
        case landmark(PlanetaryLandmark)
        case moon(PlanetaryBody)
        case solarBody(PlanetaryBody)
        case constellation(Constellation)
        case spaceXPad(missionID: String)
        case measurePoint(index: Int)
    }
}

@MainActor
public final class GlobeRenderer: NSObject, MTKViewDelegate {
    public let device: MTLDevice
    private let commandQueue: MTLCommandQueue
    private let repository: AtlasRepository

    // Pipelines
    private let bodyPipeline: MTLRenderPipelineState
    private let atmospherePipeline: MTLRenderPipelineState
    private let ringPipeline: MTLRenderPipelineState
    private let projectedLinePipeline: MTLRenderPipelineState
    private let worldLinePipeline: MTLRenderPipelineState
    private let starPipeline: MTLRenderPipelineState
    private let depthWriteState: MTLDepthStencilState
    private let depthReadOnlyState: MTLDepthStencilState
    private let depthAlwaysState: MTLDepthStencilState

    // Static Geometry Buffers
    private let bodyVertexBuffer: MTLBuffer
    private let bodyIndexBuffer: MTLBuffer
    private let bodyIndexCount: Int
    private let ringVertexBuffer: MTLBuffer
    private let ringIndexBuffer: MTLBuffer
    private let ringIndexCount: Int
    private let borderLineBuffer: MTLBuffer
    private let borderVertexCount: Int
    private let timezoneLineBuffer: MTLBuffer
    private let timezoneVertexCount: Int
    private let starBuffer: MTLBuffer
    private let starCount: Int

    // Dynamic Buffers (rebuilt cleanly when selection/routes/missions change)
    private var constellationBuffer: MTLBuffer?
    private var constellationVertexCount: Int = 0
    private var orbitRingsBuffer: MTLBuffer?
    private var orbitRingsVertexCount: Int = 0
    private var spaceXArcBuffer: MTLBuffer?
    private var spaceXArcVertexCount: Int = 0
    private var routeGeodesicBuffer: MTLBuffer?
    private var routeGeodesicCount: Int = 0
    private var routeRhumbBuffer: MTLBuffer?
    private var routeRhumbCount: Int = 0
    private var areaPolygonBuffer: MTLBuffer?
    private var areaPolygonCount: Int = 0

    // Textures
    private var textureCache: [String: MTLTexture] = [:]
    private let whiteFallbackTex: MTLTexture
    private let transparentFallbackTex: MTLTexture
    private let countryMaskTex: MTLTexture
    private let timezoneMaskTex: MTLTexture
    private var weatherPrecipTex: MTLTexture
    private var weatherGridTex: MTLTexture

    // Camera & Animation State
    public var yaw: Float = -0.35
    public var pitch: Float = 0.32
    public var distance: Float = 3.55
    private var targetYaw: Float?
    private var targetPitch: Float?
    private var targetDistance: Float?
    private var panX: Float = 0
    private var panY: Float = 0
    private var velocityYaw: Float = 0
    private var velocityPitch: Float = 0

    // Active Scene Inputs (synced from AtlasViewModel)
    public var activeBody: PlanetaryBody = SolarSystemCatalog.earth
    public var overlays: MapOverlays = MapOverlays()
    public var projection: MapProjection = .globe3D {
        didSet {
            if projection != oldValue {
                fromProjection = oldValue
                morphT = 0
                rebuildRouteBuffers()
            }
        }
    }
    private var fromProjection: MapProjection = .globe3D
    private var morphT: Float = 1.0
    public var azimuthalOrigin: GeoPoint = GeoPoint(lat: 40.64, lon: -73.78)
    public var selectedCountryID: UInt8 = 0
    public var hoveredCountryID: UInt8 = 0
    public var quizCorrectCountryID: UInt8 = 0
    public var quizWrongCountryID: UInt8 = 0
    public var hoveredTZByte: Int32 = -1
    public var hoveredConstellationID: String?
    public var selectedConstellationID: String?
    public var hoveredMoonID: String?
    public var isSolarSystemView: Bool = false
    public var isSolarSystemPaused: Bool = false
    public var isAutoRotatePaused: Bool = false
    public var isUserDragging: Bool = false
    public var hoveredSolarBodyID: String?
    public var selectedSolarBodyID: String?
    public var activeSpaceXMission: SpaceXMission?
    public var activeRoute: RouteComparison? { didSet { rebuildRouteBuffers() } }
    public var areaPoints: [GeoPoint] = [] { didSet { rebuildAreaBuffer() } }
    public var measureWaypoints: [GeoPoint] = []

    // Animation Clock & Callbacks
    private var startTime: CFTimeInterval = CACurrentMediaTime()
    private var lastFrameTime: CFTimeInterval = CACurrentMediaTime()
    private var currentViewSize: CGSize = CGSize(width: 1200, height: 800)
    private var lastViewProj: simd_float4x4 = matrix_identity_float4x4
    private var lastEye: SIMD3<Float> = SIMD3(0, 0, 3.15)
    private var lastElapsed: Double = 0
    private var solarSystemTime: Double = 0
    private var bodySpinDeg: Float = 0
    private var bodySpinRad: Float { bodySpinDeg * Float(SphereMath.degToRad) }
    private var frameCounter: Int = 0
    public var onMarkersUpdated: (@MainActor ([ProjectedMarker]) -> Void)?
    private var lastDynamicSignature: String = ""
    private var lastEmittedMarkers: [ProjectedMarker] = []

    private static let majorConstellationIDs: Set<String> = [
        "Ori", "UMa", "Cas", "Cyg", "Sco", "Tau", "Leo", "Cru", "And", "Peg", "Gem", "Sgr", "Lyr", "CMa"
    ]

    public init(repository: AtlasRepository) throws {
        guard let dev = MTLCreateSystemDefaultDevice(),
              let queue = dev.makeCommandQueue() else {
            throw NSError(domain: "GlobeRenderer", code: 1, userInfo: [NSLocalizedDescriptionKey: "Metal device unavailable"])
        }
        self.device = dev
        self.commandQueue = queue
        self.repository = repository

        // Compile GlobeShaders.metal natively at runtime (no offline Metal toolchain needed)
        guard let shaderURL = Bundle.module.url(forResource: "GlobeShaders", withExtension: "metal") else {
            throw NSError(domain: "GlobeRenderer", code: 2, userInfo: [NSLocalizedDescriptionKey: "Missing GlobeShaders.metal resource"])
        }
        let source = try String(contentsOf: shaderURL, encoding: .utf8)
        let library = try dev.makeLibrary(source: source, options: nil)

        // Vertex descriptors
        let bodyVD = MTLVertexDescriptor()
        bodyVD.attributes[0].format = .float2; bodyVD.attributes[0].offset = 0; bodyVD.attributes[0].bufferIndex = 0
        bodyVD.attributes[1].format = .float2; bodyVD.attributes[1].offset = 8; bodyVD.attributes[1].bufferIndex = 0
        bodyVD.layouts[0].stride = 16

        let lineVD = MTLVertexDescriptor()
        lineVD.attributes[0].format = .float2; lineVD.attributes[0].offset = 0; lineVD.attributes[0].bufferIndex = 0
        lineVD.layouts[0].stride = 8

        let worldLineVD = MTLVertexDescriptor()
        worldLineVD.attributes[0].format = .float3; worldLineVD.attributes[0].offset = 0; worldLineVD.attributes[0].bufferIndex = 0
        worldLineVD.attributes[1].format = .float4; worldLineVD.attributes[1].offset = 16; worldLineVD.attributes[1].bufferIndex = 0
        worldLineVD.layouts[0].stride = 32

        let starVD = MTLVertexDescriptor()
        starVD.attributes[0].format = .float3; starVD.attributes[0].offset = 0; starVD.attributes[0].bufferIndex = 0
        starVD.attributes[1].format = .float4; starVD.attributes[1].offset = 16; starVD.attributes[1].bufferIndex = 0
        starVD.attributes[2].format = .float;  starVD.attributes[2].offset = 32; starVD.attributes[2].bufferIndex = 0
        starVD.layouts[0].stride = 48

        let ringVD = MTLVertexDescriptor()
        ringVD.attributes[0].format = .float2; ringVD.attributes[0].offset = 0; ringVD.attributes[0].bufferIndex = 0
        ringVD.layouts[0].stride = 8

        func makePipeline(
            vert: String, frag: String, vd: MTLVertexDescriptor?,
            additive: Bool = false, alphaBlend: Bool = false
        ) throws -> MTLRenderPipelineState {
            let desc = MTLRenderPipelineDescriptor()
            desc.vertexFunction = library.makeFunction(name: vert)
            desc.fragmentFunction = library.makeFunction(name: frag)
            desc.vertexDescriptor = vd
            desc.depthAttachmentPixelFormat = .depth32Float
            let att = desc.colorAttachments[0]!
            att.pixelFormat = .bgra8Unorm
            if additive {
                att.isBlendingEnabled = true
                att.rgbBlendOperation = .add
                att.alphaBlendOperation = .add
                att.sourceRGBBlendFactor = .one
                att.destinationRGBBlendFactor = .one
                att.sourceAlphaBlendFactor = .one
                att.destinationAlphaBlendFactor = .one
            } else if alphaBlend {
                att.isBlendingEnabled = true
                att.sourceRGBBlendFactor = .sourceAlpha
                att.destinationRGBBlendFactor = .oneMinusSourceAlpha
                att.sourceAlphaBlendFactor = .one
                att.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            }
            return try dev.makeRenderPipelineState(descriptor: desc)
        }

        self.bodyPipeline = try makePipeline(vert: "bodyVertex", frag: "bodyFragment", vd: bodyVD)
        self.atmospherePipeline = try makePipeline(vert: "atmosphereVertex", frag: "atmosphereFragment", vd: bodyVD, additive: true)
        self.ringPipeline = try makePipeline(vert: "ringVertex", frag: "ringFragment", vd: ringVD, alphaBlend: true)
        self.projectedLinePipeline = try makePipeline(vert: "projectedLineVertex", frag: "lineFragment", vd: lineVD, alphaBlend: true)
        self.worldLinePipeline = try makePipeline(vert: "worldLineVertex", frag: "lineFragment", vd: worldLineVD, alphaBlend: true)
        self.starPipeline = try makePipeline(vert: "starVertex", frag: "starFragment", vd: starVD, alphaBlend: true)

        let dsWrite = MTLDepthStencilDescriptor()
        dsWrite.depthCompareFunction = .lessEqual
        dsWrite.isDepthWriteEnabled = true
        self.depthWriteState = dev.makeDepthStencilState(descriptor: dsWrite)!

        let dsRead = MTLDepthStencilDescriptor()
        dsRead.depthCompareFunction = .lessEqual
        dsRead.isDepthWriteEnabled = false
        self.depthReadOnlyState = dev.makeDepthStencilState(descriptor: dsRead)!

        let dsAlways = MTLDepthStencilDescriptor()
        dsAlways.depthCompareFunction = .always
        dsAlways.isDepthWriteEnabled = false
        self.depthAlwaysState = dev.makeDepthStencilState(descriptor: dsAlways)!

        // Build morphable 128×64 lat/lon grid mesh
        let (bVB, bIB, bCount) = Self.makeBodyGrid(device: dev, lonSegs: 128, latSegs: 64)
        self.bodyVertexBuffer = bVB
        self.bodyIndexBuffer = bIB
        self.bodyIndexCount = bCount

        // Build planetary ring annulus
        let (rVB, rIB, rCount) = Self.makeRingMesh(device: dev, segs: 128)
        self.ringVertexBuffer = rVB
        self.ringIndexBuffer = rIB
        self.ringIndexCount = rCount

        // Build border & timezone line buffers directly from flat [lat1,lon1,lat2,lon2,...]
        self.borderLineBuffer = dev.makeBuffer(bytes: repository.borderSegments, length: repository.borderSegments.count * 4, options: .storageModeShared)!
        self.borderVertexCount = repository.borderSegments.count / 2
        self.timezoneLineBuffer = dev.makeBuffer(bytes: repository.timezoneSegments, length: repository.timezoneSegments.count * 4, options: .storageModeShared)!
        self.timezoneVertexCount = repository.timezoneSegments.count / 2

        // Build stars buffer (r = 45 celestial sphere) — SIMD3<Float> already pads to 16 bytes
        struct StarVert {
            var pos: SIMD3<Float>       // offset 0 (stride 16)
            var colorSize: SIMD4<Float> // offset 16 (stride 16)
            var phase: Float            // offset 32 (total stride 48)
        }
        precondition(MemoryLayout<StarVert>.stride == 48, "StarVert stride must match starVD (48)")
        precondition(MemoryLayout<StarVert>.offset(of: \.colorSize) == 16)
        precondition(MemoryLayout<StarVert>.offset(of: \.phase) == 32)
        let starVerts: [StarVert] = repository.stars.enumerated().map { idx, s in
            let p = SphereMath.raDecToUnitXYZ(raDeg: Double(s.raDeg), decDeg: Double(s.decDeg)) * 45.0
            let rgb = s.rgbColor
            let size = max(1.6, Float(6.2 - Double(s.mag)) * 1.15)
            return StarVert(pos: p, colorSize: SIMD4(rgb.x, rgb.y, rgb.z, size), phase: Float(idx) * 1.37)
        }
        self.starBuffer = dev.makeBuffer(bytes: starVerts, length: starVerts.count * MemoryLayout<StarVert>.stride, options: .storageModeShared)!
        self.starCount = starVerts.count

        // Fallback 1x1 textures
        self.whiteFallbackTex = Self.makeSolidTexture(device: dev, r: 20, g: 24, b: 36, a: 255)
        self.transparentFallbackTex = Self.makeSolidTexture(device: dev, r: 0, g: 0, b: 0, a: 0)

        // Exact R8Unorm mask textures
        self.countryMaskTex = Self.makeR8Texture(device: dev, bytes: repository.hitTest.countryMask, width: repository.hitTest.maskWidth, height: repository.hitTest.maskHeight)
        self.timezoneMaskTex = Self.makeR8Texture(device: dev, bytes: repository.hitTest.timezoneMask, width: repository.hitTest.tzMaskWidth, height: repository.hitTest.tzMaskHeight)

        // Bundled offline weather fallback PNG + seasonal grid
        if let pngData = repository.weatherFallbackPNGData(),
           let tex = Self.makeTexture(device: dev, imageData: pngData) {
            self.weatherPrecipTex = tex
        } else {
            self.weatherPrecipTex = self.transparentFallbackTex
        }
        let offlineGrid = WeatherService.offlineSeasonalWeatherGrid()
        self.weatherGridTex = Self.makeRGBA8Texture(device: dev, bytes: offlineGrid.rgbaBytes, width: offlineGrid.width, height: offlineGrid.height)

        super.init()
        // Frame initial view cleanly across the solar terminator so both sunlit Earth & city lights gleam
        let initSun = SphereMath.solarSubpointDirection(for: .now, axialTiltDeg: SolarSystemCatalog.earth.axialTiltDeg)
        let initSunGeo = SphereMath.unitXYZToLatLon(initSun)
        self.yaw = Float((initSunGeo.lon + 48.0) * SphereMath.degToRad)
        self.pitch = 0.34
        self.distance = 3.55
        preloadTexture(named: "earth_day")
        preloadTexture(named: "earth_night")
        preloadTexture(named: "earth_terrain")
        rebuildDynamicBuffers()
    }

    // MARK: - Camera Control

    public func flyTo(point: GeoPoint, distance targetDist: Float? = nil) {
        if projection == .globe3D {
            targetYaw = Float((point.lon + Double(bodySpinDeg)) * SphereMath.degToRad)
            targetPitch = max(-1.45, min(1.45, Float(point.lat * SphereMath.degToRad)))
            targetDistance = targetDist ?? max(1.45, min(distance, 2.35))
        } else {
            let xy = MapProjections.forward(point: point, projection: projection, azimuthalOrigin: azimuthalOrigin)
            panX = xy.x
            panY = xy.y
            if let td = targetDist { targetDistance = td }
        }
    }

    public func resetView() {
        panX = 0; panY = 0
        velocityYaw = 0; velocityPitch = 0
        if isSolarSystemView {
            targetYaw = 0.48
            targetPitch = 0.50
            targetDistance = 27.5
            return
        }
        if projection == .globe3D {
            let sun = SphereMath.solarSubpointDirection(
                for: overlays.solarTimeOverride ?? .now,
                axialTiltDeg: activeBody.axialTiltDeg,
                rotationPeriodHours: activeBody.rotationPeriodHours
            )
            let sunLon = SphereMath.unitXYZToLatLon(sun).lon + (activeBody.isEarth ? Double(bodySpinDeg) : 0.0)
            targetYaw = Float((sunLon + 48.0) * SphereMath.degToRad)
            targetPitch = 0.34
            targetDistance = activeBody.hasRings ? 4.45 : 3.55
        } else {
            targetDistance = 4.2
        }
    }

    public func enterSolarSystemView() {
        isSolarSystemView = true
        hoveredMoonID = nil
        hoveredSolarBodyID = nil
        selectedSolarBodyID = nil
        projection = .globe3D
        morphT = 1.0
        for body in SolarSystemCatalog.primaryBodies {
            if let day = body.dayTextureName { preloadTexture(named: day) }
            if let night = body.nightTextureName { preloadTexture(named: night) }
        }
        lastDynamicSignature = ""
        resetView()
    }

    public func applyDrag(dx: Float, dy: Float) {
        targetYaw = nil; targetPitch = nil
        if isSolarSystemView || projection == .globe3D {
            let scale: Float = isSolarSystemView ? 0.0055 : max(0.0018, (distance - 1.0) * 0.0022)
            let dYaw = -dx * scale
            let dPitch = dy * scale
            yaw += dYaw
            pitch = max(-1.48, min(1.48, pitch + dPitch))
            velocityYaw = dYaw * 0.65
            velocityPitch = dPitch * 0.65
        } else {
            let panScale = distance * 0.0018
            panX -= dx * panScale
            panY += dy * panScale
        }
    }

    public func applyZoom(delta: Float) {
        targetDistance = nil
        let factor: Float = delta > 0 ? (1.0 - min(0.28, delta * 0.04)) : (1.0 + min(0.28, -delta * 0.04))
        let minD: Float = isSolarSystemView ? 6.5 : 1.26
        let maxD: Float = isSolarSystemView ? 38.0 : 6.2
        distance = max(minD, min(maxD, distance * factor))
    }

    public func updateWeatherPrecip(pngData: Data) {
        if let tex = Self.makeTexture(device: device, imageData: pngData) {
            weatherPrecipTex = tex
        }
    }

    public func updateWeatherGrid(_ grid: GlobalWeatherGrid) {
        weatherGridTex = Self.makeRGBA8Texture(device: device, bytes: grid.rgbaBytes, width: grid.width, height: grid.height)
    }

    public func setActiveBody(_ body: PlanetaryBody) {
        isSolarSystemView = false
        hoveredSolarBodyID = nil
        selectedSolarBodyID = nil
        bodySpinDeg = 0
        activeBody = body
        if let day = body.dayTextureName { preloadTexture(named: day) }
        if let night = body.nightTextureName { preloadTexture(named: night) }
        if let terrain = body.terrainTextureName { preloadTexture(named: terrain) }
        if body.hasRings && projection == .globe3D {
            targetDistance = 4.35
        } else if body.kind == .moon {
            targetDistance = 2.85
        } else if projection == .globe3D && distance > 4.0 {
            targetDistance = 3.15
        }
        lastDynamicSignature = ""
    }

    // MARK: - Pointer Ray & Screen Projection

    public func rayFromViewPoint(_ pt: CGPoint, viewSize: CGSize) -> (origin: SIMD3<Float>, dir: SIMD3<Float>) {
        let nx = Float((pt.x / max(1, viewSize.width)) * 2.0 - 1.0)
        // AppKit view coordinates have y=0 at bottom; NDC also has y=-1 bottom, y=+1 top
        let ny = Float((pt.y / max(1, viewSize.height)) * 2.0 - 1.0)
        let invVP = simd_inverse(lastViewProj)
        let near4 = invVP * SIMD4(nx, ny, 0.0, 1.0)
        let far4 = invVP * SIMD4(nx, ny, 1.0, 1.0)
        let near = SIMD3(near4.x, near4.y, near4.z) / max(1e-6, near4.w)
        let far = SIMD3(far4.x, far4.y, far4.z) / max(1e-6, far4.w)
        return (lastEye, simd_normalize(far - near))
    }

    public func solarSystemBodyAtViewPoint(_ pt: CGPoint, viewSize: CGSize) -> PlanetaryBody? {
        guard isSolarSystemView else { return nil }
        let ray = rayFromViewPoint(pt, viewSize: viewSize)
        var bestBody: PlanetaryBody?
        var bestDist = Float.greatestFiniteMagnitude
        for spec in SolarSystemCatalog.orrerySpecs {
            let pos = SphereMath.solarSystemBodyPosition(spec, timeSec: solarSystemTime)
            let hitRadius = spec.orbitRadius == 0 ? spec.visualRadius : max(spec.visualRadius * 1.5, 0.44)
            if let t = SphereMath.raySphereDistance(rayOrigin: ray.origin, rayDirection: ray.dir, center: pos, radius: hitRadius),
               t < bestDist {
                bestDist = t
                bestBody = SolarSystemCatalog.body(id: spec.bodyID)
            }
        }
        return bestBody
    }

    public func orbitingMoonAtViewPoint(_ pt: CGPoint, viewSize: CGSize) -> PlanetaryBody? {
        guard !isSolarSystemView, projection == .globe3D, overlays.moons, activeBody.capabilities.contains(.moons) else { return nil }
        let ray = rayFromViewPoint(pt, viewSize: viewSize)
        let planetDist = SphereMath.raySphereDistance(rayOrigin: ray.origin, rayDirection: ray.dir, center: .zero, radius: 1.0) ?? .greatestFiniteMagnitude
        var bestMoon: PlanetaryBody?
        var bestDist = planetDist
        for moon in SolarSystemCatalog.moons(of: activeBody.id) {
            let mp = SphereMath.moonWorldPosition(moon, timeSec: lastElapsed)
            guard !SphereMath.isOccludedByUnitSphere(point: mp, from: ray.origin) else { continue }
            let hitRadius = max(moon.visualScaleRelativeToParent * 1.35, 0.085)
            if let t = SphereMath.raySphereDistance(rayOrigin: ray.origin, rayDirection: ray.dir, center: mp, radius: hitRadius),
               t < bestDist {
                bestDist = t
                bestMoon = moon
            }
        }
        return bestMoon
    }

    public func geoPointAtViewPoint(_ pt: CGPoint, viewSize: CGSize) -> GeoPoint? {
        let ray = rayFromViewPoint(pt, viewSize: viewSize)
        if projection == .globe3D {
            guard let hit = SphereMath.raySphereIntersection(rayOrigin: ray.origin, rayDirection: ray.dir, radius: 1.0) else {
                return nil
            }
            let localHit = SphereMath.rotateY(hit, radians: -bodySpinRad)
            return SphereMath.unitXYZToLatLon(localHit)
        } else {
            // Intersect z = 0 plane
            guard abs(ray.dir.z) > 1e-5 else { return nil }
            let t = -ray.origin.z / ray.dir.z
            guard t >= 0 else { return nil }
            let hit = ray.origin + ray.dir * t
            return MapProjections.inverse(xy: SIMD2(hit.x, hit.y), projection: projection, azimuthalOrigin: azimuthalOrigin)
        }
    }

    private func projectToScreen(_ world: SIMD3<Float>, viewSize: CGSize) -> CGPoint? {
        let clip = lastViewProj * SIMD4(world.x, world.y, world.z, 1.0)
        guard clip.w > 0.05 else { return nil }
        let ndc = SIMD3(clip.x, clip.y, clip.z) / clip.w
        guard abs(ndc.x) <= 1.08, abs(ndc.y) <= 1.08, ndc.z >= -1.0, ndc.z <= 1.0 else { return nil }
        // Convert to SwiftUI top-left origin coordinate space
        let sx = Double((ndc.x + 1.0) * 0.5) * Double(viewSize.width)
        let sy = Double((1.0 - ndc.y) * 0.5) * Double(viewSize.height)
        return CGPoint(x: sx, y: sy)
    }

    // MARK: - MTKViewDelegate

    public func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        currentViewSize = view.bounds.size
    }

    public func draw(in view: MTKView) {
        let now = CACurrentMediaTime()
        let dt = Float(min(0.05, max(0.001, now - lastFrameTime)))
        lastFrameTime = now
        let elapsed = now - startTime
        lastElapsed = elapsed
        if isSolarSystemView {
            if !isSolarSystemPaused {
                solarSystemTime += Double(dt)
            }
        } else if projection == .globe3D && morphT >= 0.999 && !isAutoRotatePaused && !isUserDragging && targetYaw == nil && targetPitch == nil {
            bodySpinDeg = (bodySpinDeg + activeBody.visualAutoSpinDegPerSec * dt).truncatingRemainder(dividingBy: 360.0)
        }
        currentViewSize = view.bounds.size

        guard let drawable = view.currentDrawable,
              let passDesc = view.currentRenderPassDescriptor,
              let cmd = commandQueue.makeCommandBuffer(),
              let enc = cmd.makeRenderCommandEncoder(descriptor: passDesc) else { return }

        // Smooth morph animation
        if morphT < 1.0 {
            morphT = min(1.0, morphT + dt / 0.45)
        }
        let easedMorph = morphT * morphT * (3.0 - 2.0 * morphT)

        // Smooth fly-to / inertial orbit damping
        if let ty = targetYaw, let tp = targetPitch {
            var diffY = ty - yaw
            while diffY > .pi { diffY -= 2 * .pi }
            while diffY < -.pi { diffY += 2 * .pi }
            yaw += diffY * min(1.0, dt * 6.5)
            pitch += (tp - pitch) * min(1.0, dt * 6.5)
            if abs(diffY) < 0.002 && abs(tp - pitch) < 0.002 { targetYaw = nil; targetPitch = nil }
        } else if projection == .globe3D {
            yaw += velocityYaw
            pitch = max(-1.48, min(1.48, pitch + velocityPitch))
            velocityYaw *= 0.90
            velocityPitch *= 0.90
        }
        if let td = targetDistance {
            distance += (td - distance) * min(1.0, dt * 6.5)
            if abs(td - distance) < 0.004 { targetDistance = nil }
        }

        let aspect = Float(max(1.0, view.drawableSize.width) / max(1.0, view.drawableSize.height))
        let projM = SphereMath.perspective(
            fovyRadians: 42.0 * Float(SphereMath.degToRad),
            aspect: aspect,
            near: isSolarSystemView ? 0.25 : 0.1,
            far: isSolarSystemView ? 160.0 : 100.0
        )
        let flatFade: Float = isSolarSystemView ? 0.0 : {
            let fromFlat: Float = (fromProjection == .globe3D) ? 0.0 : 1.0
            let toFlat: Float = (projection == .globe3D) ? 0.0 : 1.0
            return fromFlat + (toFlat - fromFlat) * easedMorph
        }()

        let globeEye = SIMD3<Float>(
            distance * cos(pitch) * sin(yaw),
            distance * sin(pitch),
            distance * cos(pitch) * cos(yaw)
        )
        let flatEye = SIMD3<Float>(panX, panY, max(1.3, distance * 1.05))
        let eye = simd_mix(globeEye, flatEye, SIMD3(repeating: flatFade))
        let target = simd_mix(SIMD3<Float>.zero, SIMD3<Float>(panX, panY, 0), SIMD3(repeating: flatFade))
        let viewM = SphereMath.lookAt(eye: eye, target: target)
        let viewProj = projM * viewM
        lastViewProj = viewProj
        lastEye = eye

        let solarDate = overlays.solarTimeOverride ?? .now
        let baseSolarDir = SphereMath.solarSubpointDirection(
            for: solarDate,
            axialTiltDeg: activeBody.axialTiltDeg,
            rotationPeriodHours: activeBody.rotationPeriodHours
        )
        // Keep Earth's live UTC day/night terminator synced with geographic time zones while other worlds turn through sunlight
        let solarDir = (activeBody.isEarth && projection == .globe3D)
            ? SphereMath.rotateY(baseSolarDir, radians: bodySpinRad)
            : baseSolarDir

        var u = GlobeUniforms()
        u.viewProj = viewProj
        u.cameraPos = SIMD4(eye.x, eye.y, eye.z, Float(elapsed))
        u.solarDir = SIMD4(solarDir.x, solarDir.y, solarDir.z, overlays.dayNight && activeBody.capabilities.contains(.dayNight) ? 1.0 : 0.0)
        u.atmosphereColor = SIMD4(activeBody.atmosphereColor.x, activeBody.atmosphereColor.y, activeBody.atmosphereColor.z, activeBody.atmosphereIntensity)
        u.ringParams = SIMD4(activeBody.ringInnerRadius, activeBody.ringOuterRadius, activeBody.hasRings ? 1.0 : 0.0, Float(activeBody.axialTiltDeg * SphereMath.degToRad))
        u.projectionParams = SIMD4(Float(fromProjection.shaderIndex), Float(projection.shaderIndex), easedMorph, flatFade)
        u.azimuthalOrigin = SIMD4(
            Float(azimuthalOrigin.lat), Float(azimuthalOrigin.lon),
            overlays.terrain && activeBody.capabilities.contains(.terrain) ? 1.0 : 0.0,
            overlays.weather && activeBody.capabilities.contains(.weather) ? 1.0 : 0.0
        )
        u.overlayFlags = SIMD4(
            overlays.timeZones && activeBody.capabilities.contains(.timeZones) ? 1.0 : 0.0,
            overlays.borders && activeBody.capabilities.contains(.borders) ? 0.56 : 0.0,
            activeBody.nightTextureName != nil ? 1.0 : 0.0,
            activeBody.terrainTextureName != nil ? 1.0 : 0.0
        )
        u.highlightIDs = SIMD4(UInt32(selectedCountryID), UInt32(hoveredCountryID), UInt32(quizCorrectCountryID), UInt32(quizWrongCountryID))
        u.shaderStyle = SIMD4(shaderStyleIndex(for: activeBody), hoveredTZByte, activeBody.capabilities.contains(.countries) ? 1 : 0, 0)
        u.accentTint = SIMD4(activeBody.accentTint.x, activeBody.accentTint.y, activeBody.accentTint.z, 1.0)
        u.modelOffset = SIMD4(0, 0, 0, bodySpinDeg)

        // Rebuild dynamic vector buffers only when inputs change
        let sig = "\(isSolarSystemView)|\(activeBody.id)|\(overlays.moons)|\(overlays.constellations)|\(hoveredConstellationID ?? "")|\(selectedConstellationID ?? "")|\(hoveredSolarBodyID ?? "")|\(selectedSolarBodyID ?? "")|\(activeSpaceXMission?.id ?? "")|\(overlays.spaceXEasterEgg)"
        if sig != lastDynamicSignature {
            rebuildDynamicBuffers()
            lastDynamicSignature = sig
        }

        // 1. Starfield & Constellations (3D Space view only)
        if flatFade < 0.9 {
            enc.setDepthStencilState(depthAlwaysState)
            enc.setRenderPipelineState(starPipeline)
            enc.setVertexBuffer(starBuffer, offset: 0, index: 0)
            enc.setVertexBytes(&u, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.drawPrimitives(type: .point, vertexStart: 0, vertexCount: starCount)

            if overlays.constellations, let cb = constellationBuffer, constellationVertexCount > 0 {
                enc.setRenderPipelineState(worldLinePipeline)
                enc.setVertexBuffer(cb, offset: 0, index: 0)
                enc.setVertexBytes(&u, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                enc.drawPrimitives(type: .line, vertexStart: 0, vertexCount: constellationVertexCount)
            }
        }

        if isSolarSystemView {
            encodeSolarSystemPasses(enc: enc, baseUniforms: u)
        } else {
            // 2. Primary Celestial Body
            let dayTex = activeBody.dayTextureName.flatMap { textureCache[$0] } ?? whiteFallbackTex
            let nightTex = activeBody.nightTextureName.flatMap { textureCache[$0] } ?? whiteFallbackTex
            let terrainTex = activeBody.terrainTextureName.flatMap { textureCache[$0] } ?? dayTex

            enc.setDepthStencilState(depthWriteState)
            enc.setRenderPipelineState(bodyPipeline)
            enc.setVertexBuffer(bodyVertexBuffer, offset: 0, index: 0)
            enc.setVertexBytes(&u, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.setFragmentBytes(&u, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.setFragmentTexture(dayTex, index: 0)
            enc.setFragmentTexture(nightTex, index: 1)
            enc.setFragmentTexture(terrainTex, index: 2)
            enc.setFragmentTexture(countryMaskTex, index: 3)
            enc.setFragmentTexture(timezoneMaskTex, index: 4)
            enc.setFragmentTexture(weatherPrecipTex, index: 5)
            enc.setFragmentTexture(weatherGridTex, index: 6)
            enc.drawIndexedPrimitives(type: .triangle, indexCount: bodyIndexCount, indexType: .uint32, indexBuffer: bodyIndexBuffer, indexBufferOffset: 0)

            // 3. Orbiting Moons / Natural Satellites (when viewing a host planet in 3D space)
            if overlays.moons && flatFade < 0.7 && activeBody.capabilities.contains(.moons) {
                let moons = SolarSystemCatalog.moons(of: activeBody.id)
                for moon in moons {
                    let pos = SphereMath.moonWorldPosition(moon, timeSec: elapsed)
                    var mu = u
                    mu.shaderStyle = SIMD4(shaderStyleIndex(for: moon), -1, 0, 1)
                    mu.accentTint = SIMD4(moon.accentTint.x, moon.accentTint.y, moon.accentTint.z, moon.visualScaleRelativeToParent)
                    mu.modelOffset = SIMD4(pos.x, pos.y, pos.z, 0.0)
                    mu.atmosphereColor = SIMD4(moon.atmosphereColor.x, moon.atmosphereColor.y, moon.atmosphereColor.z, moon.atmosphereIntensity)
                    mu.overlayFlags = SIMD4(0, 0, 0, 0)
                    let mTex = moon.dayTextureName.flatMap { texture(named: $0) } ?? whiteFallbackTex
                    enc.setVertexBytes(&mu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                    enc.setFragmentBytes(&mu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                    enc.setFragmentTexture(mTex, index: 0)
                    enc.drawIndexedPrimitives(type: .triangle, indexCount: bodyIndexCount, indexType: .uint32, indexBuffer: bodyIndexBuffer, indexBufferOffset: 0)
                }
            }

            // 4. Projected Vector Overlays (Borders, Time Zones, Flight Routes, Area Polygon)
            enc.setDepthStencilState(depthReadOnlyState)
            enc.setRenderPipelineState(projectedLinePipeline)
            enc.setVertexBytes(&u, length: MemoryLayout<GlobeUniforms>.stride, index: 1)

            if overlays.borders && activeBody.capabilities.contains(.borders) {
                var colorAlt = SIMD4<Float>(0.88, 0.94, 1.0, 0.0022)
                enc.setVertexBuffer(borderLineBuffer, offset: 0, index: 0)
                enc.setVertexBytes(&colorAlt, length: 16, index: 2)
                enc.drawPrimitives(type: .line, vertexStart: 0, vertexCount: borderVertexCount)
            }
            if overlays.timeZones && activeBody.capabilities.contains(.timeZones) {
                var tzU = u
                tzU.overlayFlags.y = 0.42
                var colorAlt = SIMD4<Float>(0.36, 0.86, 1.0, 0.0028)
                enc.setVertexBytes(&tzU, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                enc.setVertexBuffer(timezoneLineBuffer, offset: 0, index: 0)
                enc.setVertexBytes(&colorAlt, length: 16, index: 2)
                enc.drawPrimitives(type: .line, vertexStart: 0, vertexCount: timezoneVertexCount)
                enc.setVertexBytes(&u, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            }
            if let gBuf = routeGeodesicBuffer, routeGeodesicCount > 1 {
                var ru = u; ru.overlayFlags.y = 0.95
                var colorAlt = SIMD4<Float>(0.24, 0.92, 1.0, 0.012)
                enc.setVertexBytes(&ru, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                enc.setVertexBuffer(gBuf, offset: 0, index: 0)
                enc.setVertexBytes(&colorAlt, length: 16, index: 2)
                enc.drawPrimitives(type: .line, vertexStart: 0, vertexCount: routeGeodesicCount)
            }
            if let rBuf = routeRhumbBuffer, routeRhumbCount > 1 {
                var ru = u; ru.overlayFlags.y = 0.78
                var colorAlt = SIMD4<Float>(1.0, 0.72, 0.24, 0.009)
                enc.setVertexBytes(&ru, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                enc.setVertexBuffer(rBuf, offset: 0, index: 0)
                enc.setVertexBytes(&colorAlt, length: 16, index: 2)
                enc.drawPrimitives(type: .line, vertexStart: 0, vertexCount: routeRhumbCount)
            }
            if let aBuf = areaPolygonBuffer, areaPolygonCount > 1 {
                var au = u; au.overlayFlags.y = 0.92
                var colorAlt = SIMD4<Float>(0.36, 0.96, 0.68, 0.008)
                enc.setVertexBytes(&au, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                enc.setVertexBuffer(aBuf, offset: 0, index: 0)
                enc.setVertexBytes(&colorAlt, length: 16, index: 2)
                enc.drawPrimitives(type: .line, vertexStart: 0, vertexCount: areaPolygonCount)
            }

            // 5. 3D Orbits (NASA Missions, Moon Ellipses, SpaceX Elevated Launch Arcs)
            if flatFade < 0.85 {
                enc.setRenderPipelineState(worldLinePipeline)
                enc.setVertexBytes(&u, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                if let oBuf = orbitRingsBuffer, orbitRingsVertexCount > 0 {
                    enc.setVertexBuffer(oBuf, offset: 0, index: 0)
                    enc.drawPrimitives(type: .line, vertexStart: 0, vertexCount: orbitRingsVertexCount)
                }
                if overlays.spaceXEasterEgg, let sBuf = spaceXArcBuffer, spaceXArcVertexCount > 0 {
                    var sxU = u
                    sxU.shaderStyle.w = 2
                    enc.setVertexBytes(&sxU, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                    enc.setVertexBuffer(sBuf, offset: 0, index: 0)
                    enc.drawPrimitives(type: .line, vertexStart: 0, vertexCount: spaceXArcVertexCount)
                }
            }

            // 6. Planetary Rings (Saturn & Uranus)
            if activeBody.hasRings && flatFade < 0.9 {
                var ringU = u
                ringU.atmosphereColor = SIMD4(activeBody.ringTint.x, activeBody.ringTint.y, activeBody.ringTint.z, 1.0)
                enc.setRenderPipelineState(ringPipeline)
                enc.setVertexBuffer(ringVertexBuffer, offset: 0, index: 0)
                enc.setVertexBytes(&ringU, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                enc.setFragmentBytes(&ringU, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                enc.drawIndexedPrimitives(type: .triangle, indexCount: ringIndexCount, indexType: .uint32, indexBuffer: ringIndexBuffer, indexBufferOffset: 0)
            }

            // 7. Atmosphere Fresnel Halo / Solar Corona (additive glow)
            if flatFade < 0.95 && activeBody.atmosphereIntensity > 0.01 {
                enc.setRenderPipelineState(atmospherePipeline)
                enc.setVertexBuffer(bodyVertexBuffer, offset: 0, index: 0)
                enc.setVertexBytes(&u, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                enc.setFragmentBytes(&u, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                enc.drawIndexedPrimitives(type: .triangle, indexCount: bodyIndexCount, indexType: .uint32, indexBuffer: bodyIndexBuffer, indexBufferOffset: 0)
            }
        }

        enc.endEncoding()
        cmd.present(drawable)
        cmd.commit()

        // Emit projected 2D overlay markers cleanly every 2 frames when positions or contents change
        frameCounter += 1
        if frameCounter % 2 == 0, let cb = onMarkersUpdated {
            let markers = computeProjectedMarkers(viewSize: currentViewSize, timeSec: elapsed, flatFade: flatFade)
            if Self.markersDifferSignificantly(lastEmittedMarkers, markers) {
                lastEmittedMarkers = markers
                cb(markers)
            }
        }
    }

    // MARK: - Full Solar System Orrery Render Passes

    private func encodeSolarSystemPasses(enc: MTLRenderCommandEncoder, baseUniforms u: GlobeUniforms) {
        // 1. Sun + All 8 Planets (opaque depth-writing spheres with heliocentric lighting & axial spin)
        enc.setDepthStencilState(depthWriteState)
        enc.setRenderPipelineState(bodyPipeline)
        enc.setVertexBuffer(bodyVertexBuffer, offset: 0, index: 0)
        enc.setFragmentTexture(countryMaskTex, index: 3)
        enc.setFragmentTexture(timezoneMaskTex, index: 4)
        enc.setFragmentTexture(weatherPrecipTex, index: 5)
        enc.setFragmentTexture(weatherGridTex, index: 6)

        for spec in SolarSystemCatalog.orrerySpecs {
            let body = SolarSystemCatalog.body(id: spec.bodyID)
            let pos = SphereMath.solarSystemBodyPosition(spec, timeSec: solarSystemTime)
            let toSun = spec.orbitRadius > 0 ? simd_normalize(-pos) : SIMD3<Float>(0, 0, 1)
            let spinDeg = Float((solarSystemTime * Double(spec.spinSpeedDegPerSec)).truncatingRemainder(dividingBy: 360.0))

            var bu = u
            bu.solarDir = SIMD4(toSun.x, toSun.y, toSun.z, (!body.isStar && overlays.dayNight) ? 1.0 : 0.0)
            bu.atmosphereColor = SIMD4(body.atmosphereColor.x, body.atmosphereColor.y, body.atmosphereColor.z, body.atmosphereIntensity)
            bu.azimuthalOrigin = .zero
            bu.overlayFlags = SIMD4(0, 0, body.nightTextureName != nil ? 1.0 : 0.0, 0)
            bu.shaderStyle = SIMD4(shaderStyleIndex(for: body), -1, 0, 1)
            bu.accentTint = SIMD4(body.accentTint.x, body.accentTint.y, body.accentTint.z, spec.visualRadius)
            bu.modelOffset = SIMD4(pos.x, pos.y, pos.z, spinDeg)

            let dayTex = body.dayTextureName.flatMap { texture(named: $0) } ?? whiteFallbackTex
            let nightTex = body.nightTextureName.flatMap { texture(named: $0) } ?? whiteFallbackTex
            enc.setVertexBytes(&bu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.setFragmentBytes(&bu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.setFragmentTexture(dayTex, index: 0)
            enc.setFragmentTexture(nightTex, index: 1)
            enc.setFragmentTexture(dayTex, index: 2)
            enc.drawIndexedPrimitives(type: .triangle, indexCount: bodyIndexCount, indexType: .uint32, indexBuffer: bodyIndexBuffer, indexBufferOffset: 0)
        }

        // 2. 3D Planetary Orbit Paths
        enc.setDepthStencilState(depthReadOnlyState)
        if let oBuf = orbitRingsBuffer, orbitRingsVertexCount > 0 {
            var lineU = u
            enc.setRenderPipelineState(worldLinePipeline)
            enc.setVertexBytes(&lineU, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.setVertexBuffer(oBuf, offset: 0, index: 0)
            enc.drawPrimitives(type: .line, vertexStart: 0, vertexCount: orbitRingsVertexCount)
        }

        // 3. Planetary Rings (Saturn & Uranus) with real solar shadows
        enc.setRenderPipelineState(ringPipeline)
        enc.setVertexBuffer(ringVertexBuffer, offset: 0, index: 0)
        for spec in SolarSystemCatalog.orrerySpecs {
            let body = SolarSystemCatalog.body(id: spec.bodyID)
            guard body.hasRings else { continue }
            let pos = SphereMath.solarSystemBodyPosition(spec, timeSec: solarSystemTime)
            let toSun = simd_normalize(-pos)
            var ru = u
            ru.solarDir = SIMD4(toSun.x, toSun.y, toSun.z, overlays.dayNight ? 1.0 : 0.0)
            ru.atmosphereColor = SIMD4(body.ringTint.x, body.ringTint.y, body.ringTint.z, 1.0)
            ru.ringParams = SIMD4(body.ringInnerRadius, body.ringOuterRadius, 1.0, Float(body.axialTiltDeg * SphereMath.degToRad))
            ru.shaderStyle = SIMD4(0, -1, 0, 1)
            ru.accentTint = SIMD4(body.ringTint.x, body.ringTint.y, body.ringTint.z, spec.visualRadius)
            ru.modelOffset = SIMD4(pos.x, pos.y, pos.z, 0)
            enc.setVertexBytes(&ru, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.setFragmentBytes(&ru, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.drawIndexedPrimitives(type: .triangle, indexCount: ringIndexCount, indexType: .uint32, indexBuffer: ringIndexBuffer, indexBufferOffset: 0)
        }

        // 4. Solar Corona & Planetary Atmosphere Halos
        enc.setRenderPipelineState(atmospherePipeline)
        enc.setVertexBuffer(bodyVertexBuffer, offset: 0, index: 0)
        for spec in SolarSystemCatalog.orrerySpecs {
            let body = SolarSystemCatalog.body(id: spec.bodyID)
            guard body.atmosphereIntensity > 0.05 else { continue }
            let pos = SphereMath.solarSystemBodyPosition(spec, timeSec: solarSystemTime)
            let toSun = spec.orbitRadius > 0 ? simd_normalize(-pos) : SIMD3<Float>(0, 0, 1)
            var au = u
            au.solarDir = SIMD4(toSun.x, toSun.y, toSun.z, (!body.isStar && overlays.dayNight) ? 1.0 : 0.0)
            au.atmosphereColor = SIMD4(body.atmosphereColor.x, body.atmosphereColor.y, body.atmosphereColor.z, body.atmosphereIntensity)
            au.shaderStyle = SIMD4(shaderStyleIndex(for: body), -1, 0, 1)
            au.accentTint = SIMD4(body.accentTint.x, body.accentTint.y, body.accentTint.z, spec.visualRadius)
            au.modelOffset = SIMD4(pos.x, pos.y, pos.z, 0)
            enc.setVertexBytes(&au, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.setFragmentBytes(&au, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.drawIndexedPrimitives(type: .triangle, indexCount: bodyIndexCount, indexType: .uint32, indexBuffer: bodyIndexBuffer, indexBufferOffset: 0)
        }
    }

    // MARK: - Projected Floating Beacons

    private static func markersDifferSignificantly(_ a: [ProjectedMarker], _ b: [ProjectedMarker]) -> Bool {
        guard a.count == b.count else { return true }
        for (x, y) in zip(a, b) {
            if x.id != y.id || x.label != y.label || x.kind != y.kind { return true }
            if abs(x.screenPoint.x - y.screenPoint.x) > 0.25 || abs(x.screenPoint.y - y.screenPoint.y) > 0.25 { return true }
        }
        return false
    }

    private func computeProjectedMarkers(viewSize: CGSize, timeSec: Double, flatFade: Float) -> [ProjectedMarker] {
        var list: [ProjectedMarker] = []

        if isSolarSystemView {
            let sunRadius = SolarSystemCatalog.orrerySpecByID["sun"]?.visualRadius ?? 1.4
            for spec in SolarSystemCatalog.orrerySpecs {
                let pos = SphereMath.solarSystemBodyPosition(spec, timeSec: solarSystemTime)
                if spec.orbitRadius > 0 && SphereMath.isOccludedByUnitSphere(point: pos, from: lastEye, sphereRadius: sunRadius) {
                    continue
                }
                if let sp = projectToScreen(pos, viewSize: viewSize) {
                    let body = SolarSystemCatalog.body(id: spec.bodyID)
                    list.append(ProjectedMarker(id: "ss-\(body.id)", label: body.name, screenPoint: sp, kind: .solarBody(body)))
                }
            }
            if overlays.constellations {
                for c in repository.constellations where Self.majorConstellationIDs.contains(c.id) || c.id == selectedConstellationID {
                    let p = SphereMath.raDecToUnitXYZ(raDeg: Double(c.centroidRA), decDeg: Double(c.centroidDec)) * 44.0
                    if let sp = projectToScreen(p, viewSize: viewSize) {
                        list.append(ProjectedMarker(id: "con-\(c.id)", label: c.name.uppercased(), screenPoint: sp, kind: .constellation(c)))
                    }
                }
            }
            return list
        }

        let cameraDir = simd_normalize(lastEye)
        let spinRad = projection == .globe3D ? bodySpinRad : 0

        func surfaceWorldPoint(_ p: SIMD3<Float>) -> SIMD3<Float> {
            projection == .globe3D ? SphereMath.rotateY(p, radians: spinRad) : p
        }

        func isVisibleOnSphere(_ worldDir: SIMD3<Float>, strict: Float = 0.08) -> Bool {
            if projection != .globe3D { return true }
            return simd_dot(simd_normalize(worldDir), cameraDir) > strict
        }

        // Microstate dots on Earth
        if activeBody.isEarth && distance < 3.4 {
            for ms in repository.microstates {
                let p = surfaceWorldPoint(MapProjections.project3D(point: GeoPoint(lat: ms.centroidLat, lon: ms.centroidLon), projection: projection, azimuthalOrigin: azimuthalOrigin, altitudeOffset: 0.005))
                if projection == .globe3D && !isVisibleOnSphere(p, strict: 0.14) { continue }
                if let sp = projectToScreen(p, viewSize: viewSize) {
                    list.append(ProjectedMarker(id: "ms-\(ms.isoA3)", label: ms.name, screenPoint: sp, kind: .microstate(ms)))
                }
            }
        }

        // Wonders & Planetary Landmarks
        if overlays.wonders {
            for lm in LandmarkCatalog.landmarks(for: activeBody.id) {
                let p = surfaceWorldPoint(MapProjections.project3D(point: GeoPoint(lat: lm.lat, lon: lm.lon), projection: projection, azimuthalOrigin: azimuthalOrigin, altitudeOffset: 0.01))
                if projection == .globe3D && !isVisibleOnSphere(p, strict: 0.08) { continue }
                if let sp = projectToScreen(p, viewSize: viewSize) {
                    list.append(ProjectedMarker(id: "lm-\(lm.id)", label: lm.name, screenPoint: sp, kind: .landmark(lm)))
                }
            }
        }

        // Orbiting Moon label: hidden by default; shown only while hovering an unoccluded moon
        if overlays.moons && flatFade < 0.5 && activeBody.capabilities.contains(.moons),
           let hoveredMoonID,
           let moon = SolarSystemCatalog.moons(of: activeBody.id).first(where: { $0.id == hoveredMoonID }) {
            let mp = SphereMath.moonWorldPosition(moon, timeSec: timeSec)
            if !SphereMath.isOccludedByUnitSphere(point: mp, from: lastEye),
               let sp = projectToScreen(mp, viewSize: viewSize) {
                list.append(ProjectedMarker(id: "moon-\(moon.id)", label: moon.name, screenPoint: sp, kind: .moon(moon)))
            }
        }

        // Constellations (subtle labels in 3D space when toggled ON)
        if overlays.constellations && flatFade < 0.3 {
            for c in repository.constellations where Self.majorConstellationIDs.contains(c.id) || c.id == selectedConstellationID {
                let p = SphereMath.raDecToUnitXYZ(raDeg: Double(c.centroidRA), decDeg: Double(c.centroidDec)) * 44.0
                if let sp = projectToScreen(p, viewSize: viewSize) {
                    list.append(ProjectedMarker(id: "con-\(c.id)", label: c.name.uppercased(), screenPoint: sp, kind: .constellation(c)))
                }
            }
        }

        // Subtle SpaceX Hidden Pad Beacons (when zoomed in or easter egg unlocked)
        if overlays.spaceXEasterEgg || distance < 2.15 {
            for pad in SpaceXCatalog.hiddenPads where pad.bodyID == activeBody.id {
                let p = surfaceWorldPoint(MapProjections.project3D(point: pad.point, projection: projection, azimuthalOrigin: azimuthalOrigin, altitudeOffset: 0.015))
                if projection == .globe3D && !isVisibleOnSphere(p, strict: 0.1) { continue }
                if let sp = projectToScreen(p, viewSize: viewSize) {
                    list.append(ProjectedMarker(id: "sx-\(pad.missionID)-\(pad.name)", label: pad.name, screenPoint: sp, kind: .spaceXPad(missionID: pad.missionID)))
                }
            }
        }

        // Measurement waypoints
        for (idx, pt) in measureWaypoints.enumerated() {
            let p = surfaceWorldPoint(MapProjections.project3D(point: pt, projection: projection, azimuthalOrigin: azimuthalOrigin, altitudeOffset: 0.012))
            if projection == .globe3D && !isVisibleOnSphere(p, strict: 0.05) { continue }
            if let sp = projectToScreen(p, viewSize: viewSize) {
                list.append(ProjectedMarker(id: "mp-\(idx)", label: "\(idx + 1)", screenPoint: sp, kind: .measurePoint(index: idx)))
            }
        }
        return list
    }

    // MARK: - Dynamic GPU Buffer Builders

    private struct WorldLineVert {
        var pos: SIMD3<Float>   // offset 0 (SIMD3 stride = 16)
        var color: SIMD4<Float> // offset 16 (total stride = 32)
    }

    private func rebuildDynamicBuffers() {
        precondition(MemoryLayout<WorldLineVert>.stride == 32, "WorldLineVert stride must match worldLineVD (32)")
        precondition(MemoryLayout<WorldLineVert>.offset(of: \.color) == 16)
        // 1. Constellations
        if overlays.constellations {
            var verts: [WorldLineVert] = []
            for c in repository.constellations {
                let highlighted = (c.id == selectedConstellationID || c.id == hoveredConstellationID)
                let col = highlighted ? SIMD4<Float>(1.0, 0.85, 0.45, 0.92) : SIMD4<Float>(0.68, 0.82, 1.0, 0.17)
                let segs = c.segments
                var i = 0
                while i + 3 < segs.count {
                    let a = SphereMath.raDecToUnitXYZ(raDeg: Double(segs[i]), decDeg: Double(segs[i + 1])) * 44.0
                    let b = SphereMath.raDecToUnitXYZ(raDeg: Double(segs[i + 2]), decDeg: Double(segs[i + 3])) * 44.0
                    verts.append(WorldLineVert(pos: a, color: col))
                    verts.append(WorldLineVert(pos: b, color: col))
                    i += 4
                }
            }
            constellationVertexCount = verts.count
            constellationBuffer = verts.isEmpty ? nil : device.makeBuffer(bytes: verts, length: verts.count * MemoryLayout<WorldLineVert>.stride, options: .storageModeShared)
        }

        // 2. Orbit ellipses (planetary orbits in Solar System view, or moon orbits around host planet)
        var orbitVerts: [WorldLineVert] = []
        if isSolarSystemView {
            let steps = 128
            for spec in SolarSystemCatalog.orrerySpecs where spec.orbitRadius > 0 {
                let body = SolarSystemCatalog.body(id: spec.bodyID)
                let highlighted = (spec.bodyID == hoveredSolarBodyID || spec.bodyID == selectedSolarBodyID)
                let col = SIMD4<Float>(body.accentTint.x, body.accentTint.y, body.accentTint.z, highlighted ? 0.65 : 0.22)
                let inc = spec.inclinationDeg * Float(SphereMath.degToRad)
                for i in 0..<steps {
                    let a0 = Float(i) / Float(steps) * Float.pi * 2.0
                    let a1 = Float(i + 1) / Float(steps) * Float.pi * 2.0
                    let p0 = SIMD3(spec.orbitRadius * cos(a0), spec.orbitRadius * sin(a0) * sin(inc), spec.orbitRadius * sin(a0) * cos(inc))
                    let p1 = SIMD3(spec.orbitRadius * cos(a1), spec.orbitRadius * sin(a1) * sin(inc), spec.orbitRadius * sin(a1) * cos(inc))
                    orbitVerts.append(WorldLineVert(pos: p0, color: col))
                    orbitVerts.append(WorldLineVert(pos: p1, color: col))
                }
            }
        } else if overlays.moons && activeBody.capabilities.contains(.moons) {
            for moon in SolarSystemCatalog.moons(of: activeBody.id) {
                let col = SIMD4<Float>(moon.accentTint.x, moon.accentTint.y, moon.accentTint.z, 0.20)
                let steps = 72
                let inc = moon.visualOrbitInclinationDeg * Float(SphereMath.degToRad)
                for i in 0..<steps {
                    let a0 = Float(i) / Float(steps) * Float.pi * 2.0
                    let a1 = Float(i + 1) / Float(steps) * Float.pi * 2.0
                    let p0 = SIMD3(moon.visualOrbitRadius * cos(a0), moon.visualOrbitRadius * sin(a0) * sin(inc), moon.visualOrbitRadius * sin(a0) * cos(inc))
                    let p1 = SIMD3(moon.visualOrbitRadius * cos(a1), moon.visualOrbitRadius * sin(a1) * sin(inc), moon.visualOrbitRadius * sin(a1) * cos(inc))
                    orbitVerts.append(WorldLineVert(pos: p0, color: col))
                    orbitVerts.append(WorldLineVert(pos: p1, color: col))
                }
            }
        }
        orbitRingsVertexCount = orbitVerts.count
        orbitRingsBuffer = orbitVerts.isEmpty ? nil : device.makeBuffer(bytes: orbitVerts, length: orbitVerts.count * MemoryLayout<WorldLineVert>.stride, options: .storageModeShared)

        // 3. SpaceX 3D elevated launch & booster return arcs
        var sxVerts: [WorldLineVert] = []
        if overlays.spaceXEasterEgg {
            let missionList = SpaceXCatalog.missions.filter { $0.bodyID == activeBody.id }
            for m in missionList {
                let isActive = (m.id == activeSpaceXMission?.id)
                let orbCol = SIMD4<Float>(0.96, 0.98, 1.0, isActive ? 0.95 : 0.38)
                let retCol = SIMD4<Float>(1.0, 0.62, 0.25, isActive ? 0.95 : 0.35)
                let orbArc = SphereMath.elevatedArcPoints(from: m.launchCoord, to: m.orbitalTargetCoord, peakAltitudeRatio: m.isMarsEDL ? 0.36 : 0.24, steps: 64)
                for i in 0..<(orbArc.count - 1) {
                    sxVerts.append(WorldLineVert(pos: orbArc[i], color: orbCol))
                    sxVerts.append(WorldLineVert(pos: orbArc[i + 1], color: orbCol))
                }
                if !m.isMarsEDL {
                    let retArc = SphereMath.elevatedArcPoints(from: m.launchCoord, to: m.boosterLandCoord, peakAltitudeRatio: 0.14, steps: 40)
                    for i in 0..<(retArc.count - 1) {
                        sxVerts.append(WorldLineVert(pos: retArc[i], color: retCol))
                        sxVerts.append(WorldLineVert(pos: retArc[i + 1], color: retCol))
                    }
                }
            }
        }
        spaceXArcVertexCount = sxVerts.count
        spaceXArcBuffer = sxVerts.isEmpty ? nil : device.makeBuffer(bytes: sxVerts, length: sxVerts.count * MemoryLayout<WorldLineVert>.stride, options: .storageModeShared)
    }

    private func rebuildRouteBuffers() {
        guard let route = activeRoute else {
            routeGeodesicBuffer = nil; routeGeodesicCount = 0
            routeRhumbBuffer = nil; routeRhumbCount = 0
            return
        }
        var gCoords: [Float] = []
        for i in 0..<(route.geodesicPoints.count - 1) {
            let a = route.geodesicPoints[i], b = route.geodesicPoints[i + 1]
            if projection != .globe3D && abs(b.lon - a.lon) > 180 { continue }
            gCoords.append(Float(a.lat)); gCoords.append(Float(a.lon))
            gCoords.append(Float(b.lat)); gCoords.append(Float(b.lon))
        }
        routeGeodesicCount = gCoords.count / 2
        routeGeodesicBuffer = gCoords.isEmpty ? nil : device.makeBuffer(bytes: gCoords, length: gCoords.count * 4, options: .storageModeShared)

        var rCoords: [Float] = []
        for i in stride(from: 0, to: route.rhumbPoints.count - 1, by: 2) {
            let a = route.rhumbPoints[i], b = route.rhumbPoints[i + 1]
            if abs(b.lon - a.lon) > 180 { continue }
            rCoords.append(Float(a.lat)); rCoords.append(Float(a.lon))
            rCoords.append(Float(b.lat)); rCoords.append(Float(b.lon))
        }
        routeRhumbCount = rCoords.count / 2
        routeRhumbBuffer = rCoords.isEmpty ? nil : device.makeBuffer(bytes: rCoords, length: rCoords.count * 4, options: .storageModeShared)
    }

    private func rebuildAreaBuffer() {
        guard areaPoints.count >= 2 else {
            areaPolygonBuffer = nil; areaPolygonCount = 0
            return
        }
        var coords: [Float] = []
        let count = areaPoints.count
        let edges = count >= 3 ? count : count - 1
        for i in 0..<edges {
            let a = areaPoints[i], b = areaPoints[(i + 1) % count]
            if abs(b.lon - a.lon) > 180 { continue }
            coords.append(Float(a.lat)); coords.append(Float(a.lon))
            coords.append(Float(b.lat)); coords.append(Float(b.lon))
        }
        areaPolygonCount = coords.count / 2
        areaPolygonBuffer = coords.isEmpty ? nil : device.makeBuffer(bytes: coords, length: coords.count * 4, options: .storageModeShared)
    }

    private func shaderStyleIndex(for body: PlanetaryBody) -> Int32 {
        switch body.surfaceShaderStyle {
        case .textured: 0
        case .solarPlasma: 1
        case .proceduralIo: 2
        case .proceduralEuropa: 3
        case .proceduralGanymede: 4
        case .proceduralCallisto: 5
        case .proceduralTitan: 6
        case .proceduralEnceladus: 7
        case .proceduralRocky: 8
        }
    }

    // MARK: - Texture & Mesh Helpers

    private func texture(named name: String) -> MTLTexture? {
        if let cached = textureCache[name] { return cached }
        preloadTexture(named: name)
        return textureCache[name]
    }

    private func preloadTexture(named name: String) {
        guard textureCache[name] == nil,
              let url = repository.textureURL(named: name),
              let data = try? Data(contentsOf: url),
              let tex = Self.makeTexture(device: device, imageData: data) else { return }
        textureCache[name] = tex
    }

    private static func makeTexture(device: MTLDevice, imageData: Data) -> MTLTexture? {
        guard let src = CGImageSourceCreateWithData(imageData as CFData, nil),
              let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
        let w = img.width, h = img.height
        guard w > 0, h > 0, w <= 4096, h <= 2048 else { return nil }
        var rgba = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(
            data: &rgba, width: w, height: h,
            bitsPerComponent: 8, bytesPerRow: w * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
        return makeRGBA8Texture(device: device, bytes: rgba, width: w, height: h)
    }

    private static func makeRGBA8Texture(device: MTLDevice, bytes: [UInt8], width: Int, height: Int) -> MTLTexture {
        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: width, height: height, mipmapped: false)
        desc.usage = .shaderRead
        let tex = device.makeTexture(descriptor: desc)!
        bytes.withUnsafeBytes { ptr in
            tex.replace(region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0, withBytes: ptr.baseAddress!, bytesPerRow: width * 4)
        }
        return tex
    }

    private static func makeR8Texture(device: MTLDevice, bytes: [UInt8], width: Int, height: Int) -> MTLTexture {
        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r8Unorm, width: width, height: height, mipmapped: false)
        desc.usage = .shaderRead
        let tex = device.makeTexture(descriptor: desc)!
        bytes.withUnsafeBytes { ptr in
            tex.replace(region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0, withBytes: ptr.baseAddress!, bytesPerRow: width)
        }
        return tex
    }

    private static func makeSolidTexture(device: MTLDevice, r: UInt8, g: UInt8, b: UInt8, a: UInt8) -> MTLTexture {
        makeRGBA8Texture(device: device, bytes: [r, g, b, a], width: 1, height: 1)
    }

    private static func makeBodyGrid(device: MTLDevice, lonSegs: Int, latSegs: Int) -> (MTLBuffer, MTLBuffer, Int) {
        var verts: [Float] = []
        verts.reserveCapacity((latSegs + 1) * (lonSegs + 1) * 4)
        for iy in 0...latSegs {
            let v = Float(iy) / Float(latSegs)
            let latDeg = 90.0 - v * 180.0
            for ix in 0...lonSegs {
                let u = Float(ix) / Float(lonSegs)
                let lonDeg = -180.0 + u * 360.0
                verts.append(latDeg); verts.append(lonDeg)
                verts.append(u); verts.append(v)
            }
        }
        var indices: [UInt32] = []
        let rowStride = lonSegs + 1
        for iy in 0..<latSegs {
            for ix in 0..<lonSegs {
                let a = UInt32(iy * rowStride + ix)
                let b = a + 1
                let c = UInt32((iy + 1) * rowStride + ix)
                let d = c + 1
                indices.append(contentsOf: [a, c, b, b, c, d])
            }
        }
        let vb = device.makeBuffer(bytes: verts, length: verts.count * 4, options: .storageModeShared)!
        let ib = device.makeBuffer(bytes: indices, length: indices.count * 4, options: .storageModeShared)!
        return (vb, ib, indices.count)
    }

    private static func makeRingMesh(device: MTLDevice, segs: Int) -> (MTLBuffer, MTLBuffer, Int) {
        var verts: [Float] = []
        var indices: [UInt32] = []
        for i in 0...segs {
            let angle = Float(i) / Float(segs) * Float.pi * 2.0
            verts.append(angle); verts.append(0.0)
            verts.append(angle); verts.append(1.0)
        }
        for i in 0..<segs {
            let base = UInt32(i * 2)
            indices.append(contentsOf: [base, base + 1, base + 2, base + 2, base + 1, base + 3])
        }
        let vb = device.makeBuffer(bytes: verts, length: verts.count * 4, options: .storageModeShared)!
        let ib = device.makeBuffer(bytes: indices, length: indices.count * 4, options: .storageModeShared)!
        return (vb, ib, indices.count)
    }
}
