import SwiftUI
import AppKit
import SceneKit
import simd
import Observation
import AtlasCore

// MARK: - Projected 2D Screen Label & Camera Controller

struct ProjectedPartLabel: Identifiable, Equatable {
    let id: String
    let text: String
    let subtext: String?
    let point: CGPoint
    let anchorPoint: CGPoint?
    let side: Int // -1 = left margin, +1 = right margin, 0 = centered below
    let isAssembledCallout: Bool

    init(
        id: String,
        text: String,
        subtext: String? = nil,
        point: CGPoint,
        anchorPoint: CGPoint? = nil,
        side: Int = 0,
        isAssembledCallout: Bool = false
    ) {
        self.id = id
        self.text = text
        self.subtext = subtext
        self.point = point
        self.anchorPoint = anchorPoint
        self.side = side
        self.isAssembledCallout = isAssembledCallout
    }
}

@MainActor
@Observable
final class RocketViewportController {
    var projectedLabels: [ProjectedPartLabel] = []
    var isAutoSpinning: Bool = true
    var isFocusedOnPart: Bool = false

    fileprivate weak var activeView: InteractiveRocketSCNView?

    func focusPart(id: String?) { activeView?.focusPart(id: id) }
    func clearFocus() { activeView?.clearFocus() }
    func resetCamera() {
        isAutoSpinning = false
        isFocusedOnPart = false
        activeView?.resetCamera()
    }
    func toggleAutoSpin() {
        isAutoSpinning.toggle()
        activeView?.setAutoSpin(isAutoSpinning)
    }
    func stop() {
        activeView?.stopAnimationLoop()
    }
}

// MARK: - Studio Subject & SwiftUI Bridge

enum SpaceXStudioSubject: Equatable {
    case rocket(SpaceXRocketID)
    case rocketScale
    case engine(SpaceXEngineID)
    case engineCompare(SpaceXEngineCompareMode)

    var isLineup: Bool {
        switch self {
        case .rocketScale, .engineCompare: true
        case .rocket, .engine: false
        }
    }
}

struct SpaceXRocket3DView: NSViewRepresentable {
    let subject: SpaceXStudioSubject
    let explodeAmount: Double
    let selectedPartID: String?
    let isolatedPartID: String?
    let showAssembledLabels: Bool
    let inspectorOpen: Bool
    let inspectorMargin: CGFloat
    let controller: RocketViewportController
    let onSelectPart: (String) -> Void
    let onToggleIsolate: (String) -> Void
    let onClearIsolation: () -> Void
    let onSelectLineupItem: (String) -> Void

    func makeNSView(context: Context) -> InteractiveRocketSCNView {
        let view = InteractiveRocketSCNView(frame: .zero)
        view.controller = controller
        controller.activeView = view
        view.onSelectPart = onSelectPart
        view.onToggleIsolate = onToggleIsolate
        view.onClearIsolation = onClearIsolation
        view.onSelectLineupItem = onSelectLineupItem
        view.setAutoSpin(controller.isAutoSpinning)
        view.configure(
            subject: subject,
            explodeAmount: Float(explodeAmount),
            selectedPartID: selectedPartID,
            isolatedPartID: isolatedPartID,
            showAssembledLabels: showAssembledLabels,
            inspectorOpen: inspectorOpen,
            inspectorMargin: inspectorMargin
        )
        return view
    }

    func updateNSView(_ nsView: InteractiveRocketSCNView, context: Context) {
        nsView.controller = controller
        controller.activeView = nsView
        nsView.onSelectPart = onSelectPart
        nsView.onToggleIsolate = onToggleIsolate
        nsView.onClearIsolation = onClearIsolation
        nsView.onSelectLineupItem = onSelectLineupItem
        nsView.configure(
            subject: subject,
            explodeAmount: Float(explodeAmount),
            selectedPartID: selectedPartID,
            isolatedPartID: isolatedPartID,
            showAssembledLabels: showAssembledLabels,
            inspectorOpen: inspectorOpen,
            inspectorMargin: inspectorMargin
        )
    }

    static func dismantleNSView(_ nsView: InteractiveRocketSCNView, coordinator: ()) {
        nsView.teardown()
    }
}

// MARK: - Interactive 3D SceneKit Viewport

@MainActor
final class InteractiveRocketSCNView: SCNView {
    weak var controller: RocketViewportController?
    var onSelectPart: ((String) -> Void)?
    var onToggleIsolate: ((String) -> Void)?
    var onClearIsolation: (() -> Void)?
    var onSelectLineupItem: ((String) -> Void)?

    private var loadedSubject: SpaceXStudioSubject?
    private var loadedScaleMode: Bool { loadedSubject?.isLineup == true }
    private var builtScene: BuiltRocketScene?
    private var lineupItems: [StudioLineupItem] = []
    private var lineupCameraDist: Float = 20.5
    private var lineupFocusY: Float = 4.2

    private let cameraNode = SCNNode()
    private let cameraPivot = SCNNode()

