import Foundation
import AppKit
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
    var overlayFlags: SIMD4<Float> = .zero
    var highlightIDs: SIMD4<UInt32> = .zero
    var shaderStyle: SIMD4<Int32> = .zero
    var accentTint: SIMD4<Float> = SIMD4(0.8, 0.8, 0.8, 1.0)
    var modelOffset: SIMD4<Float> = SIMD4(0, 0, 0, 1)
    var cutawayParams: SIMD4<Float> = .zero
    var shadowCaster: SIMD4<Float> = .zero
    var shadowStyle: SIMD4<Float> = .zero
}

struct InteriorUniforms {
    var layerColorOuterR: (SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>) = (.zero, .zero, .zero, .zero, .zero)
    var layerMeta: (SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>) = (.zero, .zero, .zero, .zero, .zero)
    var counts: SIMD4<Int32> = .zero
}

struct LineRenderParams {
    var color: SIMD4<Float> = .zero
    var viewportStyle: SIMD4<Float> = SIMD4(1200, 800, 1.0, 0.0)
}

struct SurfacePinInstance {
    var posOrLatLon: SIMD4<Float>
    var modeAlphaScale: SIMD4<Float>
    var uvRect: SIMD4<Float>
    var sizeAnchor: SIMD4<Float>
    var tintHighlight: SIMD4<Float>
}

public enum InteractiveBillboardTarget: Equatable, Sendable {
    case solarBody(PlanetaryBody)
    case solarZone(SolarSystemZone)
    case halleyComet
    case hiddenSignal(id: String)
    case mission(SpaceMission)
    case spaceXPad(name: String, missionID: String)
    case constellation(Constellation)
}

@MainActor
public final class GlobeRenderer: NSObject, MTKViewDelegate {
    public let device: MTLDevice
    public let sampleCount: Int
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
    private let surfacePinPipeline: MTLRenderPipelineState
    private let depthWriteState: MTLDepthStencilState
    private let depthReadOnlyState: MTLDepthStencilState
    private let depthAlwaysState: MTLDepthStencilState

    // Static Geometry Buffers
    private let bodyVertexBuffer: MTLBuffer
    private let bodyIndexBuffer: MTLBuffer
    private let bodyIndexCount: Int
    private let secondaryBodyVertexBuffer: MTLBuffer
    private let secondaryBodyIndexBuffer: MTLBuffer
    private let secondaryBodyIndexCount: Int
    private let azimuthalVertexBuffer: MTLBuffer
    private let azimuthalIndexBuffer: MTLBuffer
    private let azimuthalIndexCount: Int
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
    private var constellationHighlightBuffers: [MTLBuffer?] = [nil, nil, nil]
    private var orbitRingsBuffer: MTLBuffer?
    private var orbitRingsVertexCount: Int = 0
    private var orbitHighlightBuffers: [MTLBuffer?] = [nil, nil, nil]
    private var missionOrbitsBuffer: MTLBuffer?
    private var missionOrbitsVertexCount: Int = 0
    private var extraOrbitsBuffer: MTLBuffer?
    private var extraOrbitsVertexCount: Int = 0
    private var spaceXArcBuffer: MTLBuffer?
    private var spaceXArcVertexCount: Int = 0
    private var frostLineBuffer: MTLBuffer?
    private var frostLineVertexCount: Int = 0
    private var marsTransferBuffers: [MTLBuffer?] = [nil, nil, nil]
    private var solarEventLineBuffers: [MTLBuffer?] = [nil, nil, nil]
    private var routeGeodesicBuffer: MTLBuffer?
    private var routeGeodesicCount: Int = 0
    private var routeRhumbBuffer: MTLBuffer?
    private var routeRhumbCount: Int = 0
    private var areaPolygonBuffer: MTLBuffer?
    private var areaPolygonCount: Int = 0

    // Textures
    private var textureCache: [String: MTLTexture] = [:]
    private var inFlightTextureNames: Set<String> = []
    private let whiteFallbackTex: MTLTexture
    private let transparentFallbackTex: MTLTexture
    private let countryMaskTex: MTLTexture
    private let timezoneMaskTex: MTLTexture
    private var weatherPrecipTex: MTLTexture
    private var weatherGridTex: MTLTexture
    private var weatherFallbackLoaded = false
    private let inFlightSemaphore = DispatchSemaphore(value: 3)
    weak var hostedView: MTKView?
    private var isWindowOccluded: Bool = false
    private var isExternallyPaused: Bool = false

    // Camera & Animation State
    private var yaw: Float = -0.35
    private var pitch: Float = 0.32
    private var distance: Float = 3.55
    private var targetYaw: Float?
    private var targetPitch: Float?
    private var targetDistance: Float?
    private var cameraTarget: SIMD3<Float> = .zero
    private var targetCameraTarget: SIMD3<Float> = .zero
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
                velocityYaw = 0
                velocityPitch = 0
                rebuildRouteBuffers()
                rebuildAreaBuffer()
                requestRender()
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
    public var hoveredLandmarkID: String?
    public var selectedLandmarkID: String?
    public var hoveredMicrostateID: UInt8?
    public var uiFontScale: Float = 1.0
    public var hideWonderLabels: Bool = false
    public var showWondersForQuiz: Bool = false
    private var isSolarSystemView: Bool = false
    public var isSolarSystemPaused: Bool = false {
        didSet {
            if isSolarSystemPaused != oldValue { requestRender() }
        }
    }
    public var isSolarEventActive: Bool = false
    public var solarEventState: SolarEventState = SolarEventState()
    private var isEarthEclipseActive: Bool {
        !isSolarSystemView && activeBody.isEarth && projection == .globe3D
            && isSolarEventActive
            && (solarEventState.preset == .solarEclipse || solarEventState.preset == .lunarEclipse)
    }
    public var isSizeLineupActive: Bool = false
    public var sizeLineupFocus: SizeLineupFocus = .allWithSun
    public var isAutoRotatePaused: Bool = true
    public var isUserDragging: Bool = false
    public var hoveredSolarBodyID: String?
    public var selectedSolarBodyID: String?
    public var selectedMissionID: String?
    public var hoveredMissionID: String?
    public var hoveredSpaceXPadKey: String?
    public var hoveredSolarZoneID: String?
    public var selectedSolarZoneID: String?
    public var hoveredHalley: Bool = false
    public var isHalleySelected: Bool = false
    public var hoveredHiddenSignalID: String?
    public var highlightedInteriorLayerIndex: Int32 = -1
    public var plutoUnlocked: Bool = false
    public var halleyUnlocked: Bool = false
    public var activeSpaceXMission: SpaceXMission?
    public var activeRoute: RouteComparison? {
        didSet {
            rebuildRouteBuffers()
            requestRender()
        }
    }
    public var areaPoints: [GeoPoint] = [] {
        didSet {
            rebuildAreaBuffer()
            requestRender()
        }
    }
    public var measureWaypoints: [GeoPoint] = []

    // Mars Hohmann Transfer state
    private var marsLaunchEarthAngle: Float?
    private var marsLaunchStartTime: Double?
    private var marsTransferLockedProgress: Double?
    private var marsLaunchWasInWindow: Bool?
    private var marsTransferOutcome: String?
    private var marsLastHUDEmit: Double = -1
    private static let marsTransferDurationSec: Double = 12.802 // Exact synodic intercept from +44.3° at Mars speed 0.185 rad/s

    // Solar Event & True Size Lineup smooth transition state
    private var modeTransitionT: Float = 1.0
    private var transitionFromPositions: [SIMD3<Float>] = []
    private var transitionFromRadii: [Float] = []
    private var transitionFromPlutoPos: SIMD3<Float>?
    private var transitionFromPlutoRadius: Float = 0.22
    private var lineupVisibility: Float = 0.0
    private var solarEventLastHUDEmit: Double = -1
    private var lastOrrerySnapshot: OrreryFrameSnapshot?

    // Animation Clock & Callbacks
    private var startTime: CFTimeInterval = CACurrentMediaTime()
    private var lastFrameTime: CFTimeInterval = CACurrentMediaTime()
    private var currentViewSize: CGSize = CGSize(width: 1200, height: 800)
    private var currentDrawableSize: SIMD2<Float> = SIMD2(2400, 1600)
    private var currentBackingScale: Float = 2.0
    private var lastViewProj: simd_float4x4 = matrix_identity_float4x4
    private var lastInvViewProj: simd_float4x4 = matrix_identity_float4x4
    private var lastEye: SIMD3<Float> = SIMD3(0, 0, 3.15)
    private var cachedSolarDirKey: (sec: Int64, bodyID: String, overrideSec: Int64?)?
    private var cachedSolarDirBase: SIMD3<Float> = SIMD3(0, 0, 1)
    private var lastLineupByID: (pluto: Bool, map: [String: SizeLineupEntry])?
    private var lastInteriorKey: (bodyID: String, highlighted: Int32)?
    private var lastInteriorUniforms: InteriorUniforms = InteriorUniforms()
    private static let earthOrreryIndex: Int? = SolarSystemCatalog.orrerySpecs.firstIndex { $0.bodyID == "earth" }
    private static let rockyStaggerOffsets: [String: CGFloat] = [
        "mercury": -34, "venus": 18, "earth": -16, "mars": 36
    ]
    private var majorConstellationCache: [(constellation: Constellation, pos: SIMD3<Float>, upperName: String)] = []
    private var lastElapsed: Double = 0
    private var solarSystemTime: Double = 0
    private var cutawayProgress: Float = 0.0
    private var bodySpinDeg: Float = 0
    private var bodySpinRad: Float { bodySpinDeg * Float(SphereMath.degToRad) }
    private var frameCounter: Int = 0
    public var onMarsTransferUpdated: (@MainActor (MarsTransferState) -> Void)?
    public var onSolarEventUpdated: (@MainActor (SolarEventState) -> Void)?
    private var lastConstellationKey: ConstellationBufferKey?
    private var lastOrbitRingsKey: OrbitRingsBufferKey?
    private var lastExtraOrbitsKey: ExtraOrbitsBufferKey?
    private var lastMissionOrbitsKey: MissionOrbitsBufferKey?
    private var lastSpaceXArcKey: SpaceXArcBufferKey?
    private var skyPinInstanceBuffers: [MTLBuffer?] = [nil, nil, nil]
    private var pinInstanceBuffers: [MTLBuffer?] = [nil, nil, nil]
    private var probePinInstanceBuffers: [MTLBuffer?] = [nil, nil, nil]
    private var auxPinInstanceBuffers: [MTLBuffer?] = [nil, nil, nil]
    private var auxSkyPinInstanceBuffers: [MTLBuffer?] = [nil, nil, nil]
    private var solarPinAtlas: SurfacePinAtlas?
    private var bodyPinAtlas: SurfacePinAtlas?
    private var transferProbeCache: (day: Int, fontScalePercent: Int, atlasScaleInt: Int, texture: MTLTexture, entry: PinSpriteEntry)?
    private var waypointAtlasCache: (count: Int, fontScalePercent: Int, atlasScaleInt: Int, texture: MTLTexture, entries: [PinSpriteEntry])?
    private var extraConSpriteCache: (id: String, fontScalePercent: Int, atlasScaleInt: Int, texture: MTLTexture, entry: PinSpriteEntry)?
    private var cachedMarsLaunchKey: (angle: Float, r1: Float, r2: Float)?
    private var cachedMarsLaunchPts: [SIMD3<Float>] = []
    private var scratchSkyInstances: [SurfacePinInstance] = []
    private var scratchPinInstances: [SurfacePinInstance] = []
    private var lastInteractiveHitBoxes: [InteractiveHitBox] = []
    private static let pinSpritePadPt: CGFloat = 2.0

    private static func smoothstep01(_ x: Float) -> Float {
        let t = max(0.0, min(1.0, x))
        return t * t * (3.0 - 2.0 * t)
    }

    private struct InteractiveHitBox {
        let target: InteractiveBillboardTarget
        let centerPt: CGPoint
        let halfSizePt: CGSize
        let isSky: Bool
    }

    private struct PinSpriteEntry {
        let uvRect: SIMD4<Float>
        let quadSizePt: CGSize
        let pillSizePt: CGSize
        let anchorOffsetPt: CGPoint
    }

    private struct PinAtlasKey: Equatable {
        let isSolarSystemView: Bool
        let bodyID: String
        let fontScalePercent: Int
        let atlasScaleInt: Int
    }

    private struct SurfacePinAtlas {
        let key: PinAtlasKey
        let texture: MTLTexture
        let iconOnly: [WonderEra: PinSpriteEntry]
        let labeled: [String: PinSpriteEntry]
        let constellations: [String: PinSpriteEntry]
        let solarBodies: [String: PinSpriteEntry]
        let solarZones: [String: PinSpriteEntry]
        let missions: [String: PinSpriteEntry]
        let moons: [String: PinSpriteEntry]
        let spaceXPads: [String: PinSpriteEntry]
        let halley: PinSpriteEntry?
        let hidden: PinSpriteEntry?
    }

    private struct ConstellationBufferKey: Equatable {
        let enabled: Bool
    }
    private struct OrbitRingsBufferKey: Equatable {
        let isSolarSystemView: Bool
        let bodyID: String
        let moonsEnabled: Bool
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
        let bodyRadii: [Float]
        let moonPos: SIMD3<Float>?
        let moonRadius: Float
        let plutoPos: SIMD3<Float>?
        let plutoRadius: Float
        let halleyPos: SIMD3<Float>?
        let halleyVel: SIMD3<Float>?
    }

    private static let majorConstellationIDs: Set<String> = [
        "Ori", "UMa", "Cas", "Cyg", "Sco", "Tau", "Leo", "Cru", "And", "Peg", "Gem", "Sgr", "Lyr", "CMa"
    ]

    private lazy var constellationArtworkXYZ: [String: [SIMD3<Float>]] = repository.buildConstellationArtworkXYZ()

    public init(repository: AtlasRepository, gpuData: AtlasStartupGPUData) throws {
        precondition(MemoryLayout<GlobeUniforms>.stride == 288, "GlobeUniforms stride must match Metal (288)")
        precondition(MemoryLayout<LineRenderParams>.stride == 32, "LineRenderParams stride must match Metal (32)")
        precondition(MemoryLayout<SurfacePinInstance>.stride == 80, "SurfacePinInstance stride must match Metal (80)")
        guard let dev = MTLCreateSystemDefaultDevice(),
              let queue = dev.makeCommandQueue() else {
            throw NSError(domain: "GlobeRenderer", code: 1, userInfo: [NSLocalizedDescriptionKey: "Metal device unavailable"])
        }
        self.device = dev
        let resolvedSamples = dev.supportsTextureSampleCount(4) ? 4 : 1
        self.sampleCount = resolvedSamples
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
            additive: Bool = false, alphaBlend: Bool = false, premultipliedAlpha: Bool = false
        ) throws -> MTLRenderPipelineState {
            let desc = MTLRenderPipelineDescriptor()
            desc.vertexFunction = library.makeFunction(name: vert)
            desc.fragmentFunction = library.makeFunction(name: frag)
            desc.vertexDescriptor = vd
            desc.depthAttachmentPixelFormat = .depth32Float
            desc.rasterSampleCount = resolvedSamples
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
            } else if premultipliedAlpha {
                att.isBlendingEnabled = true
                att.sourceRGBBlendFactor = .one
                att.destinationRGBBlendFactor = .oneMinusSourceAlpha
                att.sourceAlphaBlendFactor = .one
                att.destinationAlphaBlendFactor = .oneMinusSourceAlpha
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
        self.projectedLinePipeline = try makePipeline(vert: "projectedLineVertex", frag: "lineFragment", vd: nil, alphaBlend: true)
        self.worldLinePipeline = try makePipeline(vert: "worldLineVertex", frag: "lineFragment", vd: nil, alphaBlend: true)
        self.starPipeline = try makePipeline(vert: "starVertex", frag: "starFragment", vd: starVD, alphaBlend: true)
        self.cutawayFacePipeline = try makePipeline(vert: "cutawayFaceVertex", frag: "cutawayFaceFragment", vd: cutawayVD)
        self.solarZonePipeline = try makePipeline(vert: "solarZoneVertex", frag: "solarZoneFragment", vd: ringVD, alphaBlend: true)
        self.beltPipeline = try makePipeline(vert: "beltVertex", frag: "beltFragment", vd: beltVD, alphaBlend: true)
        self.cometTailPipeline = try makePipeline(vert: "cometTailVertex", frag: "cometTailFragment", vd: worldLineVD, additive: true)
        self.surfacePinPipeline = try makePipeline(vert: "surfacePinVertex", frag: "surfacePinFragment", vd: nil, premultipliedAlpha: true)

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

        // Build morphable 192×96 primary mesh, 64×32 secondary sphere mesh (moons/orrery/halos), & 64×128 polar Azimuthal mesh
        let (bVB, bIB, bCount) = Self.makeBodyGrid(device: dev, lonSegs: 192, latSegs: 96)
        self.bodyVertexBuffer = bVB
        self.bodyIndexBuffer = bIB
        self.bodyIndexCount = bCount
        let (sVB, sIB, sCount) = Self.makeBodyGrid(device: dev, lonSegs: 64, latSegs: 32)
        self.secondaryBodyVertexBuffer = sVB
        self.secondaryBodyIndexBuffer = sIB
        self.secondaryBodyIndexCount = sCount
        let (azVB, azIB, azCount) = Self.makeAzimuthalGrid(device: dev, radialSegs: 64, azSegs: 128)
        self.azimuthalVertexBuffer = azVB
        self.azimuthalIndexBuffer = azIB
        self.azimuthalIndexCount = azCount

        // Build planetary ring annulus
        let (rVB, rIB, rCount) = Self.makeRingMesh(device: dev, segs: 256)
        self.ringVertexBuffer = rVB
        self.ringIndexBuffer = rIB
        self.ringIndexCount = rCount

        // Build planetary interior cutaway planes (3 quarter-discs, 64 radial wedges each)
        let (cVB, cCount) = Self.makeCutawayFaceBuffer(device: dev, segs: 64)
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
        let borderBytes = max(16, gpuData.borderSegments.count * 4)
        self.borderLineBuffer = gpuData.borderSegments.isEmpty
            ? dev.makeBuffer(length: borderBytes, options: .storageModeShared)!
            : dev.makeBuffer(bytes: gpuData.borderSegments, length: borderBytes, options: .storageModeShared)!
        self.borderVertexCount = gpuData.borderSegments.count / 2
        let tzBytes = max(16, gpuData.timezoneSegments.count * 4)
        self.timezoneLineBuffer = gpuData.timezoneSegments.isEmpty
            ? dev.makeBuffer(length: tzBytes, options: .storageModeShared)!
            : dev.makeBuffer(bytes: gpuData.timezoneSegments, length: tzBytes, options: .storageModeShared)!
        self.timezoneVertexCount = gpuData.timezoneSegments.count / 2

        // Build stars buffer (r = 45 celestial sphere) — SIMD3<Float> already pads to 16 bytes
        struct StarVert {
            var pos: SIMD3<Float>       // offset 0 (stride 16)
            var colorSize: SIMD4<Float> // offset 16 (stride 16)
            var phase: Float            // offset 32 (total stride 48)
        }
        precondition(MemoryLayout<StarVert>.stride == 48, "StarVert stride must match starVD (48)")
        precondition(MemoryLayout<StarVert>.offset(of: \.colorSize) == 16)
        precondition(MemoryLayout<StarVert>.offset(of: \.phase) == 32)
        precondition(MemoryLayout<WorldLineVert>.stride == 32, "WorldLineVert stride must match worldLineVD (32)")
        precondition(MemoryLayout<WorldLineVert>.offset(of: \.color) == 16)
        precondition(MemoryLayout<InteriorUniforms>.stride == 176, "InteriorUniforms stride must match Metal (176)")
        let starVerts: [StarVert] = gpuData.stars.enumerated().map { idx, s in
            let p = SphereMath.raDecToUnitXYZ(raDeg: Double(s.raDeg), decDeg: Double(s.decDeg)) * 45.0
            let rgb = s.rgbColor
            let size = max(1.6, Float(6.2 - Double(s.mag)) * 1.15)
            return StarVert(pos: p, colorSize: SIMD4(rgb.x, rgb.y, rgb.z, size), phase: Float(idx) * 1.37)
        }
        let starBytes = max(MemoryLayout<StarVert>.stride, starVerts.count * MemoryLayout<StarVert>.stride)
        self.starBuffer = starVerts.isEmpty
            ? dev.makeBuffer(length: starBytes, options: .storageModeShared)!
            : dev.makeBuffer(bytes: starVerts, length: starBytes, options: .storageModeShared)!
        self.starCount = starVerts.count

        // Fallback 1x1 textures
        self.whiteFallbackTex = Self.makeSolidTexture(device: dev, r: 20, g: 24, b: 36, a: 255)
        self.transparentFallbackTex = Self.makeSolidTexture(device: dev, r: 0, g: 0, b: 0, a: 0)

        // Exact R8Unorm mask textures
        self.countryMaskTex = Self.makeR8Texture(device: dev, bytes: repository.hitTest.countryMask, width: repository.hitTest.maskWidth, height: repository.hitTest.maskHeight)
        self.timezoneMaskTex = Self.makeR8Texture(device: dev, bytes: repository.hitTest.timezoneMask, width: repository.hitTest.tzMaskWidth, height: repository.hitTest.tzMaskHeight)

        // Defer weather_fallback.png decode until Weather overlay is first enabled.
        self.weatherPrecipTex = self.transparentFallbackTex
        let offlineGrid = WeatherService.offlineSeasonalWeatherGrid()
        self.weatherGridTex = Self.makeRGBA8Texture(device: dev, bytes: offlineGrid.rgbaBytes, width: offlineGrid.width, height: offlineGrid.height)

        super.init()
        // Frame initial view cleanly across the solar terminator so both sunlit Earth & city lights gleam
        let initSun = SphereMath.solarSubpointDirection(for: .now, axialTiltDeg: SolarSystemCatalog.earth.axialTiltDeg)
        let initSunGeo = SphereMath.unitXYZToLatLon(initSun)
        self.yaw = Float((initSunGeo.lon + 48.0) * SphereMath.degToRad)
        self.pitch = 0.34
        self.distance = 3.55
        self.majorConstellationCache = repository.constellations.map { c in
            (c, SphereMath.raDecToUnitXYZ(raDeg: Double(c.centroidRA), decDeg: Double(c.centroidDec)) * 44.0, c.name.uppercased())
        }
        preloadTexturesSync(["earth_day", "earth_night"])
        rebuildDynamicBuffers()
    }

    // MARK: - Camera Control

