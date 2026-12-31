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
}

@MainActor
@Observable
final class RocketViewportController {
    var projectedLabels: [ProjectedPartLabel] = []
    var hoveredPartID: String?
    var isAutoSpinning: Bool = false

    fileprivate weak var activeView: InteractiveRocketSCNView?

    func zoomIn() { activeView?.stepZoom(factor: 0.82) }
    func zoomOut() { activeView?.stepZoom(factor: 1.22) }
    func rotateLeft() { activeView?.stepYaw(delta: -Float.pi / 4) }
    func rotateRight() { activeView?.stepYaw(delta: Float.pi / 4) }
    func resetCamera() {
        isAutoSpinning = false
        activeView?.resetCamera()
    }
    func toggleAutoSpin() {
        isAutoSpinning.toggle()
        activeView?.setAutoSpin(isAutoSpinning)
    }
}

// MARK: - SwiftUI Bridge

struct SpaceXRocket3DView: NSViewRepresentable {
    let rocket: SpaceXRocket
    let scaleCompareMode: Bool
    let explodeAmount: Double
    let selectedPartID: String?
    let isolatedPartID: String?
    let controller: RocketViewportController
    let onSelectPart: (String) -> Void
    let onToggleIsolate: (String) -> Void
    let onClearIsolation: () -> Void
    let onSelectFleetRocket: (SpaceXRocketID) -> Void

    func makeNSView(context: Context) -> InteractiveRocketSCNView {
        let view = InteractiveRocketSCNView(frame: .zero)
        view.controller = controller
        controller.activeView = view
        view.onSelectPart = onSelectPart
        view.onToggleIsolate = onToggleIsolate
        view.onClearIsolation = onClearIsolation
        view.onSelectFleetRocket = onSelectFleetRocket
        view.configure(
            rocket: rocket,
            scaleCompareMode: scaleCompareMode,
            explodeAmount: Float(explodeAmount),
            selectedPartID: selectedPartID,
            isolatedPartID: isolatedPartID
        )
        return view
    }

    func updateNSView(_ nsView: InteractiveRocketSCNView, context: Context) {
        nsView.controller = controller
        controller.activeView = nsView
        nsView.onSelectPart = onSelectPart
        nsView.onToggleIsolate = onToggleIsolate
        nsView.onClearIsolation = onClearIsolation
        nsView.onSelectFleetRocket = onSelectFleetRocket
        nsView.configure(
            rocket: rocket,
            scaleCompareMode: scaleCompareMode,
            explodeAmount: Float(explodeAmount),
            selectedPartID: selectedPartID,
            isolatedPartID: isolatedPartID
        )
    }

    static func dismantleNSView(_ nsView: InteractiveRocketSCNView, coordinator: ()) {
        nsView.stopAnimationLoop()
    }
}

// MARK: - Interactive 3D SceneKit Viewport

@MainActor
final class InteractiveRocketSCNView: SCNView {
    weak var controller: RocketViewportController?
    var onSelectPart: ((String) -> Void)?
    var onToggleIsolate: ((String) -> Void)?
    var onClearIsolation: (() -> Void)?
    var onSelectFleetRocket: ((SpaceXRocketID) -> Void)?

    private var loadedRocketID: SpaceXRocketID?
    private var loadedScaleMode: Bool = false
    private var builtScene: BuiltRocketScene?
    private var fleetNodes: [(rocket: SpaceXRocket, node: SCNNode, topY: Float)] = []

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
    private var activeIsolatedTrackID: String?
    private var currentIsolate: Float = 0.0
    private var targetIsolate: Float = 0.0
    private var autoSpin: Bool = false

    // Mouse interaction state
    private var isDragging = false
    private var dragStartPoint: NSPoint = .zero
    private var lastDragPoint: NSPoint = .zero
    private var dragMovedEnough = false
    private var hoverTrackingArea: NSTrackingArea?

