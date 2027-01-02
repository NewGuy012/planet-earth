import SwiftUI
import AppKit
import SceneKit
import simd
import Observation
import AtlasCore

// MARK: - Flight Playback & Camera Controller

@MainActor
@Observable
final class FlightViewportController {
    var progress: Double = 0.0
    var isPlaying: Bool = true
    var autoRepeat: Bool = false
    var playbackSpeed: Double = 1.0
    var cameraMode: SpaceXCameraMode = .director
    var hasManualCameraOverride: Bool = false
    var currentState: SpaceXFlightState

    fileprivate weak var activeView: LiveFlightSCNView?

    init(vehicle: SpaceXFlightVehicle) {
        self.currentState = SpaceXFlightSimulator.evaluate(vehicle: vehicle, progress: 0.0)
    }

    func togglePlayPause() {
        if !isPlaying && progress >= 0.995 {
            progress = 0.0
            activeView?.applyScrub(0.0)
        }
        isPlaying.toggle()
        activeView?.syncPlaybackState()
    }

    func setPlaying(_ playing: Bool) {
        isPlaying = playing
        activeView?.syncPlaybackState()
    }

    func stop() {
        isPlaying = false
        activeView?.stopLoop()
    }

    func scrub(to value: Double) {
        let clamped = max(0.0, min(1.0, value))
        progress = clamped
        activeView?.applyScrub(clamped)
    }

    func resetForVehicle(_ vehicle: SpaceXFlightVehicle) {
        progress = 0.0
        hasManualCameraOverride = false
        currentState = SpaceXFlightSimulator.evaluate(vehicle: vehicle, progress: 0.0)
        activeView?.resetForVehicleSwitch()
    }

    func setCameraMode(_ mode: SpaceXCameraMode) {
        cameraMode = mode
        hasManualCameraOverride = false
        activeView?.resetManualOverride()
    }

    func resetCameraOverride() {
        hasManualCameraOverride = false
        activeView?.resetManualOverride()
    }
}

// MARK: - SwiftUI Bridge

struct SpaceXFlight3DView: NSViewRepresentable {
    let vehicle: SpaceXFlightVehicle
    let repository: AtlasRepository?
    let controller: FlightViewportController

    func makeNSView(context: Context) -> LiveFlightSCNView {
        let view = LiveFlightSCNView(frame: .zero)
        view.controller = controller
        controller.activeView = view
        view.configure(vehicle: vehicle, repository: repository)
        return view
    }

    func updateNSView(_ nsView: LiveFlightSCNView, context: Context) {
        nsView.controller = controller
        controller.activeView = nsView
        nsView.configure(vehicle: vehicle, repository: repository)
    }

    static func dismantleNSView(_ nsView: LiveFlightSCNView, coordinator: ()) {
        nsView.stopLoop()
    }
}

// MARK: - Live Transparent HDR SceneKit Flight Viewport

@MainActor
final class LiveFlightSCNView: SCNView {
    weak var controller: FlightViewportController?

    private var loadedVehicle: SpaceXFlightVehicle?
    private var builtScene: BuiltFlightScene?

    private let cameraNode = SCNNode()
    private var currentCamTarget = SIMD3<Float>(-11, 5, 0)
    private var currentCamEye = SIMD3<Float>(-4.5, 7.2, 16.5)
    private var currentCamFOV: Float = 40

    // Interactive orbit/zoom override around the live hero target
    private var isDragging = false
    private var lastDragPoint: NSPoint = .zero
    private var manualYaw: Float = 0.0
    private var manualPitch: Float = 0.14
    private var manualZoom: Float = 1.0
    private var baseOrbitDist: Float = 16.5

    // Seamless touchdown hold timer before auto-looping
    private var holdTimer: Double = 0.0

    // 60fps driver loop
    private var animTimer: Timer?
    private var lastTickTime: CFTimeInterval = 0
    private var elapsed: Double = 0
    private var lastReportedProgress: Double = -1
    private nonisolated(unsafe) var windowObservers: [NSObjectProtocol] = []