    // Smoothed camera & transition parameters
    private var currentYaw: Float = -0.34
    private var targetYaw: Float = -0.34
    private var currentPitch: Float = 0.14
    private var targetPitch: Float = 0.14
    private var currentZoom: Float = 1.0
    private var targetZoom: Float = 1.0
    private var currentFocusY: Float = 0.0
    private var targetFocusY: Float = 0.0

    private var currentExplode: Float = 0.0
    private var targetExplode: Float = 0.0
    private var lastReportedExplodeSide: Bool = false // false = assembled, true = exploded

    private var selectedPartID: String?
    private var hoveredPartID: String?
    private var isolatedPartID: String?
    private var focusedPartID: String?
    private var activeFocusDist: Float = 6.5
    private var currentFocusBlend: Float = 0.0
    private var targetFocusBlend: Float = 0.0
    private var showAssembledLabels: Bool = false
    private var inspectorOpen: Bool = true
    private var inspectorMargin: CGFloat = 332
    private var currentInspectorShift: Float = 0.0
    private var targetInspectorShift: Float = 1.0
    private var activeIsolatedTrackID: String?
    private var currentIsolate: Float = 0.0
    private var targetIsolate: Float = 0.0
    private var autoSpin: Bool = true

    // Mouse interaction state
    private var isDragging = false
    private var dragStartPoint: NSPoint = .zero
    private var lastDragPoint: NSPoint = .zero
    private var dragMovedEnough = false
    private var hoverTrackingArea: NSTrackingArea?

