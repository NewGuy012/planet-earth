import SwiftUI
import AppKit
import MetalKit
import AtlasCore

final class InteractiveMTKView: MTKView {
    var onDrag: ((Float, Float) -> Void)?
    var onDragStateChanged: ((Bool) -> Void)?
    var onZoom: ((Float) -> Void)?
    var onClick: ((CGPoint, Int) -> Void)?
    var onHover: ((CGPoint?) -> Void)?
    var onCancel: (() -> Void)?
    var onOcclusionChanged: ((Bool) -> Void)?

    private var dragOrigin: CGPoint?
    private var lastDrag: CGPoint?
    private var didDragFar = false
    private var trackingArea: NSTrackingArea?
    private nonisolated(unsafe) var occlusionObserver: NSObjectProtocol?

    override var acceptsFirstResponder: Bool { true }

    func removeOcclusionObserver() {
        if let obs = occlusionObserver {
            NotificationCenter.default.removeObserver(obs)
            occlusionObserver = nil
        }
    }

    deinit {
        if let obs = occlusionObserver {
            NotificationCenter.default.removeObserver(obs)
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        removeOcclusionObserver()
        guard let window else {
            dragOrigin = nil
            lastDrag = nil
            onDragStateChanged?(false)
            onOcclusionChanged?(true)
            return
        }
        onOcclusionChanged?(!window.occlusionState.contains(.visible))
        occlusionObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didChangeOcclusionStateNotification,
            object: window,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let win = self.window else { return }
                self.onOcclusionChanged?(!win.occlusionState.contains(.visible))
            }
        }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let ta = trackingArea { removeTrackingArea(ta) }
        let ta = NSTrackingArea(rect: bounds, options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(ta)
        trackingArea = ta
    }

    override func cancelOperation(_ sender: Any?) {
        onCancel?()
    }

    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        dragOrigin = p
        lastDrag = p
        didDragFar = false
        onDragStateChanged?(true)
    }

    override func mouseDragged(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        if let last = lastDrag {
            let dx = Float(p.x - last.x)
            let dy = Float(p.y - last.y)
            onDrag?(dx, dy)
        }
        if let origin = dragOrigin, hypot(p.x - origin.x, p.y - origin.y) > 4.5 {
            didDragFar = true
        }
        lastDrag = p
    }

    override func mouseUp(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        if !didDragFar {
            onClick?(p, event.clickCount)
        }
        dragOrigin = nil
        lastDrag = nil
        onDragStateChanged?(false)
    }

    override func mouseMoved(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        onHover?(p)
    }

    override func mouseExited(with event: NSEvent) {
        onHover?(nil)
    }

    override func scrollWheel(with event: NSEvent) {
        let delta = Float(event.scrollingDeltaY) * (event.hasPreciseScrollingDeltas ? 0.08 : 0.6)
        if abs(delta) > 0.001 {
            onZoom?(delta)
        }
    }

    override func magnify(with event: NSEvent) {
        onZoom?(Float(event.magnification) * 14.0)
    }
}

struct GlobeCanvasView: NSViewRepresentable {
    let renderer: GlobeRenderer
    var isPaused: Bool = false
    var toolTip: String? = nil
    var onCancel: (() -> Void)? = nil
    let onHover: (CGPoint?, CGSize) -> Void
    let onClick: (CGPoint, CGSize, Int) -> Void

    final class Coordinator {
        var onHover: (CGPoint?, CGSize) -> Void
        var onClick: (CGPoint, CGSize, Int) -> Void
        var onCancel: (() -> Void)?
        var externalPaused: Bool
        var occluded: Bool = false

        init(
            onHover: @escaping (CGPoint?, CGSize) -> Void,
            onClick: @escaping (CGPoint, CGSize, Int) -> Void,
            onCancel: (() -> Void)?,
            externalPaused: Bool
        ) {
            self.onHover = onHover
            self.onClick = onClick
            self.onCancel = onCancel
            self.externalPaused = externalPaused
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onHover: onHover, onClick: onClick, onCancel: onCancel, externalPaused: isPaused)
    }

    func makeNSView(context: Context) -> InteractiveMTKView {
        let view = InteractiveMTKView(frame: .zero, device: renderer.device)
        view.colorPixelFormat = .bgra8Unorm
        view.depthStencilPixelFormat = .depth32Float
        if renderer.device.supportsFamily(.apple1) {
            view.depthStencilStorageMode = .memoryless
        }
        view.sampleCount = renderer.sampleCount
        view.clearColor = MTLClearColor(red: 0.014, green: 0.019, blue: 0.038, alpha: 1.0)
        view.preferredFramesPerSecond = 120
        view.isPaused = isPaused
        view.enableSetNeedsDisplay = false
        view.delegate = renderer
        renderer.hostedView = view

        let coord = context.coordinator
        view.onDrag = { [weak renderer] dx, dy in
            renderer?.applyDrag(dx: dx, dy: dy)
            renderer?.requestRender()
        }
        view.onDragStateChanged = { [weak renderer] dragging in
            renderer?.isUserDragging = dragging
            renderer?.requestRender()
        }
        view.onZoom = { [weak renderer] delta in
            renderer?.applyZoom(delta: delta)
            renderer?.requestRender()
        }
        view.onHover = { [weak view, weak coord] pt in
            guard let view, let coord, !coord.externalPaused, !coord.occluded else { return }
            coord.onHover(pt, view.bounds.size)
        }
        view.onClick = { [weak view, weak coord] pt, clicks in
            guard let view, let coord, !coord.externalPaused else { return }
            coord.onClick(pt, view.bounds.size, clicks)
        }
        view.onCancel = { [weak coord] in
            coord?.onCancel?()
        }
        view.onOcclusionChanged = { [weak renderer, weak coord] occluded in
            guard let coord else { return }
            coord.occluded = occluded
            renderer?.setPauseState(external: coord.externalPaused, occluded: occluded)
        }
        renderer.setPauseState(external: isPaused, occluded: false)
        return view
    }

    func updateNSView(_ nsView: InteractiveMTKView, context: Context) {
        let coord = context.coordinator
        coord.onHover = onHover
        coord.onClick = onClick
        coord.onCancel = onCancel
        coord.externalPaused = isPaused
        renderer.hostedView = nsView
        renderer.setPauseState(external: isPaused, occluded: coord.occluded)
        if nsView.toolTip != toolTip {
            nsView.toolTip = toolTip
        }
    }

    static func dismantleNSView(_ nsView: InteractiveMTKView, coordinator: Coordinator) {
        nsView.removeOcclusionObserver()
        nsView.isPaused = true
        nsView.delegate = nil
    }
}
