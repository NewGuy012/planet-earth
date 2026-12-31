import SwiftUI
import AtlasCore

struct ContentView: View {
    @Bindable var vm: AtlasViewModel

    var body: some View {
        ZStack {
            // Full-bleed edge-to-edge Metal space & globe canvas
            GlobeCanvasView(
                renderer: vm.renderer,
                onHover: { pt, size in vm.handleHover(at: pt, viewSize: size) },
                onClick: { pt, size, clicks in vm.handleClick(at: pt, viewSize: size, clickCount: clicks) }
            )
            .ignoresSafeArea()

            // Projected interactive pins (microstates, Wonders, orbiting moons, JWST/ISS/Voyager, SpaceX pads)
            ProjectedMarkersOverlay(vm: vm)
                .ignoresSafeArea()

            // Top Center Floating Capsule
            VStack {
                TopFloatingCapsule(vm: vm)
                    .padding(.top, 14)
                Spacer()
            }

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

            // Right Floating Inspector Card (Country / Body / Wonder / NASA Mission / Constellation)
            if let selection = vm.selection, !vm.showSpaceX {
                HStack {
                    Spacer()
                    VStack {
                        InspectorCardView(vm: vm, target: selection)
                            .padding(.trailing, 20)
                            .padding(.top, 72)
                        Spacer()
                    }
                }
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }

            // Bottom HUD Bar: Contextual Hover/Weather Pill (Left) + Adaptive Layer Dock (Right)
            VStack {
                Spacer()
                if case .measure(let tool) = vm.mode {
                    MeasureOverlayView(vm: vm, tool: tool)
                        .padding(.bottom, 10)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                HStack(alignment: .bottom) {
                    HoverStatusPill(vm: vm)
                    Spacer()
                    BottomLayerDock(vm: vm)
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 16)
            }

            // Quick Search Overlay (⌘K)
            if vm.showSearch {
                Color.black.opacity(0.32)
                    .ignoresSafeArea()
                    .onTapGesture { vm.showSearch = false }
                SearchSheetView(vm: vm)
                    .transition(.scale(scale: 0.96).combined(with: .opacity))
            }

            // SpaceX Monochrome Flight Profile & Interactive Rocket Fleet Easter Egg (⌥⇧X)
            if vm.showSpaceX {
                Color.black.opacity(0.45)
                    .ignoresSafeArea()
                    .onTapGesture { vm.showSpaceX = false }
                SpaceXProfileView(vm: vm)
                    .transition(.scale(scale: 0.95).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.86), value: vm.selection != nil)
        .animation(.spring(response: 0.28, dampingFraction: 0.88), value: vm.showSearch)
        .animation(.spring(response: 0.30, dampingFraction: 0.86), value: vm.showSpaceX)
        .frame(minWidth: 1024, minHeight: 680)
        .background(Color(red: 0.014, green: 0.019, blue: 0.038))
        .onKeyPress(.escape) {
            vm.dismissOverlays()
            return .handled
        }
    }
}