    deinit {
        for observer in windowObservers {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    private var isWindowVisible: Bool {
        guard let window else { return false }
        return !window.isMiniaturized && window.occlusionState.contains(.visible) && !isHiddenOrHasHiddenAncestor
    }

    private func removeWindowObservers() {
        for observer in windowObservers {
            NotificationCenter.default.removeObserver(observer)
        }
        windowObservers.removeAll()
    }

    private func installWindowObservers(for window: NSWindow) {
        removeWindowObservers()
        let center = NotificationCenter.default
        let names: [Notification.Name] = [
            NSWindow.didChangeOcclusionStateNotification,
            NSWindow.didMiniaturizeNotification,
            NSWindow.didDeminiaturizeNotification
        ]
        windowObservers = names.map { name in
            center.addObserver(forName: name, object: window, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.handleWindowVisibilityChange()
                }
            }
        }
    }

    private func handleWindowVisibilityChange() {
        if isWindowVisible {
            syncPlaybackState()
        } else {
            stopLoop()
        }
    }

    override init(frame frameRect: NSRect, options: [String: Any]? = nil) {
        super.init(frame: frameRect, options: options)
        setupView()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupView()
    }

    private func setupView() {
        wantsLayer = true
        backgroundColor = .clear
        antialiasingMode = .multisampling4X
        autoenablesDefaultLighting = false
        allowsCameraControl = false
        rendersContinuously = false

        let cam = SCNCamera()
        cam.fieldOfView = 40
        cam.zNear = 0.15
        cam.zFar = 220
        cam.wantsHDR = true
        cam.wantsExposureAdaptation = false
        cam.exposureOffset = 0.0
        cam.whitePoint = 1.0
        cam.bloomIntensity = 0.24
        cam.bloomThreshold = 1.25
        cameraNode.camera = cam
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let window {
            installWindowObservers(for: window)
            handleWindowVisibilityChange()
        } else {
            removeWindowObservers()
            stopLoop()
        }
    }

    func resetForVehicleSwitch() {
        holdTimer = 0
        lastReportedProgress = -1
    }

    func configure(vehicle: SpaceXFlightVehicle, repository: AtlasRepository?) {
        if loadedVehicle != vehicle {
            loadedVehicle = vehicle
            holdTimer = 0
            let built = SpaceXFlightSceneBuilder.buildScene(for: vehicle, repository: repository)
            builtScene = built
            self.scene = built.scene
            built.scene.rootNode.addChildNode(cameraNode)
            pointOfView = cameraNode

            let p = controller?.progress ?? 0.0
            let state = SpaceXFlightSimulator.evaluate(vehicle: vehicle, progress: p)
            SCNTransaction.begin()
            SCNTransaction.disableActions = true
            snapCamera(to: state)
            built.apply(state: state, elapsed: elapsed)
            SCNTransaction.commit()
            lastReportedProgress = p

            let capturedVehicle = vehicle
            DispatchQueue.main.async { [weak self] in
                guard let self, self.loadedVehicle == capturedVehicle else { return }
                self.controller?.currentState = state
                self.controller?.hasManualCameraOverride = false
            }
        }
        syncPlaybackState()
    }

    func syncPlaybackState() {
        if isWindowVisible && controller?.isPlaying == true {
            startLoop()
        } else if !isWindowVisible {
            stopLoop()
        }
    }

    func applyScrub(_ progress: Double) {
        holdTimer = 0
        guard let vehicle = loadedVehicle, let built = builtScene else { return }
        let state = SpaceXFlightSimulator.evaluate(vehicle: vehicle, progress: progress)
        controller?.currentState = state
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        built.apply(state: state, elapsed: elapsed)
        lastReportedProgress = progress
        if let ctrl = controller, !ctrl.hasManualCameraOverride {
            snapCamera(to: state)
        }
        SCNTransaction.commit()
        if window != nil && controller?.hasManualCameraOverride == true {
            startLoop()
        }
    }

    func resetManualOverride() {
        manualYaw = 0
        manualPitch = 0.14
        manualZoom = 1.0
        if window != nil { startLoop() }
    }

    // MARK: - Pointer Orbit & Zoom Controls

    override func mouseDown(with event: NSEvent) {
        isDragging = true
        lastDragPoint = convert(event.locationInWindow, from: nil)
        captureCurrentCameraAsManualBase()
        if window != nil { startLoop() }
    }

    override func mouseDragged(with event: NSEvent) {
        guard isDragging else { return }
        let pt = convert(event.locationInWindow, from: nil)
        let dx = Float(pt.x - lastDragPoint.x)
        let dy = Float(pt.y - lastDragPoint.y)
        lastDragPoint = pt

        manualYaw -= dx * 0.0085
        manualPitch = max(-0.85, min(1.25, manualPitch - dy * 0.0075))
        if window != nil { startLoop() }
    }

    override func mouseUp(with event: NSEvent) {
        isDragging = false
    }

    override func scrollWheel(with event: NSEvent) {
        captureCurrentCameraAsManualBase()
        let delta = Float(event.scrollingDeltaY)
        let scale: Float = event.hasPreciseScrollingDeltas ? 0.0055 : 0.06
        manualZoom = max(0.35, min(2.8, manualZoom * exp(-delta * scale)))
        if window != nil { startLoop() }
    }

    override func magnify(with event: NSEvent) {
        captureCurrentCameraAsManualBase()
        let factor = Float(1.0 - event.magnification)
        manualZoom = max(0.35, min(2.8, manualZoom * max(0.6, min(1.5, factor))))
        if window != nil { startLoop() }
    }

    private func captureCurrentCameraAsManualBase() {
        guard let ctrl = controller, !ctrl.hasManualCameraOverride else { return }
        let rel = currentCamEye - currentCamTarget
        baseOrbitDist = max(4.5, simd_length(rel))
        manualYaw = atan2(rel.x, rel.z)
        manualPitch = asin(max(-0.98, min(0.98, rel.y / baseOrbitDist)))
        manualZoom = 1.0
        ctrl.hasManualCameraOverride = true
    }

    // MARK: - 60fps Loop

    private func startLoop() {
        guard isWindowVisible else { return }
        rendersContinuously = true
        guard animTimer == nil else { return }
        lastTickTime = CACurrentMediaTime()
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] timer in
            guard let self else {
                timer.invalidate()
                return
            }
            MainActor.assumeIsolated {
                self.tick()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        animTimer = timer
    }

    func stopLoop() {
        animTimer?.invalidate()
        animTimer = nil
        rendersContinuously = false
    }

    private func tick() {
        guard let vehicle = loadedVehicle, let built = builtScene, let ctrl = controller else { return }
        let now = CACurrentMediaTime()
        let dt = min(0.05, max(0.001, now - lastTickTime))
        lastTickTime = now
        elapsed += dt

        // Advance flight timeline when playing; stop cleanly on touchdown unless autoRepeat is enabled
        if ctrl.isPlaying {
            if ctrl.progress >= 1.0 {
                if ctrl.autoRepeat {
                    holdTimer += dt * ctrl.playbackSpeed
                    if holdTimer >= vehicle.touchdownHoldSeconds {
                        holdTimer = 0
                        ctrl.progress = 0.0
                        let freshState = SpaceXFlightSimulator.evaluate(vehicle: vehicle, progress: 0.0)
                        if !ctrl.hasManualCameraOverride {
                            snapCamera(to: freshState)
                        }
                    }
                } else {
                    holdTimer = 0
                    ctrl.isPlaying = false
                }
            } else {
                let deltaP = (dt * ctrl.playbackSpeed) / vehicle.loopCycleSeconds
                ctrl.progress = min(1.0, ctrl.progress + deltaP)
            }
        }

        let state = SpaceXFlightSimulator.evaluate(vehicle: vehicle, progress: ctrl.progress)
        if abs(ctrl.progress - lastReportedProgress) > 0.0002 || ctrl.isPlaying {
            ctrl.currentState = state
            lastReportedProgress = ctrl.progress
        }

        SCNTransaction.begin()
        SCNTransaction.disableActions = true

        built.apply(state: state, elapsed: elapsed)
        let cameraSettled = updateCamera(
            state: state,
            mode: ctrl.cameraMode,
            manualOverride: ctrl.hasManualCameraOverride,
            dt: Float(dt)
        )

        SCNTransaction.commit()

        if !ctrl.isPlaying && !isDragging && cameraSettled {
            stopLoop()
        }
    }

    private func snapCamera(to state: SpaceXFlightState) {
        let mode = controller?.cameraMode ?? .director
        let preset = state.cameraPreset(for: mode)
        currentCamTarget = preset.target
        currentCamEye = preset.target + preset.eyeOffset
        currentCamFOV = preset.fov
        cameraNode.camera?.fieldOfView = CGFloat(currentCamFOV)
        cameraNode.simdPosition = currentCamEye
        cameraNode.look(at: SCNVector3(currentCamTarget.x, currentCamTarget.y, currentCamTarget.z))
    }

    private func updateCamera(state: SpaceXFlightState, mode: SpaceXCameraMode, manualOverride: Bool, dt: Float) -> Bool {
        let smooth = 1.0 - exp(-5.2 * dt)
        let desiredTarget: SIMD3<Float>
        let desiredEye: SIMD3<Float>
        let desiredFOV: Float

        let preset = state.cameraPreset(for: mode)
        desiredTarget = preset.target
        desiredFOV = preset.fov
        if manualOverride {
            let dist = baseOrbitDist * manualZoom
            let offset = SIMD3<Float>(
                dist * cos(manualPitch) * sin(manualYaw),
                dist * sin(manualPitch),
                dist * cos(manualPitch) * cos(manualYaw)
            )
            desiredEye = desiredTarget + offset
        } else {
            desiredEye = preset.target + preset.eyeOffset
        }

        currentCamTarget += (desiredTarget - currentCamTarget) * smooth
        currentCamEye += (desiredEye - currentCamEye) * smooth
        currentCamFOV += (desiredFOV - currentCamFOV) * smooth

        let settled = simd_distance(currentCamTarget, desiredTarget) < 0.002
            && simd_distance(currentCamEye, desiredEye) < 0.002
            && abs(currentCamFOV - desiredFOV) < 0.05
        if settled {
            currentCamTarget = desiredTarget
            currentCamEye = desiredEye
            currentCamFOV = desiredFOV
        }

        // Subtle physical camera vibration during liftoff, Max-Q & reentry heating
        let shakeAmp = state.cameraShake * (controller?.isPlaying == true ? 0.14 : 0.0)
        let sx = Float(sin(elapsed * 53.0) * cos(elapsed * 37.0)) * shakeAmp
        let sy = Float(cos(elapsed * 61.0) * sin(elapsed * 29.0)) * shakeAmp

        cameraNode.camera?.fieldOfView = CGFloat(currentCamFOV)
        cameraNode.simdPosition = currentCamEye + SIMD3(sx, sy, 0)
        cameraNode.look(at: SCNVector3(currentCamTarget.x + sx * 0.4, currentCamTarget.y + sy * 0.4, currentCamTarget.z))
        return settled
    }
}