    // On-demand 60fps animation timer (sleeps at 0% CPU when settled)
    private var animTimer: Timer?
    private var lastTickTime: CFTimeInterval = 0
    private var lastLabels: [ProjectedPartLabel] = []

    override init(frame frameRect: NSRect, options: [String: Any]? = nil) {
        super.init(frame: frameRect, options: options)
        setupView()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupView()
    }

    deinit {
        // Timer invalidated in viewDidMoveToWindow when removed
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
        cam.exposureOffset = -0.06
        cam.bloomIntensity = 0.08
        cam.bloomThreshold = 1.25
        cameraNode.camera = cam
        cameraPivot.addChildNode(cameraNode)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil {
            stopAnimationLoop()
        } else {
            kickAnimationLoop()
        }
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
        updateProjectedLabels()
    }

    // MARK: - Configuration from SwiftUI

    func configure(
        rocket: SpaceXRocket,
        scaleCompareMode: Bool,
        explodeAmount: Float,
        selectedPartID: String?,
        isolatedPartID: String?
    ) {
        let needsRebuild = (loadedRocketID != rocket.id) || (loadedScaleMode != scaleCompareMode)
        if needsRebuild {
            loadedRocketID = rocket.id
            loadedScaleMode = scaleCompareMode
            hoveredPartID = nil
            controller?.hoveredPartID = nil
            rebuildScene(for: rocket, scaleMode: scaleCompareMode, initialExplode: explodeAmount)
        }

        let selectedChanged = (self.selectedPartID != selectedPartID)
        self.selectedPartID = selectedPartID

        let clampedExplode = max(0, min(1, explodeAmount))
        let explodeChanged = abs(self.targetExplode - clampedExplode) > 0.0005

        // Smoothly re-center orientation when crossing between assembled and exploded showcase
        let explodeSide = clampedExplode >= 0.55
        if !needsRebuild && !scaleCompareMode && explodeSide != lastReportedExplodeSide {
            lastReportedExplodeSide = explodeSide
            if explodeSide {
                targetYaw = 0.0
                targetPitch = 0.06
                targetZoom = 1.0
            } else {
                targetYaw = builtScene?.defaultYaw ?? -0.34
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
                targetIsolate = 1.0
                targetYaw = 0.22
                targetPitch = 0.14
                targetZoom = 1.0
            } else {
                targetIsolate = 0.0
                targetZoom = 1.0
            }
        }

        if needsRebuild || selectedChanged {
            applySelectionHighlights()
        }
        if needsRebuild || explodeChanged || isolateChanged {
            kickAnimationLoop()
        }
    }

    private func rebuildScene(for rocket: SpaceXRocket, scaleMode: Bool, initialExplode: Float) {
        cameraPivot.removeFromParentNode()
        fleetNodes = []
        builtScene = nil

        if scaleMode {
            let built = SpaceXRocketSceneBuilder.buildScaleLineupScene()
            self.scene = built.scene
            self.fleetNodes = built.vehicleNodes
            built.scene.rootNode.addChildNode(cameraPivot)
            pointOfView = cameraNode

            currentYaw = 0.0
            targetYaw = 0.0
            currentPitch = 0.14
            targetPitch = 0.14
            currentZoom = 1.0
            targetZoom = 1.0
            currentFocusY = 4.2
            targetFocusY = 4.2
            currentExplode = 0
            targetExplode = 0
            currentIsolate = 0
            targetIsolate = 0
            activeIsolatedTrackID = nil
        } else {
            let built = SpaceXRocketSceneBuilder.buildVehicleScene(for: rocket)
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
            activeIsolatedTrackID = nil
        }

        applyTransformsImmediately()
        updateProjectedLabels()
    }

    // MARK: - Camera Controls

    func stepZoom(factor: Float) {
        targetZoom = max(0.38, min(2.25, targetZoom * factor))
        kickAnimationLoop()
    }

