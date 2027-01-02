import SwiftUI
import AppKit
import AtlasCore

@main
struct PlanetEarthApp: App {
    @AppStorage(UIFontScale.storageKey) private var uiFontScale: Double = UIFontScale.defaultScale
    @State private var viewModel: AtlasViewModel?
    @State private var startupError: String?
    @State private var titlebarExcludedRects: [CGRect] = []

    private var clampedFontScale: Double { UIFontScale.clamp(uiFontScale) }

    private var actualTextSizeTitle: String {
        let pct = Int((clampedFontScale * 100).rounded())
        return pct == 100 ? "Actual Text Size" : "Actual Text Size (\(pct)%)"
    }

    private func increaseFontSize() {
        uiFontScale = UIFontScale.stepped(uiFontScale, delta: UIFontScale.step)
    }

    private func decreaseFontSize() {
        uiFontScale = UIFontScale.stepped(uiFontScale, delta: -UIFontScale.step)
    }

    private func resetFontSize() {
        uiFontScale = UIFontScale.defaultScale
    }

    init() {
        NSApplication.shared.setActivationPolicy(.regular)
    }

    var body: some Scene {
        WindowGroup("Planet Earth") {
            Group {
                if let vm = viewModel {
                    ContentView(vm: vm)
                } else if let err = startupError {
                    VStack(spacing: 12) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .scaledFont(size: 36)
                            .foregroundStyle(.orange)
                        Text("Unable to initialize Planet Earth")
                            .scaledFont(size: 13, weight: .bold)
                        Text(err)
                            .scaledFont(size: 10)
                            .foregroundStyle(.secondary)
                    }
                    .frame(width: 480, height: 320)
                } else {
                    ZStack {
                        Color(red: 0.014, green: 0.019, blue: 0.038).ignoresSafeArea()
                        ProgressView("Loading Solar System…")
                            .foregroundStyle(.white)
                    }
                    .frame(minWidth: 1024, minHeight: 680)
                    .task {
                        do {
                            let (repo, gpuData) = try await Task.detached(priority: .userInitiated) {
                                try AtlasRepository.loadBundledWithGPUData()
                            }.value
                            let renderer = try GlobeRenderer(repository: repo, gpuData: gpuData)
                            viewModel = AtlasViewModel(repository: repo, renderer: renderer)
                        } catch {
                            startupError = error.localizedDescription
                        }
                    }
                }
            }
            .scaledFont(size: 13)
            .environment(\.uiFontScale, CGFloat(clampedFontScale))
            .onPreferenceChange(TitlebarExcludedRectsKey.self) { titlebarExcludedRects = $0 }
            .background {
                TitlebarDoubleClickBridge(excludedRects: titlebarExcludedRects)
                    .allowsHitTesting(false)
                // AppKit's ⌘+ menu item requires Shift on US keyboards; mirror unshifted ⌘= without duplicating the menu entry.
                Button("", action: increaseFontSize)
                    .keyboardShortcut("=", modifiers: .command)
                    .opacity(0)
                    .frame(width: 0, height: 0)
                    .accessibilityHidden(true)
            }
            .preferredColorScheme(.dark)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1320, height: 840)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(after: .toolbar) {
                Divider()
                // Keep text-size items enabled (UIFontScale clamps safely) so macOS CommandGroup doesn't cache stale disabled state before View opens.
                Button("Larger Text", action: increaseFontSize)
                    .keyboardShortcut("+", modifiers: .command)
                Button("Smaller Text", action: decreaseFontSize)
                    .keyboardShortcut("-", modifiers: .command)
                Button(actualTextSizeTitle, action: resetFontSize)
                    .keyboardShortcut("0", modifiers: [.option, .command])
            }
            CommandMenu("Atlas") {
                Button("Quick Search…") {
                    guard let vm = viewModel, !vm.showSpaceX else { return }
                    vm.lightboxLandmark = nil
                    vm.showSearch = true
                }
                    .keyboardShortcut("k", modifiers: .command)
                Button("Find…") {
                    guard let vm = viewModel, !vm.showSpaceX else { return }
                    vm.lightboxLandmark = nil
                    vm.showSearch = true
                }
                    .keyboardShortcut("f", modifiers: .command)
                Button("Solar System Overview") { viewModel?.enterSolarSystemView() }
                    .keyboardShortcut("0", modifiers: .command)
                Divider()
                Button("Toggle Borders") { viewModel?.toggleBorders() }
                    .keyboardShortcut("1", modifiers: .command)
                Button("Toggle Terrain") { viewModel?.toggleTerrain() }
                    .keyboardShortcut("2", modifiers: .command)
                Button("Toggle Weather") { viewModel?.toggleWeather() }
                    .keyboardShortcut("3", modifiers: .command)
                Button("Toggle Time Zones") { viewModel?.toggleTimeZones() }
                    .keyboardShortcut("4", modifiers: .command)
                Button("Toggle Wonders & Sites") { viewModel?.toggleWonders() }
                    .keyboardShortcut("5", modifiers: .command)
                Button("Toggle Constellations") { viewModel?.toggleConstellations() }
                    .keyboardShortcut("6", modifiers: .command)
                Button("Toggle Day / Night") { viewModel?.toggleDayNight() }
                    .keyboardShortcut("7", modifiers: .command)
                Button("Toggle Satellites & Missions") { viewModel?.toggleMissions() }
                    .keyboardShortcut("8", modifiers: .command)
                Button("Toggle Planetary Interior") { viewModel?.toggleInteriorCutaway() }
                    .keyboardShortcut("9", modifiers: .command)
                Divider()
                Button("Reset Orbit View") { viewModel?.resetView() }
                    .keyboardShortcut("r", modifiers: .command)
                Button(viewModel?.progress.plutoUnlocked == true ? "Pluto & Charon" : "Deep Space Signal…") {
                    viewModel?.unlockAndVisitPluto(visitBody: false)
                }
                .keyboardShortcut("p", modifiers: [.option, .shift])
                Button(viewModel?.progress.halleyUnlocked == true ? "Halley's Comet (1P/Halley)" : "Periodic Visitor…") {
                    viewModel?.unlockAndInspectHalley(jumpToPerihelion: true)
                }
                .keyboardShortcut("h", modifiers: [.option, .shift])
                Button("Flight Architecture (Easter Egg)") { viewModel?.openSpaceX() }
                    .keyboardShortcut("x", modifiers: [.option, .shift])
            }
        }
    }
}

