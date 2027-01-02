import SwiftUI
import AtlasCore

struct ContentView: View {
    private enum FloatingPanelID { case top, bottom, inspector }
    private static let hudCoordinateSpace = "atlasHUDCanvas"

    @Environment(\.uiFontScale) private var fontScale
    let vm: AtlasViewModel
    @State private var containerSize: CGSize = .zero
    @State private var bottomDockSize: CGSize = .zero
    @State private var stackedHUDSize: CGSize = .zero
    @State private var panelOrder: [FloatingPanelID] = [.bottom, .top, .inspector]

    private func bringToFront(_ panel: FloatingPanelID) {
        guard panelOrder.last != panel else { return }
        panelOrder.removeAll { $0 == panel }
        panelOrder.append(panel)
    }

    private func zIndex(for panel: FloatingPanelID) -> Double {
        Double(panelOrder.firstIndex(of: panel) ?? 0)
    }

    private var bottomHUDInset: CGFloat {
        max(66, 16 + bottomDockSize.height + 10)
    }

    private var hasActiveBottomHUD: Bool {
        if case .measure = vm.mode { return true }
        if vm.isEarthEclipseActive { return true }
        return vm.isSolarSystemView && (vm.overlays.marsLaunchWindow || vm.isSolarEventActive || vm.isSizeLineupActive)
    }

    private var bottomDockSideSpace: CGFloat {
        guard containerSize.width > 0, bottomDockSize.width > 0 else { return 400 }
        return (containerSize.width - bottomDockSize.width) / 2 - 18
    }

    private var hoverPillBottomPadding: CGFloat {
        if bottomDockSideSpace >= 240 { return 16 }
        let stackedExtra: CGFloat = (hasActiveBottomHUD && stackedHUDSize.height > 0) ? (stackedHUDSize.height + 10) : 0
        return bottomHUDInset + stackedExtra
    }

    private var hoverPillMaxWidth: CGFloat? {
        guard bottomDockSideSpace >= 240 else { return nil }
        return max(180, bottomDockSideSpace - 10)
    }

    private var inspectorBottomInset: CGFloat {
        max(68, 16 + bottomDockSize.height + 14)
    }

