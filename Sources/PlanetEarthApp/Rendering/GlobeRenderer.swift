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
    var cutawayParams: SIMD4<Float> = .zero
}

struct InteriorUniforms {
    var layerColorOuterR: (SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>) = (.zero, .zero, .zero, .zero, .zero)
    var layerMeta: (SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>) = (.zero, .zero, .zero, .zero, .zero)
    var counts: SIMD4<Int32> = .zero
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
        case mission(SpaceMission)
        case solarBody(PlanetaryBody)
        case solarZone(SolarSystemZone)
        case halleyComet
        case transferProbe(day: Int)
        case hiddenSignal(id: String)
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
    private let cutawayFacePipeline: MTLRenderPipelineState
    private let solarZonePipeline: MTLRenderPipelineState
    private let beltPipeline: MTLRenderPipelineState
    private let cometTailPipeline: MTLRenderPipelineState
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
    private let cutawayFaceBuffer: MTLBuffer
    private let cutawayFaceVertexCount: Int
    private let asteroidBeltBuffer: MTLBuffer
    private let asteroidBeltCount: Int
    private let kuiperBeltBuffer: MTLBuffer
    private let kuiperBeltCount: Int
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
    private var missionOrbitsBuffer: MTLBuffer?
    private var missionOrbitsVertexCount: Int = 0
    private var extraOrbitsBuffer: MTLBuffer?
    private var extraOrbitsVertexCount: Int = 0
    private var spaceXArcBuffer: MTLBuffer?
    private var spaceXArcVertexCount: Int = 0
    private var frostLineBuffer: MTLBuffer?
    private var frostLineVertexCount: Int = 0
    private var marsTransferBuffers: [MTLBuffer?] = [nil, nil, nil]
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
    public var isAutoRotatePaused: Bool = true
    public var isUserDragging: Bool = false
    public var hoveredSolarBodyID: String?
    public var selectedSolarBodyID: String?
    public var selectedMissionID: String?
    public var highlightedInteriorLayerIndex: Int32 = -1
    public var plutoUnlocked: Bool = false
    public var halleyUnlocked: Bool = false
    public var activeSpaceXMission: SpaceXMission?
    public var activeRoute: RouteComparison? { didSet { rebuildRouteBuffers() } }
    public var areaPoints: [GeoPoint] = [] { didSet { rebuildAreaBuffer() } }
    public var measureWaypoints: [GeoPoint] = []

    // Mars Hohmann Transfer state
    private var marsLaunchEarthAngle: Float?
    private var marsLaunchStartTime: Double?
    private var marsTransferLockedProgress: Double?
    private var marsLaunchWasInWindow: Bool?
    private var marsTransferOutcome: String?
    private var marsLastHUDEmit: Double = -1
    private static let marsTransferDurationSec: Double = 12.802 // Exact synodic intercept from +44.3° at Mars speed 0.185 rad/s

    // Animation Clock & Callbacks
    private var startTime: CFTimeInterval = CACurrentMediaTime()
    private var lastFrameTime: CFTimeInterval = CACurrentMediaTime()
    private var currentViewSize: CGSize = CGSize(width: 1200, height: 800)
    private var lastViewProj: simd_float4x4 = matrix_identity_float4x4
    private var lastEye: SIMD3<Float> = SIMD3(0, 0, 3.15)
    private var lastElapsed: Double = 0
    private var solarSystemTime: Double = 0
    private var cutawayProgress: Float = 0.0
    private var bodySpinDeg: Float = 0
    private var bodySpinRad: Float { bodySpinDeg * Float(SphereMath.degToRad) }
    private var frameCounter: Int = 0
    public var onMarkersUpdated: (@MainActor ([ProjectedMarker]) -> Void)?
    public var onMarsTransferUpdated: (@MainActor (MarsTransferState) -> Void)?
    private var lastConstellationKey: ConstellationBufferKey?
    private var lastOrbitRingsKey: OrbitRingsBufferKey?
    private var lastExtraOrbitsKey: ExtraOrbitsBufferKey?
    private var lastMissionOrbitsKey: MissionOrbitsBufferKey?
    private var lastSpaceXArcKey: SpaceXArcBufferKey?
    private var lastEmittedMarkers: [ProjectedMarker] = []

    private struct ConstellationBufferKey: Equatable {
        let enabled: Bool
        let selectedID: String?
        let hoveredID: String?
    }
    private struct OrbitRingsBufferKey: Equatable {
        let isSolarSystemView: Bool
        let bodyID: String
        let moonsEnabled: Bool
        let hoveredSolarBodyID: String?
        let selectedSolarBodyID: String?
    }
    private struct ExtraOrbitsBufferKey: Equatable {
        let isSolarSystemView: Bool
        let plutoUnlocked: Bool
        let halleyUnlocked: Bool
        let plutoSelected: Bool
    }
    private struct MissionOrbitsBufferKey: Equatable {
        let isSolarSystemView: Bool
        let bodyID: String
        let missionsEnabled: Bool
        let plutoUnlocked: Bool
        let halleyUnlocked: Bool
        let selectedMissionID: String?
    }
    private struct SpaceXArcBufferKey: Equatable {
        let bodyID: String
        let enabled: Bool
        let activeMissionID: String?
    }

    private struct OrreryFrameSnapshot {
        let bodyPositions: [SIMD3<Float>]
        let plutoPos: SIMD3<Float>?
        let halleyPos: SIMD3<Float>?
        let halleyVel: SIMD3<Float>?
    }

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

        let cutawayVD = MTLVertexDescriptor()
        cutawayVD.attributes[0].format = .float3; cutawayVD.attributes[0].offset = 0;  cutawayVD.attributes[0].bufferIndex = 0
        cutawayVD.attributes[1].format = .float3; cutawayVD.attributes[1].offset = 16; cutawayVD.attributes[1].bufferIndex = 0
        cutawayVD.attributes[2].format = .float;  cutawayVD.attributes[2].offset = 32; cutawayVD.attributes[2].bufferIndex = 0
        cutawayVD.layouts[0].stride = 48

        let beltVD = MTLVertexDescriptor()
        beltVD.attributes[0].format = .float4; beltVD.attributes[0].offset = 0;  beltVD.attributes[0].bufferIndex = 0
        beltVD.attributes[1].format = .float4; beltVD.attributes[1].offset = 16; beltVD.attributes[1].bufferIndex = 0
        beltVD.layouts[0].stride = 32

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
        self.cutawayFacePipeline = try makePipeline(vert: "cutawayFaceVertex", frag: "cutawayFaceFragment", vd: cutawayVD)
        self.solarZonePipeline = try makePipeline(vert: "solarZoneVertex", frag: "solarZoneFragment", vd: ringVD, alphaBlend: true)
        self.beltPipeline = try makePipeline(vert: "beltVertex", frag: "beltFragment", vd: beltVD, alphaBlend: true)
        self.cometTailPipeline = try makePipeline(vert: "cometTailVertex", frag: "cometTailFragment", vd: worldLineVD, additive: true)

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

        // Build planetary interior cutaway planes (3 quarter-discs, 36 radial wedges each)
        let (cVB, cCount) = Self.makeCutawayFaceBuffer(device: dev, segs: 36)
        self.cutawayFaceBuffer = cVB
        self.cutawayFaceVertexCount = cCount

        // Build deterministic GPU-animated Asteroid Belt & Kuiper Belt particle buffers
        let (aVB, aCount) = Self.makeBeltBuffer(
            device: dev, count: 1_400, innerR: 6.05, outerR: 6.95, ySpread: 0.24,
            speedMin: 0.08, speedMax: 0.145, seed: 0xA57E_101D,
            colorA: SIMD3(0.68, 0.62, 0.54), colorB: SIMD3(0.84, 0.78, 0.68),
            sizeMin: 1.8, sizeMax: 3.4
        )
        self.asteroidBeltBuffer = aVB
        self.asteroidBeltCount = aCount