struct TitlebarExcludedRectsKey: PreferenceKey {
    static let defaultValue: [CGRect] = []

    static func reduce(value: inout [CGRect], nextValue: () -> [CGRect]) {
        value.append(contentsOf: nextValue())
    }
}

extension View {
    func excludeFromTitlebarDoubleClick() -> some View {
        background(
            GeometryReader { proxy in
                Color.clear
                    .preference(key: TitlebarExcludedRectsKey.self, value: [proxy.frame(in: .global)])
            }
        )
    }
}

/// Restores standard double-click-to-zoom on macOS `.hiddenTitleBar` windows,
/// whose transparent titlebar suppresses AppKit's built-in double-click handler.
private struct TitlebarDoubleClickBridge: NSViewRepresentable {
    let excludedRects: [CGRect]

    func makeNSView(context: Context) -> TitlebarDoubleClickView {
        let view = TitlebarDoubleClickView()
        view.excludedRects = excludedRects
        return view
    }

    func updateNSView(_ nsView: TitlebarDoubleClickView, context: Context) {
        nsView.excludedRects = excludedRects
    }

    static func dismantleNSView(_ nsView: TitlebarDoubleClickView, coordinator: ()) {
        nsView.removeMonitor()
    }
}

private final class TitlebarDoubleClickView: NSView {
    var excludedRects: [CGRect] = []
    private var eventMonitor: Any?
    private var pendingDoubleClickOrigin: NSPoint?

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        removeMonitor()
        guard window != nil else { return }
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .leftMouseUp]) { [weak self] event in
            self?.handle(event)
            return event
        }
    }

    func removeMonitor() {
        if let eventMonitor {
            NSEvent.removeMonitor(eventMonitor)
            self.eventMonitor = nil
        }
        pendingDoubleClickOrigin = nil
    }

    private func handle(_ event: NSEvent) {
        guard let window, event.window === window else { return }
        if event.type == .leftMouseDown {
            pendingDoubleClickOrigin = event.clickCount == 2 ? event.locationInWindow : nil
            return
        }

        let downOrigin = pendingDoubleClickOrigin
        pendingDoubleClickOrigin = nil

        guard event.clickCount == 2,
              event.modifierFlags.intersection([.command, .control, .option, .shift]).isEmpty,
              let origin = downOrigin,
              hypot(event.locationInWindow.x - origin.x, event.locationInWindow.y - origin.y) <= 4.5,
              !window.isSheet,
              window.attachedSheet == nil,
              window.level == .normal,
              window.styleMask.contains(.resizable),
              !window.styleMask.contains(.fullScreen),
              window.standardWindowButton(.zoomButton)?.isEnabled != false else {
            return
        }

        let point = event.locationInWindow
        let contentTop = window.contentLayoutRect.maxY
        guard window.frame.height - contentTop > 0,
              point.y >= contentTop,
              point.y <= window.frame.height,
              point.x >= 0,
              point.x <= window.frame.width,
              !isInTrafficLights(point, in: window) else {
            return
        }

        let topLeftPoint = CGPoint(x: point.x, y: window.frame.height - point.y)
        guard !excludedRects.contains(where: { $0.insetBy(dx: -4, dy: -4).contains(topLeftPoint) }) else {
            return
        }

        // Defer zoom until AppKit finishes dispatching mouseUp so frame changes do not interrupt tracking.
        DispatchQueue.main.async { [weak window] in
            window?.performZoom(nil)
        }
    }

    private func isInTrafficLights(_ point: NSPoint, in window: NSWindow) -> Bool {
        let unionRect = [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton]
            .compactMap { window.standardWindowButton($0) }
            .map { $0.convert($0.bounds, to: nil) }
            .reduce(CGRect.null) { $0.union($1) }
        return !unionRect.isNull && unionRect.insetBy(dx: -6, dy: -6).contains(point)
    }
}