    func stepYaw(delta: Float) {
        targetYaw += delta
        kickAnimationLoop()
    }

    func setAutoSpin(_ enabled: Bool) {
        autoSpin = enabled
        if enabled { kickAnimationLoop() }
    }

    func resetCamera() {
        autoSpin = false
        if loadedScaleMode {
            targetYaw = 0.0
            targetPitch = 0.14
            targetZoom = 1.0
        } else if isolatedPartID != nil {
            targetYaw = 0.22
            targetPitch = 0.14
            targetZoom = 1.0
        } else if targetExplode >= 0.55 {
            targetYaw = 0.0
            targetPitch = 0.06
            targetZoom = 1.0
        } else {
            targetYaw = builtScene?.defaultYaw ?? -0.34
            targetPitch = builtScene?.defaultPitch ?? 0.14
            targetZoom = 1.0
        }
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
            if let rid = hitFleetRocket(at: pt) {
                onSelectFleetRocket?(rid)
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
            let hit = hitFleetRocket(at: pt)
            if hit != nil { NSCursor.pointingHand.set() } else { NSCursor.arrow.set() }
            return
        }
        let pid = hitPartID(at: pt)
        if pid != hoveredPartID {
            hoveredPartID = pid
            controller?.hoveredPartID = pid
            applySelectionHighlights()
            if pid != nil { NSCursor.pointingHand.set() } else { NSCursor.arrow.set() }
        }
    }

