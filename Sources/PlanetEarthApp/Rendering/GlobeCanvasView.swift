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

    private var dragOrigin: CGPoint?
    private var lastDrag: CGPoint?
    private var didDragFar = false
    private var trackingArea: NSTrackingArea?

    override var acceptsFirstResponder: Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let ta = trackingArea { removeTrackingArea(ta) }
        let ta = NSTrackingArea(rect: bounds, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways], owner: self, userInfo: nil)
        addTrackingArea(ta)
        trackingArea = ta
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
    let onHover: (CGPoint?, CGSize) -> Void
    let onClick: (CGPoint, CGSize, Int) -> Void

    func makeNSView(context: Context) -> InteractiveMTKView {
        let view = InteractiveMTKView(frame: .zero, device: renderer.device)
        view.colorPixelFormat = .bgra8Unorm
        view.depthStencilPixelFormat = .depth32Float
        view.sampleCount = renderer.sampleCount
        view.clearColor = MTLClearColor(red: 0.014, green: 0.019, blue: 0.038, alpha: 1.0)
        view.preferredFramesPerSecond = 120
        view.isPaused = isPaused
        view.enableSetNeedsDisplay = false
        view.delegate = renderer

        view.onDrag = { [weak renderer] dx, dy in
            renderer?.applyDrag(dx: dx, dy: dy)
        }
        view.onDragStateChanged = { [weak renderer] dragging in
            renderer?.isUserDragging = dragging
        }
        view.onZoom = { [weak renderer] delta in
            renderer?.applyZoom(delta: delta)
        }
        view.onHover = { [weak view] pt in
            guard let view else { return }
            onHover(pt, view.bounds.size)
        }
        view.onClick = { [weak view] pt, clicks in
            guard let view else { return }
            onClick(pt, view.bounds.size, clicks)
        }
        return view
    }

    func updateNSView(_ nsView: InteractiveMTKView, context: Context) {
        if nsView.isPaused != isPaused {
            nsView.isPaused = isPaused
        }
        if nsView.toolTip != toolTip {
            nsView.toolTip = toolTip
        }
    }
}