    // Display-synced CADisplayLink driver (sleeps at 0% CPU when settled)
    private var displayLink: CADisplayLink?
    private var displayLinkProxy: SpaceXDisplayLinkProxy?
    private var lastTickTime: CFTimeInterval = 0
    private var lastAppliedPartMorph: (explode: Float, isolate: Float, isoID: String?)?
    private var lastLabels: [ProjectedPartLabel] = []
    private var pendingLabelPublish = false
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
            if autoSpin || !isCameraSettled() {
                kickAnimationLoop()
            }
        } else {
            isDragging = false
            NSCursor.arrow.set()
            stopAnimationLoop()
        }
    }

    private func deferControllerState(_ update: @escaping @MainActor (RocketViewportController) -> Void) {
        DispatchQueue.main.async { [weak self] in
            guard let self, let ctrl = self.controller, ctrl.activeView === self else { return }
            update(ctrl)
        }
    }

    private func wrapCurrentYawNear(_ target: Float) {
        let twoPi = Float.pi * 2
        var delta = (currentYaw - target).truncatingRemainder(dividingBy: twoPi)
        if delta > .pi { delta -= twoPi }
        if delta < -.pi { delta += twoPi }
        currentYaw = target + delta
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
        cam.fieldOfView = 34
        cam.zNear = 0.1
        cam.zFar = 120
        cam.wantsHDR = true
        cam.wantsExposureAdaptation = false
        cam.exposureOffset = 0.0
        cam.whitePoint = 1.0
        cam.contrast = 0.05
        cam.bloomIntensity = 0.025
        cam.bloomThreshold = 1.45
        cam.screenSpaceAmbientOcclusionIntensity = 0.45
        cam.screenSpaceAmbientOcclusionRadius = 0.35
        cam.screenSpaceAmbientOcclusionBias = 0.03
        cam.screenSpaceAmbientOcclusionDepthThreshold = 0.2
        cam.screenSpaceAmbientOcclusionNormalThreshold = 0.3
        cameraNode.camera = cam
        cameraPivot.addChildNode(cameraNode)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let window {
            installWindowObservers(for: window)
            handleWindowVisibilityChange()
        } else {
            isDragging = false
            NSCursor.arrow.set()
            removeWindowObservers()
            stopAnimationLoop()
        }
    }

    func teardown() {
        isDragging = false
        NSCursor.arrow.set()
        stopAnimationLoop()
        removeWindowObservers()
        if controller?.activeView === self {
            controller?.activeView = nil
        }
        cameraPivot.removeFromParentNode()
        scene = nil
        builtScene = nil
        lineupItems = []
        loadedSubject = nil
        lastAppliedPartMorph = nil
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let existing = hoverTrackingArea {
            removeTrackingArea(existing)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.activeInKeyWindow, .mouseMoved, .mouseEnteredAndExited, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        hoverTrackingArea = area
    }

    override func layout() {
        super.layout()
        updateProjectedLabels(deferred: true)
    }

    // MARK: - Configuration from SwiftUI

    func configure(
        subject: SpaceXStudioSubject,
        explodeAmount: Float,
        selectedPartID: String?,
        isolatedPartID: String?,
        showAssembledLabels: Bool,
        inspectorOpen: Bool,
        inspectorMargin: CGFloat
    ) {
        let scaleCompareMode = subject.isLineup
        let labelsToggled = (self.showAssembledLabels != showAssembledLabels)
        self.showAssembledLabels = showAssembledLabels
        let inspectorChanged = (self.inspectorOpen != inspectorOpen) || (self.inspectorMargin != inspectorMargin)
        self.inspectorOpen = inspectorOpen
        self.inspectorMargin = inspectorMargin
        targetInspectorShift = (inspectorOpen && !scaleCompareMode) ? 1.0 : 0.0

        let needsRebuild = (loadedSubject != subject)
        var shouldClearFocusFlag = false
        if needsRebuild {
            loadedSubject = subject
            hoveredPartID = nil
            focusedPartID = nil
            currentFocusBlend = 0
            targetFocusBlend = 0
            shouldClearFocusFlag = true
            rebuildScene(for: subject, initialExplode: explodeAmount)
        }

        let selectedChanged = (self.selectedPartID != selectedPartID)
        self.selectedPartID = selectedPartID

        // If the user is already focused on a component and steps to another, smoothly follow it!
        if !needsRebuild && selectedChanged && focusedPartID != nil, let sid = selectedPartID,
           let part = builtScene?.parts.first(where: { $0.id == sid }), explodeAmount < 0.05, isolatedPartID == nil {
            focusedPartID = sid
            activeFocusDist = part.focusDistance
            targetFocusY = part.assembledPos.y + part.calloutAnchorOffset.y * 0.45
            targetFocusBlend = 1.0
        }

        let prevExplode = self.targetExplode
        let clampedExplode = max(0, min(1, explodeAmount))
        let explodeChanged = abs(prevExplode - clampedExplode) > 0.0005
        let explodeDimCrossed = (prevExplode < 0.12) != (clampedExplode < 0.12)
        var focusCleared = false
        if clampedExplode > 0.05 && focusedPartID != nil {
            focusedPartID = nil
            targetFocusBlend = 0.0
            targetFocusY = 0.0
            focusCleared = true
            shouldClearFocusFlag = true
        }

        // Smoothly re-center orientation via shortest-angle delta when crossing between assembled and exploded showcase
        let explodeSide = clampedExplode >= 0.55
        if !needsRebuild && !scaleCompareMode && explodeSide != lastReportedExplodeSide {
            lastReportedExplodeSide = explodeSide
            if explodeSide {
                wrapCurrentYawNear(0.0)
                targetYaw = 0.0
                targetPitch = 0.06
                targetZoom = 1.0
            } else {
                let nextYaw = builtScene?.defaultYaw ?? -0.34
                wrapCurrentYawNear(nextYaw)
                targetYaw = nextYaw
                targetPitch = builtScene?.defaultPitch ?? 0.14
                targetZoom = 1.0
            }
        }
        self.targetExplode = clampedExplode

        // Handle isolation state change
        let isolateChanged = (self.isolatedPartID != isolatedPartID)
        if isolateChanged {
            self.isolatedPartID = isolatedPartID
            if let iso = isolatedPartID {
                activeIsolatedTrackID = iso
                if focusedPartID != nil { focusCleared = true }
                focusedPartID = nil
                targetFocusBlend = 0.0
                targetFocusY = 0.0
                shouldClearFocusFlag = true
                targetIsolate = 1.0
                wrapCurrentYawNear(0.22)
                targetYaw = 0.22
                targetPitch = 0.14
                targetZoom = 1.0
            } else {
                targetIsolate = 0.0
                targetZoom = 1.0
            }
        }

        if shouldClearFocusFlag {
            deferControllerState { ctrl in
                ctrl.isFocusedOnPart = false
            }
        }

        if needsRebuild || selectedChanged || isolateChanged || explodeDimCrossed || focusCleared {
            applySelectionHighlights()
        }
        if labelsToggled || inspectorChanged {
            updateProjectedLabels(deferred: true)
        }
        if needsRebuild || explodeChanged || isolateChanged || inspectorChanged || (selectedChanged && focusedPartID != nil) {
            kickAnimationLoop()
        }
    }

    private func rebuildScene(for subject: SpaceXStudioSubject, initialExplode: Float) {
        cameraPivot.removeFromParentNode()
        lineupItems = []
        builtScene = nil
        lastAppliedPartMorph = nil

        switch subject {
        case .rocketScale:
            let built = SpaceXRocketSceneBuilder.buildScaleLineupScene()
            self.scene = built.scene
            self.lineupItems = built.vehicleNodes.map {
                StudioLineupItem(
                    id: $0.rocket.id.rawValue,
                    label: $0.rocket.shortName,
                    subtext: String(format: "%.0f m", $0.rocket.heightMeters),
                    node: $0.node
                )
            }
            self.lineupCameraDist = 20.5
            self.lineupFocusY = 4.2
            built.scene.rootNode.addChildNode(cameraPivot)
            pointOfView = cameraNode

            currentYaw = 0.0; targetYaw = 0.0
            currentPitch = 0.14; targetPitch = 0.14
            currentZoom = 1.0; targetZoom = 1.0
            currentFocusY = lineupFocusY; targetFocusY = lineupFocusY
            currentExplode = 0; targetExplode = 0
            currentIsolate = 0; targetIsolate = 0
            activeIsolatedTrackID = nil

        case .engineCompare(let mode):
            let built = SpaceXEngineSceneBuilder.buildCompareScene(mode: mode)
            self.scene = built.scene
            self.lineupItems = built.items
            self.lineupCameraDist = built.cameraDist
            self.lineupFocusY = built.focusY
            built.scene.rootNode.addChildNode(cameraPivot)
            pointOfView = cameraNode

            currentYaw = 0.0; targetYaw = 0.0
            currentPitch = 0.12; targetPitch = 0.12
            currentZoom = 1.0; targetZoom = 1.0
            currentFocusY = lineupFocusY; targetFocusY = lineupFocusY
            currentExplode = 0; targetExplode = 0
            currentIsolate = 0; targetIsolate = 0
            activeIsolatedTrackID = nil

        case .rocket(let rid):
            configureSingleScene(SpaceXRocketSceneBuilder.buildVehicleScene(for: SpaceXCatalog.rocket(id: rid)), initialExplode: initialExplode)

        case .engine(let eid):
            configureSingleScene(SpaceXEngineSceneBuilder.buildEngineScene(for: SpaceXEngineCatalog.engine(id: eid)), initialExplode: initialExplode)
        }

        applyTransformsImmediately()
        updateProjectedLabels(deferred: true)
    }

    private func configureSingleScene(_ built: BuiltRocketScene, initialExplode: Float) {
        self.builtScene = built
        self.scene = built.scene
        built.scene.rootNode.addChildNode(cameraPivot)
        pointOfView = cameraNode

        let clamped = max(0, min(1, initialExplode))
        currentExplode = clamped
        targetExplode = clamped
        lastReportedExplodeSide = clamped >= 0.55

        let startYaw: Float = clamped >= 0.55 ? 0.0 : built.defaultYaw
        let startPitch: Float = clamped >= 0.55 ? 0.06 : built.defaultPitch
        currentYaw = startYaw
        targetYaw = startYaw
        currentPitch = startPitch
        targetPitch = startPitch
        currentZoom = 1.0
        targetZoom = 1.0
        currentFocusY = 0.0
        targetFocusY = 0.0
        currentIsolate = 0.0
        targetIsolate = 0.0
        currentInspectorShift = inspectorOpen ? 1.0 : 0.0
        targetInspectorShift = currentInspectorShift
        activeIsolatedTrackID = nil
    }

    // MARK: - Camera Controls

    func setAutoSpin(_ enabled: Bool) {
        autoSpin = enabled
        if enabled { kickAnimationLoop() }
    }

    func focusPart(id: String?) {
        guard !loadedScaleMode, isolatedPartID == nil, targetExplode < 0.08, let built = builtScene else { return }
        guard let id, let part = built.parts.first(where: { $0.id == id }) else {
            clearFocus()
            return
        }
        focusedPartID = id
        activeFocusDist = part.focusDistance
        targetFocusY = part.assembledPos.y + part.calloutAnchorOffset.y * 0.45
        targetFocusBlend = 1.0
        targetZoom = 1.0
        controller?.isFocusedOnPart = true
        applySelectionHighlights()
        kickAnimationLoop()
    }

    func clearFocus() {
        focusedPartID = nil
        targetFocusBlend = 0.0
        targetFocusY = loadedScaleMode ? lineupFocusY : 0.0
        targetZoom = 1.0
        controller?.isFocusedOnPart = false
        applySelectionHighlights()
        kickAnimationLoop()
    }

    func resetCamera() {
        autoSpin = false
        focusedPartID = nil
        targetFocusBlend = 0.0
        controller?.isFocusedOnPart = false
        if loadedScaleMode {
            targetYaw = 0.0
            targetPitch = 0.14
            targetZoom = 1.0
            targetFocusY = lineupFocusY
        } else if isolatedPartID != nil {
            targetYaw = 0.22
            targetPitch = 0.14
            targetZoom = 1.0
            targetFocusY = 0.0
        } else if targetExplode >= 0.55 {
            targetYaw = 0.0
            targetPitch = 0.06
            targetZoom = 1.0
            targetFocusY = 0.0
        } else {
            targetYaw = builtScene?.defaultYaw ?? -0.34
            targetPitch = builtScene?.defaultPitch ?? 0.14
            targetZoom = 1.0
            targetFocusY = 0.0
        }
        wrapCurrentYawNear(targetYaw)
        applySelectionHighlights()
        kickAnimationLoop()
    }

    // MARK: - Mouse & Trackpad Interaction

    override func mouseDown(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        isDragging = true
        dragStartPoint = pt
        lastDragPoint = pt
        dragMovedEnough = false
        if autoSpin {
            autoSpin = false
            controller?.isAutoSpinning = false
        }
    }

    override func mouseDragged(with event: NSEvent) {
        guard isDragging else { return }
        let pt = convert(event.locationInWindow, from: nil)
        let dx = Float(pt.x - lastDragPoint.x)
        let dy = Float(pt.y - lastDragPoint.y)
        lastDragPoint = pt

        if hypot(pt.x - dragStartPoint.x, pt.y - dragStartPoint.y) > 4.0 {
            dragMovedEnough = true
        }

        targetYaw -= dx * 0.0092
        targetPitch = max(-1.18, min(1.18, targetPitch - dy * 0.0082))
        kickAnimationLoop()
    }

    override func mouseUp(with event: NSEvent) {
        defer { isDragging = false }
        guard !dragMovedEnough else { return }
        let pt = convert(event.locationInWindow, from: nil)

        if loadedScaleMode {
            if let lid = hitLineupItemID(at: pt) {
                onSelectLineupItem?(lid)
            }
            return
        }

        if let pid = hitPartID(at: pt) {
            if event.clickCount >= 2 {
                onSelectPart?(pid)
                onToggleIsolate?(pid)
            } else {
                onSelectPart?(pid)
            }
        } else if isolatedPartID != nil {
            onClearIsolation?()
        }
    }

    override func mouseMoved(with event: NSEvent) {
        guard !isDragging else { return }
        let pt = convert(event.locationInWindow, from: nil)
        if loadedScaleMode {
            let hit = hitLineupItemID(at: pt)
            if hit != nil { NSCursor.pointingHand.set() } else { NSCursor.arrow.set() }
            return
        }
        let pid = hitPartID(at: pt)
        if pid != hoveredPartID {
            hoveredPartID = pid
            applySelectionHighlights()
            updateProjectedLabels()
            if pid != nil { NSCursor.pointingHand.set() } else { NSCursor.arrow.set() }
        }
    }

    override func mouseExited(with event: NSEvent) {
        if hoveredPartID != nil {
            hoveredPartID = nil
            applySelectionHighlights()
            updateProjectedLabels()
        }
        NSCursor.arrow.set()
    }

    override func scrollWheel(with event: NSEvent) {
        let delta = Float(event.scrollingDeltaY)
        let scale: Float = event.hasPreciseScrollingDeltas ? 0.0055 : 0.06
        targetZoom = max(0.38, min(2.25, targetZoom * exp(-delta * scale)))
        kickAnimationLoop()
    }

    override func magnify(with event: NSEvent) {
        let factor = Float(1.0 - event.magnification)
        targetZoom = max(0.38, min(2.25, targetZoom * max(0.6, min(1.5, factor))))
        kickAnimationLoop()
    }

    private func hitPartID(at point: NSPoint) -> String? {
        let hits = hitTest(point, options: [
            .searchMode: SCNHitTestSearchMode.closest.rawValue,
            .ignoreHiddenNodes: true
        ])
        for hit in hits {
            var node: SCNNode? = hit.node
            while let n = node {
                if let name = n.name, name.hasPrefix("part:") {
                    let pid = String(name.dropFirst(5))
                    if let iso = isolatedPartID, iso != pid { return nil }
                    return pid
                }
                node = n.parent
            }
        }
        return nil
    }

    private func hitLineupItemID(at point: NSPoint) -> String? {
        let hits = hitTest(point, options: [
            .searchMode: SCNHitTestSearchMode.closest.rawValue,
            .ignoreHiddenNodes: true
        ])
        for hit in hits {
            var node: SCNNode? = hit.node
            while let n = node {
                if let name = n.name {
                    if name.hasPrefix("fleet:") { return String(name.dropFirst(6)) }
                    if name.hasPrefix("lineup:") { return String(name.dropFirst(7)) }
                }
                node = n.parent
            }
        }
        return nil
    }

    private func applySelectionHighlights() {
        guard let built = builtScene else { return }
        let dim: Float
        if isolatedPartID != nil {
            dim = 0.0
        } else if focusedPartID != nil {
            dim = 0.55
        } else if hoveredPartID != nil {
            dim = 0.40
        } else if targetExplode < 0.12 {
            dim = 0.20
        } else {
            dim = 0.0
        }
        for part in built.parts {
            let isSel = (part.id == selectedPartID)
            let isHov = (part.id == hoveredPartID)
            part.applyVisualState(isSelected: isSel, isHovered: isHov, dimAmount: dim)
        }
    }

    // MARK: - On-Demand Display-Synced Animation Loop

    private func kickAnimationLoop() {
        guard isWindowVisible, displayLink == nil else { return }
        lastTickTime = CACurrentMediaTime()
        let proxy = SpaceXDisplayLinkProxy { [weak self] in
            self?.tickFrame()
        }
        let link = self.displayLink(target: proxy, selector: #selector(SpaceXDisplayLinkProxy.handleDisplayLink(_:)))
        link.add(to: .main, forMode: .common)
        displayLinkProxy = proxy
        displayLink = link
    }

    func stopAnimationLoop() {
        displayLink?.invalidate()
        displayLink = nil
        displayLinkProxy = nil
    }

    private func tickFrame() {
        let now = CACurrentMediaTime()
        let dt = Float(min(0.05, max(0.001, now - lastTickTime)))
        lastTickTime = now

        if autoSpin {
            targetYaw += 0.42 * dt
        }

        let camSmooth = 1.0 - exp(-12.5 * dt)
        let morphSmooth = 1.0 - exp(-10.5 * dt)

        currentYaw += (targetYaw - currentYaw) * camSmooth
        currentPitch += (targetPitch - currentPitch) * camSmooth
        currentZoom += (targetZoom - currentZoom) * camSmooth
        currentFocusY += (targetFocusY - currentFocusY) * camSmooth
        currentExplode += (targetExplode - currentExplode) * morphSmooth
        currentIsolate += (targetIsolate - currentIsolate) * morphSmooth
        currentFocusBlend += (targetFocusBlend - currentFocusBlend) * camSmooth
        currentInspectorShift += (targetInspectorShift - currentInspectorShift) * camSmooth

        if abs(targetExplode - currentExplode) < 0.0008 { currentExplode = targetExplode }
        if abs(targetIsolate - currentIsolate) < 0.0008 {
            currentIsolate = targetIsolate
            if targetIsolate == 0 { activeIsolatedTrackID = nil }
        }
        if abs(targetFocusBlend - currentFocusBlend) < 0.0008 { currentFocusBlend = targetFocusBlend }
        if abs(targetInspectorShift - currentInspectorShift) < 0.001 { currentInspectorShift = targetInspectorShift }

        applyTransformsImmediately()
        updateProjectedLabels()

        let settled = !autoSpin && isCameraSettled()

        if settled {
            stopAnimationLoop()
        }
    }

    private func isCameraSettled() -> Bool {
        !isDragging
            && abs(targetYaw - currentYaw) < 0.0006
            && abs(targetPitch - currentPitch) < 0.0006
            && abs(targetZoom - currentZoom) < 0.0006
            && abs(targetFocusY - currentFocusY) < 0.0006
            && abs(targetExplode - currentExplode) < 0.0006
            && abs(targetIsolate - currentIsolate) < 0.0006
            && abs(targetFocusBlend - currentFocusBlend) < 0.0006
            && abs(targetInspectorShift - currentInspectorShift) < 0.001
    }

    private func applyTransformsImmediately() {
        SCNTransaction.begin()
        SCNTransaction.disableActions = true

        if loadedScaleMode {
            cameraPivot.position = SCNVector3(0, currentFocusY, 0)
            cameraPivot.eulerAngles = SCNVector3(-currentPitch, currentYaw, 0)
            cameraNode.position = SCNVector3(0, 0, lineupCameraDist * currentZoom)
            SCNTransaction.commit()
            return
        }

        guard let built = builtScene else {
            SCNTransaction.commit()
            return
        }

        // Smooth quintic easing for buttery mechanical motion
        let t = smootherstep(currentExplode)
        let iso = smootherstep(currentIsolate)
        let focus = smootherstep(currentFocusBlend)

        // Compute base camera distance smoothly between assembled, focused, exploded, and isolated framing
        let assembledOrExploded = lerp(built.assembledCameraDist, built.explodedCameraDist, t)
        let withFocus = lerp(assembledOrExploded, activeFocusDist, focus * (1.0 - t))
        let finalDist = lerp(withFocus, built.isolatedCameraDist, iso) * currentZoom

        // Fade turntable pedestal cleanly when exploding or isolating a part
        if let floor = built.stageFloorNode {
            let floorAlpha = CGFloat(max(0.0, 1.0 - max(t, iso) * 3.0))
            floor.opacity = floorAlpha
            floor.isHidden = floorAlpha < 0.02
        }

        // Shift camera pivot horizontally so rocket sits visually centered left of the floating glass inspector
        let aspect = Float(max(0.8, bounds.width / max(1.0, bounds.height)))
        let halfW = finalDist * tan(Float(17.0 * Double.pi / 180.0)) * aspect
        let shiftFrac = Float(min(0.20, (inspectorMargin * 0.5) / max(500.0, bounds.width)))
        let shiftAmount = currentInspectorShift * (1.0 - iso * 0.5) * (2.0 * halfW * shiftFrac)
        cameraPivot.position = SCNVector3(cos(currentYaw) * shiftAmount, currentFocusY, -sin(currentYaw) * shiftAmount)
        cameraPivot.eulerAngles = SCNVector3(-currentPitch, currentYaw, 0)
        cameraNode.position = SCNVector3(0, 0, finalDist)

        // Skip part & sub-part transform loop during pure orbit/turntable spin when explode/isolate are unchanged.
        let partMorphChanged: Bool = {
            guard let prev = lastAppliedPartMorph else { return true }
            return abs(prev.explode - currentExplode) > 0.0001
                || abs(prev.isolate - currentIsolate) > 0.0001
                || prev.isoID != activeIsolatedTrackID
        }()
        if partMorphChanged {
            lastAppliedPartMorph = (currentExplode, currentIsolate, activeIsolatedTrackID)
            let arcBell = sin(t * Float.pi)
            for part in built.parts {
                let normalPos = lerp(part.assembledPos, part.explodedPos, t) + part.arcOffset * arcBell
                let normalScale = lerp(part.assembledScale, part.explodedScale, t)
                let normalQuat = simd_slerp(part.assembledQuat, part.explodedQuat, t)

                let isIsolatedTarget = (activeIsolatedTrackID != nil && part.id == activeIsolatedTrackID)

                if iso > 0.001 && activeIsolatedTrackID != nil {
                    if isIsolatedTarget {
                        let finalPos = lerp(normalPos, .zero, iso)
                        let finalScale = lerp(normalScale, part.isolatedScale, iso)
                        let finalQuat = simd_slerp(normalQuat, part.isolatedQuat, iso)
                        part.rootNode.simdPosition = finalPos
                        part.rootNode.simdOrientation = finalQuat
                        part.rootNode.scale = SCNVector3(finalScale, finalScale, finalScale)
                        part.rootNode.opacity = 1.0
                        part.rootNode.isHidden = false
                    } else {
                        part.rootNode.simdPosition = normalPos
                        part.rootNode.simdOrientation = normalQuat
                        part.rootNode.scale = SCNVector3(normalScale, normalScale, normalScale)
                        let alpha = CGFloat(max(0, 1.0 - iso * 1.45))
                        part.rootNode.opacity = alpha
                        part.rootNode.isHidden = alpha < 0.02
                    }
                } else {
                    part.rootNode.simdPosition = normalPos
                    part.rootNode.simdOrientation = normalQuat
                    part.rootNode.scale = SCNVector3(normalScale, normalScale, normalScale)
                    part.rootNode.opacity = 1.0
                    part.rootNode.isHidden = false
                }

                // Internal sub-part explosion (clamshell fairings, curved TPS blankets, grid fins, legs, flaps, barrels)
                let subT = isIsolatedTarget ? max(t, iso) : t
                for sub in part.subParts {
                    sub.node.simdPosition = lerp(sub.assembledPos, sub.explodedPos, subT)
                    sub.node.simdOrientation = simd_slerp(sub.assembledQuat, sub.explodedQuat, subT)
                    let ss = lerp(sub.assembledScale, sub.explodedScale, subT)
                    sub.node.scale = SCNVector3(ss, ss, ss)
                }
            }
        }

        SCNTransaction.commit()
    }

    // MARK: - 3D -> 2D Screen Label Projection

    private func updateProjectedLabels(deferred: Bool = false) {
        guard bounds.width > 10, bounds.height > 10, let controller else { return }
        var next: [ProjectedPartLabel] = []

        if loadedScaleMode {
            for (idx, item) in lineupItems.enumerated() {
                let worldBase = SCNVector3(item.node.position.x, -0.45, item.node.position.z)
                let proj = projectPoint(worldBase)
                guard proj.z >= 0 && proj.z <= 1 else { continue }
                let y = isFlipped ? proj.y : (bounds.height - proj.y)
                next.append(ProjectedPartLabel(
                    id: "\(idx):\(item.id)",
                    text: item.label,
                    subtext: item.subtext,
                    point: CGPoint(x: proj.x, y: y)
                ))
            }
        } else if let built = builtScene, currentExplode > 0.58 && currentIsolate < 0.25 {
            for part in built.parts where !part.rootNode.isHidden {
                // Use fixed world offset underneath the part's center so labels never swing sideways when tilted
                let worldCenter = part.rootNode.worldPosition
                let scaledOffset = CGFloat(part.labelOffsetY * Float(part.rootNode.scale.y))
                let anchor = SCNVector3(worldCenter.x, worldCenter.y + scaledOffset, worldCenter.z)
                let proj = projectPoint(anchor)
                guard proj.z >= 0 && proj.z <= 1 else { continue }
                let y = isFlipped ? proj.y : (bounds.height - proj.y)
                next.append(ProjectedPartLabel(
                    id: part.id,
                    text: part.label,
                    subtext: nil,
                    point: CGPoint(x: proj.x, y: y),
                    anchorPoint: nil,
                    side: 0,
                    isAssembledCallout: false
                ))
            }
        } else if let built = builtScene, currentExplode < 0.12 && currentIsolate < 0.15 && currentFocusBlend < 0.5 {
            if !showAssembledLabels {
                // Clean unobstructed silhouette: show only a single minimal callout when hovering a component
                if let hovID = hoveredPartID, let part = built.parts.first(where: { $0.id == hovID && !$0.rootNode.isHidden }) {
                    let worldAnchor = part.rootNode.simdConvertPosition(part.calloutAnchorOffset, to: nil)
                    let proj = projectPoint(SCNVector3(worldAnchor.x, worldAnchor.y, worldAnchor.z))
                    if proj.z >= 0 && proj.z <= 1 {
                        let ay = isFlipped ? CGFloat(proj.y) : (bounds.height - CGFloat(proj.y))
                        let side = part.calloutSide.rawValue
                        let offsetX: CGFloat = side < 0 ? -96 : 96
                        next.append(ProjectedPartLabel(
                            id: part.id,
                            text: part.label,
                            point: CGPoint(x: CGFloat(proj.x) + offsetX, y: max(68, min(bounds.height - 92, ay))),
                            anchorPoint: CGPoint(x: CGFloat(proj.x), y: ay),
                            side: side,
                            isAssembledCallout: true
                        ))
                    }
                }
            } else {
                // Non-overlapping left/right technical callout pins with leader lines when toggled on
                let axisProj = projectPoint(SCNVector3Zero)
                let centerScreenX = (axisProj.z >= 0 && axisProj.z <= 1) ? CGFloat(axisProj.x) : (bounds.width * 0.5)
                let minY: CGFloat = 80
                let maxY: CGFloat = max(minY + 40, bounds.height - 96)
                let minGap: CGFloat = 29

                struct PendingCallout {
                    let id: String
                    let text: String
                    let anchor: CGPoint
                    let side: Int
                    var labelY: CGFloat
                }

                var leftGroup: [PendingCallout] = []
                var rightGroup: [PendingCallout] = []

                for part in built.parts where !part.rootNode.isHidden {
                    let worldAnchor = part.rootNode.simdConvertPosition(part.calloutAnchorOffset, to: nil)
                    let proj = projectPoint(SCNVector3(worldAnchor.x, worldAnchor.y, worldAnchor.z))
                    guard proj.z >= 0 && proj.z <= 1 else { continue }
                    let ay = isFlipped ? CGFloat(proj.y) : (bounds.height - CGFloat(proj.y))
                    let anchorPt = CGPoint(x: CGFloat(proj.x), y: ay)
                    let side = part.calloutSide.rawValue
                    let entry = PendingCallout(id: part.id, text: part.label, anchor: anchorPt, side: side, labelY: max(minY, min(maxY, ay)))
                    if side < 0 { leftGroup.append(entry) } else { rightGroup.append(entry) }
                }

                func resolveVerticalSpacing(_ group: inout [PendingCallout]) {
                    guard !group.isEmpty else { return }
                    group.sort { $0.labelY < $1.labelY }
                    for i in 1..<group.count {
                        if group[i].labelY - group[i - 1].labelY < minGap {
                            group[i].labelY = group[i - 1].labelY + minGap
                        }
                    }
                    if let last = group.last, last.labelY > maxY {
                        group[group.count - 1].labelY = maxY
                        for i in stride(from: group.count - 2, through: 0, by: -1) {
                            if group[i + 1].labelY - group[i].labelY < minGap {
                                group[i].labelY = max(minY, group[i + 1].labelY - minGap)
                            }
                        }
                    }
                }

                resolveVerticalSpacing(&leftGroup)
                resolveVerticalSpacing(&rightGroup)

                let leftX = max(86, min(bounds.width * 0.24, centerScreenX - 135))
                let rightLimit = inspectorOpen ? max(centerScreenX + 90, bounds.width - inspectorMargin) : (bounds.width - 86)
                let rightX = min(rightLimit, max(centerScreenX + 135, centerScreenX + (centerScreenX - leftX)))

                for c in leftGroup {
                    next.append(ProjectedPartLabel(
                        id: c.id,
                        text: c.text,
                        point: CGPoint(x: leftX, y: c.labelY),
                        anchorPoint: c.anchor,
                        side: -1,
                        isAssembledCallout: true
                    ))
                }
                for c in rightGroup {
                    next.append(ProjectedPartLabel(
                        id: c.id,
                        text: c.text,
                        point: CGPoint(x: rightX, y: c.labelY),
                        anchorPoint: c.anchor,
                        side: 1,
                        isAssembledCallout: true
                    ))
                }
            }
        }

        if labelsDifferSignificantly(lastLabels, next) {
            lastLabels = next
            if deferred {
                guard !pendingLabelPublish else { return }
                pendingLabelPublish = true
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    self.pendingLabelPublish = false
                    guard self.controller?.activeView === self else { return }
                    self.controller?.projectedLabels = self.lastLabels
                }
            } else {
                controller.projectedLabels = next
            }
        }
    }

    private func labelsDifferSignificantly(_ a: [ProjectedPartLabel], _ b: [ProjectedPartLabel]) -> Bool {
        guard a.count == b.count else { return true }
        for (x, y) in zip(a, b) {
            if x.id != y.id || x.text != y.text || x.subtext != y.subtext || x.isAssembledCallout != y.isAssembledCallout { return true }
            if abs(x.point.x - y.point.x) > 0.6 || abs(x.point.y - y.point.y) > 0.6 { return true }
            if let xa = x.anchorPoint, let ya = y.anchorPoint {
                if abs(xa.x - ya.x) > 0.6 || abs(xa.y - ya.y) > 0.6 { return true }
            } else if (x.anchorPoint == nil) != (y.anchorPoint == nil) {
                return true
            }
        }
        return false
    }

    // MARK: - Math Helpers

    private func smootherstep(_ x: Float) -> Float {
        let c = max(0, min(1, x))
        return c * c * c * (c * (c * 6 - 15) + 10)
    }

    private func lerp(_ a: Float, _ b: Float, _ t: Float) -> Float {
        a + (b - a) * t
    }

    private func lerp(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ t: Float) -> SIMD3<Float> {
        a + (b - a) * t
    }
}