    override func mouseExited(with event: NSEvent) {
        if hoveredPartID != nil {
            hoveredPartID = nil
            controller?.hoveredPartID = nil
            applySelectionHighlights()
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

    private func hitFleetRocket(at point: NSPoint) -> SpaceXRocketID? {
        let hits = hitTest(point, options: [
            .searchMode: SCNHitTestSearchMode.closest.rawValue,
            .ignoreHiddenNodes: true
        ])
        for hit in hits {
            var node: SCNNode? = hit.node
            while let n = node {
                if let name = n.name, name.hasPrefix("fleet:") {
                    return SpaceXRocketID(rawValue: String(name.dropFirst(6)))
                }
                node = n.parent
            }
        }
        return nil
    }

    private func applySelectionHighlights() {
        guard let built = builtScene else { return }
        for part in built.parts {
            let isSel = (part.id == selectedPartID)
            let isHov = (part.id == hoveredPartID)
            part.applyVisualState(isSelected: isSel, isHovered: isHov)
        }
    }

    // MARK: - On-Demand 60fps Animation Loop

    private func kickAnimationLoop() {
        guard animTimer == nil else { return }
        lastTickTime = CACurrentMediaTime()
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] timer in
            guard let self else {
                timer.invalidate()
                return
            }
            MainActor.assumeIsolated {
                self.tickFrame()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        animTimer = timer
    }

    func stopAnimationLoop() {
        animTimer?.invalidate()
        animTimer = nil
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

        if abs(targetExplode - currentExplode) < 0.0008 { currentExplode = targetExplode }
        if abs(targetIsolate - currentIsolate) < 0.0008 {
            currentIsolate = targetIsolate
            if targetIsolate == 0 { activeIsolatedTrackID = nil }
        }

        applyTransformsImmediately()
        updateProjectedLabels()

        let settled = !autoSpin
            && !isDragging
            && abs(targetYaw - currentYaw) < 0.0006
            && abs(targetPitch - currentPitch) < 0.0006
            && abs(targetZoom - currentZoom) < 0.0006
            && abs(targetExplode - currentExplode) < 0.0006
            && abs(targetIsolate - currentIsolate) < 0.0006

        if settled {
            stopAnimationLoop()
        }
    }

    private func applyTransformsImmediately() {
        SCNTransaction.begin()
        SCNTransaction.disableActions = true

        if loadedScaleMode {
            let baseDist: Float = 20.5
            cameraPivot.position = SCNVector3(0, currentFocusY, 0)
            cameraPivot.eulerAngles = SCNVector3(-currentPitch, currentYaw, 0)
            cameraNode.position = SCNVector3(0, 0, baseDist * currentZoom)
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

        // Compute base camera distance smoothly between assembled, exploded, and isolated framing
        let normalDist = lerp(built.assembledCameraDist, built.explodedCameraDist, t)
        let finalDist = lerp(normalDist, built.isolatedCameraDist, iso) * currentZoom

        cameraPivot.position = SCNVector3(0, currentFocusY, 0)
        cameraPivot.eulerAngles = SCNVector3(-currentPitch, currentYaw, 0)
        cameraNode.position = SCNVector3(0, 0, finalDist)

        // Update every modular rocket part & its internal sub-pieces
        let arcBell = sin(t * Float.pi)
        for part in built.parts {
            let normalPos = lerp(part.assembledPos, part.explodedPos, t) + part.arcOffset * arcBell
            let normalScale = lerp(part.assembledScale, part.explodedScale, t)
            let qA = eulerToQuat(part.assembledEuler)
            let qE = eulerToQuat(part.explodedEuler)
            let normalQuat = simd_slerp(qA, qE, t)

            let isIsolatedTarget = (activeIsolatedTrackID != nil && part.id == activeIsolatedTrackID)

            if iso > 0.001 && activeIsolatedTrackID != nil {
                if isIsolatedTarget {
                    let finalPos = lerp(normalPos, .zero, iso)
                    let finalScale = lerp(normalScale, part.isolatedScale, iso)
                    let qIso = eulerToQuat(part.isolatedEuler)
                    let finalQuat = simd_slerp(normalQuat, qIso, iso)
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
                let sq = simd_slerp(eulerToQuat(sub.assembledEuler), eulerToQuat(sub.explodedEuler), subT)
                sub.node.simdOrientation = sq
                let ss = lerp(sub.assembledScale, sub.explodedScale, subT)
                sub.node.scale = SCNVector3(ss, ss, ss)
            }
        }

        SCNTransaction.commit()
    }

    // MARK: - 3D -> 2D Screen Label Projection

    private func updateProjectedLabels() {
        guard bounds.width > 10, bounds.height > 10, let controller else { return }
        var next: [ProjectedPartLabel] = []

        if loadedScaleMode {
            for item in fleetNodes {
                let worldBase = SCNVector3(item.node.position.x, -0.45, item.node.position.z)
                let proj = projectPoint(worldBase)
                guard proj.z >= 0 && proj.z <= 1 else { continue }
                let y = isFlipped ? proj.y : (bounds.height - proj.y)
                next.append(ProjectedPartLabel(
                    id: item.rocket.id.rawValue,
                    text: item.rocket.shortName,
                    subtext: String(format: "%.0f m", item.rocket.heightMeters),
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
                    point: CGPoint(x: proj.x, y: y)
                ))
            }
        }

        if labelsDifferSignificantly(lastLabels, next) {
            lastLabels = next
            controller.projectedLabels = next
        }
    }

    private func labelsDifferSignificantly(_ a: [ProjectedPartLabel], _ b: [ProjectedPartLabel]) -> Bool {
        guard a.count == b.count else { return true }
        for (x, y) in zip(a, b) {
            if x.id != y.id || x.text != y.text || x.subtext != y.subtext { return true }
            if abs(x.point.x - y.point.x) > 0.6 || abs(x.point.y - y.point.y) > 0.6 { return true }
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

    private func eulerToQuat(_ e: SIMD3<Float>) -> simd_quatf {
        let qx = simd_quatf(angle: e.x, axis: SIMD3(1, 0, 0))
        let qy = simd_quatf(angle: e.y, axis: SIMD3(0, 1, 0))
        let qz = simd_quatf(angle: e.z, axis: SIMD3(0, 0, 1))
        return qz * qy * qx
    }
}