    var body: some View {
        ZStack {
            GlobeCanvasContainer(vm: vm)
                .ignoresSafeArea()

            ProjectedMarkersOverlay(vm: vm)
                .ignoresSafeArea()

            // Left Quiz HUD when playing Quiz Mode
            if case .quiz = vm.mode {
                HStack {
                    VStack {
                        QuizOverlayView(vm: vm)
                            .padding(.leading, 20)
                            .padding(.top, 76)
                        Spacer()
                    }
                    Spacer()
                }
                .transition(.move(edge: .leading).combined(with: .opacity))
            }

            // Contextual Bottom Simulation / Measure HUD (dynamically clears the floating bottom dock)
            if hasActiveBottomHUD {
                VStack {
                    Spacer()
                    Group {
                        if case .measure(let tool) = vm.mode {
                            MeasureOverlayView(vm: vm, tool: tool)
                        } else if vm.isSolarSystemView && vm.overlays.marsLaunchWindow {
                            MarsLaunchWindowHUD(vm: vm)
                        } else if vm.isEarthEclipseActive || (vm.isSolarSystemView && vm.isSolarEventActive) {
                            SolarEventHUD(vm: vm)
                        } else if vm.isSolarSystemView && vm.isSizeLineupActive {
                            SizeLineupHUD(vm: vm)
                        }
                    }
                    .onGeometryChange(for: CGSize.self) { $0.size } action: { stackedHUDSize = $0 }
                    .padding(.bottom, bottomHUDInset)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            // First-Discovery Easter Egg Unlock Toast
            if let toast = vm.unlockToast {
                VStack {
                    HStack(spacing: 10) {
                        Image(systemName: toast.icon)
                            .scaledFont(size: 16, weight: .semibold)
                            .foregroundStyle(.cyan)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(toast.title)
                                .scaledFont(size: 13, weight: .semibold, design: .rounded)
                            Text(toast.subtitle)
                                .scaledFont(size: 10.5)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .atlasGlassCapsule()
                    .foregroundStyle(.white)
                    .padding(.top, 64)
                    Spacer()
                }
                .transition(.move(edge: .top).combined(with: .opacity))
                .allowsHitTesting(false)
            }

            // Contextual Hover / Weather Status Pill (bottom-left, lifting cleanly above the dock when narrow)
            VStack {
                Spacer()
                HStack {
                    HoverStatusPill(vm: vm, maxWidth: hoverPillMaxWidth)
                    Spacer()
                }
                .padding(.leading, 18)
                .padding(.bottom, hoverPillBottomPadding)
            }

            // Draggable Floating HUD (isolated ZStack keeps their zIndex below modal overlays)
            ZStack {
                // Subtle left / right planet cycling buttons aligned with the top bar in Explore mode
                if !vm.isSolarSystemView && !vm.showSearch && !vm.showSpaceX, case .explore = vm.mode {
                    VStack {
                        HStack {
                            PlanetCycleButton(direction: .previous, targetBody: vm.adjacentBody(delta: -1)) {
                                vm.stepBody(delta: -1)
                            }
                            .padding(.leading, 16)
                            Spacer()
                            PlanetCycleButton(direction: .next, targetBody: vm.adjacentBody(delta: 1)) {
                                vm.stepBody(delta: 1)
                            }
                            .padding(.trailing, 16)
                        }
                        .padding(.top, 17)
                        Spacer()
                    }
                    .transition(.opacity)
                }

                DraggableFloatingToolbar(
                    anchor: .top(inset: 14),
                    containerSize: containerSize,
                    coordinateSpace: Self.hudCoordinateSpace,
                    trailingPadding: 12,
                    verticalPadding: 7,
                    onBringToFront: { bringToFront(.top) }
                ) {
                    TopFloatingCapsule(vm: vm)
                        .excludeFromTitlebarDoubleClick()
                }
                .zIndex(zIndex(for: .top))

                DraggableFloatingToolbar(
                    anchor: .bottom(inset: 16),
                    containerSize: containerSize,
                    coordinateSpace: Self.hudCoordinateSpace,
                    trailingPadding: 10,
                    verticalPadding: 6,
                    onBringToFront: { bringToFront(.bottom) },
                    onSizeChange: { bottomDockSize = $0 }
                ) {
                    BottomLayerDock(vm: vm)
                }
                .zIndex(zIndex(for: .bottom))

                // Right Floating Inspector Card (Country / Body / Wonder / NASA Mission / Constellation)
                if let selection = vm.selection, !vm.showSpaceX {
                    InspectorCardView(
                        vm: vm,
                        target: selection,
                        containerSize: containerSize,
                        bottomInset: inspectorBottomInset,
                        coordinateSpace: Self.hudCoordinateSpace,
                        onBringToFront: { bringToFront(.inspector) }
                    )
                    .onAppear { bringToFront(.inspector) }
                    .zIndex(zIndex(for: .inspector))
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }

            // Quick Search Overlay (⌘K) — zIndex(60) keeps it above Lightbox (40) & SpaceX (50)
            if vm.showSearch {
                Color.black.opacity(0.32)
                    .ignoresSafeArea()
                    .onTapGesture { vm.showSearch = false }
                    .zIndex(59)
                SearchSheetView(vm: vm)
                    .zIndex(60)
                    .transition(.scale(scale: 0.96).combined(with: .opacity))
            }

            // Enlarged Landmark Photo Lightbox
            if let lightboxLandmark = vm.lightboxLandmark, !vm.showSpaceX {
                LandmarkLightboxView(vm: vm, landmark: lightboxLandmark)
                    .zIndex(40)
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
            }

            // SpaceX Full-Window Flight Webcast & Interactive 3D Rocket Studio (⌥⇧X)
            if vm.showSpaceX {
                SpaceXProfileView(vm: vm)
                    .ignoresSafeArea()
                    .transition(.opacity)
                    .zIndex(50)
            }
        }
        .coordinateSpace(name: Self.hudCoordinateSpace)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { containerSize = $0 }
        .animation(.spring(response: 0.32, dampingFraction: 0.86), value: vm.selection != nil)
        .animation(.spring(response: 0.28, dampingFraction: 0.88), value: vm.showSearch)
        .animation(.spring(response: 0.24, dampingFraction: 0.88), value: vm.lightboxLandmark != nil)
        .animation(.spring(response: 0.30, dampingFraction: 0.86), value: vm.showSpaceX)
        .animation(.spring(response: 0.30, dampingFraction: 0.86), value: vm.unlockToast)
        .animation(.spring(response: 0.28, dampingFraction: 0.86), value: vm.overlays.marsLaunchWindow)
        .animation(.spring(response: 0.28, dampingFraction: 0.86), value: vm.isSolarEventActive)
        .animation(.spring(response: 0.28, dampingFraction: 0.86), value: vm.isSizeLineupActive)
        .animation(.spring(response: 0.28, dampingFraction: 0.86), value: vm.mode)
        .animation(.spring(response: 0.28, dampingFraction: 0.86), value: vm.isSolarSystemView)
        .onChange(of: fontScale, initial: true) { _, newScale in
            vm.renderer.uiFontScale = Float(newScale)
        }
        .onChange(of: hasActiveBottomHUD) { _, active in
            if !active { stackedHUDSize = .zero }
        }
        .frame(minWidth: 1024, minHeight: 680)
        .background(Color(red: 0.014, green: 0.019, blue: 0.038))
        .onKeyPress(.escape) {
            vm.dismissOverlays()
            return .handled
        }
    }
}

/// Isolates `canvasToolTip` observation so pin/microstate hovers don't invalidate root `ContentView`.
private struct GlobeCanvasContainer: View {
    let vm: AtlasViewModel

    var body: some View {
        GlobeCanvasView(
            renderer: vm.renderer,
            isPaused: vm.showSpaceX,
            toolTip: vm.canvasToolTip,
            onCancel: { vm.dismissOverlays() },
            onHover: { pt, size in vm.handleHover(at: pt, viewSize: size) },
            onClick: { pt, size, clicks in vm.handleClick(at: pt, viewSize: size, clickCount: clicks) }
        )
    }
}