        let (kVB, kCount) = Self.makeBeltBuffer(
            device: dev, count: 2_000, innerR: 15.8, outerR: 20.8, ySpread: 0.85,
            speedMin: 0.015, speedMax: 0.032, seed: 0x4B55_4950,
            colorA: SIMD3(0.46, 0.66, 0.94), colorB: SIMD3(0.76, 0.88, 1.0),
            sizeMin: 1.5, sizeMax: 3.0
        )
        self.kuiperBeltBuffer = kVB
        self.kuiperBeltCount = kCount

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
        let maxD: Float = isSolarSystemView ? 48.0 : 6.2
        distance = max(minD, min(maxD, distance * factor))
    }

    public func frameInteriorCutaway() {
        guard !isSolarSystemView, projection == .globe3D else { return }
        targetYaw = Float(Double.pi * 0.25) + bodySpinRad
        targetPitch = 0.44
        targetDistance = max(2.25, min(distance, activeBody.hasRings ? 3.85 : 3.05))
    }

    public func snapToMarsOptimalWindow() {
        resetMarsTransferProbe()
        solarSystemTime = SphereMath.nextMarsOptimalWindowTime(from: solarSystemTime)
        marsLastHUDEmit = -1
        emitMarsTransferState()
    }

    public func launchMarsTransferProbe() {
        guard let earth = SolarSystemCatalog.orrerySpecByID["earth"] else { return }
        let phase = SphereMath.marsPhaseAngleDeg(timeSec: solarSystemTime)
        let inWindow = abs(phase - MarsTransferState.optimalPhaseDeg) <= MarsTransferState.windowToleranceDeg
        marsLaunchEarthAngle = earth.initialPhaseRad + Float(solarSystemTime) * earth.angularSpeed
        marsLaunchStartTime = solarSystemTime
        marsTransferLockedProgress = nil
        marsLaunchWasInWindow = inWindow
        marsTransferOutcome = nil
        isSolarSystemPaused = false
        marsLastHUDEmit = -1
        emitMarsTransferState()
    }

    public func resetMarsTransferProbe() {
        marsLaunchEarthAngle = nil
        marsLaunchStartTime = nil
        marsTransferLockedProgress = nil
        marsLaunchWasInWindow = nil
        marsTransferOutcome = nil
        marsLastHUDEmit = -1
        emitMarsTransferState()
    }

    public func jumpHalleyToPerihelion() {
        let h = SolarSystemPhenomenaCatalog.halleyOrbit
        let m = 0.08 // Just past perihelion so tail streams dramatically
        let targetAngleDiff = m - Double(h.initialMeanAnomalyRad)
        let tOffset = targetAngleDiff / Double(h.angularSpeed)
        solarSystemTime = tOffset >= 0 ? tOffset : (tOffset + (2.0 * .pi) / Double(h.angularSpeed))
        focusOrreryPoint(SphereMath.eccentricOrbitPosition(h, timeSec: solarSystemTime), distance: 12.5)
    }

    public func focusPlutoInOrrery() {
        let p = SphereMath.eccentricOrbitPosition(SolarSystemPhenomenaCatalog.plutoOrbit, timeSec: solarSystemTime)
        focusOrreryPoint(p, distance: 32.0)
    }

    private func focusOrreryPoint(_ worldPoint: SIMD3<Float>, distance targetDist: Float) {
        let dir = simd_length(worldPoint) > 1e-4 ? simd_normalize(worldPoint) : SIMD3<Float>(0, 0, 1)
        targetYaw = atan2(dir.x, dir.z)
        targetPitch = max(0.32, min(0.85, asin(max(-0.9, min(0.9, dir.y))) + 0.34))
        targetDistance = targetDist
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
        if plutoUnlocked {
            let pPos = SphereMath.eccentricOrbitPosition(SolarSystemPhenomenaCatalog.plutoOrbit, timeSec: solarSystemTime)
            if let t = SphereMath.raySphereDistance(rayOrigin: ray.origin, rayDirection: ray.dir, center: pPos, radius: 0.56),
               t < bestDist {
                bestDist = t
                bestBody = SolarSystemCatalog.pluto
            }
        }
        return bestBody
    }

    public func isHalleyCometAtViewPoint(_ pt: CGPoint, viewSize: CGSize) -> Bool {
        guard isSolarSystemView, halleyUnlocked else { return false }
        let ray = rayFromViewPoint(pt, viewSize: viewSize)
        let pos = SphereMath.eccentricOrbitPosition(SolarSystemPhenomenaCatalog.halleyOrbit, timeSec: solarSystemTime)
        return SphereMath.raySphereDistance(rayOrigin: ray.origin, rayDirection: ray.dir, center: pos, radius: 0.65) != nil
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
            if !isSolarSystemView && cutawayProgress > 0.005 {
                let eased = cutawayProgress * cutawayProgress * (3.0 - 2.0 * cutawayProgress)
                let cutAngle = eased * (Float.pi * 0.5)
                if localHit.y > 0.0 && localHit.z > -0.001 && localHit.x > -0.001 {
                    let phi = atan2(max(0.0, localHit.x), max(0.0, localHit.z))
                    if phi < cutAngle { return nil }
                }
            }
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
        guard abs(ndc.x) <= 1.08, abs(ndc.y) <= 1.08, ndc.z >= 0.0, ndc.z <= 1.0 else { return nil }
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

        // Smooth cutaway open/close animation
        let cutawayTarget: Float = (!isSolarSystemView && projection == .globe3D && overlays.interiorCutaway) ? 1.0 : 0.0
        if abs(cutawayTarget - cutawayProgress) > 0.001 {
            let step = dt / 0.38
            cutawayProgress = cutawayTarget > cutawayProgress ? min(cutawayTarget, cutawayProgress + step) : max(cutawayTarget, cutawayProgress - step)
        } else {
            cutawayProgress = cutawayTarget
        }
        let easedCutaway = cutawayProgress * cutawayProgress * (3.0 - 2.0 * cutawayProgress)

        // Update Mars Hohmann transfer progress & throttled HUD telemetry
        if isSolarSystemView && overlays.marsLaunchWindow {
            if let startT = marsLaunchStartTime, marsTransferLockedProgress == nil {
                let p = (solarSystemTime - startT) / Self.marsTransferDurationSec
                if p >= 1.0 {
                    marsTransferLockedProgress = 1.0
                    let marsPos = SphereMath.solarSystemBodyPosition(SolarSystemCatalog.orrerySpecByID["mars"]!, timeSec: solarSystemTime)
                    let probePos = SphereMath.hohmannTransferPosition(
                        launchEarthAngle: marsLaunchEarthAngle ?? 0,
                        r1: SolarSystemCatalog.orrerySpecByID["earth"]!.orbitRadius,
                        r2: SolarSystemCatalog.orrerySpecByID["mars"]!.orbitRadius,
                        fraction: 1.0
                    )
                    let missDist = simd_distance(marsPos, probePos)
                    marsTransferOutcome = missDist < 1.35 ? "Mars Intercept Achieved!" : String(format: "Missed Mars (%.1f u off) — Align 44°!", missDist)
                    marsLastHUDEmit = -1
                }
            }
            if elapsed - marsLastHUDEmit >= 0.12 {
                emitMarsTransferState()
            }
        }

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
        let bodyLayers = activeBody.interiorLayers
        let innerCoreR = bodyLayers.first?.outerRadiusFraction ?? 0.25
        u.cutawayParams = SIMD4(easedCutaway, Float(highlightedInteriorLayerIndex), Float(bodyLayers.count), innerCoreR)

        // Rebuild only the specific dynamic GPU buffers whose inputs actually changed
        rebuildDynamicBuffers()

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

        let orrerySnapshot: OrreryFrameSnapshot?
        if isSolarSystemView {
            let snap = computeOrreryFrameSnapshot()
            orrerySnapshot = snap
            encodeSolarSystemPasses(enc: enc, baseUniforms: u, snapshot: snap)
        } else {
            orrerySnapshot = nil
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

            // 2b. Animated 3D Planetary Interior Cutaway Faces & Protruding Inner Core
            if easedCutaway > 0.005 && flatFade < 0.05 {
                var iu = buildInteriorUniforms(for: bodyLayers, isStar: activeBody.isStar, highlightedIndex: highlightedInteriorLayerIndex)
                enc.setRenderPipelineState(cutawayFacePipeline)
                enc.setVertexBuffer(cutawayFaceBuffer, offset: 0, index: 0)
                enc.setVertexBytes(&u, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                enc.setFragmentBytes(&u, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                enc.setFragmentBytes(&iu, length: MemoryLayout<InteriorUniforms>.stride, index: 3)
                enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: cutawayFaceVertexCount)

                // Solid protruding inner core sphere nestled cleanly inside cutaway walls
                if let coreLayer = bodyLayers.first {
                    let isCoreHot = (highlightedInteriorLayerIndex == 0)
                    let coreBoost: Float = isCoreHot ? 1.35 : (highlightedInteriorLayerIndex >= 0 ? 0.58 : 1.0)
                    var cu = u
                    cu.shaderStyle = SIMD4(8, -1, 0, 1) // proceduralRocky tinted cleanly by core albedo
                    cu.accentTint = SIMD4(
                        min(1.0, coreLayer.color.x * coreBoost),
                        min(1.0, coreLayer.color.y * coreBoost),
                        min(1.0, coreLayer.color.z * coreBoost),
                        coreLayer.outerRadiusFraction
                    )
                    cu.solarDir.w = activeBody.isStar ? 0.0 : 0.45
                    cu.overlayFlags = .zero
                    cu.cutawayParams = .zero
                    cu.atmosphereColor = SIMD4(coreLayer.color.x, coreLayer.color.y, coreLayer.color.z, coreLayer.emissive)
                    cu.modelOffset = SIMD4(0, 0, 0, bodySpinDeg)
                    enc.setRenderPipelineState(bodyPipeline)
                    enc.setVertexBuffer(bodyVertexBuffer, offset: 0, index: 0)
                    enc.setVertexBytes(&cu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                    enc.setFragmentBytes(&cu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                    enc.drawIndexedPrimitives(type: .triangle, indexCount: bodyIndexCount, indexType: .uint32, indexBuffer: bodyIndexBuffer, indexBufferOffset: 0)
                }
            }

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

            // 5. 3D Orbits (Moon Ellipses, SpaceX Elevated Launch Arcs)
            if flatFade < 0.85 {
                enc.setRenderPipelineState(worldLinePipeline)
                enc.setVertexBytes(&u, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                if let oBuf = orbitRingsBuffer, orbitRingsVertexCount > 0 {
                    enc.setVertexBuffer(oBuf, offset: 0, index: 0)
                    enc.drawPrimitives(type: .line, vertexStart: 0, vertexCount: orbitRingsVertexCount)
                }
                if overlays.missions, let mBuf = missionOrbitsBuffer, missionOrbitsVertexCount > 0 {
                    enc.setVertexBuffer(mBuf, offset: 0, index: 0)
                    enc.drawPrimitives(type: .line, vertexStart: 0, vertexCount: missionOrbitsVertexCount)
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
            let markers = computeProjectedMarkers(
                viewSize: currentViewSize,
                timeSec: elapsed,
                flatFade: flatFade,
                solarDir: solarDir,
                orrerySnapshot: orrerySnapshot
            )
            if Self.markersDifferSignificantly(lastEmittedMarkers, markers) {
                lastEmittedMarkers = markers
                cb(markers)
            }
        }
    }

    // MARK: - Full Solar System Orrery Render Passes

    private func computeOrreryFrameSnapshot() -> OrreryFrameSnapshot {
        let positions = SolarSystemCatalog.orrerySpecs.map {
            SphereMath.solarSystemBodyPosition($0, timeSec: solarSystemTime)
        }
        let needPluto = plutoUnlocked || overlays.solarZones || distance > 29.0
        let plutoPos = needPluto ? SphereMath.eccentricOrbitPosition(SolarSystemPhenomenaCatalog.plutoOrbit, timeSec: solarSystemTime) : nil
        let needHalley = halleyUnlocked || distance > 29.0
        let halleyPos = needHalley ? SphereMath.eccentricOrbitPosition(SolarSystemPhenomenaCatalog.halleyOrbit, timeSec: solarSystemTime) : nil
        let halleyVel = halleyUnlocked ? SphereMath.eccentricOrbitVelocityDir(SolarSystemPhenomenaCatalog.halleyOrbit, timeSec: solarSystemTime) : nil
        return OrreryFrameSnapshot(bodyPositions: positions, plutoPos: plutoPos, halleyPos: halleyPos, halleyVel: halleyVel)
    }

    private func encodeSolarSystemPasses(enc: MTLRenderCommandEncoder, baseUniforms u: GlobeUniforms, snapshot: OrreryFrameSnapshot) {
        var lineBaseU = u
        // 1. Sun + All 8 Planets (opaque depth-writing spheres with heliocentric lighting & axial spin)
        enc.setDepthStencilState(depthWriteState)
        enc.setRenderPipelineState(bodyPipeline)
        enc.setVertexBuffer(bodyVertexBuffer, offset: 0, index: 0)
        enc.setFragmentTexture(countryMaskTex, index: 3)
        enc.setFragmentTexture(timezoneMaskTex, index: 4)
        enc.setFragmentTexture(weatherPrecipTex, index: 5)
        enc.setFragmentTexture(weatherGridTex, index: 6)

        for (idx, spec) in SolarSystemCatalog.orrerySpecs.enumerated() {
            let body = SolarSystemCatalog.body(id: spec.bodyID)
            let pos = snapshot.bodyPositions[idx]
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

        // 2. 3D Planetary Orbit Paths + Unlocked Eccentric Orbits (Pluto / Halley) + Voyager Vectors
        enc.setDepthStencilState(depthReadOnlyState)
        let hasOrbitLines = (orbitRingsBuffer != nil && orbitRingsVertexCount > 0)
            || (extraOrbitsBuffer != nil && extraOrbitsVertexCount > 0)
            || (overlays.missions && missionOrbitsBuffer != nil && missionOrbitsVertexCount > 0)
        if hasOrbitLines {
            enc.setRenderPipelineState(worldLinePipeline)
            enc.setVertexBytes(&lineBaseU, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            if let oBuf = orbitRingsBuffer, orbitRingsVertexCount > 0 {
                enc.setVertexBuffer(oBuf, offset: 0, index: 0)
                enc.drawPrimitives(type: .line, vertexStart: 0, vertexCount: orbitRingsVertexCount)
            }
            if let eBuf = extraOrbitsBuffer, extraOrbitsVertexCount > 0 {
                enc.setVertexBuffer(eBuf, offset: 0, index: 0)
                enc.drawPrimitives(type: .line, vertexStart: 0, vertexCount: extraOrbitsVertexCount)
            }
            if overlays.missions, let mBuf = missionOrbitsBuffer, missionOrbitsVertexCount > 0 {
                enc.setVertexBuffer(mBuf, offset: 0, index: 0)
                enc.drawPrimitives(type: .line, vertexStart: 0, vertexCount: missionOrbitsVertexCount)
            }
        }

        // 2b. Unlocked Dwarf Planet Pluto (+ Charon) & Halley's Comet Nucleus
        if plutoUnlocked, let pPos = snapshot.plutoPos {
            let pToSun = simd_normalize(-pPos)
            let pBody = SolarSystemCatalog.pluto
            var pu = u
            pu.solarDir = SIMD4(pToSun.x, pToSun.y, pToSun.z, overlays.dayNight ? 1.0 : 0.0)
            pu.atmosphereColor = SIMD4(pBody.atmosphereColor.x, pBody.atmosphereColor.y, pBody.atmosphereColor.z, pBody.atmosphereIntensity)
            pu.overlayFlags = .zero
            pu.cutawayParams = .zero
            pu.shaderStyle = SIMD4(shaderStyleIndex(for: pBody), -1, 0, 1)
            pu.accentTint = SIMD4(pBody.accentTint.x, pBody.accentTint.y, pBody.accentTint.z, 0.22)
            pu.modelOffset = SIMD4(pPos.x, pPos.y, pPos.z, Float(solarSystemTime * 14.0))
            enc.setDepthStencilState(depthWriteState)
            enc.setRenderPipelineState(bodyPipeline)
            enc.setVertexBuffer(bodyVertexBuffer, offset: 0, index: 0)
            enc.setVertexBytes(&pu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.setFragmentBytes(&pu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.drawIndexedPrimitives(type: .triangle, indexCount: bodyIndexCount, indexType: .uint32, indexBuffer: bodyIndexBuffer, indexBufferOffset: 0)

            // Charon binary companion orbiting Pluto
            let cOffset = SIMD3<Float>(cos(Float(solarSystemTime) * 0.9) * 0.56, sin(Float(solarSystemTime) * 0.9) * 0.08, sin(Float(solarSystemTime) * 0.9) * 0.56)
            var cu = pu
            cu.shaderStyle = SIMD4(8, -1, 0, 1)
            cu.accentTint = SIMD4(0.68, 0.65, 0.63, 0.11)
            cu.modelOffset = SIMD4(pPos.x + cOffset.x, pPos.y + cOffset.y, pPos.z + cOffset.z, 0)
            enc.setVertexBytes(&cu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.setFragmentBytes(&cu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.drawIndexedPrimitives(type: .triangle, indexCount: bodyIndexCount, indexType: .uint32, indexBuffer: bodyIndexBuffer, indexBufferOffset: 0)
            enc.setDepthStencilState(depthReadOnlyState)
        }

        if halleyUnlocked, let hPos = snapshot.halleyPos, let hVel = snapshot.halleyVel {
            let hToSun = simd_normalize(-hPos)
            var hu = u
            hu.solarDir = SIMD4(hToSun.x, hToSun.y, hToSun.z, 0.0)
            hu.overlayFlags = .zero
            hu.cutawayParams = .zero
            hu.shaderStyle = SIMD4(8, -1, 0, 1)
            hu.accentTint = SIMD4(0.84, 0.93, 1.0, 0.14)
            hu.modelOffset = SIMD4(hPos.x, hPos.y, hPos.z, 0)
            enc.setDepthStencilState(depthWriteState)
            enc.setRenderPipelineState(bodyPipeline)
            enc.setVertexBuffer(bodyVertexBuffer, offset: 0, index: 0)
            enc.setVertexBytes(&hu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.setFragmentBytes(&hu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.drawIndexedPrimitives(type: .triangle, indexCount: bodyIndexCount, indexType: .uint32, indexBuffer: bodyIndexBuffer, indexBufferOffset: 0)

            // Dynamic anti-solar blue ion tail + curved golden dust tail (72 verts = 2304 B < 4 KB inline limit)
            enc.setDepthStencilState(depthReadOnlyState)
            let tailVerts = Self.makeHalleyTailVertices(cometPos: hPos, velocityDir: hVel)
            if !tailVerts.isEmpty {
                let needed = tailVerts.count * MemoryLayout<WorldLineVert>.stride
                enc.setRenderPipelineState(cometTailPipeline)
                enc.setVertexBytes(&lineBaseU, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                tailVerts.withUnsafeBytes { raw in
                    if let base = raw.baseAddress {
                        enc.setVertexBytes(base, length: needed, index: 0)
                    }
                }
                enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: tailVerts.count)
            }
        }

        // 2c. Scientific Zones (Habitable Zone, Frost Line) & GPU-Animated Asteroid/Kuiper Belts
        if overlays.solarZones {
            if let hz = SolarSystemPhenomenaCatalog.zone(id: "habitable-zone") {
                var zu = u
                zu.ringParams = SIMD4(hz.innerRadius, hz.outerRadius, 1.0, 0.0)
                zu.atmosphereColor = SIMD4(hz.accentColor.x, hz.accentColor.y, hz.accentColor.z, 0.17)
                enc.setRenderPipelineState(solarZonePipeline)
                enc.setVertexBuffer(ringVertexBuffer, offset: 0, index: 0)
                enc.setVertexBytes(&zu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                enc.setFragmentBytes(&zu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                enc.drawIndexedPrimitives(type: .triangle, indexCount: ringIndexCount, indexType: .uint32, indexBuffer: ringIndexBuffer, indexBufferOffset: 0)
            }

            if let fl = SolarSystemPhenomenaCatalog.zone(id: "frost-line") {
                if frostLineBuffer == nil {
                    var frostVerts: [WorldLineVert] = []
                    let steps = 128
                    let col = SIMD4<Float>(fl.accentColor.x, fl.accentColor.y, fl.accentColor.z, 0.68)
                    for i in stride(from: 0, to: steps, by: 2) {
                        let a0 = Float(i) / Float(steps) * Float.pi * 2.0
                        let a1 = Float(i + 1) / Float(steps) * Float.pi * 2.0
                        frostVerts.append(WorldLineVert(pos: SIMD3(cos(a0) * fl.innerRadius, 0.01, sin(a0) * fl.innerRadius), color: col))
                        frostVerts.append(WorldLineVert(pos: SIMD3(cos(a1) * fl.innerRadius, 0.01, sin(a1) * fl.innerRadius), color: col))
                    }
                    frostLineVertexCount = frostVerts.count
                    frostLineBuffer = device.makeBuffer(bytes: frostVerts, length: frostVerts.count * MemoryLayout<WorldLineVert>.stride, options: .storageModeShared)
                }
                if let fBuf = frostLineBuffer, frostLineVertexCount > 0 {
                    enc.setRenderPipelineState(worldLinePipeline)
                    enc.setVertexBytes(&lineBaseU, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                    enc.setVertexBuffer(fBuf, offset: 0, index: 0)
                    enc.drawPrimitives(type: .line, vertexStart: 0, vertexCount: frostLineVertexCount)
                }
            }

            var bu = u
            bu.modelOffset.w = Float(solarSystemTime)
            enc.setRenderPipelineState(beltPipeline)
            enc.setVertexBytes(&bu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.setVertexBuffer(asteroidBeltBuffer, offset: 0, index: 0)
            enc.drawPrimitives(type: .point, vertexStart: 0, vertexCount: asteroidBeltCount)
            enc.setVertexBuffer(kuiperBeltBuffer, offset: 0, index: 0)
            enc.drawPrimitives(type: .point, vertexStart: 0, vertexCount: kuiperBeltCount)
        }

        // 2d. Interactive Mars Hohmann Transfer Arc & Phase Wedge (triple-buffered to avoid CPU/GPU race)
        if overlays.marsLaunchWindow {
            let marsVerts = makeMarsTransferLineVertices()
            if !marsVerts.isEmpty {
                let needed = marsVerts.count * MemoryLayout<WorldLineVert>.stride
                let slot = frameCounter % marsTransferBuffers.count
                if marsTransferBuffers[slot] == nil || marsTransferBuffers[slot]!.length < needed {
                    marsTransferBuffers[slot] = device.makeBuffer(length: max(needed, 8192), options: .storageModeShared)
                }
                if let mBuf = marsTransferBuffers[slot] {
                    _ = marsVerts.withUnsafeBytes { raw in
                        memcpy(mBuf.contents(), raw.baseAddress!, raw.count)
                    }
                    enc.setRenderPipelineState(worldLinePipeline)
                    enc.setVertexBytes(&lineBaseU, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                    enc.setVertexBuffer(mBuf, offset: 0, index: 0)
                    enc.drawPrimitives(type: .line, vertexStart: 0, vertexCount: marsVerts.count)
                }
            }
        }

        // 3. Planetary Rings (Saturn & Uranus) with real solar shadows
        enc.setRenderPipelineState(ringPipeline)
        enc.setVertexBuffer(ringVertexBuffer, offset: 0, index: 0)
        for (idx, spec) in SolarSystemCatalog.orrerySpecs.enumerated() {
            let body = SolarSystemCatalog.body(id: spec.bodyID)
            guard body.hasRings else { continue }
            let pos = snapshot.bodyPositions[idx]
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
        for (idx, spec) in SolarSystemCatalog.orrerySpecs.enumerated() {
            let body = SolarSystemCatalog.body(id: spec.bodyID)
            guard body.atmosphereIntensity > 0.05 else { continue }
            let pos = snapshot.bodyPositions[idx]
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
        if halleyUnlocked, let hPos = snapshot.halleyPos {
            let r = max(2.2, simd_length(hPos))
            let intensity = min(1.45, max(0.35, 3.6 / r))
            var hu = u
            hu.solarDir = SIMD4(0, 0, 1, 0)
            hu.atmosphereColor = SIMD4(0.45, 0.84, 1.0, intensity)
            hu.shaderStyle = SIMD4(1, -1, 0, 1) // Soft omnidirectional coma glow
            hu.accentTint = SIMD4(0.55, 0.88, 1.0, 0.28 + 0.14 * intensity)
            hu.modelOffset = SIMD4(hPos.x, hPos.y, hPos.z, 0)
            enc.setVertexBytes(&hu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.setFragmentBytes(&hu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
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

    private func computeProjectedMarkers(
        viewSize: CGSize,
        timeSec: Double,
        flatFade: Float,
        solarDir: SIMD3<Float>,
        orrerySnapshot: OrreryFrameSnapshot?
    ) -> [ProjectedMarker] {
        var list: [ProjectedMarker] = []

        if isSolarSystemView {
            let sunRadius = SolarSystemCatalog.orrerySpecByID["sun"]?.visualRadius ?? 1.4
            let snap = orrerySnapshot ?? computeOrreryFrameSnapshot()
            for (idx, spec) in SolarSystemCatalog.orrerySpecs.enumerated() {
                let pos = snap.bodyPositions[idx]
                if spec.orbitRadius > 0 && SphereMath.isOccludedByUnitSphere(point: pos, from: lastEye, sphereRadius: sunRadius) {
                    continue
                }
                if let sp = projectToScreen(pos, viewSize: viewSize) {
                    let body = SolarSystemCatalog.body(id: spec.bodyID)
                    list.append(ProjectedMarker(id: "ss-\(body.id)", label: body.name, screenPoint: sp, kind: .solarBody(body)))
                }
            }
            if plutoUnlocked, let pPos = snap.plutoPos {
                if let sp = projectToScreen(pPos, viewSize: viewSize) {
                    list.append(ProjectedMarker(id: "ss-pluto", label: "Pluto", screenPoint: sp, kind: .solarBody(SolarSystemCatalog.pluto)))
                }
            } else if (overlays.solarZones || distance > 29.0), let pPos = snap.plutoPos {
                if let sp = projectToScreen(pPos, viewSize: viewSize) {
                    list.append(ProjectedMarker(id: "hidden-pluto", label: "???", screenPoint: sp, kind: .hiddenSignal(id: "pluto")))
                }
            }
            if halleyUnlocked, let hPos = snap.halleyPos {
                if let sp = projectToScreen(hPos, viewSize: viewSize) {
                    list.append(ProjectedMarker(id: "ss-halley", label: "1P/Halley", screenPoint: sp, kind: .halleyComet))
                }
            } else if distance > 29.0, let hPos = snap.halleyPos {
                if let sp = projectToScreen(hPos, viewSize: viewSize) {
                    list.append(ProjectedMarker(id: "hidden-halley", label: "???", screenPoint: sp, kind: .hiddenSignal(id: "halley")))
                }
            }
            if overlays.solarZones {
                for zone in SolarSystemPhenomenaCatalog.zones {
                    let r = (zone.innerRadius + zone.outerRadius) * 0.5
                    let zp = SIMD3<Float>(cos(zone.labelAngleRad) * r, 0.25, sin(zone.labelAngleRad) * r)
                    if let sp = projectToScreen(zp, viewSize: viewSize) {
                        list.append(ProjectedMarker(id: "zone-\(zone.id)", label: zone.name, screenPoint: sp, kind: .solarZone(zone)))
                    }
                }
            }
            if overlays.missions {
                let earthIdx = SolarSystemCatalog.orrerySpecs.firstIndex { $0.bodyID == "earth" }
                for mission in SpaceMissionCatalog.visibleMissions(plutoUnlocked: plutoUnlocked, halleyUnlocked: halleyUnlocked) where mission.showInOrrery {
                    let mp: SIMD3<Float>
                    if case .escaping = mission.orbitSpec {
                        mp = SphereMath.missionWorldPosition(mission.orbitSpec, timeSec: solarSystemTime, solarDir: SIMD3(0, 0, 1))
                    } else if mission.bodyID == "sun" {
                        mp = SphereMath.missionWorldPosition(.orbiting(radius: 1.92, inclinationDeg: 14, speed: 0.55, initialPhaseRad: 1.1, eccentricity: 0.2), timeSec: solarSystemTime, solarDir: SIMD3(0, 0, 1))
                    } else if mission.bodyID == "earth", let eIdx = earthIdx {
                        let ePos = snap.bodyPositions[eIdx]
                        mp = ePos + simd_normalize(ePos) * 0.72
                    } else if mission.bodyID == "pluto", let pPos = snap.plutoPos {
                        mp = pPos + SIMD3(0.45, 0.28, 0.0)
                    } else if mission.bodyID == "halley", let hPos = snap.halleyPos {
                        mp = hPos + SIMD3(0.35, 0.30, 0.0)
                    } else {
                        continue
                    }
                    if let sp = projectToScreen(mp, viewSize: viewSize) {
                        list.append(ProjectedMarker(id: "mis-\(mission.id)", label: mission.shortLabel, screenPoint: sp, kind: .mission(mission)))
                    }
                }
            }
            if overlays.marsLaunchWindow, let launchAngle = marsLaunchEarthAngle, let startT = marsLaunchStartTime {
                let rawFrac = marsTransferLockedProgress ?? min(1.0, max(0.0, (solarSystemTime - startT) / Self.marsTransferDurationSec))
                let rE = SolarSystemCatalog.orrerySpecByID["earth"]!.orbitRadius
                let rM = SolarSystemCatalog.orrerySpecByID["mars"]!.orbitRadius
                let pp = SphereMath.hohmannTransferPosition(launchEarthAngle: launchAngle, r1: rE, r2: rM, fraction: Float(rawFrac))
                if let sp = projectToScreen(pp, viewSize: viewSize) {
                    list.append(ProjectedMarker(id: "mars-probe", label: "Day \(Int((rawFrac * Double(MarsTransferState.cruiseDays)).rounded()))", screenPoint: sp, kind: .transferProbe(day: Int((rawFrac * Double(MarsTransferState.cruiseDays)).rounded()))))
                }
            }
            if overlays.constellations {
                appendConstellationMarkers(to: &list, viewSize: viewSize)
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
            appendConstellationMarkers(to: &list, viewSize: viewSize)
        }

        // 3D Orbiting & Surface NASA Missions (primary missions for the active world)
        if overlays.missions && flatFade < 0.5 && !overlays.interiorCutaway {
            let primaryMissions = SpaceMissionCatalog.visibleMissions(plutoUnlocked: plutoUnlocked, halleyUnlocked: halleyUnlocked)
                .filter { m in
                    guard m.bodyID == activeBody.id else { return false }
                    if case .escaping = m.orbitSpec { return false }
                    return true
                }
            for mission in primaryMissions {
                let mp = SphereMath.missionWorldPosition(mission.orbitSpec, timeSec: timeSec, solarDir: solarDir, bodySpinRad: spinRad)
                if SphereMath.isOccludedByUnitSphere(point: mp, from: lastEye) { continue }
                if let sp = projectToScreen(mp, viewSize: viewSize) {
                    list.append(ProjectedMarker(id: "mis-\(mission.id)", label: mission.shortLabel, screenPoint: sp, kind: .mission(mission)))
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

    private func appendConstellationMarkers(to list: inout [ProjectedMarker], viewSize: CGSize) {
        for c in repository.constellations where Self.majorConstellationIDs.contains(c.id) || c.id == selectedConstellationID {
            let p = SphereMath.raDecToUnitXYZ(raDeg: Double(c.centroidRA), decDeg: Double(c.centroidDec)) * 44.0
            if let sp = projectToScreen(p, viewSize: viewSize) {
                list.append(ProjectedMarker(id: "con-\(c.id)", label: c.name.uppercased(), screenPoint: sp, kind: .constellation(c)))
            }
        }
    }

    private static func appendOrbitRing(radius: Float, inclinationDeg: Float, steps: Int, color: SIMD4<Float>, into verts: inout [WorldLineVert]) {
        let inc = inclinationDeg * Float(SphereMath.degToRad)
        for i in 0..<steps {
            let a0 = Float(i) / Float(steps) * Float.pi * 2.0
            let a1 = Float(i + 1) / Float(steps) * Float.pi * 2.0
            let p0 = SIMD3(radius * cos(a0), radius * sin(a0) * sin(inc), radius * sin(a0) * cos(inc))
            let p1 = SIMD3(radius * cos(a1), radius * sin(a1) * sin(inc), radius * sin(a1) * cos(inc))
            verts.append(WorldLineVert(pos: p0, color: color))
            verts.append(WorldLineVert(pos: p1, color: color))
        }
    }

    // MARK: - Dynamic GPU Buffer Builders

    private struct WorldLineVert {
        var pos: SIMD3<Float>   // offset 0 (SIMD3 stride = 16)
        var color: SIMD4<Float> // offset 16 (total stride = 32)
    }

    private func rebuildDynamicBuffers() {
        precondition(MemoryLayout<WorldLineVert>.stride == 32, "WorldLineVert stride must match worldLineVD (32)")
        precondition(MemoryLayout<WorldLineVert>.offset(of: \.color) == 16)

        // 1. Constellations (using precomputed unit-sphere segments — zero trig on hover/select)
        let conKey = ConstellationBufferKey(enabled: overlays.constellations, selectedID: selectedConstellationID, hoveredID: hoveredConstellationID)
        if conKey != lastConstellationKey {
            lastConstellationKey = conKey
            if overlays.constellations {
                var verts: [WorldLineVert] = []
                verts.reserveCapacity(8_000)
                for entry in repository.precomputedConstellations {
                    let highlighted = (entry.constellation.id == selectedConstellationID || entry.constellation.id == hoveredConstellationID)
                    let starCol = highlighted ? SIMD4<Float>(1.0, 0.86, 0.46, 0.95) : SIMD4<Float>(0.76, 0.88, 1.0, 0.24)
                    for pt in entry.segmentsXYZ {
                        verts.append(WorldLineVert(pos: pt * 44.0, color: starCol))
                    }
                    if let artPts = repository.constellationArtworkXYZ[entry.constellation.id] {
                        let artCol = highlighted ? SIMD4<Float>(0.48, 0.84, 1.0, 0.68) : SIMD4<Float>(0.42, 0.72, 1.0, 0.14)
                        for pt in artPts {
                            verts.append(WorldLineVert(pos: pt * 44.1, color: artCol))
                        }
                    }
                }
                constellationVertexCount = verts.count
                constellationBuffer = verts.isEmpty ? nil : device.makeBuffer(bytes: verts, length: verts.count * MemoryLayout<WorldLineVert>.stride, options: .storageModeShared)
            } else {
                constellationVertexCount = 0
                constellationBuffer = nil
            }
        }

        // 2. Orbit ellipses (planetary orbits in Solar System view, or moon orbits around host planet)
        let orbitKey = OrbitRingsBufferKey(
            isSolarSystemView: isSolarSystemView,
            bodyID: activeBody.id,
            moonsEnabled: overlays.moons,
            hoveredSolarBodyID: hoveredSolarBodyID,
            selectedSolarBodyID: selectedSolarBodyID
        )
        if orbitKey != lastOrbitRingsKey {
            lastOrbitRingsKey = orbitKey
            var orbitVerts: [WorldLineVert] = []
            if isSolarSystemView {
                orbitVerts.reserveCapacity(SolarSystemCatalog.orrerySpecs.count * 256)
                for spec in SolarSystemCatalog.orrerySpecs where spec.orbitRadius > 0 {
                    let body = SolarSystemCatalog.body(id: spec.bodyID)
                    let highlighted = (spec.bodyID == hoveredSolarBodyID || spec.bodyID == selectedSolarBodyID)
                    let col = SIMD4<Float>(body.accentTint.x, body.accentTint.y, body.accentTint.z, highlighted ? 0.65 : 0.22)
                    Self.appendOrbitRing(radius: spec.orbitRadius, inclinationDeg: spec.inclinationDeg, steps: 128, color: col, into: &orbitVerts)
                }
            } else if overlays.moons && activeBody.capabilities.contains(.moons) {
                for moon in SolarSystemCatalog.moons(of: activeBody.id) {
                    let col = SIMD4<Float>(moon.accentTint.x, moon.accentTint.y, moon.accentTint.z, 0.20)
                    Self.appendOrbitRing(radius: moon.visualOrbitRadius, inclinationDeg: moon.visualOrbitInclinationDeg, steps: 72, color: col, into: &orbitVerts)
                }
            }
            orbitRingsVertexCount = orbitVerts.count
            orbitRingsBuffer = orbitVerts.isEmpty ? nil : device.makeBuffer(bytes: orbitVerts, length: orbitVerts.count * MemoryLayout<WorldLineVert>.stride, options: .storageModeShared)
        }

        // 2b. Unlocked Eccentric Orbits (Pluto & Halley's Comet) in Solar System View
        let extraKey = ExtraOrbitsBufferKey(
            isSolarSystemView: isSolarSystemView,
            plutoUnlocked: plutoUnlocked,
            halleyUnlocked: halleyUnlocked,
            plutoSelected: selectedSolarBodyID == "pluto"
        )
        if extraKey != lastExtraOrbitsKey {
            lastExtraOrbitsKey = extraKey
            var extraVerts: [WorldLineVert] = []
            if isSolarSystemView {
                if plutoUnlocked {
                    let pts = SphereMath.eccentricOrbitPoints(SolarSystemPhenomenaCatalog.plutoOrbit, steps: 160)
                    let col = SIMD4<Float>(0.88, 0.76, 0.66, selectedSolarBodyID == "pluto" ? 0.85 : 0.42)
                    for i in 0..<(pts.count - 1) {
                        extraVerts.append(WorldLineVert(pos: pts[i], color: col))
                        extraVerts.append(WorldLineVert(pos: pts[i + 1], color: col))
                    }
                }
                if halleyUnlocked {
                    let pts = SphereMath.eccentricOrbitPoints(SolarSystemPhenomenaCatalog.halleyOrbit, steps: 180)
                    let col = SIMD4<Float>(0.42, 0.86, 1.0, 0.48)
                    for i in 0..<(pts.count - 1) {
                        extraVerts.append(WorldLineVert(pos: pts[i], color: col))
                        extraVerts.append(WorldLineVert(pos: pts[i + 1], color: col))
                    }
                }
            }
            extraOrbitsVertexCount = extraVerts.count
            extraOrbitsBuffer = extraVerts.isEmpty ? nil : device.makeBuffer(bytes: extraVerts, length: extraVerts.count * MemoryLayout<WorldLineVert>.stride, options: .storageModeShared)
        }

        // 2c. 3D Space Mission Orbit Tracks & Voyager Interstellar Vectors
        let missionKey = MissionOrbitsBufferKey(
            isSolarSystemView: isSolarSystemView,
            bodyID: activeBody.id,
            missionsEnabled: overlays.missions,
            plutoUnlocked: plutoUnlocked,
            halleyUnlocked: halleyUnlocked,
            selectedMissionID: selectedMissionID
        )
        if missionKey != lastMissionOrbitsKey {
            lastMissionOrbitsKey = missionKey
            var missionVerts: [WorldLineVert] = []
            if overlays.missions {
                if isSolarSystemView {
                    for m in SpaceMissionCatalog.visibleMissions(plutoUnlocked: plutoUnlocked, halleyUnlocked: halleyUnlocked) {
                        if case .escaping(let az, let inc, let r) = m.orbitSpec {
                            let end = SphereMath.missionWorldPosition(.escaping(azimuthDeg: az, inclinationDeg: inc, orreryRadius: r), timeSec: 0, solarDir: SIMD3(0, 0, 1))
                            let start = simd_normalize(end) * 4.4
                            let hot = (m.id == selectedMissionID)
                            let col = SIMD4<Float>(0.42, 0.88, 1.0, hot ? 0.90 : 0.34)
                            missionVerts.append(WorldLineVert(pos: start, color: SIMD4(col.x, col.y, col.z, 0.08)))
                            missionVerts.append(WorldLineVert(pos: end, color: col))
                        }
                    }
                } else {
                    for m in SpaceMissionCatalog.visibleMissions(plutoUnlocked: plutoUnlocked, halleyUnlocked: halleyUnlocked) where m.bodyID == activeBody.id {
                        if case .orbiting(let radius, let incDeg, _, _, let ecc) = m.orbitSpec {
                            let hot = (m.id == selectedMissionID)
                            let col = SIMD4<Float>(0.45, 0.90, 1.0, hot ? 0.85 : 0.28)
                            let steps = 72
                            let inc = incDeg * Float(SphereMath.degToRad)
                            for i in 0..<steps {
                                let a0 = Float(i) / Float(steps) * Float.pi * 2.0
                                let a1 = Float(i + 1) / Float(steps) * Float.pi * 2.0
                                let r0 = radius * (1.0 - ecc * ecc) / max(0.35, 1.0 + ecc * cos(a0))
                                let r1 = radius * (1.0 - ecc * ecc) / max(0.35, 1.0 + ecc * cos(a1))
                                let p0 = SIMD3<Float>(r0 * cos(a0), r0 * sin(a0) * sin(inc), r0 * sin(a0) * cos(inc))
                                let p1 = SIMD3<Float>(r1 * cos(a1), r1 * sin(a1) * sin(inc), r1 * sin(a1) * cos(inc))
                                missionVerts.append(WorldLineVert(pos: p0, color: col))
                                missionVerts.append(WorldLineVert(pos: p1, color: col))
                            }
                        }
                    }
                }
            }
            missionOrbitsVertexCount = missionVerts.count
            missionOrbitsBuffer = missionVerts.isEmpty ? nil : device.makeBuffer(bytes: missionVerts, length: missionVerts.count * MemoryLayout<WorldLineVert>.stride, options: .storageModeShared)
        }

        // 3. SpaceX 3D elevated launch & booster return arcs
        let sxKey = SpaceXArcBufferKey(bodyID: activeBody.id, enabled: overlays.spaceXEasterEgg, activeMissionID: activeSpaceXMission?.id)
        if sxKey != lastSpaceXArcKey {
            lastSpaceXArcKey = sxKey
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
        case .proceduralPluto: 9
        }
    }

    // MARK: - Cutaway, Belt, Comet Tail & Mars Transfer Geometry Helpers

    private func buildInteriorUniforms(for layers: [PlanetaryLayer], isStar: Bool, highlightedIndex: Int32) -> InteriorUniforms {
        precondition(MemoryLayout<InteriorUniforms>.stride == 176, "InteriorUniforms stride must match Metal (176)")
        var iu = InteriorUniforms()
        var colorArr = [SIMD4<Float>](repeating: .zero, count: 5)
        var metaArr = [SIMD4<Float>](repeating: .zero, count: 5)
        let count = min(5, layers.count)
        for i in 0..<count {
            let l = layers[i]
            colorArr[i] = SIMD4(l.color.x, l.color.y, l.color.z, l.outerRadiusFraction)
            metaArr[i] = SIMD4(l.innerRadiusFraction, l.emissive, Int32(i) == highlightedIndex ? 1.0 : 0.0, Float(i) * 1.7)
        }
        iu.layerColorOuterR = (colorArr[0], colorArr[1], colorArr[2], colorArr[3], colorArr[4])
        iu.layerMeta = (metaArr[0], metaArr[1], metaArr[2], metaArr[3], metaArr[4])
        iu.counts = SIMD4(Int32(count), highlightedIndex, isStar ? 1 : 0, 0)
        return iu
    }

    private func emitMarsTransferState() {
        let phase = SphereMath.marsPhaseAngleDeg(timeSec: solarSystemTime)
        let distAU = SphereMath.marsEarthDistanceAU(phaseAngleDeg: phase)
        var state = MarsTransferState()
        state.phaseAngleDeg = phase
        state.isWindowOpen = abs(phase - MarsTransferState.optimalPhaseDeg) <= MarsTransferState.windowToleranceDeg
        state.earthMarsDistanceAU = distAU
        state.oneWayLightMinutes = distAU * 8.3167
        if let startT = marsLaunchStartTime {
            state.transferProgress = marsTransferLockedProgress ?? min(1.0, max(0.0, (solarSystemTime - startT) / Self.marsTransferDurationSec))
        }
        state.outcomeLabel = marsTransferOutcome
        marsLastHUDEmit = lastElapsed
        onMarsTransferUpdated?(state)
    }

    private func makeMarsTransferLineVertices() -> [WorldLineVert] {
        guard let earth = SolarSystemCatalog.orrerySpecByID["earth"],
              let mars = SolarSystemCatalog.orrerySpecByID["mars"] else { return [] }
        var verts: [WorldLineVert] = []
        let ePos = SphereMath.solarSystemBodyPosition(earth, timeSec: solarSystemTime)
        let mPos = SphereMath.solarSystemBodyPosition(mars, timeSec: solarSystemTime)
        let eAngle = earth.initialPhaseRad + Float(solarSystemTime) * earth.angularSpeed
        let phase = SphereMath.marsPhaseAngleDeg(timeSec: solarSystemTime)
        let windowOpen = abs(phase - MarsTransferState.optimalPhaseDeg) <= MarsTransferState.windowToleranceDeg
        let wedgeCol = windowOpen ? SIMD4<Float>(0.22, 0.94, 0.56, 0.85) : SIMD4<Float>(1.0, 0.68, 0.24, 0.55)

        // Live Sun -> Earth & Sun -> Mars phase wedge
        verts.append(WorldLineVert(pos: .zero, color: wedgeCol))
        verts.append(WorldLineVert(pos: ePos, color: wedgeCol))
        verts.append(WorldLineVert(pos: .zero, color: wedgeCol))
        verts.append(WorldLineVert(pos: mPos, color: wedgeCol))

        // Optimal +44.3° departure ray marker on Mars's orbit
        let optAngle = eAngle + Float(MarsTransferState.optimalPhaseDeg * SphereMath.degToRad)
        let optPos = SIMD3<Float>(cos(optAngle) * mars.orbitRadius, 0.04, sin(optAngle) * mars.orbitRadius)
        let optCol = SIMD4<Float>(0.22, 0.94, 0.56, 0.36)
        verts.append(WorldLineVert(pos: .zero, color: optCol))
        verts.append(WorldLineVert(pos: optPos, color: optCol))

        // Subtle dashed preview ellipse from Earth's current position
        let previewPts = SphereMath.hohmannTransferPoints(launchEarthAngle: eAngle, r1: earth.orbitRadius, r2: mars.orbitRadius, steps: 64)
        let prevCol = SIMD4<Float>(0.36, 0.88, 1.0, windowOpen ? 0.68 : 0.28)
        for i in stride(from: 0, to: previewPts.count - 1, by: 2) {
            verts.append(WorldLineVert(pos: previewPts[i], color: prevCol))
            verts.append(WorldLineVert(pos: previewPts[i + 1], color: prevCol))
        }

        // Solid launched Hohmann trajectory arc
        if let launchAngle = marsLaunchEarthAngle, let startT = marsLaunchStartTime {
            let frac = Float(marsTransferLockedProgress ?? min(1.0, max(0.0, (solarSystemTime - startT) / Self.marsTransferDurationSec)))
            let launchPts = SphereMath.hohmannTransferPoints(launchEarthAngle: launchAngle, r1: earth.orbitRadius, r2: mars.orbitRadius, steps: 72)
            let activeCol = (marsLaunchWasInWindow == true)
                ? SIMD4<Float>(0.24, 0.96, 0.62, 0.95)
                : SIMD4<Float>(1.0, 0.48, 0.28, 0.90)
            let trailLimit = max(1, Int(Float(launchPts.count - 1) * frac))
            for i in 0..<trailLimit {
                verts.append(WorldLineVert(pos: launchPts[i], color: activeCol))
                verts.append(WorldLineVert(pos: launchPts[i + 1], color: activeCol))
            }
        }
        return verts
    }

    private static func makeHalleyTailVertices(cometPos: SIMD3<Float>, velocityDir: SIMD3<Float>) -> [WorldLineVert] {
        let dist = max(1.8, simd_length(cometPos))
        let antiSun = cometPos / dist
        // Scale both tails dramatically near perihelion
        let strength = min(1.0, max(0.18, pow(3.2 / dist, 1.15)))
        let ionLen = 1.4 + 4.8 * strength
        let dustLen = 1.1 + 3.6 * strength

        var side = simd_cross(antiSun, SIMD3<Float>(0, 1, 0))
        if simd_length(side) < 1e-4 { side = SIMD3<Float>(1, 0, 0) }
        side = simd_normalize(side)

        var verts: [WorldLineVert] = []
        let ionSegs = 6
        verts.reserveCapacity(ionSegs * 12)
        // 1. Straight electric-blue ion tail (solar wind pressure)
        for i in 0..<ionSegs {
            let t0 = Float(i) / Float(ionSegs)
            let t1 = Float(i + 1) / Float(ionSegs)
            let w0 = 0.08 + t0 * 0.34
            let w1 = 0.08 + t1 * 0.34
            let c0 = cometPos + antiSun * (ionLen * t0)
            let c1 = cometPos + antiSun * (ionLen * t1)
            let col0 = SIMD4<Float>(0.24, 0.72, 1.0, (1.0 - t0) * 0.42 * strength)
            let col1 = SIMD4<Float>(0.20, 0.62, 1.0, (1.0 - t1) * 0.42 * strength)
            let l0 = c0 - side * w0; let r0 = c0 + side * w0
            let l1 = c1 - side * w1; let r1 = c1 + side * w1
            verts.append(WorldLineVert(pos: l0, color: col0))
            verts.append(WorldLineVert(pos: r0, color: col0))
            verts.append(WorldLineVert(pos: l1, color: col1))
            verts.append(WorldLineVert(pos: r0, color: col0))
            verts.append(WorldLineVert(pos: r1, color: col1))
            verts.append(WorldLineVert(pos: l1, color: col1))
        }

        // 2. Curved golden dust tail trailing slightly behind orbital velocity
        let dustBias = simd_normalize(-velocityDir)
        var dustSide = simd_cross(antiSun, dustBias)
        if simd_length(dustSide) < 1e-4 { dustSide = side }
        dustSide = simd_normalize(dustSide)
        for i in 0..<ionSegs {
            let t0 = Float(i) / Float(ionSegs)
            let t1 = Float(i + 1) / Float(ionSegs)
            let w0 = 0.12 + t0 * 0.62
            let w1 = 0.12 + t1 * 0.62
            let dir0 = simd_normalize(antiSun + dustBias * (t0 * 0.62))
            let dir1 = simd_normalize(antiSun + dustBias * (t1 * 0.62))
            let c0 = cometPos + dir0 * (dustLen * t0)
            let c1 = cometPos + dir1 * (dustLen * t1)
            let col0 = SIMD4<Float>(1.0, 0.86, 0.56, (1.0 - t0) * 0.30 * strength)
            let col1 = SIMD4<Float>(0.98, 0.74, 0.42, (1.0 - t1) * 0.30 * strength)
            let l0 = c0 - dustSide * w0; let r0 = c0 + dustSide * w0
            let l1 = c1 - dustSide * w1; let r1 = c1 + dustSide * w1
            verts.append(WorldLineVert(pos: l0, color: col0))
            verts.append(WorldLineVert(pos: r0, color: col0))
            verts.append(WorldLineVert(pos: l1, color: col1))
            verts.append(WorldLineVert(pos: r0, color: col0))
            verts.append(WorldLineVert(pos: r1, color: col1))
            verts.append(WorldLineVert(pos: l1, color: col1))
        }
        return verts
    }

    private struct CutawayFaceVert {
        var localPos: SIMD3<Float>    // offset 0 (stride 16)
        var localNormal: SIMD3<Float> // offset 16 (stride 16)
        var planeTag: Float           // offset 32 (total stride 48)
    }

    private static func makeCutawayFaceBuffer(device: MTLDevice, segs: Int) -> (MTLBuffer, Int) {
        precondition(MemoryLayout<CutawayFaceVert>.stride == 48, "CutawayFaceVert stride must match cutawayVD (48)")
        var verts: [CutawayFaceVert] = []
        let rMax: Float = 0.998
        let halfPi = Float.pi * 0.5

        // Plane 0: Equatorial floor encoded as (r, 0, thetaFrac) so shader sweeps dynamically
        for i in 0..<segs {
            let f0 = Float(i) / Float(segs)
            let f1 = Float(i + 1) / Float(segs)
            verts.append(CutawayFaceVert(localPos: SIMD3(0, 0, f0), localNormal: SIMD3(0, 1, 0), planeTag: 0))
            verts.append(CutawayFaceVert(localPos: SIMD3(rMax, 0, f0), localNormal: SIMD3(0, 1, 0), planeTag: 0))
            verts.append(CutawayFaceVert(localPos: SIMD3(rMax, 0, f1), localNormal: SIMD3(0, 1, 0), planeTag: 0))
        }

        // Plane 1: Fixed meridian wall (x = 0, y >= 0, z >= 0), normal +X
        for i in 0..<segs {
            let a0 = Float(i) / Float(segs) * halfPi
            let a1 = Float(i + 1) / Float(segs) * halfPi
            let p0 = SIMD3<Float>(0, sin(a0) * rMax, cos(a0) * rMax)
            let p1 = SIMD3<Float>(0, sin(a1) * rMax, cos(a1) * rMax)
            verts.append(CutawayFaceVert(localPos: .zero, localNormal: SIMD3(1, 0, 0), planeTag: 1))
            verts.append(CutawayFaceVert(localPos: p0, localNormal: SIMD3(1, 0, 0), planeTag: 1))
            verts.append(CutawayFaceVert(localPos: p1, localNormal: SIMD3(1, 0, 0), planeTag: 1))
        }

        // Plane 2: Sweeping vertical wall rotated dynamically around +Y by cutAngle in vertex shader
        for i in 0..<segs {
            let a0 = Float(i) / Float(segs) * halfPi
            let a1 = Float(i + 1) / Float(segs) * halfPi
            let p0 = SIMD3<Float>(0, sin(a0) * rMax, cos(a0) * rMax)
            let p1 = SIMD3<Float>(0, sin(a1) * rMax, cos(a1) * rMax)
            verts.append(CutawayFaceVert(localPos: .zero, localNormal: SIMD3(-1, 0, 0), planeTag: 2))
            verts.append(CutawayFaceVert(localPos: p1, localNormal: SIMD3(-1, 0, 0), planeTag: 2))
            verts.append(CutawayFaceVert(localPos: p0, localNormal: SIMD3(-1, 0, 0), planeTag: 2))
        }

        let buf = device.makeBuffer(bytes: verts, length: verts.count * MemoryLayout<CutawayFaceVert>.stride, options: .storageModeShared)!
        return (buf, verts.count)
    }

    private struct BeltParticleVert {
        var orbitParams: SIMD4<Float>
        var colorSize: SIMD4<Float>
    }

    private static func makeBeltBuffer(
        device: MTLDevice,
        count: Int,
        innerR: Float,
        outerR: Float,
        ySpread: Float,
        speedMin: Float,
        speedMax: Float,
        seed: UInt64,
        colorA: SIMD3<Float>,
        colorB: SIMD3<Float>,
        sizeMin: Float,
        sizeMax: Float
    ) -> (MTLBuffer, Int) {
        precondition(MemoryLayout<BeltParticleVert>.stride == 32, "BeltParticleVert stride must match beltVD (32)")
        var rng = seed
        func nextRand() -> Float {
            rng = rng &* 6364136223846793005 &+ 1442695040888963407
            return Float((rng >> 33) & 0xFFFF) / 65535.0
        }
        var verts: [BeltParticleVert] = []
        verts.reserveCapacity(count)
        for _ in 0..<count {
            let rf = nextRand()
            let r = innerR + (outerR - innerR) * rf
            let angle = nextRand() * Float.pi * 2.0
            let y = (nextRand() - 0.5) * 2.0 * ySpread * (0.5 + 0.5 * nextRand())
            let speed = speedMax - (speedMax - speedMin) * rf
            let tint = simd_mix(colorA, colorB, SIMD3(repeating: nextRand()))
            let size = sizeMin + (sizeMax - sizeMin) * nextRand() * nextRand()
            verts.append(BeltParticleVert(orbitParams: SIMD4(r, angle, y, speed), colorSize: SIMD4(tint.x, tint.y, tint.z, size)))
        }
        let buf = device.makeBuffer(bytes: verts, length: verts.count * MemoryLayout<BeltParticleVert>.stride, options: .storageModeShared)!
        return (buf, verts.count)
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
        indices.reserveCapacity(latSegs * lonSegs * 6)
        let rowStride = lonSegs + 1
        for iy in 0..<latSegs {
            for ix in 0..<lonSegs {
                let a = UInt32(iy * rowStride + ix)
                let b = a + 1
                let c = UInt32((iy + 1) * rowStride + ix)
                let d = c + 1
                indices.append(a); indices.append(c); indices.append(b)
                indices.append(b); indices.append(c); indices.append(d)
            }
        }
        let vb = device.makeBuffer(bytes: verts, length: verts.count * 4, options: .storageModeShared)!
        let ib = device.makeBuffer(bytes: indices, length: indices.count * 4, options: .storageModeShared)!
        return (vb, ib, indices.count)
    }

    private static func makeRingMesh(device: MTLDevice, segs: Int) -> (MTLBuffer, MTLBuffer, Int) {
        var verts: [Float] = []
        verts.reserveCapacity((segs + 1) * 4)
        var indices: [UInt32] = []
        indices.reserveCapacity(segs * 6)
        for i in 0...segs {
            let angle = Float(i) / Float(segs) * Float.pi * 2.0
            verts.append(angle); verts.append(0.0)
            verts.append(angle); verts.append(1.0)
        }
        for i in 0..<segs {
            let base = UInt32(i * 2)
            indices.append(base); indices.append(base + 1); indices.append(base + 2)
            indices.append(base + 2); indices.append(base + 1); indices.append(base + 3)
        }
        let vb = device.makeBuffer(bytes: verts, length: verts.count * 4, options: .storageModeShared)!
        let ib = device.makeBuffer(bytes: indices, length: indices.count * 4, options: .storageModeShared)!
        return (vb, ib, indices.count)
    }
}