    private func clearTransientHighlights() {
        hoveredMoonID = nil
        hoveredLandmarkID = nil
        selectedLandmarkID = nil
        hoveredMicrostateID = nil
        hoveredSolarBodyID = nil
        selectedSolarBodyID = nil
        hoveredMissionID = nil
        hoveredSpaceXPadKey = nil
        hoveredSolarZoneID = nil
        selectedSolarZoneID = nil
        hoveredHalley = false
        isHalleySelected = false
        hoveredHiddenSignalID = nil
    }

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
        requestRender()
    }

    private var activeParentBody: PlanetaryBody? {
        guard activeBody.kind == .moon, let parentID = activeBody.parentID else { return nil }
        return SolarSystemCatalog.byID[parentID]
    }

    public func frameParentBody() {
        guard !isSolarSystemView, projection == .globe3D, let parent = activeParentBody else { return }
        velocityYaw = 0; velocityPitch = 0
        let layout = SphereMath.parentWorldLayout(for: activeBody, parent: parent)
        targetYaw = bodySpinRad + Float.pi - layout.cameraYawOffsetRad
        targetPitch = layout.cameraPitchRad
        targetDistance = layout.cameraDistance
        requestRender()
    }

    public func resetView() {
        panX = 0; panY = 0
        velocityYaw = 0; velocityPitch = 0
        defer { requestRender() }
        if isSolarSystemView {
            if isSizeLineupActive {
                frameSizeLineup(sizeLineupFocus)
                return
            }
            if isSolarEventActive {
                frameSolarEvent(solarEventState.preset)
                return
            }
            targetCameraTarget = .zero
            targetYaw = 0.48
            targetPitch = 0.50
            targetDistance = 27.5
            return
        }
        cameraTarget = .zero
        targetCameraTarget = .zero
        if isEarthEclipseActive {
            frameEarthEclipse(solarEventState.preset)
            return
        }
        if projection == .globe3D {
            if overlays.parentBody, activeParentBody != nil {
                frameParentBody()
                return
            }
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
        clearTransientHighlights()
        projection = .globe3D
        morphT = 1.0
        var names: [String] = ["moon_day"]
        for body in SolarSystemCatalog.primaryBodies {
            if let day = body.dayTextureName { names.append(day) }
            if let night = body.nightTextureName { names.append(night) }
        }
        preloadTexturesAsync(names)
        resetView()
    }

    public func beginSolarModeTransition() {
        let snap = lastOrrerySnapshot ?? computeOrreryFrameSnapshot(ignoreTransition: true)
        transitionFromPositions = snap.bodyPositions
        transitionFromRadii = snap.bodyRadii
        transitionFromPlutoPos = snap.plutoPos
        transitionFromPlutoRadius = snap.plutoRadius
        modeTransitionT = 0.0
        requestRender()
    }

    public func frameSolarEvent(_ preset: SolarSystemEventPreset) {
        velocityYaw = 0; velocityPitch = 0
        switch preset {
        case .planetParade:
            targetCameraTarget = SIMD3<Float>(6.8, 0, 0)
            targetYaw = -0.34
            targetPitch = 0.24
            targetDistance = 21.5
        case .solarEclipse:
            targetCameraTarget = SIMD3<Float>(4.10, 0, 0)
            targetYaw = -0.68
            targetPitch = 0.18
            targetDistance = 1.92
        case .lunarEclipse:
            targetCameraTarget = SIMD3<Float>(4.72, 0, 0)
            targetYaw = -0.26
            targetPitch = 0.20
            targetDistance = 2.18
        }
        requestRender()
    }

    public func frameEarthEclipse(_ preset: SolarSystemEventPreset) {
        guard !isSolarSystemView, activeBody.isEarth, projection == .globe3D else { return }
        velocityYaw = 0; velocityPitch = 0
        let solarDir = currentBodySolarDir(flatFade: 0.0)
        let sunYaw = atan2(solarDir.x, solarDir.z)
        let sunPitch = asin(max(-0.9, min(0.9, solarDir.y)))
        switch preset {
        case .solarEclipse:
            targetYaw = sunYaw + 0.48
            targetPitch = max(-0.55, min(0.72, sunPitch + 0.20))
            targetDistance = 4.65
        case .lunarEclipse:
            // Position slightly sunward on the left side so the full Blood-Moon face and diagonal umbra sweep stay clear of the right inspector
            targetYaw = sunYaw - 1.22
            targetPitch = max(-0.55, min(0.70, sunPitch + 0.16))
            targetDistance = 5.15
        case .planetParade:
            break
        }
        requestRender()
    }

    private func currentBodySolarDir(flatFade: Float = 0.0) -> SIMD3<Float> {
        let solarDate = overlays.solarTimeOverride ?? .now
        let sec = Int64(solarDate.timeIntervalSince1970.rounded(.down))
        let overrideSec = overlays.solarTimeOverride.map { Int64($0.timeIntervalSince1970) }
        let baseSolarDir: SIMD3<Float>
        if let k = cachedSolarDirKey, k.sec == sec && k.bodyID == activeBody.id && k.overrideSec == overrideSec {
            baseSolarDir = cachedSolarDirBase
        } else {
            let computed = SphereMath.solarSubpointDirection(
                for: solarDate,
                axialTiltDeg: activeBody.axialTiltDeg,
                rotationPeriodHours: activeBody.rotationPeriodHours
            )
            cachedSolarDirKey = (sec, activeBody.id, overrideSec)
            cachedSolarDirBase = computed
            baseSolarDir = computed
        }
        // Keep Earth's live UTC day/night terminator synced with geographic time zones, smoothly unwinding spin across 3D <-> Flat morphs
        let spinFactor = max(0.0, min(1.0, 1.0 - flatFade))
        return (activeBody.isEarth && spinFactor > 1e-4)
            ? SphereMath.rotateY(baseSolarDir, radians: bodySpinRad * spinFactor)
            : baseSolarDir
    }

    private func activeMoonPosition(_ moon: PlanetaryBody, timeSec: Double, solarDir: SIMD3<Float>) -> SIMD3<Float> {
        if isEarthEclipseActive && moon.id == "moon" {
            return SphereMath.earthViewEclipseMoonPosition(
                solarDir: solarDir,
                preset: solarEventState.preset,
                phase: solarEventState.phase
            )
        }
        return SphereMath.moonWorldPosition(moon, timeSec: timeSec)
    }

    private func activeMoonScale(_ moon: PlanetaryBody) -> Float {
        if isEarthEclipseActive && moon.id == "moon" {
            return solarEventState.preset == .lunarEclipse ? 0.21 : 0.19
        }
        return moon.visualScaleRelativeToParent
    }

    public func frameSizeLineup(_ focus: SizeLineupFocus) {
        velocityYaw = 0; velocityPitch = 0
        let entries = SphereMath.trueSizeLineup(includePluto: plutoUnlocked)
        let frame = SphereMath.sizeLineupCameraFrame(entries: entries, focus: focus)
        targetCameraTarget = frame.target
        targetYaw = 0.0
        targetPitch = 0.08
        targetDistance = frame.distance
        requestRender()
    }

    public func returnToOrreryCamera() {
        velocityYaw = 0; velocityPitch = 0
        targetCameraTarget = .zero
        targetYaw = 0.48
        targetPitch = 0.50
        targetDistance = 27.5
        requestRender()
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

    private func clampedDistance(_ value: Float) -> Float {
        let allowCloseOrrery = isSolarSystemView && (isSolarEventActive || isSizeLineupActive)
        let minD: Float = isSolarSystemView ? (allowCloseOrrery ? 1.15 : 6.5) : 1.26
        let maxD: Float = isSolarSystemView ? 48.0 : 6.2
        return max(minD, min(maxD, value))
    }

    public func applyZoom(delta: Float) {
        targetDistance = nil
        let factor: Float = delta > 0 ? (1.0 - min(0.28, delta * 0.04)) : (1.0 + min(0.28, -delta * 0.04))
        distance = clampedDistance(distance * factor)
    }

    public func stepZoom(factor: Float) {
        targetDistance = clampedDistance((targetDistance ?? distance) * factor)
        requestRender()
    }

    public func frameInteriorCutaway() {
        guard !isSolarSystemView, projection == .globe3D else { return }
        targetYaw = Float(Double.pi * 0.25) + bodySpinRad
        targetPitch = 0.44
        targetDistance = max(2.25, min(distance, activeBody.hasRings ? 3.85 : 3.05))
        requestRender()
    }

    public func snapToMarsOptimalWindow() {
        resetMarsTransferProbe()
        solarSystemTime = SphereMath.nextMarsOptimalWindowTime(from: solarSystemTime)
        marsLastHUDEmit = -1
        emitMarsTransferState()
        requestRender()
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
        requestRender()
    }

    public func resetMarsTransferProbe() {
        marsLaunchEarthAngle = nil
        marsLaunchStartTime = nil
        marsTransferLockedProgress = nil
        marsLaunchWasInWindow = nil
        marsTransferOutcome = nil
        cachedMarsLaunchKey = nil
        cachedMarsLaunchPts.removeAll(keepingCapacity: true)
        marsLastHUDEmit = -1
        emitMarsTransferState()
        requestRender()
    }

    public func jumpHalleyToPerihelion() {
        let h = SolarSystemPhenomenaCatalog.halleyOrbit
        let m = 0.08 // Just past perihelion so tail streams dramatically
        let targetAngleDiff = m - Double(h.initialMeanAnomalyRad)
        let tOffset = targetAngleDiff / Double(h.angularSpeed)
        solarSystemTime = tOffset >= 0 ? tOffset : (tOffset + (2.0 * .pi) / Double(h.angularSpeed))
        focusOrreryPoint(SphereMath.eccentricOrbitPosition(h, timeSec: solarSystemTime), distance: 12.5)
        requestRender()
    }

    public func focusPlutoInOrrery() {
        let p = SphereMath.eccentricOrbitPosition(SolarSystemPhenomenaCatalog.plutoOrbit, timeSec: solarSystemTime)
        focusOrreryPoint(p, distance: 32.0)
        requestRender()
    }

    private func focusOrreryPoint(_ worldPoint: SIMD3<Float>, distance targetDist: Float) {
        let dir = simd_length(worldPoint) > 1e-4 ? simd_normalize(worldPoint) : SIMD3<Float>(0, 0, 1)
        targetYaw = atan2(dir.x, dir.z)
        targetPitch = max(0.32, min(0.85, asin(max(-0.9, min(0.9, dir.y))) + 0.34))
        targetDistance = targetDist
    }

    public func updateWeatherPrecip(pngData: Data) {
        weatherFallbackLoaded = true
        let dev = device
        let queue = commandQueue
        Task.detached(priority: .userInitiated) {
            guard let decoded = Self.decodeImageToRGBA(imageData: pngData) else { return }
            await MainActor.run { [weak self] in
                guard let self else { return }
                let tex = Self.makeRGBA8Texture(
                    device: dev,
                    bytes: decoded.rgba,
                    width: decoded.width,
                    height: decoded.height,
                    mipmapped: decoded.width > 1 || decoded.height > 1,
                    commandQueue: queue
                )
                self.weatherPrecipTex = tex
                self.requestRender()
            }
        }
    }

    public func updateWeatherGrid(_ grid: GlobalWeatherGrid) {
        weatherGridTex = Self.makeRGBA8Texture(device: device, bytes: grid.rgbaBytes, width: grid.width, height: grid.height)
        requestRender()
    }

    func setPauseState(external: Bool, occluded: Bool) {
        let wasBlocked = isExternallyPaused || isWindowOccluded
        isExternallyPaused = external
        isWindowOccluded = occluded
        if external || occluded {
            isUserDragging = false
        }
        updateRenderLoopMode()
        if wasBlocked && !isExternallyPaused && !isWindowOccluded {
            requestRender()
        }
    }

    func requestRender() {
        guard let view = hostedView, !isExternallyPaused, !isWindowOccluded else { return }
        updateRenderLoopMode()
        if view.isPaused {
            view.enableSetNeedsDisplay = true
            view.setNeedsDisplay(view.bounds)
        }
    }

    private func isActivelyAnimating() -> Bool {
        if isUserDragging || targetYaw != nil || targetPitch != nil || targetDistance != nil { return true }
        if abs(velocityYaw) > 1e-5 || abs(velocityPitch) > 1e-5 { return true }
        if !isSolarSystemView && morphT < 0.999 { return true }
        if isSolarSystemView {
            if modeTransitionT < 0.999 || simd_length_squared(targetCameraTarget - cameraTarget) > 1e-6 { return true }
            let lineupGoal: Float = isSizeLineupActive ? 1.0 : 0.0
            if abs(lineupGoal - lineupVisibility) > 0.001 { return true }
            if isSolarEventActive && solarEventState.isSweeping { return true }
            if !isSolarSystemPaused && !isSolarEventActive && !isSizeLineupActive { return true }
            return false
        }
        let cutawayTarget: Float = (projection == .globe3D && overlays.interiorCutaway) ? 1.0 : 0.0
        if abs(cutawayTarget - cutawayProgress) > 0.001 { return true }
        if isEarthEclipseActive && solarEventState.isSweeping { return true }
        if projection == .globe3D && !isAutoRotatePaused { return true }
        return false
    }

    private func updateRenderLoopMode() {
        guard let view = hostedView else { return }
        if isExternallyPaused || isWindowOccluded {
            view.enableSetNeedsDisplay = false
            view.isPaused = true
            return
        }
        let active = isActivelyAnimating()
        let staticFlat = !isSolarSystemView && projection != .globe3D && morphT >= 0.999 && !active && !overlays.weather
        let staticPausedOrrery = isSolarSystemView && isSolarSystemPaused && !active
        if staticFlat || staticPausedOrrery {
            view.enableSetNeedsDisplay = true
            view.isPaused = true
            return
        }
        view.enableSetNeedsDisplay = false
        view.isPaused = false
        let targetFPS = active ? 120 : 30
        if view.preferredFramesPerSecond != targetFPS {
            view.preferredFramesPerSecond = targetFPS
        }
    }

    public func setActiveBody(_ body: PlanetaryBody) {
        isSolarSystemView = false
        isSolarEventActive = false
        isSizeLineupActive = false
        cameraTarget = .zero
        targetCameraTarget = .zero
        clearTransientHighlights()
        bodySpinDeg = 0
        activeBody = body
        var names: [String] = []
        if let day = body.dayTextureName { names.append(day) }
        if let night = body.nightTextureName { names.append(night) }
        if let terrain = body.terrainTextureName { names.append(terrain) }
        if let parent = activeParentBody {
            if let day = parent.dayTextureName { names.append(day) }
            if let night = parent.nightTextureName { names.append(night) }
        }
        preloadTexturesAsync(names)
        requestRender()
    }

    // MARK: - Pointer Ray & Screen Projection

    public func rayFromViewPoint(_ pt: CGPoint, viewSize: CGSize) -> (origin: SIMD3<Float>, dir: SIMD3<Float>) {
        let nx = Float((pt.x / max(1, viewSize.width)) * 2.0 - 1.0)
        // AppKit view coordinates have y=0 at bottom; NDC also has y=-1 bottom, y=+1 top
        let ny = Float((pt.y / max(1, viewSize.height)) * 2.0 - 1.0)
        let near4 = lastInvViewProj * SIMD4(nx, ny, 0.0, 1.0)
        let far4 = lastInvViewProj * SIMD4(nx, ny, 1.0, 1.0)
        let near = SIMD3(near4.x, near4.y, near4.z) / max(1e-6, near4.w)
        let far = SIMD3(far4.x, far4.y, far4.z) / max(1e-6, far4.w)
        return (lastEye, simd_normalize(far - near))
    }

    public func solarSystemBodyAtViewPoint(_ pt: CGPoint, viewSize: CGSize) -> PlanetaryBody? {
        guard isSolarSystemView else { return nil }
        let ray = rayFromViewPoint(pt, viewSize: viewSize)
        let snap = lastOrrerySnapshot ?? computeOrreryFrameSnapshot()
        var bestBody: PlanetaryBody?
        var bestDist = Float.greatestFiniteMagnitude
        for (idx, spec) in SolarSystemCatalog.orrerySpecs.enumerated() {
            let pos = snap.bodyPositions[idx]
            let r = snap.bodyRadii[idx]
            let minHit: Float = isSizeLineupActive ? max(r * 1.35, 0.08) : max(r * 1.5, 0.44)
            let hitRadius = spec.orbitRadius == 0 ? r : minHit
            if let t = SphereMath.raySphereDistance(rayOrigin: ray.origin, rayDirection: ray.dir, center: pos, radius: hitRadius),
               t < bestDist {
                bestDist = t
                bestBody = SolarSystemCatalog.body(id: spec.bodyID)
            }
        }
        if let mPos = snap.moonPos {
            if let t = SphereMath.raySphereDistance(rayOrigin: ray.origin, rayDirection: ray.dir, center: mPos, radius: max(snap.moonRadius * 1.6, 0.14)),
               t < bestDist {
                bestDist = t
                bestBody = SolarSystemCatalog.body(id: "moon")
            }
        }
        if plutoUnlocked, let pPos = snap.plutoPos {
            let pHit: Float = isSizeLineupActive ? max(snap.plutoRadius * 2.2, 0.08) : 0.56
            if let t = SphereMath.raySphereDistance(rayOrigin: ray.origin, rayDirection: ray.dir, center: pPos, radius: pHit),
               t < bestDist {
                bestDist = t
                bestBody = SolarSystemCatalog.pluto
            }
        }
        return bestBody
    }

    public func isHalleyCometAtViewPoint(_ pt: CGPoint, viewSize: CGSize) -> Bool {
        guard isSolarSystemView, halleyUnlocked, !isSizeLineupActive else { return false }
        let ray = rayFromViewPoint(pt, viewSize: viewSize)
        let pos = SphereMath.eccentricOrbitPosition(SolarSystemPhenomenaCatalog.halleyOrbit, timeSec: solarSystemTime)
        return SphereMath.raySphereDistance(rayOrigin: ray.origin, rayDirection: ray.dir, center: pos, radius: 0.65) != nil
    }

    public func orbitingMoonAtViewPoint(_ pt: CGPoint, viewSize: CGSize) -> PlanetaryBody? {
        guard !isSolarSystemView, projection == .globe3D, (overlays.moons || isEarthEclipseActive), activeBody.capabilities.contains(.moons) else { return nil }
        let ray = rayFromViewPoint(pt, viewSize: viewSize)
        let planetDist = SphereMath.raySphereDistance(rayOrigin: ray.origin, rayDirection: ray.dir, center: .zero, radius: 1.0) ?? .greatestFiniteMagnitude
        let solarDir = currentBodySolarDir()
        var bestMoon: PlanetaryBody?
        var bestDist = planetDist
        for moon in SolarSystemCatalog.moons(of: activeBody.id) {
            let mp = activeMoonPosition(moon, timeSec: lastElapsed, solarDir: solarDir)
            guard !SphereMath.isOccludedByUnitSphere(point: mp, from: ray.origin) else { continue }
            let hitRadius = max(activeMoonScale(moon) * 1.35, 0.085)
            if let t = SphereMath.raySphereDistance(rayOrigin: ray.origin, rayDirection: ray.dir, center: mp, radius: hitRadius),
               t < bestDist {
                bestDist = t
                bestMoon = moon
            }
        }
        return bestMoon
    }

    public func parentBodyAtViewPoint(_ pt: CGPoint, viewSize: CGSize) -> PlanetaryBody? {
        guard !isSolarSystemView, projection == .globe3D, overlays.parentBody, let parent = activeParentBody else { return nil }
        let ray = rayFromViewPoint(pt, viewSize: viewSize)
        let moonDist = SphereMath.raySphereDistance(rayOrigin: ray.origin, rayDirection: ray.dir, center: .zero, radius: 1.0) ?? .greatestFiniteMagnitude
        let layout = SphereMath.parentWorldLayout(for: activeBody, parent: parent)
        let pos = SphereMath.parentWorldPosition(distance: layout.distance, bodySpinRad: bodySpinRad)
        if let t = SphereMath.raySphereDistance(rayOrigin: ray.origin, rayDirection: ray.dir, center: pos, radius: layout.radius * 1.08),
           t < moonDist {
            return parent
        }
        return nil
    }

    public func backgroundSunAtViewPoint(_ pt: CGPoint, viewSize: CGSize) -> PlanetaryBody? {
        guard !isSolarSystemView,
              projection == .globe3D,
              (overlays.dayNight || isEarthEclipseActive),
              activeBody.capabilities.contains(.dayNight) else { return nil }
        let ray = rayFromViewPoint(pt, viewSize: viewSize)
        let solarDir = currentBodySolarDir()
        let layout = SphereMath.backgroundSunLayout(for: activeBody)
        let sunPos = SphereMath.backgroundSunPosition(solarDir: solarDir, distance: layout.distance)
        guard let sunDist = SphereMath.raySphereDistance(rayOrigin: ray.origin, rayDirection: ray.dir, center: sunPos, radius: layout.radius * 1.35) else {
            return nil
        }
        if let bodyDist = SphereMath.raySphereDistance(rayOrigin: ray.origin, rayDirection: ray.dir, center: .zero, radius: 1.0),
           bodyDist < sunDist {
            return nil
        }
        if (overlays.moons || isEarthEclipseActive) && activeBody.capabilities.contains(.moons) {
            for moon in SolarSystemCatalog.moons(of: activeBody.id) {
                let mp = activeMoonPosition(moon, timeSec: lastElapsed, solarDir: solarDir)
                if let mDist = SphereMath.raySphereDistance(rayOrigin: ray.origin, rayDirection: ray.dir, center: mp, radius: activeMoonScale(moon)),
                   mDist < sunDist {
                    return nil
                }
            }
        }
        if overlays.parentBody, let parent = activeParentBody {
            let pLayout = SphereMath.parentWorldLayout(for: activeBody, parent: parent)
            let pPos = SphereMath.parentWorldPosition(distance: pLayout.distance, bodySpinRad: bodySpinRad)
            if let pDist = SphereMath.raySphereDistance(rayOrigin: ray.origin, rayDirection: ray.dir, center: pPos, radius: pLayout.radius),
               pDist < sunDist {
                return nil
            }
        }
        return SolarSystemCatalog.sun
    }

    private func isSphereFullyOccludedByUnitSphere(center: SIMD3<Float>, radius: Float, from eye: SIMD3<Float>) -> Bool {
        let toCenter = center - eye
        let pDist = simd_length(toCenter)
        let eyeDist = simd_length(eye)
        guard pDist > eyeDist, eyeDist > 1.001, pDist > radius + 1e-4 else { return false }
        let cosSep = max(-1.0, min(1.0, simd_dot(toCenter / pDist, -eye / eyeDist)))
        let sep = acos(cosSep)
        let moonAng = asin(min(1.0, 1.0 / eyeDist))
        let parentAng = asin(min(1.0, radius / pDist))
        return sep + parentAng <= moonAng
    }

    private func isLocalDirInCutaway(_ localDir: SIMD3<Float>) -> Bool {
        guard !isSolarSystemView, projection == .globe3D, cutawayProgress > 0.005 else { return false }
        guard localDir.y > 0.0 && localDir.z > -0.001 && localDir.x > -0.001 else { return false }
        let lx = max(0.0, localDir.x)
        let lz = max(0.0, localDir.z)
        guard lx + lz >= 1e-6 else { return false }
        return atan2(lx, lz) < Self.smoothstep01(cutawayProgress) * (Float.pi * 0.5)
    }

    private func isPointInCutaway(lat: Double, lon: Double) -> Bool {
        isLocalDirInCutaway(SphereMath.latLonToUnitXYZ(latDeg: lat, lonDeg: lon))
    }

    private func projectedSurfacePinPoint(lat: Double, lon: Double, viewSize: CGSize, minDot: Float = 0.04, altitudeOffset: Float = 0.0015) -> CGPoint? {
        if isPointInCutaway(lat: lat, lon: lon) { return nil }
        let spinRad = projection == .globe3D ? bodySpinRad : 0
        let raw = MapProjections.project3D(
            point: GeoPoint(lat: lat, lon: lon),
            projection: projection,
            azimuthalOrigin: azimuthalOrigin,
            altitudeOffset: altitudeOffset
        )
        let worldPos = projection == .globe3D
            ? SphereMath.rotateY(raw, radians: spinRad)
            : SIMD3<Float>(raw.x, raw.y, max(0.004, altitudeOffset + 0.0025))
        if projection == .globe3D {
            let toEye = lastEye - worldPos
            let toEyeLen = simd_length(toEye)
            guard toEyeLen > 1e-4 else { return nil }
            let viewDir = toEye / toEyeLen
            if simd_dot(simd_normalize(worldPos), viewDir) <= minDot { return nil }
        }
        return projectToScreen(worldPos, viewSize: viewSize)
    }

    public func billboardAtViewPoint(_ pt: CGPoint, viewSize: CGSize, includeSky: Bool) -> InteractiveBillboardTarget? {
        guard viewSize.width > 1 && viewSize.height > 1 else { return nil }
        let cursor = CGPoint(x: pt.x, y: viewSize.height - pt.y)
        for box in lastInteractiveHitBoxes.reversed() where box.isSky == includeSky {
            if abs(cursor.x - box.centerPt.x) <= box.halfSizePt.width
                && abs(cursor.y - box.centerPt.y) <= box.halfSizePt.height {
                return box.target
            }
        }
        return nil
    }

    public func landmarkAtViewPoint(_ pt: CGPoint, viewSize: CGSize) -> PlanetaryLandmark? {
        guard !isSolarSystemView, overlays.wonders || showWondersForQuiz else { return nil }
        let landmarks = LandmarkCatalog.landmarks(for: activeBody.id)
        guard !landmarks.isEmpty else { return nil }
        let atlas = ensurePinAtlas()
        let showLabeled = landmarkLabelBlend() >= 0.5
        let cursor = CGPoint(x: pt.x, y: viewSize.height - pt.y)

        var best: PlanetaryLandmark?
        var bestDistSq = CGFloat.greatestFiniteMagnitude
        var bestPriority = -1

        for lm in landmarks {
            guard let sp = projectedSurfacePinPoint(lat: lm.lat, lon: lm.lon, viewSize: viewSize, minDot: 0.04) else { continue }
            let entry = (showLabeled ? atlas.labeled[lm.id] : nil) ?? atlas.iconOnly[lm.era]
            let pillSize = entry?.pillSizePt ?? CGSize(width: 18, height: 18)
            let anchor = entry?.anchorOffsetPt ?? .zero
            let cx = sp.x + anchor.x
            let cy = sp.y - anchor.y
            let hitHalfW = max(10.5, pillSize.width * 0.5 + 3.0)
            let hitHalfH = max(10.5, pillSize.height * 0.5 + 3.0)
            let dx = cursor.x - cx
            let dy = cursor.y - cy
            guard abs(dx) <= hitHalfW && abs(dy) <= hitHalfH else { continue }
            let priority = (lm.id == hoveredLandmarkID || lm.id == selectedLandmarkID) ? 1 : 0
            let distSq = dx * dx + dy * dy
            if priority > bestPriority || (priority == bestPriority && distSq < bestDistSq) {
                bestPriority = priority
                bestDistSq = distSq
                best = lm
            }
        }
        return best
    }

    public func microstateAtViewPoint(_ pt: CGPoint, viewSize: CGSize) -> Country? {
        guard !isSolarSystemView, activeBody.isEarth, microstateVisibilityAlpha() > 0.15 else { return nil }
        let cursor = CGPoint(x: pt.x, y: viewSize.height - pt.y)
        let maxR2: CGFloat = 10.5 * 10.5
        var best: Country?
        var bestDistSq = maxR2

        for ms in repository.microstates {
            guard let sp = projectedSurfacePinPoint(lat: ms.centroidLat, lon: ms.centroidLon, viewSize: viewSize, minDot: 0.04) else { continue }
            let dx = cursor.x - sp.x
            let dy = cursor.y - sp.y
            let d2 = dx * dx + dy * dy
            if d2 <= bestDistSq {
                bestDistSq = d2
                best = ms
            }
        }
        return best
    }

    public func geoPointAtViewPoint(_ pt: CGPoint, viewSize: CGSize) -> GeoPoint? {
        let ray = rayFromViewPoint(pt, viewSize: viewSize)
        if projection == .globe3D {
            guard let hit = SphereMath.raySphereIntersection(rayOrigin: ray.origin, rayDirection: ray.dir, radius: 1.0) else {
                return nil
            }
            let localHit = SphereMath.rotateY(hit, radians: -bodySpinRad)
            if isLocalDirInCutaway(localHit) { return nil }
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
        guard abs(ndc.x) <= 1.35, abs(ndc.y) <= 1.35, ndc.z >= 0.0, ndc.z <= 1.0 else { return nil }
        // Convert to SwiftUI top-left origin coordinate space
        let sx = Double((ndc.x + 1.0) * 0.5) * Double(viewSize.width)
        let sy = Double((1.0 - ndc.y) * 0.5) * Double(viewSize.height)
        return CGPoint(x: sx, y: sy)
    }

    private func projectedRadiusPt(center: SIMD3<Float>, radius: Float, viewSize: CGSize) -> CGFloat {
        let clipC = lastViewProj * SIMD4(center.x, center.y, center.z, 1.0)
        let clipT = lastViewProj * SIMD4(center.x, center.y + radius, center.z, 1.0)
        guard clipC.w > 0.05, clipT.w > 0.05 else { return 12.0 }
        let ndcCy = clipC.y / clipC.w
        let ndcTy = clipT.y / clipT.w
        return CGFloat(abs(ndcTy - ndcCy) * 0.5) * viewSize.height
    }

    // MARK: - MTKViewDelegate

    private func syncDrawableMetrics(for view: MTKView) {
        currentViewSize = view.bounds.size
        let dw = Float(max(1.0, view.drawableSize.width))
        let dh = Float(max(1.0, view.drawableSize.height))
        currentDrawableSize = SIMD2(dw, dh)
        currentBackingScale = max(1.0, min(4.0, dw / Float(max(1.0, view.bounds.width))))
    }

    public func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        syncDrawableMetrics(for: view)
    }

    public func draw(in view: MTKView) {
        let now = CACurrentMediaTime()
        let dt = Float(min(0.05, max(0.001, now - lastFrameTime)))
        lastFrameTime = now
        let elapsed = now - startTime
        lastElapsed = elapsed
        if isSolarSystemView {
            if !isSolarSystemPaused && !isSolarEventActive && !isSizeLineupActive {
                solarSystemTime += Double(dt)
            }
            if modeTransitionT < 1.0 {
                modeTransitionT = min(1.0, modeTransitionT + dt / 0.72)
            }
            let lineupGoal: Float = isSizeLineupActive ? 1.0 : 0.0
            if abs(lineupGoal - lineupVisibility) > 0.001 {
                let step = dt / 0.55
                lineupVisibility = lineupGoal > lineupVisibility ? min(lineupGoal, lineupVisibility + step) : max(lineupGoal, lineupVisibility - step)
            } else {
                lineupVisibility = lineupGoal
            }
            if isSolarEventActive && solarEventState.isSweeping {
                advanceSolarEventSweep(dt: dt, elapsed: elapsed)
            }
        } else {
            if isEarthEclipseActive && solarEventState.isSweeping {
                advanceSolarEventSweep(dt: dt, elapsed: elapsed)
            } else if projection == .globe3D && morphT >= 0.999 && !isAutoRotatePaused && !isUserDragging && targetYaw == nil && targetPitch == nil {
                bodySpinDeg = (bodySpinDeg + activeBody.visualAutoSpinDegPerSec * dt).truncatingRemainder(dividingBy: 360.0)
            }
        }
        syncDrawableMetrics(for: view)

        // Prepare pin atlas & lazy textures BEFORE acquiring a CAMetalDrawable so we never hold a drawable across I/O.
        if overlays.weather && !weatherFallbackLoaded {
            weatherFallbackLoaded = true
            let repo = repository
            let dev = device
            let queue = commandQueue
            Task.detached(priority: .userInitiated) {
                guard let pngData = repo.weatherFallbackPNGData(),
                      let decoded = Self.decodeImageToRGBA(imageData: pngData) else { return }
                await MainActor.run { [weak self] in
                    guard let self else { return }
                    self.weatherPrecipTex = Self.makeRGBA8Texture(
                        device: dev,
                        bytes: decoded.rgba,
                        width: decoded.width,
                        height: decoded.height,
                        mipmapped: decoded.width > 1 || decoded.height > 1,
                        commandQueue: queue
                    )
                    self.requestRender()
                }
            }
        }
        let preparedAtlas = ensurePinAtlas()
        if !isSolarSystemView && !measureWaypoints.isEmpty {
            _ = ensureWaypointAtlas(count: measureWaypoints.count)
        }
        if overlays.constellations,
           let selCon = selectedConstellationID,
           !Self.majorConstellationIDs.contains(selCon) {
            _ = ensureExtraConstellationSprite(id: selCon)
        }
        if isSolarSystemView && !isSizeLineupActive && overlays.marsLaunchWindow,
           marsLaunchEarthAngle != nil, let startT = marsLaunchStartTime {
            let rawFrac = marsTransferLockedProgress ?? min(1.0, max(0.0, (solarSystemTime - startT) / Self.marsTransferDurationSec))
            let day = Int((rawFrac * Double(MarsTransferState.cruiseDays)).rounded())
            _ = ensureTransferProbeSprite(day: day)
        }
        let earthEclipseOn = isEarthEclipseActive
        let dayNightEnabled = !isSolarSystemView && (overlays.dayNight || earthEclipseOn) && activeBody.capabilities.contains(.dayNight)
        let preparedDayTex = isSolarSystemView ? whiteFallbackTex : (activeBody.dayTextureName.flatMap { textureOrAsyncLoad(named: $0) } ?? whiteFallbackTex)
        let preparedNightTex = isSolarSystemView ? whiteFallbackTex : (activeBody.nightTextureName.flatMap { textureOrAsyncLoad(named: $0) } ?? whiteFallbackTex)
        let preparedTerrainTex = (!isSolarSystemView && overlays.terrain && activeBody.capabilities.contains(.terrain))
            ? (activeBody.terrainTextureName.flatMap { textureOrAsyncLoad(named: $0) } ?? preparedDayTex)
            : preparedDayTex
        let preparedSunTex = (dayNightEnabled && (projection == .globe3D || fromProjection == .globe3D))
            ? (textureOrAsyncLoad(named: "sun_day") ?? whiteFallbackTex)
            : whiteFallbackTex

        let waitTimeout: DispatchTime = view.isPaused ? (.now() + .milliseconds(16)) : .now()
        guard inFlightSemaphore.wait(timeout: waitTimeout) == .success else {
            if view.isPaused { view.setNeedsDisplay(view.bounds) }
            return
        }
        guard let drawable = view.currentDrawable,
              let passDesc = view.currentRenderPassDescriptor,
              let cmd = commandQueue.makeCommandBuffer(),
              let enc = cmd.makeRenderCommandEncoder(descriptor: passDesc) else {
            inFlightSemaphore.signal()
            return
        }
        cmd.addCompletedHandler { [inFlightSemaphore] _ in
            inFlightSemaphore.signal()
        }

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
                if p >= 1.0,
                   let earthSpec = SolarSystemCatalog.orrerySpecByID["earth"],
                   let marsSpec = SolarSystemCatalog.orrerySpecByID["mars"] {
                    marsTransferLockedProgress = 1.0
                    let marsPos = SphereMath.solarSystemBodyPosition(marsSpec, timeSec: solarSystemTime)
                    let probePos = SphereMath.hohmannTransferPosition(
                        launchEarthAngle: marsLaunchEarthAngle ?? 0,
                        r1: earthSpec.orbitRadius,
                        r2: marsSpec.orbitRadius,
                        fraction: 1.0
                    )
                    let missDist = simd_distance(marsPos, probePos)
                    marsTransferOutcome = missDist < 1.35 ? "Mars Intercept Achieved!" : String(format: "Missed Mars (%.1f u off) — Align 44°!", missDist)
                    marsLastHUDEmit = -1
                }
            }
            if elapsed - marsLastHUDEmit >= 0.12 && (!isSolarSystemPaused || marsLastHUDEmit < 0) {
                emitMarsTransferState()
            }
        }

        // Smooth morph animation (two-stage sphere bridge between ±180°-cut flat maps and antipode-cut Azimuthal)
        let useAzimuthalBridge = !isSolarSystemView
            && fromProjection != projection
            && fromProjection != .globe3D
            && projection != .globe3D
            && (fromProjection == .azimuthalEquidistant || projection == .azimuthalEquidistant)
        let morphDuration: Float = useAzimuthalBridge ? 0.62 : 0.45
        if morphT < 1.0 {
            morphT = min(1.0, morphT + dt / morphDuration)
        }
        let easedMorph = morphT * morphT * (3.0 - 2.0 * morphT)

        // Smooth fly-to / frame-rate-independent inertial orbit damping
        if let ty = targetYaw, let tp = targetPitch {
            let diffY = remainder(ty - yaw, 2.0 * .pi)
            yaw += diffY * min(1.0, dt * 6.5)
            pitch += (tp - pitch) * min(1.0, dt * 6.5)
            if abs(diffY) < 0.002 && abs(tp - pitch) < 0.002 { targetYaw = nil; targetPitch = nil }
        } else if (isSolarSystemView || projection == .globe3D) && !isUserDragging {
            let step = dt * 60.0
            yaw += velocityYaw * step
            pitch = max(-1.48, min(1.48, pitch + velocityPitch * step))
            let damp = pow(Float(0.90), step)
            velocityYaw *= damp
            velocityPitch *= damp
            if abs(velocityYaw) < 1e-5 { velocityYaw = 0 }
            if abs(velocityPitch) < 1e-5 { velocityPitch = 0 }
        }
        if let td = targetDistance {
            distance += (td - distance) * min(1.0, dt * 6.5)
            if abs(td - distance) < 0.004 { targetDistance = nil }
        }
        if isSolarSystemView {
            let diffT = targetCameraTarget - cameraTarget
            if simd_length_squared(diffT) > 1e-6 {
                cameraTarget += diffT * min(1.0, dt * 6.5)
            } else {
                cameraTarget = targetCameraTarget
            }
        } else {
            cameraTarget = .zero
            targetCameraTarget = .zero
        }

        let aspect = Float(max(1.0, view.drawableSize.width) / max(1.0, view.drawableSize.height))
        let projM = SphereMath.perspective(
            fovyRadians: 42.0 * Float(SphereMath.degToRad),
            aspect: aspect,
            near: isSolarSystemView ? (distance < 5.0 ? 0.12 : 0.25) : 0.1,
            far: isSolarSystemView ? 160.0 : 100.0
        )
        let effFrom: MapProjection
        let effTo: MapProjection
        let effT: Float
        let surfaceFlatFade: Float
        let cameraFlatFade: Float
        let usePolarMesh: Bool
        if isSolarSystemView {
            effFrom = fromProjection
            effTo = projection
            effT = easedMorph
            surfaceFlatFade = 0.0
            cameraFlatFade = 0.0
            usePolarMesh = false
        } else if useAzimuthalBridge && morphT < 1.0 {
            if morphT < 0.5 {
                let s = morphT * 2.0
                let e = s * s * (3.0 - 2.0 * s)
                effFrom = fromProjection
                effTo = .globe3D
                effT = e
                surfaceFlatFade = 1.0 - e
                usePolarMesh = (fromProjection == .azimuthalEquidistant)
            } else {
                let s = (morphT - 0.5) * 2.0
                let e = s * s * (3.0 - 2.0 * s)
                effFrom = .globe3D
                effTo = projection
                effT = e
                surfaceFlatFade = e
                usePolarMesh = (projection == .azimuthalEquidistant)
            }
            cameraFlatFade = 1.0
        } else {
            effFrom = fromProjection
            effTo = projection
            effT = easedMorph
            let fromFlat: Float = (fromProjection == .globe3D) ? 0.0 : 1.0
            let toFlat: Float = (projection == .globe3D) ? 0.0 : 1.0
            surfaceFlatFade = fromFlat + (toFlat - fromFlat) * easedMorph
            cameraFlatFade = surfaceFlatFade
            usePolarMesh = (projection == .azimuthalEquidistant)
                || (fromProjection == .azimuthalEquidistant && morphT < 1.0)
        }

        let orbitOrigin = isSolarSystemView ? cameraTarget : SIMD3<Float>.zero
        let globeEye = orbitOrigin + SIMD3<Float>(
            distance * cos(pitch) * sin(yaw),
            distance * sin(pitch),
            distance * cos(pitch) * cos(yaw)
        )
        let flatEye = SIMD3<Float>(panX, panY, max(1.3, distance * 1.05))
        let eye = simd_mix(globeEye, flatEye, SIMD3(repeating: cameraFlatFade))
        let target = simd_mix(orbitOrigin, SIMD3<Float>(panX, panY, 0), SIMD3(repeating: cameraFlatFade))
        let viewM = SphereMath.lookAt(eye: eye, target: target)
        let viewProj = projM * viewM
        lastViewProj = viewProj
        lastInvViewProj = simd_inverse(viewProj)
        lastEye = eye

        let solarDir = (!isSolarSystemView && (dayNightEnabled || overlays.moons || earthEclipseOn)) ? currentBodySolarDir(flatFade: surfaceFlatFade) : SIMD3<Float>(0, 0, 1)
        let earthEclipseMoonPos: SIMD3<Float>? = earthEclipseOn
            ? SphereMath.earthViewEclipseMoonPosition(solarDir: solarDir, preset: solarEventState.preset, phase: solarEventState.phase)
            : nil
        let earthEclipseMoonRadius: Float = solarEventState.preset == .lunarEclipse ? 0.21 : 0.19

        var u = GlobeUniforms()
        u.viewProj = viewProj
        u.cameraPos = SIMD4(eye.x, eye.y, eye.z, Float(elapsed))
        u.solarDir = SIMD4(solarDir.x, solarDir.y, solarDir.z, dayNightEnabled ? 1.0 : 0.0)
        u.atmosphereColor = SIMD4(activeBody.atmosphereColor.x, activeBody.atmosphereColor.y, activeBody.atmosphereColor.z, activeBody.atmosphereIntensity)
        u.ringParams = SIMD4(activeBody.ringInnerRadius, activeBody.ringOuterRadius, activeBody.hasRings ? 1.0 : 0.0, Float(activeBody.axialTiltDeg * SphereMath.degToRad))
        u.projectionParams = SIMD4(Float(effFrom.shaderIndex), Float(effTo.shaderIndex), effT, surfaceFlatFade)
        u.azimuthalOrigin = SIMD4(
            Float(azimuthalOrigin.lat), Float(azimuthalOrigin.lon),
            overlays.terrain && activeBody.capabilities.contains(.terrain) ? 1.0 : 0.0,
            overlays.weather && activeBody.capabilities.contains(.weather) ? 1.0 : 0.0
        )
        u.overlayFlags = SIMD4(
            overlays.timeZones && activeBody.capabilities.contains(.timeZones) ? 1.0 : 0.0,
            0.0,
            activeBody.nightTextureName != nil ? 1.0 : 0.0,
            activeBody.terrainTextureName != nil ? 1.0 : 0.0
        )
        u.highlightIDs = SIMD4(UInt32(selectedCountryID), UInt32(hoveredCountryID), UInt32(quizCorrectCountryID), UInt32(quizWrongCountryID))
        let countryMapOn = !isSolarSystemView && overlays.countryMap && activeBody.capabilities.contains(.countries) && !activeBody.isStar
        u.shaderStyle = SIMD4(shaderStyleIndex(for: activeBody), hoveredTZByte, activeBody.capabilities.contains(.countries) ? 1 : 0, 0)
        if earthEclipseOn && solarEventState.preset == .solarEclipse, let mPos = earthEclipseMoonPos {
            u.shadowCaster = SIMD4(mPos.x, mPos.y, mPos.z, earthEclipseMoonRadius * 1.18)
            u.shadowStyle = SIMD4(0.68, 0.95, 0.0, countryMapOn ? 1.0 : 0.0)
        } else {
            u.shadowStyle = SIMD4(0, 0, 0, countryMapOn ? 1.0 : 0.0)
        }
        u.accentTint = SIMD4(activeBody.accentTint.x, activeBody.accentTint.y, activeBody.accentTint.z, 1.0)
        u.modelOffset = SIMD4(0, 0, 0, (useAzimuthalBridge && morphT < 1.0) ? 0.0 : bodySpinDeg)
        let bodyLayers = activeBody.interiorLayers
        let innerCoreR = bodyLayers.first?.outerRadiusFraction ?? 0.25
        u.cutawayParams = SIMD4(easedCutaway, 0, 0, innerCoreR)

        // Rebuild only the specific dynamic GPU buffers whose inputs actually changed
        rebuildDynamicBuffers()
        lastInteractiveHitBoxes.removeAll(keepingCapacity: true)

        // 1. Starfield & Constellations (3D Space view only; constellation labels sit in sky behind planets)
        if cameraFlatFade < 0.9 {
            enc.setDepthStencilState(depthAlwaysState)
            enc.setRenderPipelineState(starPipeline)
            enc.setVertexBuffer(starBuffer, offset: 0, index: 0)
            enc.setVertexBytes(&u, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.drawPrimitives(type: .point, vertexStart: 0, vertexCount: starCount)

            if overlays.constellations, let cb = constellationBuffer, constellationVertexCount > 1 {
                enc.setRenderPipelineState(worldLinePipeline)
                enc.setVertexBytes(&u, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                drawLines(enc: enc, buffer: cb, vertexCount: constellationVertexCount, widthPt: 1.05)
                if let hlVerts = makeHighlightedConstellationVertices(),
                   let hlBuf = uploadToRingBuffer(hlVerts, pool: &constellationHighlightBuffers, minBytes: 4096) {
                    drawLines(enc: enc, buffer: hlBuf, vertexCount: hlVerts.count, widthPt: 1.25)
                }
                if isSolarSystemView || cameraFlatFade < 0.3 {
                    drawSkyConstellationBillboards(enc: enc, uniforms: u, atlas: preparedAtlas, flatFade: cameraFlatFade)
                }
            }
        }

        let orrerySnapshot: OrreryFrameSnapshot?
        if isSolarSystemView {
            let snap = computeOrreryFrameSnapshot()
            lastOrrerySnapshot = snap
            orrerySnapshot = snap
            encodeSolarSystemPasses(enc: enc, baseUniforms: u, snapshot: snap)
        } else {
            orrerySnapshot = nil
            // 2. Primary Celestial Body
            let dayTex = preparedDayTex
            let nightTex = preparedNightTex
            let terrainTex = preparedTerrainTex

            var bodyU = u
            bodyU.shaderStyle.w = usePolarMesh ? 3 : 0
            enc.setDepthStencilState(depthWriteState)
            enc.setRenderPipelineState(bodyPipeline)
            if easedCutaway <= 0.005 {
                enc.setFrontFacing(.counterClockwise)
                enc.setCullMode(.back)
            }
            enc.setVertexBuffer(usePolarMesh ? azimuthalVertexBuffer : bodyVertexBuffer, offset: 0, index: 0)
            enc.setVertexBytes(&bodyU, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.setFragmentBytes(&bodyU, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.setFragmentTexture(dayTex, index: 0)
            enc.setFragmentTexture(nightTex, index: 1)
            enc.setFragmentTexture(terrainTex, index: 2)
            enc.setFragmentTexture(countryMaskTex, index: 3)
            enc.setFragmentTexture(timezoneMaskTex, index: 4)
            enc.setFragmentTexture(weatherPrecipTex, index: 5)
            enc.setFragmentTexture(weatherGridTex, index: 6)
            enc.drawIndexedPrimitives(
                type: .triangle,
                indexCount: usePolarMesh ? azimuthalIndexCount : bodyIndexCount,
                indexType: .uint16,
                indexBuffer: usePolarMesh ? azimuthalIndexBuffer : bodyIndexBuffer,
                indexBufferOffset: 0
            )
            if easedCutaway <= 0.005 {
                enc.setCullMode(.none)
            }

            // 2b. Animated 3D Planetary Interior Cutaway Faces & Protruding Inner Core
            if easedCutaway > 0.005 && cameraFlatFade < 0.05 {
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
                    enc.setFrontFacing(.counterClockwise)
                    enc.setCullMode(.back)
                    enc.setVertexBuffer(secondaryBodyVertexBuffer, offset: 0, index: 0)
                    enc.setVertexBytes(&cu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                    enc.setFragmentBytes(&cu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                    enc.drawIndexedPrimitives(type: .triangle, indexCount: secondaryBodyIndexCount, indexType: .uint16, indexBuffer: secondaryBodyIndexBuffer, indexBufferOffset: 0)
                    enc.setCullMode(.none)
                }
            }

            // 3. Orbiting Moons / Natural Satellites (always bind bodyPipeline + secondaryBodyVertexBuffer)
            if (overlays.moons || earthEclipseOn) && cameraFlatFade < 0.7 && activeBody.capabilities.contains(.moons) {
                let moons = SolarSystemCatalog.moons(of: activeBody.id)
                enc.setDepthStencilState(depthWriteState)
                enc.setRenderPipelineState(bodyPipeline)
                enc.setFrontFacing(.counterClockwise)
                enc.setCullMode(.back)
                enc.setVertexBuffer(secondaryBodyVertexBuffer, offset: 0, index: 0)
                for moon in moons {
                    let pos = activeMoonPosition(moon, timeSec: elapsed, solarDir: solarDir)
                    let mScale = activeMoonScale(moon)
                    var mu = u
                    mu.shaderStyle = SIMD4(shaderStyleIndex(for: moon), -1, 0, 1)
                    mu.accentTint = SIMD4(moon.accentTint.x, moon.accentTint.y, moon.accentTint.z, mScale)
                    mu.modelOffset = SIMD4(pos.x, pos.y, pos.z, earthEclipseOn ? 25.0 : 0.0)
                    mu.atmosphereColor = SIMD4(moon.atmosphereColor.x, moon.atmosphereColor.y, moon.atmosphereColor.z, moon.atmosphereIntensity)
                    mu.overlayFlags = SIMD4(0, 0, 0, 0)
                    mu.shadowCaster = .zero
                    mu.shadowStyle = .zero
                    if earthEclipseOn && moon.id == "moon" && solarEventState.preset == .lunarEclipse {
                        mu.shadowCaster = SIMD4(0, 0, 0, SphereMath.earthLunarEclipseUmbraRadius)
                        mu.shadowStyle = SIMD4(0.48, 0.86, 0.94, 0.0)
                    }
                    let mTex = moon.dayTextureName.flatMap { textureOrAsyncLoad(named: $0) } ?? whiteFallbackTex
                    enc.setVertexBytes(&mu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                    enc.setFragmentBytes(&mu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                    enc.setFragmentTexture(mTex, index: 0)
                    enc.drawIndexedPrimitives(type: .triangle, indexCount: secondaryBodyIndexCount, indexType: .uint16, indexBuffer: secondaryBodyIndexBuffer, indexBufferOffset: 0)
                }
                enc.setCullMode(.none)
            }

            // 3b. Parent Planet visible in the sky of a tidally locked moon (e.g. Earth from the Moon)
            let parentCtx: (body: PlanetaryBody, pos: SIMD3<Float>, layout: SphereMath.ParentWorldLayout)? = {
                guard overlays.parentBody && cameraFlatFade < 0.7, let parent = activeParentBody else { return nil }
                let layout = SphereMath.parentWorldLayout(for: activeBody, parent: parent)
                let pos = SphereMath.parentWorldPosition(distance: layout.distance, bodySpinRad: bodySpinRad)
                return (parent, pos, layout)
            }()
            if let pCtx = parentCtx {
                let pBody = pCtx.body
                let baseSpin: Double = pBody.isEarth ? 165.0 : 0.0
                let pSpinDeg = Float((baseSpin + elapsed * Double(pBody.visualAutoSpinDegPerSec) * 0.85).truncatingRemainder(dividingBy: 360.0))
                var pu = u
                pu.solarDir = SIMD4(solarDir.x, solarDir.y, solarDir.z, (overlays.dayNight && pBody.capabilities.contains(.dayNight)) ? 1.0 : 0.0)
                pu.atmosphereColor = SIMD4(pBody.atmosphereColor.x, pBody.atmosphereColor.y, pBody.atmosphereColor.z, pBody.atmosphereIntensity)
                pu.azimuthalOrigin = .zero
                pu.overlayFlags = SIMD4(0, 0, pBody.nightTextureName != nil ? 1.0 : 0.0, 0)
                pu.highlightIDs = .zero
                pu.shaderStyle = SIMD4(shaderStyleIndex(for: pBody), -1, pBody.capabilities.contains(.countries) ? 1 : 0, 1)
                pu.accentTint = SIMD4(pBody.accentTint.x, pBody.accentTint.y, pBody.accentTint.z, pCtx.layout.radius)
                pu.modelOffset = SIMD4(pCtx.pos.x, pCtx.pos.y, pCtx.pos.z, pSpinDeg)
                pu.cutawayParams = .zero
                pu.shadowCaster = .zero
                pu.shadowStyle = .zero
                let pDayTex = pBody.dayTextureName.flatMap { textureOrAsyncLoad(named: $0) } ?? whiteFallbackTex
                let pNightTex = pBody.nightTextureName.flatMap { textureOrAsyncLoad(named: $0) } ?? whiteFallbackTex
                enc.setDepthStencilState(depthWriteState)
                enc.setRenderPipelineState(bodyPipeline)
                enc.setFrontFacing(.counterClockwise)
                enc.setCullMode(.back)
                enc.setVertexBuffer(bodyVertexBuffer, offset: 0, index: 0)
                enc.setVertexBytes(&pu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                enc.setFragmentBytes(&pu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                enc.setFragmentTexture(pDayTex, index: 0)
                enc.setFragmentTexture(pNightTex, index: 1)
                enc.setFragmentTexture(pDayTex, index: 2)
                enc.setFragmentTexture(countryMaskTex, index: 3)
                enc.drawIndexedPrimitives(type: .triangle, indexCount: bodyIndexCount, indexType: .uint16, indexBuffer: bodyIndexBuffer, indexBufferOffset: 0)
                enc.setCullMode(.none)
            }

            // 3c. Distant Background Sun when Day / Night lighting is enabled in 3D Globe view
            let backgroundSunCtx: (pos: SIMD3<Float>, radius: Float, coronaIntensity: Float, flatFade: Float)? = {
                guard dayNightEnabled && cameraFlatFade < 0.65 else { return nil }
                let sunFade = max(0.0, min(1.0, 1.0 - cameraFlatFade / 0.65))
                let layout = SphereMath.backgroundSunLayout(for: activeBody)
                let pos = SphereMath.backgroundSunPosition(solarDir: solarDir, distance: layout.distance)
                return (pos, layout.radius * sunFade, layout.coronaIntensity, 1.0 - sunFade)
            }()
            if let sCtx = backgroundSunCtx, sCtx.radius > 0.005 {
                let sun = SolarSystemCatalog.sun
                let sunSpinDeg = Float((elapsed * 4.0).truncatingRemainder(dividingBy: 360.0))
                var su = u
                su.azimuthalOrigin = .zero
                su.overlayFlags = .zero
                su.highlightIDs = .zero
                su.shaderStyle = SIMD4(1, -1, 0, 1)
                su.accentTint = SIMD4(sun.accentTint.x, sun.accentTint.y, sun.accentTint.z, sCtx.radius)
                su.modelOffset = SIMD4(sCtx.pos.x, sCtx.pos.y, sCtx.pos.z, sunSpinDeg)
                su.cutawayParams = .zero
                su.shadowCaster = .zero
                su.shadowStyle = SIMD4(0, 0, 0, 2.0)
                enc.setDepthStencilState(depthWriteState)
                enc.setRenderPipelineState(bodyPipeline)
                enc.setFrontFacing(.counterClockwise)
                enc.setCullMode(.back)
                enc.setVertexBuffer(secondaryBodyVertexBuffer, offset: 0, index: 0)
                enc.setVertexBytes(&su, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                enc.setFragmentBytes(&su, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                enc.setFragmentTexture(preparedSunTex, index: 0)
                enc.drawIndexedPrimitives(type: .triangle, indexCount: secondaryBodyIndexCount, indexType: .uint16, indexBuffer: secondaryBodyIndexBuffer, indexBufferOffset: 0)
                enc.setCullMode(.none)
            }

            // 4. Projected Vector Overlays (Borders, Time Zones, Flight Routes, Area Polygon)
            enc.setDepthStencilState(depthReadOnlyState)
            enc.setRenderPipelineState(projectedLinePipeline)
            enc.setVertexBytes(&u, length: MemoryLayout<GlobeUniforms>.stride, index: 1)

            if (overlays.borders || countryMapOn) && activeBody.capabilities.contains(.borders) {
                let color = countryMapOn
                    ? SIMD4<Float>(0.24, 0.31, 0.38, 0.78)
                    : SIMD4<Float>(0.88, 0.94, 1.0, 0.56)
                drawLines(enc: enc, buffer: borderLineBuffer, vertexCount: borderVertexCount, color: color, altOffset: 0.0022, widthPt: countryMapOn ? 1.05 : 0.85)
            }
            if overlays.timeZones && activeBody.capabilities.contains(.timeZones) {
                drawLines(enc: enc, buffer: timezoneLineBuffer, vertexCount: timezoneVertexCount, color: SIMD4<Float>(0.36, 0.86, 1.0, 0.42), altOffset: 0.0028, widthPt: 0.85)
            }
            if let gBuf = routeGeodesicBuffer, routeGeodesicCount > 1 {
                drawLines(enc: enc, buffer: gBuf, vertexCount: routeGeodesicCount, color: SIMD4<Float>(0.24, 0.92, 1.0, 0.95), altOffset: 0.012, widthPt: 1.75)
            }
            if let rBuf = routeRhumbBuffer, routeRhumbCount > 1 {
                drawLines(enc: enc, buffer: rBuf, vertexCount: routeRhumbCount, color: SIMD4<Float>(1.0, 0.72, 0.24, 0.78), altOffset: 0.009, widthPt: 1.4, roundCaps: true)
            }
            if let aBuf = areaPolygonBuffer, areaPolygonCount > 1 {
                drawLines(enc: enc, buffer: aBuf, vertexCount: areaPolygonCount, color: SIMD4<Float>(0.36, 0.96, 0.68, 0.92), altOffset: 0.008, widthPt: 1.65)
            }

            // 5. 3D Orbits (Moon Ellipses, SpaceX Elevated Launch Arcs, Earth Eclipse Shadow Cones)
            if cameraFlatFade < 0.85 {
                enc.setRenderPipelineState(worldLinePipeline)
                enc.setVertexBytes(&u, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                if !earthEclipseOn, let oBuf = orbitRingsBuffer, orbitRingsVertexCount > 1 {
                    drawLines(enc: enc, buffer: oBuf, vertexCount: orbitRingsVertexCount, widthPt: 0.95)
                }
                if earthEclipseOn, let mPos = earthEclipseMoonPos {
                    let eclipseVerts = makeEarthEclipseLineVertices(solarDir: solarDir, moonPos: mPos, moonRadius: earthEclipseMoonRadius)
                    if let eBuf = uploadToRingBuffer(eclipseVerts, pool: &solarEventLineBuffers, minBytes: 4096) {
                        drawLines(enc: enc, buffer: eBuf, vertexCount: eclipseVerts.count, widthPt: 1.15)
                    }
                }
                if overlays.missions, let mBuf = missionOrbitsBuffer, missionOrbitsVertexCount > 1 {
                    drawLines(enc: enc, buffer: mBuf, vertexCount: missionOrbitsVertexCount, widthPt: 1.1)
                }
                if overlays.spaceXEasterEgg, let sBuf = spaceXArcBuffer, spaceXArcVertexCount > 1 {
                    var sxU = u
                    sxU.shaderStyle.w = 2
                    enc.setVertexBytes(&sxU, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                    drawLines(enc: enc, buffer: sBuf, vertexCount: spaceXArcVertexCount, widthPt: 1.45)
                }
            }

            // 6. Planetary Rings (active body or parent ringed planet visible from a moon)
            let drawActiveRings = activeBody.hasRings && cameraFlatFade < 0.9
            let drawParentRings = (parentCtx?.body.hasRings == true) && cameraFlatFade < 0.7
            if drawActiveRings || drawParentRings {
                enc.setRenderPipelineState(ringPipeline)
                enc.setVertexBuffer(ringVertexBuffer, offset: 0, index: 0)
                if drawActiveRings {
                    var ringU = u
                    ringU.atmosphereColor = SIMD4(activeBody.ringTint.x, activeBody.ringTint.y, activeBody.ringTint.z, 1.0)
                    enc.setVertexBytes(&ringU, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                    enc.setFragmentBytes(&ringU, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                    enc.drawIndexedPrimitives(type: .triangle, indexCount: ringIndexCount, indexType: .uint16, indexBuffer: ringIndexBuffer, indexBufferOffset: 0)
                }
                if let pCtx = parentCtx, pCtx.body.hasRings {
                    let pBody = pCtx.body
                    var ringU = u
                    ringU.solarDir = SIMD4(solarDir.x, solarDir.y, solarDir.z, (overlays.dayNight && pBody.capabilities.contains(.dayNight)) ? 1.0 : 0.0)
                    ringU.atmosphereColor = SIMD4(pBody.ringTint.x, pBody.ringTint.y, pBody.ringTint.z, 1.0)
                    ringU.ringParams = SIMD4(pBody.ringInnerRadius, pBody.ringOuterRadius, 1.0, Float(pBody.axialTiltDeg * SphereMath.degToRad))
                    ringU.shaderStyle = SIMD4(0, -1, 0, 1)
                    ringU.accentTint = SIMD4(pBody.ringTint.x, pBody.ringTint.y, pBody.ringTint.z, pCtx.layout.radius)
                    ringU.modelOffset = SIMD4(pCtx.pos.x, pCtx.pos.y, pCtx.pos.z, 0)
                    enc.setVertexBytes(&ringU, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                    enc.setFragmentBytes(&ringU, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                    enc.drawIndexedPrimitives(type: .triangle, indexCount: ringIndexCount, indexType: .uint16, indexBuffer: ringIndexBuffer, indexBufferOffset: 0)
                }
            }

            // 7. Atmosphere Fresnel Halo / Solar Corona (back-face only additive glow)
            let drawActiveAtmo = cameraFlatFade < 0.95 && activeBody.atmosphereIntensity > 0.01
            let drawParentAtmo = (parentCtx?.body.atmosphereIntensity ?? 0) > 0.01 && cameraFlatFade < 0.7
            let drawBackgroundSunCorona = backgroundSunCtx != nil
            if drawActiveAtmo || drawParentAtmo || drawBackgroundSunCorona {
                enc.setFrontFacing(.counterClockwise)
                enc.setCullMode(.front)
                enc.setRenderPipelineState(atmospherePipeline)
                enc.setVertexBuffer(secondaryBodyVertexBuffer, offset: 0, index: 0)
                if drawActiveAtmo {
                    enc.setVertexBytes(&u, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                    enc.setFragmentBytes(&u, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                    enc.drawIndexedPrimitives(type: .triangle, indexCount: secondaryBodyIndexCount, indexType: .uint16, indexBuffer: secondaryBodyIndexBuffer, indexBufferOffset: 0)
                }
                if let pCtx = parentCtx, pCtx.body.atmosphereIntensity > 0.01 {
                    let pBody = pCtx.body
                    var au = u
                    au.solarDir = SIMD4(solarDir.x, solarDir.y, solarDir.z, (overlays.dayNight && pBody.capabilities.contains(.dayNight)) ? 1.0 : 0.0)
                    au.atmosphereColor = SIMD4(pBody.atmosphereColor.x, pBody.atmosphereColor.y, pBody.atmosphereColor.z, pBody.atmosphereIntensity)
                    au.shaderStyle = SIMD4(shaderStyleIndex(for: pBody), -1, 0, 1)
                    au.accentTint = SIMD4(pBody.accentTint.x, pBody.accentTint.y, pBody.accentTint.z, pCtx.layout.radius)
                    au.modelOffset = SIMD4(pCtx.pos.x, pCtx.pos.y, pCtx.pos.z, 0)
                    au.shadowStyle = .zero
                    enc.setVertexBytes(&au, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                    enc.setFragmentBytes(&au, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                    enc.drawIndexedPrimitives(type: .triangle, indexCount: secondaryBodyIndexCount, indexType: .uint16, indexBuffer: secondaryBodyIndexBuffer, indexBufferOffset: 0)
                }
                if let sCtx = backgroundSunCtx, sCtx.radius > 0.005 {
                    let sun = SolarSystemCatalog.sun
                    var au = u
                    au.projectionParams.w = sCtx.flatFade
                    au.atmosphereColor = SIMD4(sun.atmosphereColor.x, sun.atmosphereColor.y, sun.atmosphereColor.z, sCtx.coronaIntensity)
                    au.shaderStyle = SIMD4(1, -1, 0, 1)
                    au.accentTint = SIMD4(sun.accentTint.x, sun.accentTint.y, sun.accentTint.z, sCtx.radius)
                    au.modelOffset = SIMD4(sCtx.pos.x, sCtx.pos.y, sCtx.pos.z, 0)
                    au.shadowStyle = SIMD4(0, 0, 0, 2.0)
                    enc.setVertexBytes(&au, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                    enc.setFragmentBytes(&au, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                    enc.drawIndexedPrimitives(type: .triangle, indexCount: secondaryBodyIndexCount, indexType: .uint16, indexBuffer: secondaryBodyIndexBuffer, indexBufferOffset: 0)
                }
                enc.setCullMode(.none)
            }

        }

        // 8. Unified GPU Instanced Billboards (all surface pins, SpaceX pads, moons, missions, measure & orrery labels — locked 1:1 to Metal frame)
        drawForegroundBillboards(
            enc: enc,
            uniforms: u,
            atlas: preparedAtlas,
            timeSec: elapsed,
            flatFade: cameraFlatFade,
            solarDir: solarDir,
            orrerySnapshot: orrerySnapshot
        )

        enc.endEncoding()
        cmd.present(drawable)
        cmd.commit()
        frameCounter += 1
        updateRenderLoopMode()
    }

    // MARK: - Full Solar System Orrery Render Passes

    private func computeOrreryFrameSnapshot(ignoreTransition: Bool = false) -> OrreryFrameSnapshot {
        let specs = SolarSystemCatalog.orrerySpecs
        var goalPositions: [SIMD3<Float>] = []
        var goalRadii: [Float] = []
        goalPositions.reserveCapacity(specs.count)
        goalRadii.reserveCapacity(specs.count)

        var goalPlutoPos: SIMD3<Float>? = nil
        var goalPlutoRadius: Float = 0.22

        if isSizeLineupActive {
            let byID: [String: SizeLineupEntry]
            if let cached = lastLineupByID, cached.pluto == plutoUnlocked {
                byID = cached.map
            } else {
                let built = Dictionary(uniqueKeysWithValues: SphereMath.trueSizeLineup(includePluto: plutoUnlocked).map { ($0.bodyID, $0) })
                lastLineupByID = (plutoUnlocked, built)
                byID = built
            }
            for spec in specs {
                if let entry = byID[spec.bodyID] {
                    goalPositions.append(entry.position)
                    goalRadii.append(entry.visualRadius)
                } else {
                    goalPositions.append(.zero)
                    goalRadii.append(spec.visualRadius)
                }
            }
            if plutoUnlocked, let pEntry = byID["pluto"] {
                goalPlutoPos = pEntry.position
                goalPlutoRadius = pEntry.visualRadius
            }
        } else if isSolarEventActive {
            let preset = solarEventState.preset
            let phase = solarEventState.phase
            for spec in specs {
                goalPositions.append(SphereMath.solarEventBodyPosition(spec, preset: preset, phase: phase))
                goalRadii.append(spec.visualRadius)
            }
            if plutoUnlocked {
                goalPlutoPos = preset == .planetParade
                    ? SphereMath.planetParadePlutoPosition(phase: phase)
                    : SphereMath.eccentricOrbitPosition(SolarSystemPhenomenaCatalog.plutoOrbit, timeSec: solarSystemTime)
            }
        } else {
            for spec in specs {
                goalPositions.append(SphereMath.solarSystemBodyPosition(spec, timeSec: solarSystemTime))
                goalRadii.append(spec.visualRadius)
            }
            let needPluto = plutoUnlocked || overlays.solarZones || distance > 29.0
            goalPlutoPos = needPluto ? SphereMath.eccentricOrbitPosition(SolarSystemPhenomenaCatalog.plutoOrbit, timeSec: solarSystemTime) : nil
        }

        let t = ignoreTransition ? Float(1.0) : modeTransitionT
        let eased = t * t * (3.0 - 2.0 * t)
        let finalPositions: [SIMD3<Float>]
        let finalRadii: [Float]
        let finalPlutoPos: SIMD3<Float>?
        let finalPlutoRadius: Float

        if eased < 0.999 && transitionFromPositions.count == specs.count && transitionFromRadii.count == specs.count {
            finalPositions = (0..<specs.count).map { i in
                simd_mix(transitionFromPositions[i], goalPositions[i], SIMD3(repeating: eased))
            }
            finalRadii = (0..<specs.count).map { i in
                transitionFromRadii[i] + (goalRadii[i] - transitionFromRadii[i]) * eased
            }
            if let gP = goalPlutoPos, let fP = transitionFromPlutoPos {
                finalPlutoPos = simd_mix(fP, gP, SIMD3(repeating: eased))
                finalPlutoRadius = transitionFromPlutoRadius + (goalPlutoRadius - transitionFromPlutoRadius) * eased
            } else {
                finalPlutoPos = goalPlutoPos
                finalPlutoRadius = goalPlutoRadius
            }
        } else {
            finalPositions = goalPositions
            finalRadii = goalRadii
            finalPlutoPos = goalPlutoPos
            finalPlutoRadius = goalPlutoRadius
        }

        var moonPos: SIMD3<Float>? = nil
        let showMoon = isSolarEventActive && (solarEventState.preset == .solarEclipse || solarEventState.preset == .lunarEclipse)
        if showMoon, let earthIdx = Self.earthOrreryIndex {
            moonPos = SphereMath.orreryEclipseMoonPosition(
                earthPos: finalPositions[earthIdx],
                preset: solarEventState.preset,
                phase: solarEventState.phase
            )
        }

        let hideComet = isSizeLineupActive || (isSolarEventActive && solarEventState.preset != .planetParade)
        let needHalley = !hideComet && (halleyUnlocked || distance > 29.0)
        let halleyPos: SIMD3<Float>?
        let halleyVel: SIMD3<Float>?
        if needHalley {
            let hs = SphereMath.eccentricOrbitState(SolarSystemPhenomenaCatalog.halleyOrbit, timeSec: solarSystemTime)
            halleyPos = hs.position
            halleyVel = halleyUnlocked ? hs.velocityDir : nil
        } else {
            halleyPos = nil
            halleyVel = nil
        }
        return OrreryFrameSnapshot(
            bodyPositions: finalPositions,
            bodyRadii: finalRadii,
            moonPos: moonPos,
            moonRadius: SphereMath.eclipseMoonVisualRadius,
            plutoPos: finalPlutoPos,
            plutoRadius: finalPlutoRadius,
            halleyPos: halleyPos,
            halleyVel: halleyVel
        )
    }

    private func bestPlanetaryShadowCaster(
        for targetPos: SIMD3<Float>,
        targetIndex: Int,
        snapshot: OrreryFrameSnapshot
    ) -> SIMD4<Float> {
        let targetDist = simd_length(targetPos)
        guard targetDist > 1e-4 else { return .zero }
        let toSun = -targetPos / targetDist
        var bestCaster = SIMD4<Float>.zero
        var bestScore: Float = 0.0

        for i in 1..<snapshot.bodyPositions.count where i != targetIndex {
            let cPos = snapshot.bodyPositions[i]
            let cDist = simd_length(cPos)
            guard cDist > 0.1 && cDist < targetDist - 0.1 else { continue }
            let toCaster = cPos - targetPos
            let proj = simd_dot(toCaster, toSun)
            guard proj > 0 else { continue }
            let perp = simd_length(toCaster - toSun * proj)
            let effR = snapshot.bodyRadii[i] * 0.72
            guard perp < effR * 2.2 else { continue }
            let score = effR / max(0.05, perp)
            if score > bestScore {
                bestScore = score
                bestCaster = SIMD4(cPos.x, cPos.y, cPos.z, effR)
            }
        }
        return bestCaster
    }

    private func encodeSolarSystemPasses(enc: MTLRenderCommandEncoder, baseUniforms u: GlobeUniforms, snapshot: OrreryFrameSnapshot) {
        var lineBaseU = u
        let showOrbitsAndZones = lineupVisibility < 0.18
        let lineupSunDir = simd_normalize(SIMD3<Float>(-0.76, 0.22, 0.61))
        let spinClock = (isSolarEventActive || isSizeLineupActive) ? lastElapsed : solarSystemTime

        // 1. Sun + All 8 Planets (opaque depth-writing spheres with backface culling & 64×32 mesh)
        enc.setDepthStencilState(depthWriteState)
        enc.setRenderPipelineState(bodyPipeline)
        enc.setFrontFacing(.counterClockwise)
        enc.setCullMode(.back)
        enc.setVertexBuffer(secondaryBodyVertexBuffer, offset: 0, index: 0)
        enc.setFragmentTexture(countryMaskTex, index: 3)
        enc.setFragmentTexture(timezoneMaskTex, index: 4)
        enc.setFragmentTexture(weatherPrecipTex, index: 5)
        enc.setFragmentTexture(weatherGridTex, index: 6)

        for (idx, spec) in SolarSystemCatalog.orrerySpecs.enumerated() {
            let body = SolarSystemCatalog.body(id: spec.bodyID)
            let pos = snapshot.bodyPositions[idx]
            let radius = snapshot.bodyRadii[idx]
            let heliocentricToSun = simd_length(pos) > 1e-4 ? simd_normalize(-pos) : SIMD3<Float>(0, 0, 1)
            let toSun = isSizeLineupActive
                ? lineupSunDir
                : (spec.orbitRadius > 0 ? heliocentricToSun : SIMD3<Float>(0, 0, 1))
            let spinRate: Double = (isSolarEventActive || isSizeLineupActive) ? Double(spec.spinSpeedDegPerSec) * 0.45 : Double(spec.spinSpeedDegPerSec)
            let spinDeg: Float
            if isSolarEventActive && solarEventState.preset == .solarEclipse && body.id == "earth" {
                // Orient bright sunlit continents cleanly under the Moon's umbral shadow
                spinDeg = Float((-105.0 + spinClock * 2.5).truncatingRemainder(dividingBy: 360.0))
            } else {
                spinDeg = Float((spinClock * spinRate).truncatingRemainder(dividingBy: 360.0))
            }

            var bu = u
            bu.solarDir = SIMD4(toSun.x, toSun.y, toSun.z, (!body.isStar && overlays.dayNight) ? 1.0 : 0.0)
            bu.atmosphereColor = SIMD4(body.atmosphereColor.x, body.atmosphereColor.y, body.atmosphereColor.z, body.atmosphereIntensity)
            bu.azimuthalOrigin = .zero
            bu.overlayFlags = SIMD4(0, 0, body.nightTextureName != nil ? 1.0 : 0.0, 0)
            bu.shaderStyle = SIMD4(shaderStyleIndex(for: body), -1, 0, 1)
            bu.accentTint = SIMD4(body.accentTint.x, body.accentTint.y, body.accentTint.z, radius)
            bu.modelOffset = SIMD4(pos.x, pos.y, pos.z, spinDeg)

            // Eclipse / Planetary Parade real-time shadow casting
            if isSolarEventActive && !body.isStar {
                if solarEventState.preset == .solarEclipse, body.id == "earth", let mPos = snapshot.moonPos {
                    bu.shadowCaster = SIMD4(mPos.x, mPos.y, mPos.z, snapshot.moonRadius * 1.12)
                    bu.shadowStyle = SIMD4(0.60, 0.94, 0.0, 0.0)
                } else if solarEventState.preset == .planetParade && idx > 1 {
                    let caster = bestPlanetaryShadowCaster(for: pos, targetIndex: idx, snapshot: snapshot)
                    if caster.w > 0 {
                        bu.shadowCaster = caster
                        bu.shadowStyle = SIMD4(0.55, 0.82, 0.0, 0.0)
                    }
                }
            }

            let dayTex = body.dayTextureName.flatMap { textureOrAsyncLoad(named: $0) } ?? whiteFallbackTex
            let nightTex = body.nightTextureName.flatMap { textureOrAsyncLoad(named: $0) } ?? whiteFallbackTex
            enc.setVertexBytes(&bu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.setFragmentBytes(&bu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.setFragmentTexture(dayTex, index: 0)
            enc.setFragmentTexture(nightTex, index: 1)
            enc.setFragmentTexture(dayTex, index: 2)
            enc.drawIndexedPrimitives(type: .triangle, indexCount: secondaryBodyIndexCount, indexType: .uint16, indexBuffer: secondaryBodyIndexBuffer, indexBufferOffset: 0)
        }

        // 1b. Earth's Moon during Solar & Lunar Eclipse modes (with Earth's Blood-Moon umbra shadow)
        if let mPos = snapshot.moonPos {
            let moon = SolarSystemCatalog.body(id: "moon")
            let mToSun = simd_length(mPos) > 1e-4 ? simd_normalize(-mPos) : SIMD3<Float>(-1, 0, 0)
            var mu = u
            mu.solarDir = SIMD4(mToSun.x, mToSun.y, mToSun.z, overlays.dayNight ? 1.0 : 0.0)
            mu.atmosphereColor = .zero
            mu.azimuthalOrigin = .zero
            mu.overlayFlags = .zero
            mu.cutawayParams = .zero
            mu.shaderStyle = SIMD4(shaderStyleIndex(for: moon), -1, 0, 1)
            mu.accentTint = SIMD4(moon.accentTint.x, moon.accentTint.y, moon.accentTint.z, snapshot.moonRadius)
            mu.modelOffset = SIMD4(mPos.x, mPos.y, mPos.z, 25.0)
            if solarEventState.preset == .lunarEclipse, let eIdx = Self.earthOrreryIndex {
                let ePos = snapshot.bodyPositions[eIdx]
                // Converging Earth umbra radius lets the curved shadow slice realistically across the Moon as phase sweeps
                mu.shadowCaster = SIMD4(ePos.x, ePos.y, ePos.z, 0.24)
                mu.shadowStyle = SIMD4(0.50, 0.84, 0.94, 0.0)
            }
            let moonTex = moon.dayTextureName.flatMap { textureOrAsyncLoad(named: $0) } ?? whiteFallbackTex
            enc.setVertexBytes(&mu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.setFragmentBytes(&mu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.setFragmentTexture(moonTex, index: 0)
            enc.setFragmentTexture(whiteFallbackTex, index: 1)
            enc.setFragmentTexture(moonTex, index: 2)
            enc.drawIndexedPrimitives(type: .triangle, indexCount: secondaryBodyIndexCount, indexType: .uint16, indexBuffer: secondaryBodyIndexBuffer, indexBufferOffset: 0)
        }

        // 1c. Unlocked Dwarf Planet Pluto (+ Charon) & Halley's Comet Nucleus (batched into opaque Pass 1 for early-Z & zero pipeline switches)
        if plutoUnlocked, let pPos = snapshot.plutoPos {
            let pToSun = isSizeLineupActive ? lineupSunDir : (simd_length_squared(pPos) > 1e-8 ? simd_normalize(-pPos) : SIMD3<Float>(0, 0, 1))
            let pBody = SolarSystemCatalog.pluto
            var pu = u
            pu.solarDir = SIMD4(pToSun.x, pToSun.y, pToSun.z, overlays.dayNight ? 1.0 : 0.0)
            pu.atmosphereColor = SIMD4(pBody.atmosphereColor.x, pBody.atmosphereColor.y, pBody.atmosphereColor.z, pBody.atmosphereIntensity)
            pu.overlayFlags = .zero
            pu.cutawayParams = .zero
            pu.shaderStyle = SIMD4(shaderStyleIndex(for: pBody), -1, 0, 1)
            pu.accentTint = SIMD4(pBody.accentTint.x, pBody.accentTint.y, pBody.accentTint.z, snapshot.plutoRadius)
            pu.modelOffset = SIMD4(pPos.x, pPos.y, pPos.z, Float(spinClock * 14.0))
            if isSolarEventActive && solarEventState.preset == .planetParade {
                let caster = bestPlanetaryShadowCaster(for: pPos, targetIndex: -1, snapshot: snapshot)
                if caster.w > 0 {
                    pu.shadowCaster = caster
                    pu.shadowStyle = SIMD4(0.55, 0.80, 0.0, 0.0)
                }
            }
            enc.setVertexBytes(&pu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.setFragmentBytes(&pu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.drawIndexedPrimitives(type: .triangle, indexCount: secondaryBodyIndexCount, indexType: .uint16, indexBuffer: secondaryBodyIndexBuffer, indexBufferOffset: 0)

            if showOrbitsAndZones {
                let cOffset = SIMD3<Float>(cos(Float(solarSystemTime) * 0.9) * 0.56, sin(Float(solarSystemTime) * 0.9) * 0.08, sin(Float(solarSystemTime) * 0.9) * 0.56)
                var cu = pu
                cu.shadowCaster = .zero
                cu.shaderStyle = SIMD4(8, -1, 0, 1)
                cu.accentTint = SIMD4(0.68, 0.65, 0.63, 0.11)
                cu.modelOffset = SIMD4(pPos.x + cOffset.x, pPos.y + cOffset.y, pPos.z + cOffset.z, 0)
                enc.setVertexBytes(&cu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                enc.setFragmentBytes(&cu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                enc.drawIndexedPrimitives(type: .triangle, indexCount: secondaryBodyIndexCount, indexType: .uint16, indexBuffer: secondaryBodyIndexBuffer, indexBufferOffset: 0)
            }
        }

        if showOrbitsAndZones, halleyUnlocked, let hPos = snapshot.halleyPos {
            let hToSun = simd_length_squared(hPos) > 1e-8 ? simd_normalize(-hPos) : SIMD3<Float>(0, 0, 1)
            var hu = u
            hu.solarDir = SIMD4(hToSun.x, hToSun.y, hToSun.z, 0.0)
            hu.overlayFlags = .zero
            hu.cutawayParams = .zero
            hu.shaderStyle = SIMD4(8, -1, 0, 1)
            hu.accentTint = SIMD4(0.84, 0.93, 1.0, 0.14)
            hu.modelOffset = SIMD4(hPos.x, hPos.y, hPos.z, 0)
            enc.setVertexBytes(&hu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.setFragmentBytes(&hu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.drawIndexedPrimitives(type: .triangle, indexCount: secondaryBodyIndexCount, indexType: .uint16, indexBuffer: secondaryBodyIndexBuffer, indexBufferOffset: 0)
        }
        enc.setCullMode(.none)

        // 2. All World-Line Passes Grouped Consecutively (Orbits, Hover Highlights, Frost Line, Mars Hohmann, Eclipse Cones)
        enc.setDepthStencilState(depthReadOnlyState)
        if showOrbitsAndZones && overlays.solarZones,
           let fl = SolarSystemPhenomenaCatalog.zone(id: "frost-line"),
           frostLineBuffer == nil {
            var frostVerts: [WorldLineVert] = []
            let dashes = 72
            let subSteps = 3
            let col = SIMD4<Float>(fl.accentColor.x, fl.accentColor.y, fl.accentColor.z, 0.68)
            for d in 0..<dashes {
                let aStart = Float(d) / Float(dashes) * Float.pi * 2.0
                let aSpan = (0.5 / Float(dashes)) * Float.pi * 2.0
                for s in 0..<subSteps {
                    let a0 = aStart + aSpan * Float(s) / Float(subSteps)
                    let a1 = aStart + aSpan * Float(s + 1) / Float(subSteps)
                    frostVerts.append(WorldLineVert(pos: SIMD3(cos(a0) * fl.innerRadius, 0.01, sin(a0) * fl.innerRadius), color: col))
                    frostVerts.append(WorldLineVert(pos: SIMD3(cos(a1) * fl.innerRadius, 0.01, sin(a1) * fl.innerRadius), color: col))
                }
            }
            frostLineVertexCount = frostVerts.count
            frostLineBuffer = device.makeBuffer(bytes: frostVerts, length: frostVerts.count * MemoryLayout<WorldLineVert>.stride, options: .storageModeShared)
        }

        let needWorldLines = isSolarEventActive || (showOrbitsAndZones && (
            (orbitRingsBuffer != nil && orbitRingsVertexCount > 1)
                || (extraOrbitsBuffer != nil && extraOrbitsVertexCount > 1)
                || (overlays.missions && missionOrbitsBuffer != nil && missionOrbitsVertexCount > 1)
                || (overlays.solarZones && frostLineBuffer != nil && frostLineVertexCount > 1)
                || overlays.marsLaunchWindow
        ))
        if needWorldLines {
            enc.setRenderPipelineState(worldLinePipeline)
            enc.setVertexBytes(&lineBaseU, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            if showOrbitsAndZones {
                if let oBuf = orbitRingsBuffer, orbitRingsVertexCount > 1 {
                    drawLines(enc: enc, buffer: oBuf, vertexCount: orbitRingsVertexCount, widthPt: 1.0)
                }
                if let hlVerts = makeHighlightedOrbitVertices(),
                   let hlBuf = uploadToRingBuffer(hlVerts, pool: &orbitHighlightBuffers, minBytes: 4096) {
                    drawLines(enc: enc, buffer: hlBuf, vertexCount: hlVerts.count, widthPt: 1.25)
                }
                if let eBuf = extraOrbitsBuffer, extraOrbitsVertexCount > 1 {
                    drawLines(enc: enc, buffer: eBuf, vertexCount: extraOrbitsVertexCount, widthPt: 1.15)
                }
                if overlays.missions, let mBuf = missionOrbitsBuffer, missionOrbitsVertexCount > 1 {
                    drawLines(enc: enc, buffer: mBuf, vertexCount: missionOrbitsVertexCount, widthPt: 1.15, roundCaps: true)
                }
                if overlays.solarZones, let fBuf = frostLineBuffer, frostLineVertexCount > 1 {
                    drawLines(enc: enc, buffer: fBuf, vertexCount: frostLineVertexCount, widthPt: 1.2)
                }
                if overlays.marsLaunchWindow {
                    let marsVerts = makeMarsTransferLineVertices()
                    if let mBuf = uploadToRingBuffer(marsVerts, pool: &marsTransferBuffers, minBytes: 8192) {
                        drawLines(enc: enc, buffer: mBuf, vertexCount: marsVerts.count, widthPt: 1.35)
                    }
                }
            }
            if isSolarEventActive {
                let eventVerts = makeSolarEventLineVertices(snapshot: snapshot)
                if let eBuf = uploadToRingBuffer(eventVerts, pool: &solarEventLineBuffers, minBytes: 4096) {
                    drawLines(enc: enc, buffer: eBuf, vertexCount: eventVerts.count, widthPt: 1.15)
                }
            }
        }

        // 2b. Halley's Comet anti-solar blue ion tail + curved golden dust tail (120 verts = 3840 B < 4 KB inline limit)
        if showOrbitsAndZones, halleyUnlocked, let hPos = snapshot.halleyPos, let hVel = snapshot.halleyVel {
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

        // 2c. Habitable Zone & GPU-Animated Asteroid/Kuiper Belts
        if showOrbitsAndZones && overlays.solarZones {
            if let hz = SolarSystemPhenomenaCatalog.zone(id: "habitable-zone") {
                var zu = u
                zu.ringParams = SIMD4(hz.innerRadius, hz.outerRadius, 1.0, 0.0)
                zu.atmosphereColor = SIMD4(hz.accentColor.x, hz.accentColor.y, hz.accentColor.z, 0.17)
                enc.setRenderPipelineState(solarZonePipeline)
                enc.setVertexBuffer(ringVertexBuffer, offset: 0, index: 0)
                enc.setVertexBytes(&zu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                enc.setFragmentBytes(&zu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
                enc.drawIndexedPrimitives(type: .triangle, indexCount: ringIndexCount, indexType: .uint16, indexBuffer: ringIndexBuffer, indexBufferOffset: 0)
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

        // 3. Planetary Rings (Saturn & Uranus) with real solar shadows
        enc.setRenderPipelineState(ringPipeline)
        enc.setVertexBuffer(ringVertexBuffer, offset: 0, index: 0)
        for (idx, spec) in SolarSystemCatalog.orrerySpecs.enumerated() {
            let body = SolarSystemCatalog.body(id: spec.bodyID)
            guard body.hasRings else { continue }
            let pos = snapshot.bodyPositions[idx]
            let radius = snapshot.bodyRadii[idx]
            let toSun = isSizeLineupActive ? lineupSunDir : (simd_length_squared(pos) > 1e-8 ? simd_normalize(-pos) : SIMD3<Float>(0, 0, 1))
            var ru = u
            ru.solarDir = SIMD4(toSun.x, toSun.y, toSun.z, overlays.dayNight ? 1.0 : 0.0)
            ru.atmosphereColor = SIMD4(body.ringTint.x, body.ringTint.y, body.ringTint.z, 1.0)
            ru.ringParams = SIMD4(body.ringInnerRadius, body.ringOuterRadius, 1.0, Float(body.axialTiltDeg * SphereMath.degToRad))
            ru.shaderStyle = SIMD4(0, -1, 0, 1)
            ru.accentTint = SIMD4(body.ringTint.x, body.ringTint.y, body.ringTint.z, radius)
            ru.modelOffset = SIMD4(pos.x, pos.y, pos.z, 0)
            enc.setVertexBytes(&ru, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.setFragmentBytes(&ru, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.drawIndexedPrimitives(type: .triangle, indexCount: ringIndexCount, indexType: .uint16, indexBuffer: ringIndexBuffer, indexBufferOffset: 0)
        }

        // 4. Solar Corona & Planetary Atmosphere Halos (back-face only, 64×32 mesh)
        enc.setFrontFacing(.counterClockwise)
        enc.setCullMode(.front)
        enc.setRenderPipelineState(atmospherePipeline)
        enc.setVertexBuffer(secondaryBodyVertexBuffer, offset: 0, index: 0)
        for (idx, spec) in SolarSystemCatalog.orrerySpecs.enumerated() {
            let body = SolarSystemCatalog.body(id: spec.bodyID)
            guard body.atmosphereIntensity > 0.05 else { continue }
            let pos = snapshot.bodyPositions[idx]
            let radius = snapshot.bodyRadii[idx]
            let toSun = isSizeLineupActive
                ? lineupSunDir
                : (spec.orbitRadius > 0 && simd_length_squared(pos) > 1e-8 ? simd_normalize(-pos) : SIMD3<Float>(0, 0, 1))
            var au = u
            au.solarDir = SIMD4(toSun.x, toSun.y, toSun.z, (!body.isStar && overlays.dayNight) ? 1.0 : 0.0)
            au.atmosphereColor = SIMD4(body.atmosphereColor.x, body.atmosphereColor.y, body.atmosphereColor.z, body.atmosphereIntensity)
            au.shaderStyle = SIMD4(shaderStyleIndex(for: body), -1, 0, 1)
            au.accentTint = SIMD4(body.accentTint.x, body.accentTint.y, body.accentTint.z, radius)
            au.modelOffset = SIMD4(pos.x, pos.y, pos.z, 0)
            au.shadowStyle = (isSizeLineupActive && body.isStar) ? SIMD4(0, 0, 0, 1.0) : .zero
            enc.setVertexBytes(&au, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.setFragmentBytes(&au, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.drawIndexedPrimitives(type: .triangle, indexCount: secondaryBodyIndexCount, indexType: .uint16, indexBuffer: secondaryBodyIndexBuffer, indexBufferOffset: 0)
        }
        if showOrbitsAndZones, halleyUnlocked, let hPos = snapshot.halleyPos {
            let r = max(2.2, simd_length(hPos))
            let intensity = min(1.45, max(0.35, 3.6 / r))
            var hu = u
            hu.solarDir = SIMD4(0, 0, 1, 0)
            hu.atmosphereColor = SIMD4(0.45, 0.84, 1.0, intensity)
            hu.shaderStyle = SIMD4(1, -1, 0, 1) // Soft omnidirectional coma glow
            hu.accentTint = SIMD4(0.55, 0.88, 1.0, 0.28 + 0.14 * intensity)
            hu.modelOffset = SIMD4(hPos.x, hPos.y, hPos.z, 0)
            hu.shadowStyle = .zero
            enc.setVertexBytes(&hu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.setFragmentBytes(&hu, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
            enc.drawIndexedPrimitives(type: .triangle, indexCount: secondaryBodyIndexCount, indexType: .uint16, indexBuffer: secondaryBodyIndexBuffer, indexBufferOffset: 0)
        }
        enc.setCullMode(.none)
    }

    // MARK: - Unified GPU Billboard Atlas & Instanced Pass (All Globe & Solar System Labels)

    private func landmarkLabelBlend() -> Float {
        if hideWonderLabels { return 0.0 }
        if !activeBody.isEarth { return 1.0 }
        let t = max(0.0, min(1.0, (2.22 - distance) / 0.20))
        return t * t * (3.0 - 2.0 * t)
    }

    private func microstateVisibilityAlpha() -> Float {
        guard activeBody.isEarth else { return 0.0 }
        let t = max(0.0, min(1.0, (3.45 - distance) / 0.30))
        return t * t * (3.0 - 2.0 * t)
    }

    private func spaceXPadVisibilityAlpha() -> Float {
        if overlays.spaceXEasterEgg { return 1.0 }
        let t = max(0.0, min(1.0, (2.22 - distance) / 0.16))
        return t * t * (3.0 - 2.0 * t)
    }

    private static func roundedFont(size: CGFloat, weight: NSFont.Weight) -> NSFont {
        let base = NSFont.systemFont(ofSize: size, weight: weight)
        if let desc = base.fontDescriptor.withDesign(.rounded), let f = NSFont(descriptor: desc, size: size) {
            return f
        }
        return base
    }

    private static func srgb(_ rgb: SIMD3<Float>, alpha: CGFloat = 1.0) -> NSColor {
        NSColor(srgbRed: CGFloat(rgb.x), green: CGFloat(rgb.y), blue: CGFloat(rgb.z), alpha: alpha)
    }

    private static func monochromeSymbol(name: String, pointSize: CGFloat, weight: NSFont.Weight, color: NSColor) -> (image: NSImage, size: CGSize, color: NSColor)? {
        let cfg = NSImage.SymbolConfiguration(pointSize: pointSize, weight: weight)
            .applying(.preferringMonochrome())
        guard let img = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(cfg) else {
            return nil
        }
        return (img, img.size, color)
    }

    private enum SpriteLeading {
        case none
        case symbol(NSImage, CGSize, NSColor)
        case dot(CGFloat, NSColor)

        var size: CGSize {
            switch self {
            case .none: .zero
            case .symbol(_, let sz, _): sz
            case .dot(let d, _): CGSize(width: d, height: d)
            }
        }
    }

    private struct SpriteSpec {
        let key: String
        let eraIcon: WonderEra?
        let landmarkID: String?
        let leading: SpriteLeading
        let text: (NSAttributedString, CGSize)?
        let fill: NSColor?
        let stroke: NSColor?
        let strokeWidth: CGFloat
        let padH: CGFloat
        let padV: CGFloat
        let gap: CGFloat
        let minHeight: CGFloat
        let circleDiameter: CGFloat?
        let anchorToLeading: Bool
    }

    private func packAndRasterizeSprites(
        _ specs: [SpriteSpec],
        scale: CGFloat,
        widthHint: Int,
        reuseTexture: MTLTexture? = nil
    ) -> (texture: MTLTexture, iconOnly: [WonderEra: PinSpriteEntry], labeled: [String: PinSpriteEntry], sprites: [String: PinSpriteEntry]) {
        let padPt = Self.pinSpritePadPt
        let gutterPx = max(4, Int(scale) * 2)

        struct PackedSprite {
            let spec: SpriteSpec
            let pillSizePt: CGSize
            let quadSizePt: CGSize
            let anchorOffsetPt: CGPoint
            let cellW: Int
            let cellH: Int
            var pxX: Int = 0
            var pxY: Int = 0
        }

        var items: [PackedSprite] = []
        items.reserveCapacity(specs.count)

        for spec in specs {
            let leadSz = spec.leading.size
            let textSz = spec.text?.1 ?? .zero
            let hasLead = leadSz.width > 0
            let hasText = spec.text != nil
            let pillW: CGFloat
            let pillH: CGFloat
            let anchorPt: CGPoint

            if let d = spec.circleDiameter {
                let sz = ceil(d)
                pillW = sz
                pillH = sz
                anchorPt = .zero
            } else if !hasText {
                pillH = ceil(max(leadSz.height + spec.padV * 2.0, spec.minHeight))
                pillW = ceil(max(pillH, leadSz.width + spec.padH * 2.0))
                anchorPt = .zero
            } else if !hasLead {
                pillH = ceil(max(textSz.height + spec.padV * 2.0, spec.minHeight))
                pillW = ceil(textSz.width + spec.padH * 2.0)
                anchorPt = .zero
            } else {
                pillH = ceil(max(max(leadSz.height, textSz.height) + spec.padV * 2.0, spec.minHeight))
                pillW = ceil(spec.padH + leadSz.width + spec.gap + textSz.width + spec.padH)
                if spec.anchorToLeading {
                    let leadCenterX = spec.padH + leadSz.width * 0.5
                    anchorPt = CGPoint(x: pillW * 0.5 - leadCenterX, y: 0)
                } else {
                    anchorPt = .zero
                }
            }

            let cellW = Int(ceil((pillW + padPt * 2.0) * scale))
            let cellH = Int(ceil((pillH + padPt * 2.0) * scale))
            let quadSz = CGSize(width: CGFloat(cellW) / scale, height: CGFloat(cellH) / scale)
            items.append(PackedSprite(
                spec: spec,
                pillSizePt: CGSize(width: pillW, height: pillH),
                quadSizePt: quadSz,
                anchorOffsetPt: anchorPt,
                cellW: cellW,
                cellH: cellH
            ))
        }

        let atlasW = max(128, min(4096, widthHint))
        var curX = gutterPx
        var curY = gutterPx
        var rowH = 0
        for i in items.indices {
            if curX + items[i].cellW + gutterPx > atlasW {
                curX = gutterPx
                curY += rowH + gutterPx
                rowH = 0
            }
            items[i].pxX = curX
            items[i].pxY = curY
            curX += items[i].cellW + gutterPx
            rowH = max(rowH, items[i].cellH)
        }
        let neededH = curY + rowH + gutterPx
        let atlasH = min(8192, max(16, (neededH + 15) & ~15))

        var rgba = [UInt8](repeating: 0, count: atlasW * atlasH * 4)
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        if let ctx = CGContext(
            data: &rgba, width: atlasW, height: atlasH,
            bitsPerComponent: 8, bytesPerRow: atlasW * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) {
            ctx.translateBy(x: 0, y: CGFloat(atlasH))
            ctx.scaleBy(x: scale, y: -scale)
            ctx.setAllowsAntialiasing(true)
            ctx.setShouldAntialias(true)
            // Disable LCD subpixel font smoothing on transparent RGBA to avoid gray fringes
            ctx.setAllowsFontSmoothing(false)
            ctx.setShouldSmoothFonts(false)
            ctx.setAllowsFontSubpixelPositioning(true)
            ctx.setShouldSubpixelPositionFonts(true)
            ctx.interpolationQuality = .high

            let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: true)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = nsCtx
            defer { NSGraphicsContext.restoreGraphicsState() }

            for item in items {
                guard item.pxY + item.cellH <= atlasH && item.pxX + item.cellW <= atlasW else { continue }
                let spec = item.spec
                let ox = CGFloat(item.pxX) / scale
                let oy = CGFloat(item.pxY) / scale
                let pillRect = CGRect(
                    x: ox + (item.quadSizePt.width - item.pillSizePt.width) * 0.5,
                    y: oy + (item.quadSizePt.height - item.pillSizePt.height) * 0.5,
                    width: item.pillSizePt.width,
                    height: item.pillSizePt.height
                )

                if let fill = spec.fill {
                    let radius = pillRect.height * 0.5
                    let bgPath = NSBezierPath(roundedRect: pillRect, xRadius: radius, yRadius: radius)
                    fill.setFill()
                    bgPath.fill()
                }
                if let stroke = spec.stroke, spec.strokeWidth > 0 {
                    let inset = spec.strokeWidth * 0.5
                    let strokeRect = pillRect.insetBy(dx: inset, dy: inset)
                    let strokePath = NSBezierPath(roundedRect: strokeRect, xRadius: strokeRect.height * 0.5, yRadius: strokeRect.height * 0.5)
                    strokePath.lineWidth = spec.strokeWidth
                    stroke.setStroke()
                    strokePath.stroke()
                }

                let leadSz = spec.leading.size
                let hasLead = leadSz.width > 0
                let hasText = spec.text != nil

                if hasLead {
                    let leadX = hasText
                        ? (pillRect.minX + spec.padH)
                        : (pillRect.minX + (pillRect.width - leadSz.width) * 0.5)
                    let leadY = pillRect.minY + (pillRect.height - leadSz.height) * 0.5
                    let leadRect = CGRect(x: leadX, y: leadY, width: leadSz.width, height: leadSz.height)
                    switch spec.leading {
                    case .none:
                        break
                    case .symbol(let img, _, let col):
                        let layerRect = leadRect.insetBy(dx: -1, dy: -1)
                        ctx.beginTransparencyLayer(in: layerRect, auxiliaryInfo: nil)
                        img.draw(in: leadRect, from: .zero, operation: .sourceOver, fraction: 1.0, respectFlipped: true, hints: nil)
                        col.setFill()
                        layerRect.fill(using: .sourceIn)
                        ctx.endTransparencyLayer()
                    case .dot(_, let col):
                        col.setFill()
                        NSBezierPath(ovalIn: leadRect).fill()
                    }
                }

                if let (attrStr, textSz) = spec.text {
                    let textX: CGFloat
                    if hasLead {
                        textX = pillRect.minX + spec.padH + leadSz.width + spec.gap
                    } else {
                        textX = pillRect.minX + (pillRect.width - textSz.width) * 0.5
                    }
                    let textY = pillRect.minY + (pillRect.height - textSz.height) * 0.5
                    attrStr.draw(at: CGPoint(x: textX, y: textY))
                }
            }
        }

        let tex: MTLTexture
        if let reuse = reuseTexture, reuse.width == atlasW, reuse.height == atlasH {
            rgba.withUnsafeBytes { ptr in
                if let base = ptr.baseAddress {
                    reuse.replace(region: MTLRegionMake2D(0, 0, atlasW, atlasH), mipmapLevel: 0, withBytes: base, bytesPerRow: atlasW * 4)
                }
            }
            tex = reuse
        } else {
            tex = Self.makeRGBA8Texture(device: device, bytes: rgba, width: atlasW, height: atlasH, mipmapped: false)
        }

        var iconOnly: [WonderEra: PinSpriteEntry] = [:]
        var labeled: [String: PinSpriteEntry] = [:]
        var sprites: [String: PinSpriteEntry] = [:]
        let invW = 1.0 / Float(atlasW)
        let invH = 1.0 / Float(atlasH)
        for item in items where item.pxY + item.cellH <= atlasH && item.pxX + item.cellW <= atlasW {
            let uv = SIMD4<Float>(
                Float(item.pxX) * invW,
                Float(item.pxY) * invH,
                Float(item.pxX + item.cellW) * invW,
                Float(item.pxY + item.cellH) * invH
            )
            let entry = PinSpriteEntry(
                uvRect: uv,
                quadSizePt: item.quadSizePt,
                pillSizePt: item.pillSizePt,
                anchorOffsetPt: item.anchorOffsetPt
            )
            if let era = item.spec.eraIcon {
                iconOnly[era] = entry
            } else if let lmID = item.spec.landmarkID {
                labeled[lmID] = entry
            } else {
                sprites[item.spec.key] = entry
            }
        }
        return (tex, iconOnly, labeled, sprites)
    }

    private func currentAtlasMetrics() -> (fontPercent: Int, atlasScale: Int) {
        let fontPercent = Int((max(0.8, min(1.4, uiFontScale)) * 100.0).rounded())
        // 2× supersampled relative to display backing scale so 2×2 shader integration eliminates subpixel shimmer
        let atlasScale = max(2, min(4, Int((currentBackingScale * 2.0).rounded())))
        return (fontPercent, atlasScale)
    }

    private func ensurePinAtlas() -> SurfacePinAtlas {
        let (fontPercent, atlasScale) = currentAtlasMetrics()
        let key = PinAtlasKey(
            isSolarSystemView: isSolarSystemView,
            bodyID: isSolarSystemView ? "__solar__" : activeBody.id,
            fontScalePercent: fontPercent,
            atlasScaleInt: atlasScale
        )
        if isSolarSystemView {
            if let cached = solarPinAtlas, cached.key == key { return cached }
            let built = buildPinAtlas(key: key)
            solarPinAtlas = built
            return built
        }
        if let cached = bodyPinAtlas, cached.key == key { return cached }
        let built = buildPinAtlas(key: key)
        bodyPinAtlas = built
        return built
    }

    private func buildPinAtlas(key: PinAtlasKey) -> SurfacePinAtlas {
        let fScale = CGFloat(key.fontScalePercent) / 100.0
        let scale = CGFloat(key.atlasScaleInt)
        var specs: [SpriteSpec] = []
        specs.reserveCapacity(96)

        // Shared colors & fonts
        let cyanCol = NSColor(srgbRed: 0.24, green: 0.86, blue: 1.0, alpha: 1.0)
        let cyanStroke = NSColor(srgbRed: 0.24, green: 0.86, blue: 1.0, alpha: 0.45)

        // 1. Major Constellations (non-major selected constellation uses tiny dedicated cache to avoid rebuilding Earth atlas)
        let conAttrs: [NSAttributedString.Key: Any] = [
            .font: Self.roundedFont(size: 8.5 * fScale, weight: .medium),
            .foregroundColor: NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.46),
            .kern: 1.6 * fScale
        ]
        for entry in majorConstellationCache where Self.majorConstellationIDs.contains(entry.constellation.id) {
            let attr = NSAttributedString(string: entry.upperName, attributes: conAttrs)
            specs.append(SpriteSpec(
                key: "con:\(entry.constellation.id)", eraIcon: nil, landmarkID: nil,
                leading: .none, text: (attr, attr.size()),
                fill: nil, stroke: nil, strokeWidth: 0,
                padH: 3.0 * fScale, padV: 2.0 * fScale, gap: 0, minHeight: 0,
                circleDiameter: nil, anchorToLeading: false
            ))
        }

        // Reusable mission leading icons
        let missionOrbitSym = Self.monochromeSymbol(name: "antenna.radiowaves.left.and.right", pointSize: 8.5 * fScale, weight: .semibold, color: cyanCol)
        let missionSurfaceSym = Self.monochromeSymbol(name: "figure.walk", pointSize: 8.5 * fScale, weight: .semibold, color: cyanCol)
        let missionAttrs: [NSAttributedString.Key: Any] = [
            .font: Self.roundedFont(size: 8.5 * fScale, weight: .semibold),
            .foregroundColor: NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.90)
        ]

        func appendMissionSprite(_ m: SpaceMission) {
            let attr = NSAttributedString(string: m.shortLabel, attributes: missionAttrs)
            let sym = m.surfaceCoord != nil ? missionSurfaceSym : missionOrbitSym
            let leading: SpriteLeading = sym.map { .symbol($0.image, $0.size, $0.color) } ?? .dot(5.0 * fScale, cyanCol)
            specs.append(SpriteSpec(
                key: "mis:\(m.id)", eraIcon: nil, landmarkID: nil,
                leading: leading, text: (attr, attr.size()),
                fill: NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.64),
                stroke: cyanStroke, strokeWidth: 0.7,
                padH: 6.0 * fScale, padV: 2.5 * fScale, gap: 3.5 * fScale, minHeight: 16.0 * fScale,
                circleDiameter: nil, anchorToLeading: false
            ))
        }

        if key.isSolarSystemView {
            // 2. Solar System planet / Moon / Pluto labels
            let bodyAttrs: [NSAttributedString.Key: Any] = [
                .font: Self.roundedFont(size: 9.5 * fScale, weight: .medium),
                .foregroundColor: NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.86)
            ]
            var ssBodies = SolarSystemCatalog.orrerySpecs.map { SolarSystemCatalog.body(id: $0.bodyID) }
            ssBodies.append(SolarSystemCatalog.body(id: "moon"))
            ssBodies.append(SolarSystemCatalog.pluto)
            for body in ssBodies {
                let attr = NSAttributedString(string: body.name, attributes: bodyAttrs)
                specs.append(SpriteSpec(
                    key: "ss:\(body.id)", eraIcon: nil, landmarkID: nil,
                    leading: .dot(5.5 * fScale, Self.srgb(body.accentTint)),
                    text: (attr, attr.size()),
                    fill: NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.50),
                    stroke: NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.16), strokeWidth: 0.6,
                    padH: 6.0 * fScale, padV: 2.0 * fScale, gap: 4.0 * fScale, minHeight: 16.0 * fScale,
                    circleDiameter: nil, anchorToLeading: false
                ))
            }

            // 3. Solar System Zones
            for zone in SolarSystemPhenomenaCatalog.zones {
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: Self.roundedFont(size: 8.5 * fScale, weight: .semibold),
                    .foregroundColor: Self.srgb(zone.accentColor, alpha: 0.95)
                ]
                let attr = NSAttributedString(string: zone.name, attributes: attrs)
                specs.append(SpriteSpec(
                    key: "zone:\(zone.id)", eraIcon: nil, landmarkID: nil,
                    leading: .dot(5.0 * fScale, Self.srgb(zone.accentColor)),
                    text: (attr, attr.size()),
                    fill: NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.52),
                    stroke: Self.srgb(zone.accentColor, alpha: 0.35), strokeWidth: 0.5,
                    padH: 6.0 * fScale, padV: 2.0 * fScale, gap: 3.5 * fScale, minHeight: 15.0 * fScale,
                    circleDiameter: nil, anchorToLeading: false
                ))
            }

            // 4. Halley's Comet
            let halleySym = Self.monochromeSymbol(name: "sparkle", pointSize: 8.5 * fScale, weight: .bold, color: cyanCol)
            let halleyAttr = NSAttributedString(string: "1P/Halley", attributes: [
                .font: Self.roundedFont(size: 9.0 * fScale, weight: .semibold),
                .foregroundColor: NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 1.0)
            ])
            specs.append(SpriteSpec(
                key: "halley", eraIcon: nil, landmarkID: nil,
                leading: halleySym.map { .symbol($0.image, $0.size, $0.color) } ?? .dot(5.0 * fScale, cyanCol),
                text: (halleyAttr, halleyAttr.size()),
                fill: NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.62),
                stroke: NSColor(srgbRed: 0.24, green: 0.86, blue: 1.0, alpha: 0.52), strokeWidth: 0.7,
                padH: 6.0 * fScale, padV: 2.5 * fScale, gap: 3.5 * fScale, minHeight: 16.0 * fScale,
                circleDiameter: nil, anchorToLeading: false
            ))

            // 5. Hidden deep-space signal ("???")
            let purpleCol = NSColor(srgbRed: 0.70, green: 0.42, blue: 0.96, alpha: 0.92)
            let hiddenAttr = NSAttributedString(string: "???", attributes: [
                .font: NSFont.monospacedSystemFont(ofSize: 9.0 * fScale, weight: .bold),
                .foregroundColor: NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.90)
            ])
            specs.append(SpriteSpec(
                key: "hidden", eraIcon: nil, landmarkID: nil,
                leading: .dot(5.0 * fScale, purpleCol),
                text: (hiddenAttr, hiddenAttr.size()),
                fill: NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.66),
                stroke: NSColor(srgbRed: 0.70, green: 0.42, blue: 0.96, alpha: 0.65), strokeWidth: 0.7,
                padH: 6.0 * fScale, padV: 2.0 * fScale, gap: 3.0 * fScale, minHeight: 15.5 * fScale,
                circleDiameter: nil, anchorToLeading: false
            ))

            // 6. Orrery missions
            for m in SpaceMissionCatalog.allMissions where m.showInOrrery {
                appendMissionSprite(m)
            }
        } else {
            // 2. Landmark icon-only & icon+label pills
            let landmarks = LandmarkCatalog.landmarks(for: key.bodyID)
            let pillFill = NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.70)
            let pillStroke = NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.12)
            var eraSymbols: [WonderEra: (image: NSImage, size: CGSize, color: NSColor)] = [:]
            var iconPillHeights: [WonderEra: CGFloat] = [:]

            for era in WonderEra.allCases {
                let sym = Self.monochromeSymbol(name: era.markerIcon, pointSize: 8.5 * fScale, weight: .medium, color: Self.srgb(era.markerRGB))
                if let sym { eraSymbols[era] = sym }
                let symH = sym?.size.height ?? (10 * fScale)
                let minH = ceil(max(symH + 6.0 * fScale, 16.5 * fScale))
                iconPillHeights[era] = minH
                let leading: SpriteLeading = sym.map { .symbol($0.image, $0.size, $0.color) } ?? .dot(6.0 * fScale, Self.srgb(era.markerRGB))
                specs.append(SpriteSpec(
                    key: "era:\(era.rawValue)", eraIcon: era, landmarkID: nil,
                    leading: leading, text: nil,
                    fill: pillFill, stroke: pillStroke, strokeWidth: 0.5,
                    padH: 3.8 * fScale, padV: 3.0 * fScale, gap: 0, minHeight: minH,
                    circleDiameter: nil, anchorToLeading: false
                ))
            }

            let landmarkAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 9.0 * fScale, weight: .semibold),
                .foregroundColor: NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.94)
            ]
            for lm in landmarks {
                let shortName = lm.name.components(separatedBy: " (").first ?? lm.name
                let attr = NSAttributedString(string: shortName, attributes: landmarkAttrs)
                let leading: SpriteLeading = eraSymbols[lm.era].map { .symbol($0.image, $0.size, $0.color) } ?? .dot(6.0 * fScale, Self.srgb(lm.era.markerRGB))
                specs.append(SpriteSpec(
                    key: "lm:\(lm.id)", eraIcon: nil, landmarkID: lm.id,
                    leading: leading, text: (attr, attr.size()),
                    fill: pillFill, stroke: pillStroke, strokeWidth: 0.5,
                    padH: 5.0 * fScale, padV: 2.2 * fScale, gap: 3.2 * fScale,
                    minHeight: iconPillHeights[lm.era] ?? (16.5 * fScale),
                    circleDiameter: nil, anchorToLeading: true
                ))
            }

            // 3. SpaceX Hidden Launch / Landing Pads
            let sxCol = NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.94)
            let sxArrow = Self.monochromeSymbol(name: "arrow.up.forward", pointSize: 8.0 * fScale, weight: .bold, color: sxCol)
            let sxAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedSystemFont(ofSize: 8.5 * fScale, weight: .bold),
                .foregroundColor: sxCol
            ]
            for pad in SpaceXCatalog.hiddenPads where pad.bodyID == key.bodyID {
                let attr = NSAttributedString(string: pad.name, attributes: sxAttrs)
                let leading: SpriteLeading = sxArrow.map { .symbol($0.image, $0.size, $0.color) } ?? .dot(4.5 * fScale, sxCol)
                specs.append(SpriteSpec(
                    key: "sx:\(pad.name)", eraIcon: nil, landmarkID: nil,
                    leading: leading, text: (attr, attr.size()),
                    fill: NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.76),
                    stroke: NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.45), strokeWidth: 0.6,
                    padH: 5.5 * fScale, padV: 2.2 * fScale, gap: 3.0 * fScale, minHeight: 16.0 * fScale,
                    circleDiameter: nil, anchorToLeading: false
                ))
            }

            // 4. Orbiting Moons & Parent Body labels
            let moonAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 10.0 * fScale, weight: .semibold),
                .foregroundColor: NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.92)
            ]
            var moonTargets = SolarSystemCatalog.moons(of: key.bodyID)
            if let parent = activeParentBody { moonTargets.append(parent) }
            if SolarSystemCatalog.body(id: key.bodyID).capabilities.contains(.dayNight) {
                moonTargets.append(SolarSystemCatalog.sun)
            }
            for mBody in moonTargets {
                let attr = NSAttributedString(string: mBody.name, attributes: moonAttrs)
                specs.append(SpriteSpec(
                    key: "moon:\(mBody.id)", eraIcon: nil, landmarkID: nil,
                    leading: .dot(6.0 * fScale, Self.srgb(mBody.accentTint)),
                    text: (attr, attr.size()),
                    fill: NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.64),
                    stroke: NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.18), strokeWidth: 0.5,
                    padH: 6.0 * fScale, padV: 2.5 * fScale, gap: 4.0 * fScale, minHeight: 17.0 * fScale,
                    circleDiameter: nil, anchorToLeading: false
                ))
            }

            // 5. Primary NASA Missions for active body
            for m in SpaceMissionCatalog.localMissions(for: key.bodyID, plutoUnlocked: true, halleyUnlocked: true) {
                appendMissionSprite(m)
            }
        }

        let widthHint = (key.atlasScaleInt >= 3 || specs.count > 24) ? 4096 : 2048
        let packed = packAndRasterizeSprites(specs, scale: scale, widthHint: widthHint)
        var constellations: [String: PinSpriteEntry] = [:]
        var solarBodies: [String: PinSpriteEntry] = [:]
        var solarZones: [String: PinSpriteEntry] = [:]
        var missions: [String: PinSpriteEntry] = [:]
        var moons: [String: PinSpriteEntry] = [:]
        var spaceXPads: [String: PinSpriteEntry] = [:]
        var halley: PinSpriteEntry?
        var hidden: PinSpriteEntry?
        for (rawKey, entry) in packed.sprites {
            if rawKey.hasPrefix("con:") {
                constellations[String(rawKey.dropFirst(4))] = entry
            } else if rawKey.hasPrefix("ss:") {
                solarBodies[String(rawKey.dropFirst(3))] = entry
            } else if rawKey.hasPrefix("zone:") {
                solarZones[String(rawKey.dropFirst(5))] = entry
            } else if rawKey.hasPrefix("mis:") {
                missions[String(rawKey.dropFirst(4))] = entry
            } else if rawKey.hasPrefix("moon:") {
                moons[String(rawKey.dropFirst(5))] = entry
            } else if rawKey.hasPrefix("sx:") {
                spaceXPads[String(rawKey.dropFirst(3))] = entry
            } else if rawKey == "halley" {
                halley = entry
            } else if rawKey == "hidden" {
                hidden = entry
            }
        }
        return SurfacePinAtlas(
            key: key,
            texture: packed.texture,
            iconOnly: packed.iconOnly,
            labeled: packed.labeled,
            constellations: constellations,
            solarBodies: solarBodies,
            solarZones: solarZones,
            missions: missions,
            moons: moons,
            spaceXPads: spaceXPads,
            halley: halley,
            hidden: hidden
        )
    }

    private func ensureWaypointAtlas(count: Int) -> (texture: MTLTexture, entries: [PinSpriteEntry])? {
        guard count > 0 else { return nil }
        let (fontPercent, atlasScale) = currentAtlasMetrics()
        if let c = waypointAtlasCache, c.count >= count, c.fontScalePercent == fontPercent, c.atlasScaleInt == atlasScale {
            return (c.texture, c.entries)
        }
        let targetCount = max(count, waypointAtlasCache?.count ?? 0)
        let fScale = CGFloat(fontPercent) / 100.0
        let upScale = max(1.0, fScale)
        let cyanCol = NSColor(srgbRed: 0.24, green: 0.86, blue: 1.0, alpha: 1.0)
        let mpAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedSystemFont(ofSize: 9.5 * fScale, weight: .bold),
            .foregroundColor: NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 1.0)
        ]
        var specs: [SpriteSpec] = []
        specs.reserveCapacity(targetCount)
        for idx in 0..<targetCount {
            let attr = NSAttributedString(string: "\(idx + 1)", attributes: mpAttrs)
            specs.append(SpriteSpec(
                key: "\(idx)", eraIcon: nil, landmarkID: nil,
                leading: .none, text: (attr, attr.size()),
                fill: cyanCol,
                stroke: NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 1.0), strokeWidth: 1.0,
                padH: 0, padV: 0, gap: 0, minHeight: 0,
                circleDiameter: 18.0 * upScale, anchorToLeading: false
            ))
        }
        let packed = packAndRasterizeSprites(specs, scale: CGFloat(atlasScale), widthHint: 1024)
        var entries: [PinSpriteEntry] = []
        entries.reserveCapacity(targetCount)
        for idx in 0..<targetCount {
            if let e = packed.sprites["\(idx)"] { entries.append(e) }
        }
        waypointAtlasCache = (targetCount, fontPercent, atlasScale, packed.texture, entries)
        return (packed.texture, entries)
    }

    private func ensureExtraConstellationSprite(id: String) -> (texture: MTLTexture, entry: PinSpriteEntry)? {
        let (fontPercent, atlasScale) = currentAtlasMetrics()
        if let c = extraConSpriteCache, c.id == id, c.fontScalePercent == fontPercent, c.atlasScaleInt == atlasScale {
            return (c.texture, c.entry)
        }
        guard let target = majorConstellationCache.first(where: { $0.constellation.id == id }) else { return nil }
        let fScale = CGFloat(fontPercent) / 100.0
        let attr = NSAttributedString(string: target.upperName, attributes: [
            .font: Self.roundedFont(size: 8.5 * fScale, weight: .medium),
            .foregroundColor: NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.46),
            .kern: 1.6 * fScale
        ])
        let spec = SpriteSpec(
            key: "extra", eraIcon: nil, landmarkID: nil,
            leading: .none, text: (attr, attr.size()),
            fill: nil, stroke: nil, strokeWidth: 0,
            padH: 3.0 * fScale, padV: 2.0 * fScale, gap: 0, minHeight: 0,
            circleDiameter: nil, anchorToLeading: false
        )
        let reuse = (extraConSpriteCache?.fontScalePercent == fontPercent && extraConSpriteCache?.atlasScaleInt == atlasScale)
            ? extraConSpriteCache?.texture : nil
        let packed = packAndRasterizeSprites([spec], scale: CGFloat(atlasScale), widthHint: 512, reuseTexture: reuse)
        guard let entry = packed.sprites["extra"] else { return nil }
        extraConSpriteCache = (id, fontPercent, atlasScale, packed.texture, entry)
        return (packed.texture, entry)
    }

    private func ensureTransferProbeSprite(day: Int) -> (texture: MTLTexture, entry: PinSpriteEntry)? {
        let (fontPercent, atlasScale) = currentAtlasMetrics()
        if let c = transferProbeCache, c.day == day, c.fontScalePercent == fontPercent, c.atlasScaleInt == atlasScale {
            return (c.texture, c.entry)
        }
        let fScale = CGFloat(fontPercent) / 100.0
        let mintCol = NSColor(srgbRed: 0.25, green: 0.90, blue: 0.72, alpha: 1.0)
        let sym = Self.monochromeSymbol(name: "paperplane.fill", pointSize: 8.0 * fScale, weight: .bold, color: mintCol)
        let attr = NSAttributedString(string: "Day \(day)", attributes: [
            .font: NSFont.monospacedSystemFont(ofSize: 8.5 * fScale, weight: .bold),
            .foregroundColor: NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 1.0)
        ])
        let spec = SpriteSpec(
            key: "probe", eraIcon: nil, landmarkID: nil,
            leading: sym.map { .symbol($0.image, $0.size, $0.color) } ?? .dot(5.0 * fScale, mintCol),
            text: (attr, attr.size()),
            fill: NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.76),
            stroke: NSColor(srgbRed: 0.25, green: 0.90, blue: 0.72, alpha: 0.72), strokeWidth: 0.7,
            padH: 6.0 * fScale, padV: 2.0 * fScale, gap: 3.5 * fScale, minHeight: 16.0 * fScale,
            circleDiameter: nil, anchorToLeading: false
        )
        let reuse = (transferProbeCache?.fontScalePercent == fontPercent && transferProbeCache?.atlasScaleInt == atlasScale)
            ? transferProbeCache?.texture : nil
        let packed = packAndRasterizeSprites([spec], scale: CGFloat(atlasScale), widthHint: 512, reuseTexture: reuse)
        guard let entry = packed.sprites["probe"] else { return nil }
        transferProbeCache = (day, fontPercent, atlasScale, packed.texture, entry)
        return (packed.texture, entry)
    }

    private func uploadToRingBuffer<T>(_ items: [T], pool: inout [MTLBuffer?], minBytes: Int) -> MTLBuffer? {
        guard !items.isEmpty else { return nil }
        let needed = items.count * MemoryLayout<T>.stride
        let slot = frameCounter % pool.count
        if pool[slot] == nil || pool[slot]!.length < needed {
            pool[slot] = device.makeBuffer(length: max(needed, minBytes), options: .storageModeShared)
        }
        guard let buf = pool[slot] else { return nil }
        items.withUnsafeBytes { raw in
            if let base = raw.baseAddress {
                memcpy(buf.contents(), base, raw.count)
            }
        }
        return buf
    }

    private func encodeBillboardInstances(
        enc: MTLRenderCommandEncoder,
        uniforms: GlobeUniforms,
        instances: [SurfacePinInstance],
        texture: MTLTexture,
        pool: inout [MTLBuffer?],
        minSlots: Int
    ) {
        guard !instances.isEmpty,
              let buf = uploadToRingBuffer(instances, pool: &pool, minBytes: minSlots * MemoryLayout<SurfacePinInstance>.stride) else {
            return
        }
        var uCopy = uniforms
        var pinVP = SIMD4<Float>(currentDrawableSize.x, currentDrawableSize.y, currentBackingScale, Float(Self.pinSpritePadPt))
        enc.setDepthStencilState(depthAlwaysState)
        enc.setRenderPipelineState(surfacePinPipeline)
        enc.setVertexBuffer(buf, offset: 0, index: 0)
        enc.setVertexBytes(&uCopy, length: MemoryLayout<GlobeUniforms>.stride, index: 1)
        enc.setVertexBytes(&pinVP, length: MemoryLayout<SIMD4<Float>>.stride, index: 2)
        enc.setFragmentTexture(texture, index: 0)
        enc.setFragmentBytes(&pinVP, length: MemoryLayout<SIMD4<Float>>.stride, index: 2)
        enc.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: instances.count)
    }

    private func recordHitBox(
        target: InteractiveBillboardTarget,
        screenPoint: CGPoint,
        entry: PinSpriteEntry,
        anchorOverride: CGPoint? = nil,
        isSky: Bool = false
    ) {
        let anchor = anchorOverride ?? entry.anchorOffsetPt
        let cx = screenPoint.x + anchor.x
        let cy = screenPoint.y - anchor.y
        lastInteractiveHitBoxes.append(InteractiveHitBox(
            target: target,
            centerPt: CGPoint(x: cx, y: cy),
            halfSizePt: CGSize(
                width: max(12.0, entry.pillSizePt.width * 0.5 + 3.0),
                height: max(11.0, entry.pillSizePt.height * 0.5 + 3.0)
            ),
            isSky: isSky
        ))
    }

    private func drawSkyConstellationBillboards(
        enc: MTLRenderCommandEncoder,
        uniforms: GlobeUniforms,
        atlas: SurfacePinAtlas,
        flatFade: Float
    ) {
        let alpha: Float = isSolarSystemView ? 1.0 : max(0.0, min(1.0, (0.3 - flatFade) / 0.18))
        guard alpha > 0.004 else { return }

        scratchSkyInstances.removeAll(keepingCapacity: true)
        let goldTint = SIMD3<Float>(1.0, 0.86, 0.46)
        let viewSize = currentViewSize

        for entry in majorConstellationCache where Self.majorConstellationIDs.contains(entry.constellation.id) {
            guard let sprite = atlas.constellations[entry.constellation.id] else { continue }
            let isSelected = entry.constellation.id == selectedConstellationID
            let isHovered = entry.constellation.id == hoveredConstellationID
            let highlight: Float = isSelected ? 1.0 : (isHovered ? 0.85 : 0.0)
            scratchSkyInstances.append(SurfacePinInstance(
                posOrLatLon: SIMD4(entry.pos.x, entry.pos.y, entry.pos.z, 0),
                modeAlphaScale: SIMD4(1.0, alpha, 1.0, 0.0),
                uvRect: sprite.uvRect,
                sizeAnchor: SIMD4(Float(sprite.quadSizePt.width), Float(sprite.quadSizePt.height), 0, 0),
                tintHighlight: SIMD4(goldTint.x, goldTint.y, goldTint.z, highlight)
            ))
            if viewSize.width > 1 && viewSize.height > 1,
               let sp = projectToScreen(entry.pos, viewSize: viewSize) {
                recordHitBox(target: .constellation(entry.constellation), screenPoint: sp, entry: sprite, isSky: true)
            }
        }
        encodeBillboardInstances(enc: enc, uniforms: uniforms, instances: scratchSkyInstances, texture: atlas.texture, pool: &skyPinInstanceBuffers, minSlots: 24)

        if let selID = selectedConstellationID,
           !Self.majorConstellationIDs.contains(selID),
           let extra = ensureExtraConstellationSprite(id: selID),
           let entry = majorConstellationCache.first(where: { $0.constellation.id == selID }) {
            let inst = SurfacePinInstance(
                posOrLatLon: SIMD4(entry.pos.x, entry.pos.y, entry.pos.z, 0),
                modeAlphaScale: SIMD4(1.0, alpha, 1.0, 0.0),
                uvRect: extra.entry.uvRect,
                sizeAnchor: SIMD4(Float(extra.entry.quadSizePt.width), Float(extra.entry.quadSizePt.height), 0, 0),
                tintHighlight: SIMD4(goldTint.x, goldTint.y, goldTint.z, 1.0)
            )
            if viewSize.width > 1 && viewSize.height > 1,
               let sp = projectToScreen(entry.pos, viewSize: viewSize) {
                recordHitBox(target: .constellation(entry.constellation), screenPoint: sp, entry: extra.entry, isSky: true)
            }
            encodeBillboardInstances(enc: enc, uniforms: uniforms, instances: [inst], texture: extra.texture, pool: &auxSkyPinInstanceBuffers, minSlots: 4)
        }
    }

    private func drawForegroundBillboards(
        enc: MTLRenderCommandEncoder,
        uniforms: GlobeUniforms,
        atlas: SurfacePinAtlas,
        timeSec: Double,
        flatFade: Float,
        solarDir: SIMD3<Float>,
        orrerySnapshot: OrreryFrameSnapshot?
    ) {
        scratchPinInstances.removeAll(keepingCapacity: true)
        let viewSize = currentViewSize
        let hasValidView = viewSize.width > 1 && viewSize.height > 1

        func appendWorldSprite(
            _ pos: SIMD3<Float>,
            entry: PinSpriteEntry,
            anchorY: Float = 0,
            alpha: Float = 1.0,
            scaleMul: Float = 1.0,
            tint: SIMD3<Float> = SIMD3(1, 1, 1),
            highlight: Float = 0.0,
            hasRing: Bool = true,
            hitTarget: InteractiveBillboardTarget? = nil
        ) {
            scratchPinInstances.append(SurfacePinInstance(
                posOrLatLon: SIMD4(pos.x, pos.y, pos.z, 0),
                modeAlphaScale: SIMD4(1.0, alpha, scaleMul, hasRing ? 1.0 : 0.0),
                uvRect: entry.uvRect,
                sizeAnchor: SIMD4(Float(entry.quadSizePt.width), Float(entry.quadSizePt.height), Float(entry.anchorOffsetPt.x), anchorY),
                tintHighlight: SIMD4(tint.x, tint.y, tint.z, highlight)
            ))
            if let hitTarget, hasValidView, let sp = projectToScreen(pos, viewSize: viewSize) {
                recordHitBox(target: hitTarget, screenPoint: sp, entry: entry, anchorOverride: CGPoint(x: entry.anchorOffsetPt.x, y: CGFloat(anchorY)))
            }
        }

        if isSolarSystemView {
            let snap = orrerySnapshot ?? computeOrreryFrameSnapshot()
            let sunPos = snap.bodyPositions.first ?? .zero
            let sunRadius = snap.bodyRadii.first ?? 1.4
            let rockyStaggerOffsets = Self.rockyStaggerOffsets

            // 1. Solar System Zones (back-to-front, hovered/selected on top)
            if !isSizeLineupActive && overlays.solarZones {
                var hotZones: [SolarSystemZone] = []
                for zone in SolarSystemPhenomenaCatalog.zones {
                    if zone.id == hoveredSolarZoneID || zone.id == selectedSolarZoneID {
                        hotZones.append(zone)
                        continue
                    }
                    guard let entry = atlas.solarZones[zone.id] else { continue }
                    let r = (zone.innerRadius + zone.outerRadius) * 0.5
                    let zp = SIMD3<Float>(cos(zone.labelAngleRad) * r, 0.25, sin(zone.labelAngleRad) * r)
                    appendWorldSprite(zp, entry: entry, tint: zone.accentColor, highlight: 0.0, hitTarget: .solarZone(zone))
                }
                for zone in hotZones {
                    guard let entry = atlas.solarZones[zone.id] else { continue }
                    let r = (zone.innerRadius + zone.outerRadius) * 0.5
                    let zp = SIMD3<Float>(cos(zone.labelAngleRad) * r, 0.25, sin(zone.labelAngleRad) * r)
                    appendWorldSprite(zp, entry: entry, scaleMul: 1.04, tint: zone.accentColor, highlight: 0.95, hitTarget: .solarZone(zone))
                }
            }

            // 2. Hidden Deep-Space Signals ("???")
            if !isSizeLineupActive && !isSolarEventActive, let entry = atlas.hidden {
                let purpleTint = SIMD3<Float>(0.76, 0.48, 1.0)
                if !plutoUnlocked && (overlays.solarZones || distance > 29.0), let pPos = snap.plutoPos {
                    let hot = hoveredHiddenSignalID == "pluto"
                    appendWorldSprite(pPos, entry: entry, scaleMul: hot ? 1.06 : 1.0, tint: purpleTint, highlight: hot ? 1.0 : 0.0, hitTarget: .hiddenSignal(id: "pluto"))
                }
                if !halleyUnlocked && distance > 29.0, let hPos = snap.halleyPos {
                    let hot = hoveredHiddenSignalID == "halley"
                    appendWorldSprite(hPos, entry: entry, scaleMul: hot ? 1.06 : 1.0, tint: purpleTint, highlight: hot ? 1.0 : 0.0, hitTarget: .hiddenSignal(id: "halley"))
                }
            }

            // 3. Solar System Bodies (Sun + 8 Planets + Eclipse Moon + Unlocked Pluto; selected/hovered on top)
            struct PendingBodyLabel {
                let body: PlanetaryBody
                let pos: SIMD3<Float>
                let anchorY: Float
                let entry: PinSpriteEntry
                let isHot: Bool
            }
            var bodyLabels: [PendingBodyLabel] = []
            bodyLabels.reserveCapacity(12)

            for (idx, spec) in SolarSystemCatalog.orrerySpecs.enumerated() {
                let pos = snap.bodyPositions[idx]
                let radius = snap.bodyRadii[idx]
                let body = SolarSystemCatalog.body(id: spec.bodyID)
                guard let entry = atlas.solarBodies[body.id] else { continue }

                // In Size Lineup mode, pin the Sun's label onto its visible right limb since its giant center sits off-left
                let anchorPos: SIMD3<Float> = (isSizeLineupActive && body.isStar)
                    ? pos + SIMD3<Float>(radius * 0.96, 0, 0)
                    : pos
                if !isSizeLineupActive && spec.orbitRadius > 0
                    && SphereMath.isOccludedByUnitSphere(point: pos - sunPos, from: lastEye - sunPos, sphereRadius: sunRadius) {
                    continue
                }
                let radiusPx = hasValidView ? projectedRadiusPt(center: anchorPos, radius: radius, viewSize: viewSize) : 12.0
                let offsetY: CGFloat
                if isSizeLineupActive {
                    if body.isStar {
                        offsetY = 0
                    } else if sizeLineupFocus != .rockyWorlds, let stagger = rockyStaggerOffsets[body.id] {
                        offsetY = stagger
                    } else {
                        offsetY = min(130, max(18, radiusPx + 14))
                    }
                } else {
                    offsetY = body.isStar ? 38 : min(210, max(18, radiusPx + 14))
                }
                let isHot = (body.id == selectedSolarBodyID || body.id == hoveredSolarBodyID)
                bodyLabels.append(PendingBodyLabel(body: body, pos: anchorPos, anchorY: Float(-offsetY), entry: entry, isHot: isHot))
            }

            if let mPos = snap.moonPos, let entry = atlas.solarBodies["moon"] {
                let moon = SolarSystemCatalog.body(id: "moon")
                let radiusPx = hasValidView ? projectedRadiusPt(center: mPos, radius: snap.moonRadius, viewSize: viewSize) : 10.0
                let offsetY = -max(18, radiusPx + 12)
                let isHot = (moon.id == selectedSolarBodyID || moon.id == hoveredSolarBodyID)
                bodyLabels.append(PendingBodyLabel(body: moon, pos: mPos, anchorY: Float(-offsetY), entry: entry, isHot: isHot))
            }

            if plutoUnlocked, let pPos = snap.plutoPos, let entry = atlas.solarBodies["pluto"] {
                let offsetY: CGFloat = isSizeLineupActive ? -20 : 20
                let isHot = ("pluto" == selectedSolarBodyID || "pluto" == hoveredSolarBodyID)
                bodyLabels.append(PendingBodyLabel(body: SolarSystemCatalog.pluto, pos: pPos, anchorY: Float(-offsetY), entry: entry, isHot: isHot))
            }

            let cyanTint = SIMD3<Float>(0.24, 0.86, 1.0)
            for item in bodyLabels where !item.isHot {
                appendWorldSprite(item.pos, entry: item.entry, anchorY: item.anchorY, tint: cyanTint, highlight: 0.0, hitTarget: .solarBody(item.body))
            }
            for item in bodyLabels where item.isHot {
                appendWorldSprite(item.pos, entry: item.entry, anchorY: item.anchorY, tint: cyanTint, highlight: 0.95, hitTarget: .solarBody(item.body))
            }

            // 4. Halley's Comet
            if !isSizeLineupActive && halleyUnlocked, let hPos = snap.halleyPos, let entry = atlas.halley {
                let hot = isHalleySelected || hoveredHalley
                appendWorldSprite(hPos, entry: entry, scaleMul: hot ? 1.05 : 1.0, tint: cyanTint, highlight: hot ? 0.95 : 0.0, hitTarget: .halleyComet)
            }

            // 5. Orrery Missions
            if !isSizeLineupActive && overlays.missions {
                let earthIdx = Self.earthOrreryIndex
                var hotMissions: [(SpaceMission, SIMD3<Float>, PinSpriteEntry)] = []
                for mission in SpaceMissionCatalog.visibleMissions(plutoUnlocked: plutoUnlocked, halleyUnlocked: halleyUnlocked) where mission.showInOrrery {
                    guard let entry = atlas.missions[mission.id] else { continue }
                    let mp: SIMD3<Float>
                    if case .escaping = mission.orbitSpec {
                        mp = SphereMath.missionWorldPosition(mission.orbitSpec, timeSec: solarSystemTime, solarDir: SIMD3(0, 0, 1))
                    } else if mission.bodyID == "sun" {
                        mp = SphereMath.missionWorldPosition(.orbiting(radius: 1.92, inclinationDeg: 14, speed: 0.55, initialPhaseRad: 1.1, eccentricity: 0.2), timeSec: solarSystemTime, solarDir: SIMD3(0, 0, 1))
                    } else if mission.bodyID == "earth", let eIdx = earthIdx {
                        let ePos = snap.bodyPositions[eIdx]
                        let eDir = simd_length_squared(ePos) > 1e-8 ? simd_normalize(ePos) : SIMD3<Float>(1, 0, 0)
                        mp = ePos + eDir * 0.72
                    } else if mission.bodyID == "pluto", let pPos = snap.plutoPos {
                        mp = pPos + SIMD3(0.45, 0.28, 0.0)
                    } else if mission.bodyID == "halley", let hPos = snap.halleyPos {
                        mp = hPos + SIMD3(0.35, 0.30, 0.0)
                    } else {
                        continue
                    }
                    if mission.id == selectedMissionID || mission.id == hoveredMissionID {
                        hotMissions.append((mission, mp, entry))
                    } else {
                        appendWorldSprite(mp, entry: entry, tint: cyanTint, highlight: 0.0, hitTarget: .mission(mission))
                    }
                }
                for (mission, mp, entry) in hotMissions {
                    let isSel = mission.id == selectedMissionID
                    let tint = isSel ? SIMD3<Float>(1.0, 0.84, 0.18) : cyanTint
                    appendWorldSprite(mp, entry: entry, scaleMul: 1.05, tint: tint, highlight: 0.95, hitTarget: .mission(mission))
                }
            }

            encodeBillboardInstances(enc: enc, uniforms: uniforms, instances: scratchPinInstances, texture: atlas.texture, pool: &pinInstanceBuffers, minSlots: 64)

            // 6. Dynamic Mars Transfer Probe ("Day N") using dedicated reusable single-sprite texture
            if !isSizeLineupActive && overlays.marsLaunchWindow,
               let launchAngle = marsLaunchEarthAngle, let startT = marsLaunchStartTime {
                let rawFrac = marsTransferLockedProgress ?? min(1.0, max(0.0, (solarSystemTime - startT) / Self.marsTransferDurationSec))
                let day = Int((rawFrac * Double(MarsTransferState.cruiseDays)).rounded())
                if let probe = ensureTransferProbeSprite(day: day),
                   let rE = SolarSystemCatalog.orrerySpecByID["earth"]?.orbitRadius,
                   let rM = SolarSystemCatalog.orrerySpecByID["mars"]?.orbitRadius {
                    let pp = SphereMath.hohmannTransferPosition(launchEarthAngle: launchAngle, r1: rE, r2: rM, fraction: Float(rawFrac))
                    let probeInst = SurfacePinInstance(
                        posOrLatLon: SIMD4(pp.x, pp.y, pp.z, 0),
                        modeAlphaScale: SIMD4(1.0, 1.0, 1.0, 1.0),
                        uvRect: probe.entry.uvRect,
                        sizeAnchor: SIMD4(Float(probe.entry.quadSizePt.width), Float(probe.entry.quadSizePt.height), 0, 0),
                        tintHighlight: SIMD4(0.25, 0.90, 0.72, 0.0)
                    )
                    encodeBillboardInstances(enc: enc, uniforms: uniforms, instances: [probeInst], texture: probe.texture, pool: &probePinInstanceBuffers, minSlots: 4)
                }
            }
            return
        }

        // MARK: Single-Body View Billboards

        // 1. Microstate analytical AA dots (hovered drawn on top)
        let microAlpha = microstateVisibilityAlpha()
        if microAlpha > 0.004 {
            var hoveredMS: Country?
            for ms in repository.microstates {
                if ms.id == hoveredMicrostateID {
                    hoveredMS = ms
                    continue
                }
                scratchPinInstances.append(SurfacePinInstance(
                    posOrLatLon: SIMD4(Float(ms.centroidLat), Float(ms.centroidLon), 0.0015, 0.02),
                    modeAlphaScale: SIMD4(0.0, microAlpha, 1.0, 0.0),
                    uvRect: SIMD4(0, 0, 0, 2.75),
                    sizeAnchor: SIMD4(14.0, 14.0, 0, 0),
                    tintHighlight: SIMD4(0.35, 0.86, 1.0, 0.0)
                ))
            }
            if let ms = hoveredMS {
                scratchPinInstances.append(SurfacePinInstance(
                    posOrLatLon: SIMD4(Float(ms.centroidLat), Float(ms.centroidLon), 0.0015, 0.02),
                    modeAlphaScale: SIMD4(0.0, microAlpha, 1.18, 0.0),
                    uvRect: SIMD4(0, 0, 0, 2.75),
                    sizeAnchor: SIMD4(16.0, 16.0, 0, 0),
                    tintHighlight: SIMD4(0.35, 0.86, 1.0, 1.0)
                ))
            }
        }

        // 2. Landmark icon / icon+label sprites (selected & hovered drawn on top)
        let showLandmarks = overlays.wonders || showWondersForQuiz
        if showLandmarks {
            let landmarks = LandmarkCatalog.landmarks(for: activeBody.id)
            if !landmarks.isEmpty {
                let labelBlend = landmarkLabelBlend()
                func appendLandmark(_ lm: PlanetaryLandmark, highlight: Float, scaleMul: Float) {
                    let rgb = lm.era.markerRGB
                    if labelBlend < 0.996, let entry = atlas.iconOnly[lm.era] {
                        scratchPinInstances.append(SurfacePinInstance(
                            posOrLatLon: SIMD4(Float(lm.lat), Float(lm.lon), 0.0015, 0.02),
                            modeAlphaScale: SIMD4(0.0, 1.0 - labelBlend, scaleMul, 1.0),
                            uvRect: entry.uvRect,
                            sizeAnchor: SIMD4(Float(entry.quadSizePt.width), Float(entry.quadSizePt.height), Float(entry.anchorOffsetPt.x), Float(entry.anchorOffsetPt.y)),
                            tintHighlight: SIMD4(rgb.x, rgb.y, rgb.z, highlight)
                        ))
                    }
                    if labelBlend > 0.004, let entry = atlas.labeled[lm.id] {
                        scratchPinInstances.append(SurfacePinInstance(
                            posOrLatLon: SIMD4(Float(lm.lat), Float(lm.lon), 0.0015, 0.02),
                            modeAlphaScale: SIMD4(0.0, labelBlend, scaleMul, 1.0),
                            uvRect: entry.uvRect,
                            sizeAnchor: SIMD4(Float(entry.quadSizePt.width), Float(entry.quadSizePt.height), Float(entry.anchorOffsetPt.x), Float(entry.anchorOffsetPt.y)),
                            tintHighlight: SIMD4(rgb.x, rgb.y, rgb.z, highlight)
                        ))
                    }
                }

                var selectedLM: PlanetaryLandmark?
                var hoveredLM: PlanetaryLandmark?
                for lm in landmarks {
                    if lm.id == hoveredLandmarkID { hoveredLM = lm }
                    else if lm.id == selectedLandmarkID { selectedLM = lm }
                    else { appendLandmark(lm, highlight: 0.0, scaleMul: 1.0) }
                }
                if let lm = selectedLM { appendLandmark(lm, highlight: 0.85, scaleMul: 1.08) }
                if let lm = hoveredLM { appendLandmark(lm, highlight: 1.0, scaleMul: 1.12) }
            }
        }

        // 3. Orbiting Moons & Parent Body labels (3D space, smooth fade on flat morph)
        let spaceAlpha = max(0.0, min(1.0, (0.5 - flatFade) / 0.22))
        let spinRad = projection == .globe3D ? bodySpinRad : 0
        if spaceAlpha > 0.004 {
            let upScale = max(1.0, uiFontScale)
            if (overlays.moons || isEarthEclipseActive) && activeBody.capabilities.contains(.moons) {
                for moon in SolarSystemCatalog.moons(of: activeBody.id)
                where (overlays.moons && overlays.moonLabels) || moon.id == hoveredMoonID {
                    guard let entry = atlas.moons[moon.id] else { continue }
                    let mp = activeMoonPosition(moon, timeSec: timeSec, solarDir: solarDir)
                    if !SphereMath.isOccludedByUnitSphere(point: mp, from: lastEye) {
                        appendWorldSprite(mp, entry: entry, anchorY: 24.0 * upScale, alpha: spaceAlpha)
                    }
                }
            }

            if overlays.parentBody, let parent = activeParentBody,
               overlays.moonLabels || parent.id == hoveredMoonID,
               let entry = atlas.moons[parent.id] {
                let layout = SphereMath.parentWorldLayout(for: activeBody, parent: parent)
                let pPos = SphereMath.parentWorldPosition(distance: layout.distance, bodySpinRad: spinRad)
                if !isSphereFullyOccludedByUnitSphere(center: pPos, radius: layout.radius, from: lastEye) {
                    let radiusPx = hasValidView ? projectedRadiusPt(center: pPos, radius: layout.radius, viewSize: viewSize) : 24.0
                    let anchorY = Float(min(180.0, max(24.0, radiusPx + 14.0)))
                    appendWorldSprite(pPos, entry: entry, anchorY: anchorY, alpha: spaceAlpha)
                }
            }

            if (overlays.dayNight || isEarthEclipseActive),
               activeBody.capabilities.contains(.dayNight),
               hoveredMoonID == SolarSystemCatalog.sun.id,
               let entry = atlas.moons[SolarSystemCatalog.sun.id] {
                let layout = SphereMath.backgroundSunLayout(for: activeBody)
                let sPos = SphereMath.backgroundSunPosition(solarDir: solarDir, distance: layout.distance)
                if !isSphereFullyOccludedByUnitSphere(center: sPos, radius: layout.radius, from: lastEye) {
                    let radiusPx = hasValidView ? projectedRadiusPt(center: sPos, radius: layout.radius, viewSize: viewSize) : 24.0
                    let anchorY = Float(min(180.0, max(24.0, radiusPx + 14.0)))
                    appendWorldSprite(sPos, entry: entry, anchorY: anchorY, alpha: spaceAlpha)
                }
            }
        }

        // 4. SpaceX Launch / Landing Pads (GPU surface-locked, smooth horizon + zoom fade)
        let padAlpha = spaceXPadVisibilityAlpha()
        if padAlpha > 0.004 {
            var hoveredPad: (name: String, bodyID: String, point: GeoPoint, missionID: String)?
            func appendSpaceXPad(_ pad: (name: String, bodyID: String, point: GeoPoint, missionID: String), highlight: Float, scaleMul: Float) {
                guard let entry = atlas.spaceXPads[pad.name] else { return }
                scratchPinInstances.append(SurfacePinInstance(
                    posOrLatLon: SIMD4(Float(pad.point.lat), Float(pad.point.lon), 0.003, 0.03),
                    modeAlphaScale: SIMD4(0.0, padAlpha, scaleMul, 1.0),
                    uvRect: entry.uvRect,
                    sizeAnchor: SIMD4(Float(entry.quadSizePt.width), Float(entry.quadSizePt.height), 0, 0),
                    tintHighlight: SIMD4(1.0, 1.0, 1.0, highlight)
                ))
                if padAlpha > 0.15 && hasValidView,
                   let sp = projectedSurfacePinPoint(lat: pad.point.lat, lon: pad.point.lon, viewSize: viewSize, minDot: 0.04, altitudeOffset: 0.003) {
                    recordHitBox(target: .spaceXPad(name: pad.name, missionID: pad.missionID), screenPoint: sp, entry: entry)
                }
            }
            for pad in SpaceXCatalog.hiddenPads where pad.bodyID == activeBody.id {
                let padKey = "\(pad.missionID)-\(pad.name)"
                if padKey == hoveredSpaceXPadKey { hoveredPad = pad }
                else { appendSpaceXPad(pad, highlight: 0.0, scaleMul: 1.0) }
            }
            if let pad = hoveredPad {
                appendSpaceXPad(pad, highlight: 0.90, scaleMul: 1.06)
            }
        }

        // 5. Primary NASA Missions (zero-alloc dictionary lookup)
        if spaceAlpha > 0.004 && overlays.missions && !overlays.interiorCutaway {
            let cyanTint = SIMD3<Float>(0.24, 0.86, 1.0)
            let yellowTint = SIMD3<Float>(1.0, 0.84, 0.18)
            let primaryMissions = SpaceMissionCatalog.localMissions(for: activeBody.id, plutoUnlocked: plutoUnlocked, halleyUnlocked: halleyUnlocked)

            func appendBodyMission(_ mission: SpaceMission, highlight: Float, scaleMul: Float, tint: SIMD3<Float>) {
                guard let entry = atlas.missions[mission.id] else { return }
                if case .surface(let pt) = mission.orbitSpec {
                    scratchPinInstances.append(SurfacePinInstance(
                        posOrLatLon: SIMD4(Float(pt.lat), Float(pt.lon), 0.008, 0.02),
                        modeAlphaScale: SIMD4(0.0, spaceAlpha, scaleMul, 1.0),
                        uvRect: entry.uvRect,
                        sizeAnchor: SIMD4(Float(entry.quadSizePt.width), Float(entry.quadSizePt.height), 0, 0),
                        tintHighlight: SIMD4(tint.x, tint.y, tint.z, highlight)
                    ))
                    if hasValidView,
                       let sp = projectedSurfacePinPoint(lat: pt.lat, lon: pt.lon, viewSize: viewSize, minDot: 0.03, altitudeOffset: 0.008) {
                        recordHitBox(target: .mission(mission), screenPoint: sp, entry: entry)
                    }
                } else {
                    let mp = SphereMath.missionWorldPosition(mission.orbitSpec, timeSec: timeSec, solarDir: solarDir, bodySpinRad: spinRad)
                    if !SphereMath.isOccludedByUnitSphere(point: mp, from: lastEye) {
                        appendWorldSprite(mp, entry: entry, alpha: spaceAlpha, scaleMul: scaleMul, tint: tint, highlight: highlight, hitTarget: .mission(mission))
                    }
                }
            }

            var hotMissions: [SpaceMission] = []
            for mission in primaryMissions {
                if mission.id == selectedMissionID || mission.id == hoveredMissionID {
                    hotMissions.append(mission)
                } else {
                    appendBodyMission(mission, highlight: 0.0, scaleMul: 1.0, tint: cyanTint)
                }
            }
            for mission in hotMissions {
                let isSel = mission.id == selectedMissionID
                appendBodyMission(mission, highlight: 0.95, scaleMul: 1.06, tint: isSel ? yellowTint : cyanTint)
            }
        }

        encodeBillboardInstances(enc: enc, uniforms: uniforms, instances: scratchPinInstances, texture: atlas.texture, pool: &pinInstanceBuffers, minSlots: 256)

        // 6. Measurement Waypoints (dedicated tiny atlas so clicking waypoints never rebuilds Earth's landmark atlas)
        if !measureWaypoints.isEmpty, let wpAtlas = ensureWaypointAtlas(count: measureWaypoints.count) {
            var wpInstances: [SurfacePinInstance] = []
            wpInstances.reserveCapacity(measureWaypoints.count)
            for (idx, pt) in measureWaypoints.enumerated() where idx < wpAtlas.entries.count {
                let entry = wpAtlas.entries[idx]
                wpInstances.append(SurfacePinInstance(
                    posOrLatLon: SIMD4(Float(pt.lat), Float(pt.lon), 0.003, 0.02),
                    modeAlphaScale: SIMD4(0.0, 1.0, 1.0, 0.0),
                    uvRect: entry.uvRect,
                    sizeAnchor: SIMD4(Float(entry.quadSizePt.width), Float(entry.quadSizePt.height), 0, 0),
                    tintHighlight: SIMD4(1, 1, 1, 0)
                ))
            }
            encodeBillboardInstances(enc: enc, uniforms: uniforms, instances: wpInstances, texture: wpAtlas.texture, pool: &auxPinInstanceBuffers, minSlots: 16)
        }
    }

    private func drawLines(
        enc: MTLRenderCommandEncoder,
        buffer: MTLBuffer,
        vertexCount: Int,
        color: SIMD4<Float> = .zero,
        altOffset: Float = 0,
        widthPt: Float,
        roundCaps: Bool = false
    ) {
        let segCount = vertexCount / 2
        guard segCount > 0 else { return }
        let signedHW = widthPt * 0.5 * currentBackingScale * (roundCaps ? -1.0 : 1.0)
        var lp = LineRenderParams(
            color: color,
            viewportStyle: SIMD4(currentDrawableSize.x, currentDrawableSize.y, signedHW, altOffset)
        )
        enc.setVertexBuffer(buffer, offset: 0, index: 0)
        enc.setVertexBytes(&lp, length: MemoryLayout<LineRenderParams>.stride, index: 2)
        enc.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: segCount)
    }

    private static func appendOrbitRing(radius: Float, inclinationDeg: Float, steps: Int, color: SIMD4<Float>, into verts: inout [WorldLineVert]) {
        let inc = inclinationDeg * Float(SphereMath.degToRad)
        let sinInc = sin(inc)
        let cosInc = cos(inc)
        for i in 0..<steps {
            let a0 = Float(i) / Float(steps) * Float.pi * 2.0
            let a1 = Float(i + 1) / Float(steps) * Float.pi * 2.0
            let p0 = SIMD3(radius * cos(a0), radius * sin(a0) * sinInc, radius * sin(a0) * cosInc)
            let p1 = SIMD3(radius * cos(a1), radius * sin(a1) * sinInc, radius * sin(a1) * cosInc)
            verts.append(WorldLineVert(pos: p0, color: color))
            verts.append(WorldLineVert(pos: p1, color: color))
        }
    }

    private func makeHighlightedConstellationVertices() -> [WorldLineVert]? {
        guard selectedConstellationID != nil || hoveredConstellationID != nil else { return nil }
        var verts: [WorldLineVert] = []
        let starCol = SIMD4<Float>(1.0, 0.86, 0.46, 0.95)
        let artCol = SIMD4<Float>(0.48, 0.84, 1.0, 0.68)
        for entry in repository.precomputedConstellations
        where entry.constellation.id == selectedConstellationID || entry.constellation.id == hoveredConstellationID {
            for pt in entry.segmentsXYZ {
                verts.append(WorldLineVert(pos: pt * 44.0, color: starCol))
            }
            if let artPts = constellationArtworkXYZ[entry.constellation.id] {
                for pt in artPts {
                    verts.append(WorldLineVert(pos: pt * 44.1, color: artCol))
                }
            }
        }
        return verts.isEmpty ? nil : verts
    }

    private func makeHighlightedOrbitVertices() -> [WorldLineVert]? {
        guard isSolarSystemView, hoveredSolarBodyID != nil || selectedSolarBodyID != nil else { return nil }
        var verts: [WorldLineVert] = []
        for spec in SolarSystemCatalog.orrerySpecs
        where spec.orbitRadius > 0 && (spec.bodyID == hoveredSolarBodyID || spec.bodyID == selectedSolarBodyID) {
            let body = SolarSystemCatalog.body(id: spec.bodyID)
            let col = SIMD4<Float>(body.accentTint.x, body.accentTint.y, body.accentTint.z, 0.68)
            Self.appendOrbitRing(radius: spec.orbitRadius, inclinationDeg: spec.inclinationDeg, steps: 256, color: col, into: &verts)
        }
        return verts.isEmpty ? nil : verts
    }

    // MARK: - Dynamic GPU Buffer Builders

    private struct WorldLineVert {
        var pos: SIMD3<Float>   // offset 0 (SIMD3 stride = 16)
        var color: SIMD4<Float> // offset 16 (total stride = 32)
    }

    private func rebuildDynamicBuffers() {

        // 1. Constellations (static base buffer; hover/selection drawn separately via tiny highlight ring buffer)
        let conKey = ConstellationBufferKey(enabled: overlays.constellations)
        if conKey != lastConstellationKey {
            lastConstellationKey = conKey
            if overlays.constellations {
                var verts: [WorldLineVert] = []
                verts.reserveCapacity(8_000)
                let starCol = SIMD4<Float>(0.76, 0.88, 1.0, 0.24)
                let artCol = SIMD4<Float>(0.42, 0.72, 1.0, 0.14)
                for entry in repository.precomputedConstellations {
                    for pt in entry.segmentsXYZ {
                        verts.append(WorldLineVert(pos: pt * 44.0, color: starCol))
                    }
                    if let artPts = constellationArtworkXYZ[entry.constellation.id] {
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

        // 2. Orbit ellipses (static base buffer; hovered/selected planet orbit drawn via tiny highlight ring buffer)
        let orbitKey = OrbitRingsBufferKey(
            isSolarSystemView: isSolarSystemView,
            bodyID: activeBody.id,
            moonsEnabled: overlays.moons
        )
        if orbitKey != lastOrbitRingsKey {
            lastOrbitRingsKey = orbitKey
            var orbitVerts: [WorldLineVert] = []
            if isSolarSystemView {
                orbitVerts.reserveCapacity(SolarSystemCatalog.orrerySpecs.count * 512)
                for spec in SolarSystemCatalog.orrerySpecs where spec.orbitRadius > 0 {
                    let body = SolarSystemCatalog.body(id: spec.bodyID)
                    let col = SIMD4<Float>(body.accentTint.x, body.accentTint.y, body.accentTint.z, 0.22)
                    Self.appendOrbitRing(radius: spec.orbitRadius, inclinationDeg: spec.inclinationDeg, steps: 256, color: col, into: &orbitVerts)
                }
            } else if overlays.moons && activeBody.capabilities.contains(.moons) {
                for moon in SolarSystemCatalog.moons(of: activeBody.id) {
                    let col = SIMD4<Float>(moon.accentTint.x, moon.accentTint.y, moon.accentTint.z, 0.20)
                    Self.appendOrbitRing(radius: moon.visualOrbitRadius, inclinationDeg: moon.visualOrbitInclinationDeg, steps: 160, color: col, into: &orbitVerts)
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
                    let pts = SphereMath.eccentricOrbitPoints(SolarSystemPhenomenaCatalog.plutoOrbit, steps: 256)
                    let col = SIMD4<Float>(0.88, 0.76, 0.66, selectedSolarBodyID == "pluto" ? 0.85 : 0.42)
                    for i in 0..<(pts.count - 1) {
                        extraVerts.append(WorldLineVert(pos: pts[i], color: col))
                        extraVerts.append(WorldLineVert(pos: pts[i + 1], color: col))
                    }
                }
                if halleyUnlocked {
                    let pts = SphereMath.eccentricOrbitPoints(SolarSystemPhenomenaCatalog.halleyOrbit, steps: 360)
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
                            let steps = 160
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
                    let orbArc = SphereMath.elevatedArcPoints(from: m.launchCoord, to: m.orbitalTargetCoord, peakAltitudeRatio: m.isMarsEDL ? 0.36 : 0.24, steps: 128)
                    for i in 0..<(orbArc.count - 1) {
                        sxVerts.append(WorldLineVert(pos: orbArc[i], color: orbCol))
                        sxVerts.append(WorldLineVert(pos: orbArc[i + 1], color: orbCol))
                    }
                    if !m.isMarsEDL {
                        let retArc = SphereMath.elevatedArcPoints(from: m.launchCoord, to: m.boosterLandCoord, peakAltitudeRatio: 0.14, steps: 80)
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
        let skipAntimeridian = projection != .globe3D && projection != .azimuthalEquidistant
        var gCoords: [Float] = []
        if route.geodesicPoints.count >= 2 {
            for i in 0..<(route.geodesicPoints.count - 1) {
                let a = route.geodesicPoints[i], b = route.geodesicPoints[i + 1]
                if skipAntimeridian && abs(b.lon - a.lon) > 180 { continue }
                gCoords.append(Float(a.lat)); gCoords.append(Float(a.lon))
                gCoords.append(Float(b.lat)); gCoords.append(Float(b.lon))
            }
        }
        routeGeodesicCount = gCoords.count / 2
        routeGeodesicBuffer = gCoords.isEmpty ? nil : device.makeBuffer(bytes: gCoords, length: gCoords.count * 4, options: .storageModeShared)

        var rCoords: [Float] = []
        if route.rhumbPoints.count >= 2 {
            for i in stride(from: 0, to: route.rhumbPoints.count - 1, by: 2) {
                let a = route.rhumbPoints[i], b = route.rhumbPoints[i + 1]
                if skipAntimeridian && abs(b.lon - a.lon) > 180 { continue }
                rCoords.append(Float(a.lat)); rCoords.append(Float(a.lon))
                rCoords.append(Float(b.lat)); rCoords.append(Float(b.lon))
            }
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
            let va = SphereMath.latLonToUnitXYZ(latDeg: a.lat, lonDeg: a.lon)
            let vb = SphereMath.latLonToUnitXYZ(latDeg: b.lat, lonDeg: b.lon)
            let deg = acos(max(-1.0, min(1.0, Double(simd_dot(va, vb))))) * SphereMath.radToDeg
            let segSteps = max(8, min(64, Int((deg / 2.0).rounded(.up))))
            let arc = SphereMath.greatCirclePath(from: a, to: b, steps: segSteps)
            for j in 0..<(arc.count - 1) {
                let p0 = arc[j], p1 = arc[j + 1]
                if projection != .globe3D && projection != .azimuthalEquidistant && abs(p1.lon - p0.lon) > 180 { continue }
                coords.append(Float(p0.lat)); coords.append(Float(p0.lon))
                coords.append(Float(p1.lat)); coords.append(Float(p1.lon))
            }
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
        if let k = lastInteriorKey, k.bodyID == activeBody.id, k.highlighted == highlightedIndex {
            return lastInteriorUniforms
        }
        var iu = InteriorUniforms()
        let count = min(5, layers.count)
        withUnsafeMutablePointer(to: &iu.layerColorOuterR) { cPtr in
            cPtr.withMemoryRebound(to: SIMD4<Float>.self, capacity: 5) { colors in
                withUnsafeMutablePointer(to: &iu.layerMeta) { mPtr in
                    mPtr.withMemoryRebound(to: SIMD4<Float>.self, capacity: 5) { metas in
                        for i in 0..<count {
                            let l = layers[i]
                            colors[i] = SIMD4(l.color.x, l.color.y, l.color.z, l.outerRadiusFraction)
                            metas[i] = SIMD4(l.innerRadiusFraction, l.emissive, Int32(i) == highlightedIndex ? 1.0 : 0.0, 0)
                        }
                    }
                }
            }
        }
        iu.counts = SIMD4(Int32(count), highlightedIndex, isStar ? 1 : 0, 0)
        lastInteriorKey = (activeBody.id, highlightedIndex)
        lastInteriorUniforms = iu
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
        let previewPts = SphereMath.hohmannTransferPoints(launchEarthAngle: eAngle, r1: earth.orbitRadius, r2: mars.orbitRadius, steps: 128)
        let prevCol = SIMD4<Float>(0.36, 0.88, 1.0, windowOpen ? 0.68 : 0.28)
        for i in stride(from: 0, to: previewPts.count - 1, by: 2) {
            verts.append(WorldLineVert(pos: previewPts[i], color: prevCol))
            verts.append(WorldLineVert(pos: previewPts[i + 1], color: prevCol))
        }

        // Solid launched Hohmann trajectory arc (cached once per launch)
        if let launchAngle = marsLaunchEarthAngle, let startT = marsLaunchStartTime {
            let frac = Float(marsTransferLockedProgress ?? min(1.0, max(0.0, (solarSystemTime - startT) / Self.marsTransferDurationSec)))
            let launchKey = (launchAngle, earth.orbitRadius, mars.orbitRadius)
            if cachedMarsLaunchKey == nil || cachedMarsLaunchKey! != launchKey || cachedMarsLaunchPts.isEmpty {
                cachedMarsLaunchKey = launchKey
                cachedMarsLaunchPts = SphereMath.hohmannTransferPoints(launchEarthAngle: launchAngle, r1: earth.orbitRadius, r2: mars.orbitRadius, steps: 144)
            }
            let launchPts = cachedMarsLaunchPts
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

    private func advanceSolarEventSweep(dt: Float, elapsed: Double) {
        // Slow slightly near 0.0 so peak totality / syzygy lingers dramatically
        let nearPeak = max(0.32, min(1.0, abs(solarEventState.phase) * 2.2 + 0.32))
        var nextPhase = solarEventState.phase + Double(dt) * 0.34 * nearPeak
        if nextPhase > 1.0 { nextPhase = -1.0 }
        solarEventState.phase = nextPhase
        if elapsed - solarEventLastHUDEmit >= 0.08 {
            solarEventLastHUDEmit = elapsed
            onSolarEventUpdated?(solarEventState)
        }
    }

    private func makeEarthEclipseLineVertices(solarDir: SIMD3<Float>, moonPos: SIMD3<Float>, moonRadius: Float) -> [WorldLineVert] {
        var verts: [WorldLineVert] = []
        let sLen = simd_length(solarDir)
        let toSun = sLen > 1e-5 ? (solarDir / sLen) : SIMD3<Float>(0, 0, 1)
        let awaySun = -toSun
        let upRef: SIMD3<Float> = abs(awaySun.y) < 0.96 ? SIMD3(0, 1, 0) : SIMD3(1, 0, 0)
        let side = simd_normalize(simd_cross(awaySun, upRef))
        let orthoUp = simd_normalize(simd_cross(side, awaySun))

        // Moon sweep track arc across the eclipse zone
        let arcCol = SIMD4<Float>(0.84, 0.90, 1.0, 0.24)
        let steps = 96
        for i in 0..<steps {
            let p0 = -1.0 + 2.0 * Double(i) / Double(steps)
            let p1 = -1.0 + 2.0 * Double(i + 1) / Double(steps)
            let a = SphereMath.earthViewEclipseMoonPosition(solarDir: toSun, preset: solarEventState.preset, phase: p0)
            let b = SphereMath.earthViewEclipseMoonPosition(solarDir: toSun, preset: solarEventState.preset, phase: p1)
            verts.append(WorldLineVert(pos: a, color: arcCol))
            verts.append(WorldLineVert(pos: b, color: arcCol))
        }

        switch solarEventState.preset {
        case .solarEclipse:
            // Converging Moon umbra & outer penumbra shadow cones terminating cleanly at Earth's surface (or sweeping past limb)
            let hitDist = SphereMath.raySphereDistance(rayOrigin: moonPos, rayDirection: awaySun, center: .zero, radius: 1.0)
            let coneLen = max(0.55, hitDist ?? (simd_length(moonPos) * 0.96))
            let umbraStart = SIMD4<Float>(1.0, 0.84, 0.38, 0.58)
            let umbraEnd = SIMD4<Float>(0.38, 0.84, 1.0, 0.16)
            let penumbraCol = SIMD4<Float>(1.0, 0.86, 0.56, 0.18)
            for d in [orthoUp, -orthoUp, side, -side] {
                let start = moonPos + d * moonRadius
                let umbraTip = moonPos + awaySun * coneLen + d * (moonRadius * 0.30)
                let penTip = moonPos + awaySun * coneLen + d * (moonRadius * 1.55)
                verts.append(WorldLineVert(pos: start, color: umbraStart))
                verts.append(WorldLineVert(pos: umbraTip, color: umbraEnd))
                verts.append(WorldLineVert(pos: start, color: penumbraCol))
                verts.append(WorldLineVert(pos: penTip, color: SIMD4(penumbraCol.x, penumbraCol.y, penumbraCol.z, 0.04)))
            }

        case .lunarEclipse:
            // Tapering copper-red Earth umbra cone + cross-section ring at Moon orbit
            let orbitR = SphereMath.earthLunarEclipseMoonOrbitRadius
            let umbraR = SphereMath.earthLunarEclipseUmbraRadius
            let coneLen = orbitR + 0.55
            let endR = max(0.25, 1.0 - (1.0 - umbraR) * (coneLen / orbitR))
            let coneStartCol = SIMD4<Float>(0.96, 0.34, 0.16, 0.48)
            let coneEndCol = SIMD4<Float>(0.92, 0.24, 0.10, 0.10)
            let spokes = 8
            for i in 0..<spokes {
                let a = Float(i) / Float(spokes) * Float.pi * 2.0
                let radial = side * cos(a) + orthoUp * sin(a)
                let p0 = radial
                let p1 = awaySun * coneLen + radial * endR
                verts.append(WorldLineVert(pos: p0, color: coneStartCol))
                verts.append(WorldLineVert(pos: p1, color: coneEndCol))
            }
            let ringCenter = awaySun * orbitR
            let ringCol = SIMD4<Float>(0.96, 0.38, 0.18, 0.50)
            let ringSteps = 96
            for i in 0..<ringSteps {
                let a0 = Float(i) / Float(ringSteps) * Float.pi * 2.0
                let a1 = Float(i + 1) / Float(ringSteps) * Float.pi * 2.0
                let q0 = ringCenter + (side * cos(a0) + orthoUp * sin(a0)) * umbraR
                let q1 = ringCenter + (side * cos(a1) + orthoUp * sin(a1)) * umbraR
                verts.append(WorldLineVert(pos: q0, color: ringCol))
                verts.append(WorldLineVert(pos: q1, color: ringCol))
            }

        case .planetParade:
            break
        }
        return verts
    }

    private func makeSolarEventLineVertices(snapshot: OrreryFrameSnapshot) -> [WorldLineVert] {
        var verts: [WorldLineVert] = []
        switch solarEventState.preset {
        case .planetParade:
            let peakStrength = Float(max(0.22, 1.0 - abs(solarEventState.phase) * 0.72))
            let endX: Float = plutoUnlocked ? 17.4 : 15.6
            let rayColA = SIMD4<Float>(1.0, 0.84, 0.42, 0.78 * peakStrength)
            let rayColB = SIMD4<Float>(0.36, 0.88, 1.0, 0.28 * peakStrength)
            verts.append(WorldLineVert(pos: SIMD3<Float>(1.55, 0, 0), color: rayColA))
            verts.append(WorldLineVert(pos: SIMD3<Float>(endX, 0, 0), color: rayColB))

        case .solarEclipse:
            guard let earthIdx = Self.earthOrreryIndex,
                  let mPos = snapshot.moonPos else { return [] }
            let ePos = snapshot.bodyPositions[earthIdx]
            let eR = snapshot.bodyRadii[earthIdx]
            let mR = snapshot.moonRadius

            // Subtle Moon sweep track on the Sunward side of Earth
            let arcCol = SIMD4<Float>(0.82, 0.88, 1.0, 0.22)
            let steps = 96
            for i in 0..<steps {
                let p0 = -1.0 + 2.0 * Double(i) / Double(steps)
                let p1 = -1.0 + 2.0 * Double(i + 1) / Double(steps)
                verts.append(WorldLineVert(pos: SphereMath.orreryEclipseMoonPosition(earthPos: ePos, preset: .solarEclipse, phase: p0), color: arcCol))
                verts.append(WorldLineVert(pos: SphereMath.orreryEclipseMoonPosition(earthPos: ePos, preset: .solarEclipse, phase: p1), color: arcCol))
            }

            // Converging Moon umbra & outer penumbra shadow cone rays extending away from Sun
            let mLen = simd_length(mPos)
            let awaySun = mLen > 1e-4 ? (mPos / mLen) : SIMD3<Float>(1, 0, 0)
            let upRef: SIMD3<Float> = abs(awaySun.y) < 0.96 ? SIMD3(0, 1, 0) : SIMD3(1, 0, 0)
            let side = simd_normalize(simd_cross(awaySun, upRef))
            let orthoUp = simd_normalize(simd_cross(side, awaySun))
            let coneLen = max(0.35, simd_distance(mPos, ePos) - eR * 0.45)
            let umbraStart = SIMD4<Float>(1.0, 0.82, 0.36, 0.60)
            let umbraEnd = SIMD4<Float>(0.36, 0.84, 1.0, 0.14)
            let penumbraCol = SIMD4<Float>(1.0, 0.86, 0.56, 0.20)
            for d in [orthoUp, -orthoUp, side, -side] {
                let start = mPos + d * mR
                let umbraTip = mPos + awaySun * coneLen + d * (mR * 0.28)
                let penTip = mPos + awaySun * coneLen + d * (mR * 1.48)
                verts.append(WorldLineVert(pos: start, color: umbraStart))
                verts.append(WorldLineVert(pos: umbraTip, color: umbraEnd))
                verts.append(WorldLineVert(pos: start, color: penumbraCol))
                verts.append(WorldLineVert(pos: penTip, color: SIMD4(penumbraCol.x, penumbraCol.y, penumbraCol.z, 0.04)))
            }

        case .lunarEclipse:
            guard let earthIdx = Self.earthOrreryIndex else { return [] }
            let ePos = snapshot.bodyPositions[earthIdx]
            let eR = snapshot.bodyRadii[earthIdx]
            let eLen = simd_length(ePos)
            let awaySun = eLen > 1e-4 ? (ePos / eLen) : SIMD3<Float>(1, 0, 0)
            let upRef: SIMD3<Float> = abs(awaySun.y) < 0.96 ? SIMD3(0, 1, 0) : SIMD3(1, 0, 0)
            let side = simd_normalize(simd_cross(awaySun, upRef))
            let orthoUp = simd_normalize(simd_cross(side, awaySun))

            // Moon sweep track across Earth's shadow
            let arcCol = SIMD4<Float>(0.85, 0.88, 1.0, 0.24)
            let steps = 96
            for i in 0..<steps {
                let p0 = -1.0 + 2.0 * Double(i) / Double(steps)
                let p1 = -1.0 + 2.0 * Double(i + 1) / Double(steps)
                verts.append(WorldLineVert(pos: SphereMath.orreryEclipseMoonPosition(earthPos: ePos, preset: .lunarEclipse, phase: p0), color: arcCol))
                verts.append(WorldLineVert(pos: SphereMath.orreryEclipseMoonPosition(earthPos: ePos, preset: .lunarEclipse, phase: p1), color: arcCol))
            }

            // Earth's tapering copper-red umbra shadow cone behind Earth + cross-section ring at Moon orbit
            let coneLen: Float = SphereMath.eclipseMoonOrbitRadius + 0.42
            let coneStartCol = SIMD4<Float>(0.96, 0.34, 0.16, 0.52)
            let coneEndCol = SIMD4<Float>(0.92, 0.24, 0.10, 0.10)
            let spokes = 8
            for i in 0..<spokes {
                let a = Float(i) / Float(spokes) * Float.pi * 2.0
                let radial = side * cos(a) + orthoUp * sin(a)
                let p0 = ePos + radial * eR
                let p1 = ePos + awaySun * coneLen + radial * (eR * 0.62)
                verts.append(WorldLineVert(pos: p0, color: coneStartCol))
                verts.append(WorldLineVert(pos: p1, color: coneEndCol))
            }
            let ringCenter = ePos + awaySun * SphereMath.eclipseMoonOrbitRadius
            let ringR: Float = 0.24
            let ringCol = SIMD4<Float>(0.96, 0.36, 0.16, 0.48)
            let ringSteps = 96
            for i in 0..<ringSteps {
                let a0 = Float(i) / Float(ringSteps) * Float.pi * 2.0
                let a1 = Float(i + 1) / Float(ringSteps) * Float.pi * 2.0
                let q0 = ringCenter + (side * cos(a0) + orthoUp * sin(a0)) * ringR
                let q1 = ringCenter + (side * cos(a1) + orthoUp * sin(a1)) * ringR
                verts.append(WorldLineVert(pos: q0, color: ringCol))
                verts.append(WorldLineVert(pos: q1, color: ringCol))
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
        let dustSegs = 14 // Total (6 + 14) * 6 = 120 verts = 3840 B < 4 KB setVertexBytes limit
        verts.reserveCapacity((ionSegs + dustSegs) * 6)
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
        for i in 0..<dustSegs {
            let t0 = Float(i) / Float(dustSegs)
            let t1 = Float(i + 1) / Float(dustSegs)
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

    private struct DecodedTextureBytes: Sendable {
        let name: String
        let width: Int
        let height: Int
        let rgba: [UInt8]
    }

    private func textureOrAsyncLoad(named name: String) -> MTLTexture? {
        if let cached = textureCache[name] { return cached }
        preloadTexturesAsync([name])
        return nil
    }

    private func preloadTexturesSync(_ names: [String]) {
        var uploaded: [MTLTexture] = []
        for name in names where textureCache[name] == nil {
            guard let url = repository.textureURL(named: name),
                  let data = try? Data(contentsOf: url),
                  let decoded = Self.decodeImageToRGBA(imageData: data) else { continue }
            let tex = Self.makeRGBA8Texture(device: device, bytes: decoded.rgba, width: decoded.width, height: decoded.height, mipmapped: true, commandQueue: nil)
            textureCache[name] = tex
            if decoded.width > 1 || decoded.height > 1 { uploaded.append(tex) }
        }
        generateMipmapsBatch(uploaded)
    }

    private func preloadTexturesAsync(_ names: [String]) {
        var pending: [(String, URL)] = []
        for name in names {
            guard textureCache[name] == nil, !inFlightTextureNames.contains(name),
                  let url = repository.textureURL(named: name) else { continue }
            inFlightTextureNames.insert(name)
            pending.append((name, url))
        }
        guard !pending.isEmpty else { return }
        let items = pending
        Task.detached(priority: .userInitiated) {
            var decodedList: [DecodedTextureBytes] = []
            decodedList.reserveCapacity(items.count)
            for (name, url) in items {
                if let data = try? Data(contentsOf: url),
                   let d = Self.decodeImageToRGBA(imageData: data) {
                    decodedList.append(DecodedTextureBytes(name: name, width: d.width, height: d.height, rgba: d.rgba))
                }
            }
            let finishedNames = items.map(\.0)
            let batch = decodedList
            await MainActor.run { [weak self] in
                guard let self else { return }
                for name in finishedNames { self.inFlightTextureNames.remove(name) }
                var mipTargets: [MTLTexture] = []
                for item in batch where self.textureCache[item.name] == nil {
                    let tex = Self.makeRGBA8Texture(device: self.device, bytes: item.rgba, width: item.width, height: item.height, mipmapped: true, commandQueue: nil)
                    self.textureCache[item.name] = tex
                    if item.width > 1 || item.height > 1 { mipTargets.append(tex) }
                }
                self.generateMipmapsBatch(mipTargets)
                if !batch.isEmpty { self.requestRender() }
            }
        }
    }

    private func generateMipmapsBatch(_ textures: [MTLTexture]) {
        guard !textures.isEmpty,
              let cmd = commandQueue.makeCommandBuffer(),
              let blit = cmd.makeBlitCommandEncoder() else { return }
        for tex in textures where tex.mipmapLevelCount > 1 {
            blit.generateMipmaps(for: tex)
        }
        blit.endEncoding()
        cmd.commit()
    }

    private nonisolated static func decodeImageToRGBA(imageData: Data) -> (width: Int, height: Int, rgba: [UInt8])? {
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
        return (w, h, rgba)
    }

    private static func makeRGBA8Texture(
        device: MTLDevice,
        bytes: [UInt8],
        width: Int,
        height: Int,
        mipmapped: Bool = false,
        commandQueue: MTLCommandQueue? = nil
    ) -> MTLTexture {
        let validDims = width > 0 && height > 0 && width <= 8192 && height <= 8192
        let expected = validDims ? (width * height * 4) : 0
        guard validDims, bytes.count >= expected else {
            return makeSolidTexture(device: device, r: 0, g: 0, b: 0, a: 0)
        }
        let genMips = mipmapped && (width > 1 || height > 1)
        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: width, height: height, mipmapped: genMips)
        desc.usage = .shaderRead
        guard let tex = device.makeTexture(descriptor: desc) else {
            preconditionFailure("Failed to allocate RGBA8 texture \(width)x\(height)")
        }
        bytes.withUnsafeBytes { ptr in
            if let base = ptr.baseAddress {
                tex.replace(region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0, withBytes: base, bytesPerRow: width * 4)
            }
        }
        if genMips, let cmd = commandQueue?.makeCommandBuffer(), let blit = cmd.makeBlitCommandEncoder() {
            blit.generateMipmaps(for: tex)
            blit.endEncoding()
            cmd.commit()
        }
        return tex
    }

    private static func makeR8Texture(device: MTLDevice, bytes: [UInt8], width: Int, height: Int) -> MTLTexture {
        let validDims = width > 0 && height > 0 && width <= 8192 && height <= 8192
        let expected = validDims ? (width * height) : 0
        let w = validDims && bytes.count >= expected ? width : 1
        let h = validDims && bytes.count >= expected ? height : 1
        let payload = validDims && bytes.count >= expected ? bytes : [UInt8(0)]
        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r8Unorm, width: w, height: h, mipmapped: false)
        desc.usage = .shaderRead
        guard let tex = device.makeTexture(descriptor: desc) else {
            preconditionFailure("Failed to allocate R8 texture \(w)x\(h)")
        }
        payload.withUnsafeBytes { ptr in
            if let base = ptr.baseAddress {
                tex.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: base, bytesPerRow: w)
            }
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
        var indices: [UInt16] = []
        indices.reserveCapacity(latSegs * lonSegs * 6)
        let rowStride = lonSegs + 1
        for iy in 0..<latSegs {
            for ix in 0..<lonSegs {
                let a = UInt16(iy * rowStride + ix)
                let b = a + 1
                let c = UInt16((iy + 1) * rowStride + ix)
                let d = c + 1
                indices.append(a); indices.append(c); indices.append(b)
                indices.append(b); indices.append(c); indices.append(d)
            }
        }
        let vb = device.makeBuffer(bytes: verts, length: verts.count * 4, options: .storageModeShared)!
        let ib = device.makeBuffer(bytes: indices, length: indices.count * MemoryLayout<UInt16>.stride, options: .storageModeShared)!
        return (vb, ib, indices.count)
    }

    private static func makeAzimuthalGrid(device: MTLDevice, radialSegs: Int, azSegs: Int) -> (MTLBuffer, MTLBuffer, Int) {
        var verts: [Float] = []
        verts.reserveCapacity((radialSegs + 1) * (azSegs + 1) * 4)
        for ir in 0...radialSegs {
            let rho = Float(ir) / Float(radialSegs)
            for ia in 0...azSegs {
                let az = Float(ia) / Float(azSegs) * (Float.pi * 2.0)
                verts.append(rho); verts.append(az)
                verts.append(sin(az)); verts.append(cos(az))
            }
        }
        var indices: [UInt16] = []
        indices.reserveCapacity(radialSegs * azSegs * 6)
        let rowStride = azSegs + 1
        for ir in 0..<radialSegs {
            for ia in 0..<azSegs {
                let a = UInt16(ir * rowStride + ia)
                let b = a + 1
                let c = UInt16((ir + 1) * rowStride + ia)
                let d = c + 1
                indices.append(a); indices.append(b); indices.append(c)
                indices.append(b); indices.append(d); indices.append(c)
            }
        }
        let vb = device.makeBuffer(bytes: verts, length: verts.count * 4, options: .storageModeShared)!
        let ib = device.makeBuffer(bytes: indices, length: indices.count * MemoryLayout<UInt16>.stride, options: .storageModeShared)!
        return (vb, ib, indices.count)
    }

    private static func makeRingMesh(device: MTLDevice, segs: Int) -> (MTLBuffer, MTLBuffer, Int) {
        var verts: [Float] = []
        verts.reserveCapacity((segs + 1) * 4)
        var indices: [UInt16] = []
        indices.reserveCapacity(segs * 6)
        for i in 0...segs {
            let angle = Float(i) / Float(segs) * Float.pi * 2.0
            verts.append(angle); verts.append(0.0)
            verts.append(angle); verts.append(1.0)
        }
        for i in 0..<segs {
            let base = UInt16(i * 2)
            indices.append(base); indices.append(base + 1); indices.append(base + 2)
            indices.append(base + 2); indices.append(base + 1); indices.append(base + 3)
        }
        let vb = device.makeBuffer(bytes: verts, length: verts.count * 4, options: .storageModeShared)!
        let ib = device.makeBuffer(bytes: indices, length: indices.count * MemoryLayout<UInt16>.stride, options: .storageModeShared)!
        return (vb, ib, indices.count)
    }
}
