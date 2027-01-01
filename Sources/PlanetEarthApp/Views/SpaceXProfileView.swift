import SwiftUI
import AtlasCore

/// Full-window SpaceX theater experience:
/// 1) Live 3D HDR launch webcast with authentic dual-stage telemetry, engine dot matrices & curved timeline arc
/// 2) Decluttered full-bleed 3D Rocket Fleet Studio with collapsible floating glass inspector & hairline specs
struct SpaceXProfileView: View {
    @Bindable var vm: AtlasViewModel

    @State private var flightController = FlightViewportController(vehicle: .starship)

    // Rocket Fleet Studio state (clean silhouette by default; hover or toggle callouts)
    @State private var selectedPartID: String?
    @State private var isolatedPartID: String?
    @State private var explodeAmount: Double = 0.0
    @State private var scaleCompareMode: Bool = false
    @State private var showAssembledLabels: Bool = false
    @State private var showInspector: Bool = true
    @State private var inspectorTab: ComponentInspectorTab = .overview
    @State private var viewportController = RocketViewportController()

    private enum ComponentInspectorTab: String, CaseIterable {
        case overview = "Overview"
        case inFlight = "In flight"
    }

    var body: some View {
        ZStack {
            if vm.spaceXTab == .flightProfile {
                flightCinemaStage
            } else {
                rocketFleetStage
            }

            // Single Unified Floating Top Bar (clears macOS hidden-titlebar traffic lights)
            VStack {
                unifiedTopBar
                Spacer()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 0.016, green: 0.019, blue: 0.026))
        .foregroundStyle(.white)
        .onAppear {
            if selectedPartID == nil {
                selectedPartID = vm.activeSpaceXRocket.hotspots.first?.id
            }
            flightController.currentState = SpaceXFlightSimulator.evaluate(vehicle: vm.activeSpaceXFlightVehicle, progress: 0.0)
            flightController.scrub(to: 0.0)
            flightController.setPlaying(vm.spaceXTab == .flightProfile)
        }
        .onDisappear {
            flightController.stop()
        }
        .onChange(of: vm.spaceXTab) { _, newTab in
            flightController.setPlaying(newTab == .flightProfile)
        }
        .onChange(of: vm.activeSpaceXRocket.id) { _, _ in
            isolatedPartID = nil
            selectedPartID = vm.activeSpaceXRocket.hotspots.first?.id
        }
        .onChange(of: vm.activeSpaceXFlightVehicle) { _, newVehicle in
            flightController.currentState = SpaceXFlightSimulator.evaluate(vehicle: newVehicle, progress: 0.0)
            flightController.scrub(to: 0.0)
            flightController.hasManualCameraOverride = false
            flightController.setPlaying(vm.spaceXTab == .flightProfile)
        }
        .onKeyPress(.space) {
            if vm.spaceXTab == .flightProfile {
                flightController.togglePlayPause()
                return .handled
            }
            return .ignored
        }
        .onKeyPress(.leftArrow) {
            if vm.spaceXTab == .rocketFleet {
                if scaleCompareMode {
                    vm.cycleSpaceXRocket(delta: -1)
                } else {
                    stepSelectedComponent(delta: -1)
                }
                return .handled
            }
            return .ignored
        }
        .onKeyPress(.rightArrow) {
            if vm.spaceXTab == .rocketFleet {
                if scaleCompareMode {
                    vm.cycleSpaceXRocket(delta: 1)
                } else {
                    stepSelectedComponent(delta: 1)
                }
                return .handled
            }
            return .ignored
        }
        .onKeyPress(.escape) {
            if vm.spaceXTab == .rocketFleet {
                if isolatedPartID != nil {
                    isolatedPartID = nil
                    return .handled
                }
                if viewportController.isFocusedOnPart {
                    viewportController.clearFocus()
                    return .handled
                }
            }
            vm.showSpaceX = false
            return .handled
        }
    }

    // MARK: - Unified Floating Top Bar

    private var unifiedTopBar: some View {
        let isFlight = vm.spaceXTab == .flightProfile
        let title = isFlight
            ? vm.activeSpaceXFlightVehicle.displayTitle
            : (scaleCompareMode ? "SpaceX Fleet · Scale" : vm.activeSpaceXRocket.name)

        return ZStack {
            // Center Vehicle Selector Pill
            Group {
                if isFlight {
                    flightVehicleSelector
                } else {
                    fleetVehicleSelector
                }
            }
            .padding(3)
            .atlasGlassCapsule()
            .excludeFromTitlebarDoubleClick()

            // Left Brand/Title & Right Mode Switch + Close
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 5) {
                        if isFlight {
                            Circle()
                                .fill(flightController.isPlaying ? Color(red: 0.94, green: 0.28, blue: 0.24) : Color.white.opacity(0.35))
                                .frame(width: 5, height: 5)
                        }
                        Text("SPACEX")
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .tracking(1.6)
                            .foregroundStyle(.white.opacity(0.54))
                    }
                    Text(title)
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.96))
                        .lineLimit(1)
                }
                .excludeFromTitlebarDoubleClick()

                Spacer(minLength: 16)

                HStack(spacing: 8) {
                    // Flight | Fleet toggle
                    HStack(spacing: 2) {
                        modePillButton("Flight", tab: .flightProfile)
                        modePillButton("Fleet", tab: .rocketFleet)
                    }
                    .padding(3)
                    .atlasGlassCapsule()

                    Button {
                        vm.showSpaceX = false
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.80))
                            .frame(width: 28, height: 28)
                            .atlasGlassCapsule()
                    }
                    .buttonStyle(.plain)
                    .help("Close (Esc)")
                }
                .excludeFromTitlebarDoubleClick()
            }
        }
        .padding(.leading, 84)
        .padding(.trailing, 18)
        .padding(.top, 12)
    }

    private func modePillButton(_ label: String, tab: AtlasViewModel.SpaceXPanelTab) -> some View {
        let active = vm.spaceXTab == tab
        return Button {
            withAnimation(.easeOut(duration: 0.18)) {
                vm.spaceXTab = tab
            }
        } label: {
            Text(label)
                .font(.system(size: 11, weight: active ? .semibold : .medium))
                .foregroundStyle(active ? .black : .white.opacity(0.76))
                .padding(.horizontal, 12)
                .padding(.vertical, 4.5)
                .background(active ? Color.white : Color.clear, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private var flightVehicleSelector: some View {
        HStack(spacing: 2) {
            ForEach(SpaceXFlightVehicle.allCases) { v in
                let active = (vm.activeSpaceXFlightVehicle == v)
                Button {
                    withAnimation(.easeOut(duration: 0.16)) {
                        vm.selectSpaceXFlightVehicle(v)
                    }
                } label: {
                    Text(v.shortLabel)
                        .font(.system(size: 10.5, weight: active ? .semibold : .medium))
                        .foregroundStyle(active ? .white : .white.opacity(0.64))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .background(active ? Color.white.opacity(0.18) : Color.clear, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var fleetVehicleSelector: some View {
        HStack(spacing: 2) {
            ForEach(SpaceXCatalog.rockets) { r in
                let active = (!scaleCompareMode && r.id == vm.activeSpaceXRocket.id)
                let label = r.id == .starshipMars ? "Mars" : r.shortName
                Button {
                    vm.activeSpaceXRocket = r
                    scaleCompareMode = false
                    isolatedPartID = nil
                } label: {
                    Text(label)
                        .font(.system(size: 10.5, weight: active ? .semibold : .medium))
                        .foregroundStyle(active ? .white : .white.opacity(0.64))
                        .padding(.horizontal, 9.5)
                        .padding(.vertical, 5)
                        .background(active ? Color.white.opacity(0.18) : Color.clear, in: Capsule())
                }
                .buttonStyle(.plain)
            }

            Divider()
                .frame(height: 14)
                .overlay(.white.opacity(0.18))
                .padding(.horizontal, 3)

            Button {
                withAnimation(.easeOut(duration: 0.18)) {
                    scaleCompareMode.toggle()
                    isolatedPartID = nil
                }
            } label: {
                Label("Scale", systemImage: "ruler")
                    .font(.system(size: 10.5, weight: scaleCompareMode ? .semibold : .medium))
                    .foregroundStyle(scaleCompareMode ? .black : .white.opacity(0.76))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(scaleCompareMode ? Color.white : Color.clear, in: Capsule())
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Mode 1: Full-Window Live 3D Launch Webcast Stage

    private var flightCinemaStage: some View {
        let vehicle = vm.activeSpaceXFlightVehicle
        return ZStack {
            // Pure altitude-reactive sky & starfield (60 Hz isolated)
            SpaceXFlightBackdropContainer(vehicle: vehicle, controller: flightController)

            // HDR SceneKit 3D Launch Viewport
            SpaceXFlight3DView(
                vehicle: vehicle,
                repository: vm.repository,
                controller: flightController
            )

            // Authentic SpaceX Webcast Floating HUD
            SpaceXWebcastOverlayView(vehicle: vehicle, controller: flightController)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Mode 2: Full-Bleed Decluttered Rocket Fleet Studio

    private var rocketFleetStage: some View {
        let rocket = vm.activeSpaceXRocket
        let activePart = rocket.hotspots.first { $0.id == selectedPartID } ?? rocket.hotspots.first
        let inspectorVisible = showInspector && !scaleCompareMode

        return ZStack {
            // Full-bleed calibrated dark graphite cyclorama
            RadialGradient(
                colors: [
                    Color(red: 0.165, green: 0.185, blue: 0.228),
                    Color(red: 0.072, green: 0.082, blue: 0.108),
                    Color(red: 0.028, green: 0.032, blue: 0.044)
                ],
                center: inspectorVisible ? UnitPoint(x: 0.39, y: 0.50) : .center,
                startRadius: 40,
                endRadius: 680
            )
            .ignoresSafeArea()

            // Live 3D PBR Rocket Studio
            SpaceXRocket3DView(
                rocket: rocket,
                scaleCompareMode: scaleCompareMode,
                explodeAmount: explodeAmount,
                selectedPartID: activePart?.id,
                isolatedPartID: isolatedPartID,
                showAssembledLabels: showAssembledLabels,
                inspectorOpen: inspectorVisible,
                controller: viewportController,
                onSelectPart: { pid in
                    withAnimation(.easeOut(duration: 0.18)) {
                        selectedPartID = pid
                    }
                },
                onToggleIsolate: { pid in
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                        isolatedPartID = (isolatedPartID == pid) ? nil : pid
                    }
                },
                onClearIsolation: {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                        isolatedPartID = nil
                    }
                },
                onSelectFleetRocket: { rid in
                    vm.activeSpaceXRocket = SpaceXCatalog.rocket(id: rid)
                    scaleCompareMode = false
                    isolatedPartID = nil
                }
            )

            // Minimal hairline leader callouts (only active on hover, explode, scale lineup, or Callouts toggle)
            if !scaleCompareMode {
                Canvas { ctx, size in
                    for lbl in viewportController.projectedLabels where lbl.isAssembledCallout {
                        guard let anchor = lbl.anchorPoint else { continue }
                        let isSel = (lbl.id == activePart?.id)
                        let edgeX = lbl.point.x + (lbl.side < 0 ? 54 : -54)
                        let clampedEnd = CGPoint(
                            x: max(20, min(size.width - 20, edgeX)),
                            y: max(68, min(size.height - 84, lbl.point.y))
                        )
                        let elbowX = lbl.side < 0
                            ? max(anchor.x - 16, clampedEnd.x + 12)
                            : min(anchor.x + 16, clampedEnd.x - 12)
                        let lineColor = Color.white.opacity(isSel ? 0.72 : 0.30)
                        let path = Path { p in
                            p.move(to: anchor)
                            p.addLine(to: CGPoint(x: elbowX, y: clampedEnd.y))
                            p.addLine(to: clampedEnd)
                        }
                        ctx.stroke(path, with: .color(lineColor), lineWidth: isSel ? 1.0 : 0.7)
                        ctx.fill(
                            Path(ellipseIn: CGRect(x: anchor.x - 2.2, y: anchor.y - 2.2, width: 4.4, height: 4.4)),
                            with: .color(.white.opacity(isSel ? 0.95 : 0.65))
                        )
                    }
                }
                .allowsHitTesting(false)
            }

            // Projected minimal floating labels
            GeometryReader { geo in
                ForEach(viewportController.projectedLabels) { lbl in
                    let isSel = !scaleCompareMode && (lbl.id == activePart?.id)
                    Button {
                        if scaleCompareMode, let rid = SpaceXRocketID(rawValue: lbl.id) {
                            vm.activeSpaceXRocket = SpaceXCatalog.rocket(id: rid)
                            scaleCompareMode = false
                        } else {
                            withAnimation(.easeOut(duration: 0.16)) {
                                selectedPartID = lbl.id
                            }
                        }
                    } label: {
                        VStack(spacing: 1) {
                            Text(lbl.text)
                                .font(.system(size: lbl.isAssembledCallout ? 10 : 10.5, weight: isSel ? .semibold : .medium, design: .rounded))
                                .foregroundStyle(.white.opacity(isSel ? 0.98 : 0.80))
                                .lineLimit(1)
                            if let sub = lbl.subtext {
                                Text(sub)
                                    .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.50))
                            }
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3.5)
                        .background(Color.black.opacity(isSel ? 0.65 : 0.44), in: Capsule())
                        .overlay(Capsule().strokeBorder(.white.opacity(isSel ? 0.45 : 0.14), lineWidth: 0.6))
                    }
                    .buttonStyle(.plain)
                    .position(
                        x: max(70, min(geo.size.width - 70, lbl.point.x)),
                        y: max(68, min(geo.size.height - 84, lbl.point.y))
                    )
                }
            }

            // Isolation status pill (only shown when actually isolating a component)
            if let isoID = isolatedPartID, let isoPart = rocket.hotspots.first(where: { $0.id == isoID }) {
                VStack {
                    HStack(spacing: 8) {
                        Text(isoPart.label.uppercased())
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .tracking(1.0)
                        Button {
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                                isolatedPartID = nil
                            }
                        } label: {
                            Text("Show all")
                                .font(.system(size: 10, weight: .semibold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2.5)
                                .background(.white.opacity(0.18), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5.5)
                    .atlasGlassCapsule()
                    .padding(.top, 60)
                    Spacer()
                }
            }

            // Airy Floating Right Glass Inspector (collapsible)
            if !scaleCompareMode {
                HStack {
                    Spacer()
                    if showInspector {
                        fleetInspectorCard(rocket: rocket, activePart: activePart)
                            .frame(width: 292)
                            .transition(.move(edge: .trailing).combined(with: .opacity))
                    } else {
                        Button {
                            withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
                                showInspector = true
                            }
                        } label: {
                            Image(systemName: "sidebar.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.82))
                                .frame(width: 32, height: 32)
                                .atlasGlassCapsule()
                        }
                        .buttonStyle(.plain)
                        .help("Show inspector")
                    }
                }
                .padding(.trailing, 18)
                .padding(.top, 62)
                .padding(.bottom, 76)
            }

            // Streamlined Floating Bottom Studio Dock
            VStack {
                Spacer()
                studioBottomDock(activePartID: activePart?.id)
                    .padding(.bottom, 18)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func fleetInspectorCard(rocket: SpaceXRocket, activePart: SpaceXStageHotspot?) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header + collapse button
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(rocket.era.uppercased())
                        .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                        .tracking(1.0)
                        .foregroundStyle(.white.opacity(0.45))
                    Text("\(rocket.propellant) · \(rocket.reusability)")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.68))
                        .lineLimit(1)
                }
                Spacer()
                Button {
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
                        showInspector = false
                    }
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white.opacity(0.55))
                        .frame(width: 24, height: 24)
                        .background(.white.opacity(0.08), in: Circle())
                }
                .buttonStyle(.plain)
                .help("Collapse inspector")
            }

            // Hairline-separated 2×2 specs (zero boxed stat tiles)
            VStack(spacing: 10) {
                HStack(spacing: 16) {
                    hairlineStat("HEIGHT", String(format: "%.1f m", rocket.heightMeters))
                    hairlineStat(rocket.widthLabel, String(format: "%.1f m", rocket.diameterMeters))
                }
                Rectangle().fill(.white.opacity(0.10)).frame(height: 0.5)
                HStack(spacing: 16) {
                    hairlineStat("THRUST", rocket.thrustKN)
                    hairlineStat("PAYLOAD", rocket.payloadLEO)
                }
            }

            Rectangle().fill(.white.opacity(0.16)).frame(height: 0.5)

            // Selected component details
            if let part = activePart {
                let partIdx = rocket.hotspots.firstIndex(of: part) ?? 0
                let isIsolated = (isolatedPartID == part.id)

                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        Text(part.section)
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .tracking(1.1)
                            .foregroundStyle(.white.opacity(0.52))
                        Spacer()
                        Text("\(partIdx + 1)/\(rocket.hotspots.count)")
                            .font(.system(size: 9, weight: .medium, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(.white.opacity(0.42))
                        Button { stepSelectedComponent(delta: -1) } label: {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 9, weight: .bold))
                                .frame(width: 20, height: 20)
                                .background(.white.opacity(0.08), in: Circle())
                        }
                        .buttonStyle(.plain)
                        Button { stepSelectedComponent(delta: 1) } label: {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 9, weight: .bold))
                                .frame(width: 20, height: 20)
                                .background(.white.opacity(0.08), in: Circle())
                        }
                        .buttonStyle(.plain)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(part.label)
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                        Text(part.subtitle)
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.52))
                    }

                    // Minimal underline tabs
                    HStack(spacing: 16) {
                        ForEach(ComponentInspectorTab.allCases, id: \.self) { tab in
                            let sel = (inspectorTab == tab)
                            Button {
                                withAnimation(.easeOut(duration: 0.14)) {
                                    inspectorTab = tab
                                }
                            } label: {
                                VStack(spacing: 4) {
                                    Text(tab.rawValue)
                                        .font(.system(size: 11, weight: sel ? .semibold : .regular))
                                        .foregroundStyle(sel ? .white : .white.opacity(0.48))
                                    Rectangle()
                                        .fill(sel ? .white : .clear)
                                        .frame(height: 1.5)
                                }
                                .fixedSize(horizontal: true, vertical: false)
                            }
                            .buttonStyle(.plain)
                        }
                        Spacer()
                    }
                    .overlay(alignment: .bottom) {
                        Rectangle().fill(.white.opacity(0.10)).frame(height: 0.5)
                    }

                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(inspectorTab == .overview ? part.specs : part.inFlight)
                                .font(.system(size: 11.5))
                                .lineSpacing(2.6)
                                .foregroundStyle(.white.opacity(0.82))
                                .fixedSize(horizontal: false, vertical: true)

                            if !part.metrics.isEmpty {
                                Rectangle().fill(.white.opacity(0.10)).frame(height: 0.5)
                                HStack(spacing: 14) {
                                    ForEach(part.metrics, id: \.label) { m in
                                        hairlineStat(m.label.uppercased(), m.value)
                                    }
                                }
                            }
                        }
                    }

                    Spacer(minLength: 0)

                    // Understated action row
                    HStack(spacing: 8) {
                        Button {
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                                isolatedPartID = isIsolated ? nil : part.id
                            }
                        } label: {
                            Label(isIsolated ? "Show all" : "Isolate", systemImage: isIsolated ? "square.grid.2x2" : "cube")
                                .font(.system(size: 11, weight: .semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 7)
                                .background(isIsolated ? Color.white : Color.white.opacity(0.10), in: Capsule())
                                .foregroundStyle(isIsolated ? .black : .white)
                        }
                        .buttonStyle(.plain)

                        Button {
                            vm.selectSpaceXFlightVehicle(SpaceXFlightVehicle.from(rocketID: rocket.id))
                            flightController.scrub(to: 0.0)
                            flightController.isPlaying = true
                            vm.spaceXTab = .flightProfile
                        } label: {
                            HStack(spacing: 4) {
                                Text("Flight")
                                Image(systemName: "arrow.up.right")
                                    .font(.system(size: 9, weight: .bold))
                            }
                            .font(.system(size: 11, weight: .medium))
                            .padding(.horizontal, 13)
                            .padding(.vertical, 7)
                            .background(.white.opacity(0.08), in: Capsule())
                            .overlay(Capsule().strokeBorder(.white.opacity(0.16), lineWidth: 0.6))
                            .foregroundStyle(.white.opacity(0.88))
                        }
                        .buttonStyle(.plain)
                        .help("Watch live flight profile")
                    }
                }
            }
        }
        .padding(18)
        .atlasGlassCard(cornerRadius: 20)
    }

    private func studioBottomDock(activePartID: String?) -> some View {
        HStack(spacing: 10) {
            if !scaleCompareMode {
                let isExploded = explodeAmount >= 0.5
                Button {
                    withAnimation(.easeInOut(duration: 0.34)) {
                        isolatedPartID = nil
                        explodeAmount = isExploded ? 0.0 : 1.0
                    }
                } label: {
                    Text(isExploded ? "Assemble" : "Explode")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(isExploded ? .black : .white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5.5)
                        .background(isExploded ? Color.white : Color.white.opacity(0.12), in: Capsule())
                }
                .buttonStyle(.plain)

                Slider(value: Binding(
                    get: { explodeAmount },
                    set: { newVal in
                        if isolatedPartID != nil { isolatedPartID = nil }
                        explodeAmount = newVal
                    }
                ), in: 0...1)
                .tint(.white)
                .controlSize(.mini)
                .frame(width: 128)

                Text("\(Int((explodeAmount * 100).rounded()))%")
                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.55))
                    .frame(width: 30, alignment: .trailing)

                Divider()
                    .frame(height: 16)
                    .overlay(.white.opacity(0.16))
            }

            // 4 Essential Controls: Callouts, Focus, Turntable, Reset
            HStack(spacing: 4) {
                if !scaleCompareMode {
                    dockIconButton(
                        showAssembledLabels ? "tag.fill" : "tag",
                        active: showAssembledLabels,
                        help: showAssembledLabels ? "Hide callouts" : "Show callouts"
                    ) {
                        showAssembledLabels.toggle()
                    }
                    if explodeAmount < 0.08 && isolatedPartID == nil {
                        dockIconButton(
                            "scope",
                            active: viewportController.isFocusedOnPart,
                            help: viewportController.isFocusedOnPart ? "Unfocus component" : "Focus component"
                        ) {
                            if viewportController.isFocusedOnPart {
                                viewportController.clearFocus()
                            } else {
                                viewportController.focusPart(id: activePartID)
                            }
                        }
                    }
                }
                dockIconButton(
                    "arrow.trianglehead.2.clockwise.rotate.90",
                    active: viewportController.isAutoSpinning,
                    help: viewportController.isAutoSpinning ? "Stop turntable" : "Turntable spin"
                ) {
                    viewportController.toggleAutoSpin()
                }
                dockIconButton("arrow.counterclockwise", help: "Reset camera") {
                    viewportController.resetCamera()
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .atlasGlassCapsule()
    }

    private func dockIconButton(_ systemImage: String, active: Bool = false, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 11, weight: .semibold))
                .frame(width: 26, height: 26)
                .background(active ? Color.white : Color.clear, in: Circle())
                .foregroundStyle(active ? .black : .white.opacity(0.78))
        }
        .buttonStyle(.plain)
        .help(help)
    }

    private func hairlineStat(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                .tracking(0.8)
                .foregroundStyle(.white.opacity(0.42))
            Text(value)
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(.white.opacity(0.95))
                .lineLimit(1)
                .minimumScaleFactor(0.78)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func stepSelectedComponent(delta: Int) {
        let spots = vm.activeSpaceXRocket.hotspots
        guard !spots.isEmpty else { return }
        let idx = spots.firstIndex { $0.id == selectedPartID } ?? 0
        let next = spots[(idx + delta + spots.count) % spots.count]
        withAnimation(.easeOut(duration: 0.18)) {
            selectedPartID = next.id
            if isolatedPartID != nil {
                isolatedPartID = next.id
            }
        }
    }
}

// MARK: - 60 Hz Isolated Sky Backdrop

private struct SpaceXFlightBackdropContainer: View {
    let vehicle: SpaceXFlightVehicle
    let controller: FlightViewportController

    var body: some View {
        SpaceXFlightBackdropView(vehicle: vehicle, state: controller.currentState)
    }
}

// MARK: - Authentic SpaceX Real-Launch Webcast Overlay HUD

private struct SpaceXWebcastOverlayView: View {
    let vehicle: SpaceXFlightVehicle
    let controller: FlightViewportController

    var body: some View {
        let state = controller.currentState
        VStack(spacing: 0) {
            // Subtle top-right camera switcher below unified top bar
            HStack {
                Spacer()
                HStack(spacing: 6) {
                    if controller.hasManualCameraOverride {
                        Button {
                            controller.resetCameraOverride()
                        } label: {
                            Label("Re-lock", systemImage: "viewfinder")
                                .font(.system(size: 10, weight: .semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4.5)
                                .atlasGlassCapsule()
                        }
                        .buttonStyle(.plain)
                        .transition(.opacity)
                    }

                    HStack(spacing: 2) {
                        ForEach(SpaceXCameraMode.allCases) { mode in
                            let active = (controller.cameraMode == mode && !controller.hasManualCameraOverride)
                            Button {
                                controller.setCameraMode(mode)
                            } label: {
                                Text(mode.rawValue)
                                    .font(.system(size: 10, weight: active ? .semibold : .medium))
                                    .foregroundStyle(active ? .white : .white.opacity(0.60))
                                    .padding(.horizontal, 9.5)
                                    .padding(.vertical, 4.5)
                                    .background(active ? Color.white.opacity(0.18) : Color.clear, in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(3)
                    .atlasGlassCapsule()
                }
            }
            .padding(.trailing, 18)
            .padding(.top, 56)

            Spacer()

            // Frameless bottom SpaceX broadcast telemetry vignette
            bottomTelemetryBand(state: state)
        }
    }

    private func bottomTelemetryBand(state: SpaceXFlightState) -> some View {
        let tSec = state.missionSeconds
        let clockStr = String(format: "T+%02d:%02d:%02d", tSec / 3600, (tSec / 60) % 60, tSec % 60)
        let activeIdx = vehicle.milestones.firstIndex { $0.id == state.activeMilestoneID } ?? 0
        let nextMilestone = (activeIdx + 1 < vehicle.milestones.count) ? vehicle.milestones[activeIdx + 1] : nil

        return HStack(alignment: .bottom, spacing: 24) {
            // Left Pod: Stage 1 / Booster (or Mars Starship primary)
            SpaceXStageTelemetryPod(
                title: vehicle.stage1Label,
                speedKmh: state.velocityKmh,
                altitudeKm: state.altitudeKm,
                fuelLabel: vehicle.fuelLabel,
                loxFraction: state.stage1LoxFraction,
                fuelFraction: state.stage1FuelFraction,
                clusterKind: stage1ClusterKind,
                activeEngines: state.stage1ActiveEngines,
                alignment: .leading
            )
            .frame(minWidth: 260, maxWidth: 320, alignment: .leading)

            // Center Pod: Tabular Mission Elapsed Clock & Curved Milestone Arc Scrubber
            VStack(spacing: 4) {
                Text(clockStr)
                    .font(.system(size: 28, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .tracking(1.2)
                    .foregroundStyle(.white)

                Text(vehicle.siteLabel)
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .tracking(1.5)
                    .foregroundStyle(.white.opacity(0.45))

                SpaceXCurvedTimelineArc(
                    milestones: vehicle.milestones,
                    progress: controller.progress,
                    activeMilestoneLabel: state.phaseTitle,
                    nextMilestoneLabel: nextMilestone?.tickLabel,
                    onScrub: { controller.scrub(to: $0) }
                )
                .frame(height: 50)

                // Minimal playback controls beneath arc
                HStack(spacing: 10) {
                    Button {
                        controller.togglePlayPause()
                    } label: {
                        Image(systemName: controller.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.white.opacity(0.90))
                            .frame(width: 24, height: 24)
                            .background(.white.opacity(0.12), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .help(controller.isPlaying ? "Pause (Space)" : "Play (Space)")

                    HStack(spacing: 4) {
                        ForEach([0.5, 1.0, 2.0], id: \.self) { spd in
                            let sel = abs(controller.playbackSpeed - spd) < 0.01
                            Button {
                                controller.playbackSpeed = spd
                            } label: {
                                Text(spd == 0.5 ? "0.5×" : (spd == 1.0 ? "1×" : "2×"))
                                    .font(.system(size: 9.5, weight: sel ? .bold : .medium, design: .monospaced))
                                    .foregroundStyle(sel ? .white : .white.opacity(0.46))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2.5)
                                    .background(sel ? Color.white.opacity(0.16) : Color.clear, in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Button {
                        controller.autoRepeat.toggle()
                    } label: {
                        Image(systemName: "repeat")
                            .font(.system(size: 10, weight: controller.autoRepeat ? .bold : .medium))
                            .foregroundStyle(controller.autoRepeat ? .white : .white.opacity(0.42))
                            .frame(width: 24, height: 24)
                            .background(controller.autoRepeat ? Color.white.opacity(0.16) : Color.white.opacity(0.06), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .help(controller.autoRepeat ? "Auto-repeat enabled" : "Auto-repeat disabled")
                }
            }
            .frame(maxWidth: .infinity)

            // Right Pod: Stage 2 / Upper Stage (Earth) OR Attitude & TPS Silhouette (Mars)
            Group {
                if state.hasUpperStageTelemetry {
                    SpaceXStageTelemetryPod(
                        title: vehicle.stage2Label,
                        speedKmh: state.upperVelocityKmh,
                        altitudeKm: state.upperAltitudeKm,
                        fuelLabel: vehicle.fuelLabel,
                        loxFraction: state.upperLoxFraction,
                        fuelFraction: state.upperFuelFraction,
                        clusterKind: stage2ClusterKind,
                        activeEngines: state.upperActiveEngines,
                        alignment: .trailing
                    )
                } else {
                    SpaceXMarsAttitudePod(
                        pitchDeg: state.vehiclePitchDeg,
                        fwdFlapDeflect: state.fwdFlapDeflect,
                        aftFlapDeflect: state.aftFlapDeflect,
                        tpsTempC: state.tpsTemperatureC,
                        gLoad: state.gLoad
                    )
                }
            }
            .frame(minWidth: 260, maxWidth: 320, alignment: .trailing)
        }
        .padding(.horizontal, 28)
        .padding(.top, 52)
        .padding(.bottom, 18)
        .background(
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.0),
                    .init(color: Color.black.opacity(0.48), location: 0.36),
                    .init(color: Color.black.opacity(0.84), location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }

    private var stage1ClusterKind: SpaceXEngineClusterCanvas.Kind {
        switch vehicle {
        case .starship: .superHeavy33
        case .falcon9: .falcon9Octaweb
        case .falconHeavy: .falconHeavyTwin9
        case .starshipMars: .starshipShip6
        }
    }

    private var stage2ClusterKind: SpaceXEngineClusterCanvas.Kind {
        switch vehicle {
        case .starship: .starshipShip6
        case .falcon9, .falconHeavy: .mvac1
        case .starshipMars: .starshipShip6
        }
    }
}

// MARK: - Webcast Stage Telemetry Pod (Left Booster / Right Upper Stage)

private struct SpaceXStageTelemetryPod: View {
    let title: String
    let speedKmh: Double
    let altitudeKm: Double
    let fuelLabel: String
    let loxFraction: Double
    let fuelFraction: Double
    let clusterKind: SpaceXEngineClusterCanvas.Kind
    let activeEngines: Int
    let alignment: HorizontalAlignment

    var body: some View {
        let speedText = Int(speedKmh.rounded()).formatted()
        let altText = altitudeKm >= 100
            ? String(format: "%.0f", altitudeKm)
            : String(format: "%.1f", altitudeKm)

        VStack(alignment: alignment, spacing: 8) {
            HStack(spacing: 14) {
                if alignment == .trailing {
                    SpaceXEngineClusterCanvas(kind: clusterKind, activeCount: activeEngines)
                        .frame(width: clusterWidth, height: 64)
                }

                VStack(alignment: alignment, spacing: 6) {
                    Text(title)
                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                        .tracking(1.6)
                        .foregroundStyle(.white.opacity(0.50))

                    HStack(alignment: .lastTextBaseline, spacing: 14) {
                        metricColumn(label: "SPEED", value: speedText, unit: "KM/H")
                        metricColumn(label: "ALTITUDE", value: altText, unit: "KM")
                    }
                }

                if alignment == .leading {
                    SpaceXEngineClusterCanvas(kind: clusterKind, activeCount: activeEngines)
                        .frame(width: clusterWidth, height: 64)
                }
            }

            // Hairline propellant gauges (LOX + CH₄ / RP-1)
            VStack(spacing: 4) {
                propellantBar(label: "LOX", fraction: loxFraction)
                propellantBar(label: fuelLabel, fraction: fuelFraction)
            }
            .frame(maxWidth: 236)
        }
    }

    private var clusterWidth: CGFloat {
        clusterKind == .falconHeavyTwin9 ? 94 : 64
    }

    private func metricColumn(label: String, value: String, unit: String) -> some View {
        VStack(alignment: alignment, spacing: 0) {
            Text(label)
                .font(.system(size: 7.5, weight: .bold, design: .monospaced))
                .tracking(1.0)
                .foregroundStyle(.white.opacity(0.42))
            HStack(alignment: .lastTextBaseline, spacing: 3) {
                Text(value)
                    .font(.system(size: 19, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                Text(unit)
                    .font(.system(size: 7.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.42))
            }
        }
    }

    private func propellantBar(label: String, fraction: Double) -> some View {
        let clamped = max(0, min(1, fraction))
        return HStack(spacing: 7) {
            Text(label)
                .font(.system(size: 7.5, weight: .bold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.46))
                .frame(width: 28, alignment: .leading)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.16))
                    Capsule().fill(.white.opacity(0.92))
                        .frame(width: max(2, geo.size.width * clamped))
                }
            }
            .frame(height: 3)
        }
    }
}

// MARK: - Live SpaceX Engine Cluster Dot Matrix

private struct SpaceXEngineClusterCanvas: View {
    enum Kind {
        case superHeavy33
        case falcon9Octaweb
        case falconHeavyTwin9
        case starshipShip6
        case mvac1
    }

    let kind: Kind
    let activeCount: Int

    var body: some View {
        Canvas { ctx, size in
            let cx = size.width * 0.5
            let cy = size.height * 0.5
            let rMax = min(size.width, size.height) * 0.44

            switch kind {
            case .superHeavy33:
                // 3 center + 10 mid + 20 outer concentric Raptor rings
                drawRing(ctx: &ctx, center: CGPoint(x: cx, y: cy), radius: rMax * 0.90, count: 20, dotR: 2.35, phase: 0, lit: activeCount >= 33)
                drawRing(ctx: &ctx, center: CGPoint(x: cx, y: cy), radius: rMax * 0.56, count: 10, dotR: 2.6, phase: .pi / 10, lit: activeCount >= 13)
                drawRing(ctx: &ctx, center: CGPoint(x: cx, y: cy), radius: rMax * 0.22, count: 3, dotR: 2.8, phase: .pi / 6, lit: activeCount >= 3)

            case .falcon9Octaweb:
                drawOctaweb(ctx: &ctx, center: CGPoint(x: cx, y: cy), radius: rMax * 0.72, litCount: activeCount)

            case .falconHeavyTwin9:
                let perCore = activeCount / 2
                drawOctaweb(ctx: &ctx, center: CGPoint(x: size.width * 0.26, y: cy), radius: rMax * 0.62, litCount: perCore)
                drawOctaweb(ctx: &ctx, center: CGPoint(x: size.width * 0.74, y: cy), radius: rMax * 0.62, litCount: perCore)

            case .starshipShip6:
                // 3 outer wide RVac bells + 3 inner SL Raptor bells
                drawRing(ctx: &ctx, center: CGPoint(x: cx, y: cy), radius: rMax * 0.62, count: 3, dotR: 5.6, phase: .pi / 6, lit: activeCount >= 6)
                drawRing(ctx: &ctx, center: CGPoint(x: cx, y: cy), radius: rMax * 0.26, count: 3, dotR: 3.4, phase: .pi / 2, lit: activeCount >= 3)

            case .mvac1:
                drawNozzleDot(ctx: &ctx, at: CGPoint(x: cx, y: cy), radius: rMax * 0.42, lit: activeCount >= 1)
            }
        }
        .accessibilityLabel("\(activeCount) engines active")
    }

    private func drawOctaweb(ctx: inout GraphicsContext, center: CGPoint, radius: CGFloat, litCount: Int) {
        drawNozzleDot(ctx: &ctx, at: center, radius: 3.3, lit: litCount >= 1)
        for i in 0..<8 {
            let a = CGFloat(i) * (.pi / 4.0)
            let pt = CGPoint(x: center.x + cos(a) * radius, y: center.y + sin(a) * radius)
            let lit = litCount >= 9 || (litCount >= 3 && (i == 0 || i == 4))
            drawNozzleDot(ctx: &ctx, at: pt, radius: 3.0, lit: lit)
        }
    }

    private func drawRing(ctx: inout GraphicsContext, center: CGPoint, radius: CGFloat, count: Int, dotR: CGFloat, phase: CGFloat, lit: Bool) {
        for i in 0..<count {
            let a = CGFloat(i) * (2.0 * .pi / CGFloat(count)) + phase
            let pt = CGPoint(x: center.x + cos(a) * radius, y: center.y + sin(a) * radius)
            drawNozzleDot(ctx: &ctx, at: pt, radius: dotR, lit: lit)
        }
    }

    private func drawNozzleDot(ctx: inout GraphicsContext, at pt: CGPoint, radius: CGFloat, lit: Bool) {
        let rect = CGRect(x: pt.x - radius, y: pt.y - radius, width: radius * 2, height: radius * 2)
        let path = Path(ellipseIn: rect)
        if lit {
            ctx.fill(path, with: .color(.white))
        } else {
            ctx.stroke(path, with: .color(.white.opacity(0.24)), lineWidth: 0.9)
        }
    }
}

// MARK: - Mars EDL Attitude Silhouette & TPS Thermal Pod

private struct SpaceXMarsAttitudePod: View {
    let pitchDeg: Double
    let fwdFlapDeflect: Float
    let aftFlapDeflect: Float
    let tpsTempC: Double
    let gLoad: Double

    var body: some View {
        let hotFrac = max(0, min(1, (tpsTempC - 200.0) / 1260.0))
        let tempStr = tpsTempC >= 100
            ? "\(Int(tpsTempC.rounded()).formatted())"
            : String(format: "%.0f", tpsTempC)
        let gStr = String(format: "%.2f", gLoad)

        HStack(spacing: 14) {
            // Live rotating Starship attitude & TPS glow silhouette
            Canvas { ctx, size in
                let cx = size.width * 0.5
                let cy = size.height * 0.5
                ctx.translateBy(x: cx, y: cy)
                // 0° = upright vertical, 90° = belly-down horizontal nose right
                ctx.rotate(by: .degrees(pitchDeg))

                // Body & ogive nose silhouette
                let shipPath = Path { p in
                    p.move(to: CGPoint(x: -5.5, y: 18))
                    p.addLine(to: CGPoint(x: -5.5, y: -4))
                    p.addQuadCurve(to: CGPoint(x: 0, y: -20), control: CGPoint(x: -5.5, y: -15))
                    p.addQuadCurve(to: CGPoint(x: 5.5, y: -4), control: CGPoint(x: 5.5, y: -15))
                    p.addLine(to: CGPoint(x: 5.5, y: 18))
                    p.closeSubpath()
                }
                ctx.stroke(shipPath, with: .color(.white.opacity(0.75)), lineWidth: 1.2)

                // Flaps responding to live deflection
                let fwdAngle = Double(fwdFlapDeflect) * 20.0
                let aftAngle = Double(aftFlapDeflect) * 20.0
                drawFlap(ctx: &ctx, x: -5.5, y: -10, w: -6.5, h: 6, angleDeg: -fwdAngle)
                drawFlap(ctx: &ctx, x: 5.5, y: -10, w: 6.5, h: 6, angleDeg: fwdAngle)
                drawFlap(ctx: &ctx, x: -5.5, y: 11, w: -8.0, h: 9, angleDeg: -aftAngle)
                drawFlap(ctx: &ctx, x: 5.5, y: 11, w: 8.0, h: 9, angleDeg: aftAngle)

                // Incandescent windward TPS edge highlight (+X side rotates to bottom belly in Y-down coords at 90°)
                if hotFrac > 0.05 {
                    let heatColor = Color(red: 1.0, green: 0.48 - hotFrac * 0.14, blue: 0.14).opacity(0.35 + hotFrac * 0.65)
                    let tpsLine = Path { p in
                        p.move(to: CGPoint(x: 5.5, y: 18))
                        p.addLine(to: CGPoint(x: 5.5, y: -4))
                        p.addQuadCurve(to: CGPoint(x: 0, y: -20), control: CGPoint(x: 5.5, y: -15))
                    }
                    ctx.stroke(tpsLine, with: .color(heatColor), lineWidth: 2.2)
                }
            }
            .frame(width: 58, height: 58)

            VStack(alignment: .trailing, spacing: 6) {
                Text("ATTITUDE & TPS")
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .tracking(1.6)
                    .foregroundStyle(.white.opacity(0.50))

                HStack(alignment: .lastTextBaseline, spacing: 14) {
                    marsStat(label: "TPS TEMP", value: tempStr, unit: "°C")
                    marsStat(label: "G-LOAD", value: gStr, unit: "G")
                }

                Text(String(format: "PITCH %.0f°", pitchDeg))
                    .font(.system(size: 8, weight: .semibold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.42))
            }
        }
    }

    private func marsStat(label: String, value: String, unit: String) -> some View {
        VStack(alignment: .trailing, spacing: 0) {
            Text(label)
                .font(.system(size: 7.5, weight: .bold, design: .monospaced))
                .tracking(1.0)
                .foregroundStyle(.white.opacity(0.42))
            HStack(alignment: .lastTextBaseline, spacing: 2.5) {
                Text(value)
                    .font(.system(size: 19, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(unit)
                    .font(.system(size: 7.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.42))
            }
        }
    }

    private func drawFlap(ctx: inout GraphicsContext, x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat, angleDeg: Double) {
        var copy = ctx
        copy.translateBy(x: x, y: y)
        copy.rotate(by: .degrees(angleDeg))
        let p = Path { path in
            path.move(to: .zero)
            path.addLine(to: CGPoint(x: w, y: 2.0))
            path.addLine(to: CGPoint(x: w * 0.72, y: h))
            path.addLine(to: CGPoint(x: 0, y: h))
            path.closeSubpath()
        }
        copy.fill(p, with: .color(.white.opacity(0.22)))
        copy.stroke(p, with: .color(.white.opacity(0.55)), lineWidth: 0.7)
    }
}

// MARK: - Iconic SpaceX Curved Horizon Timeline Arc Scrubber

private struct SpaceXCurvedTimelineArc: View {
    let milestones: [SpaceXFlightMilestone]
    let progress: Double
    let activeMilestoneLabel: String
    let nextMilestoneLabel: String?
    let onScrub: (Double) -> Void

    var body: some View {
        VStack(spacing: 4) {
            GeometryReader { geo in
                let w = max(1, geo.size.width)
                let h = geo.size.height
                let p = max(0, min(1, progress))

                Canvas { ctx, _ in
                    let arcLift = min(14.0, h * 0.44)
                    let baseY = h - 6.0

                    func pt(_ u: Double) -> CGPoint {
                        CGPoint(x: u * w, y: baseY - sin(.pi * u) * arcLift)
                    }

                    // Faint base horizon arc
                    let bgArc = Path { path in
                        path.move(to: pt(0))
                        for i in 1...48 {
                            path.addLine(to: pt(Double(i) / 48.0))
                        }
                    }
                    ctx.stroke(bgArc, with: .color(.white.opacity(0.20)), lineWidth: 1.2)

                    // Lit progress arc
                    if p > 0.002 {
                        let steps = max(2, Int((p * 48).rounded()))
                        let progArc = Path { path in
                            path.move(to: pt(0))
                            for i in 1...steps {
                                path.addLine(to: pt(p * Double(i) / Double(steps)))
                            }
                        }
                        ctx.stroke(progArc, with: .color(.white.opacity(0.95)), lineWidth: 1.8)
                    }

                    // Milestone pips
                    for m in milestones {
                        let mp = pt(m.t)
                        let reached = p + 0.004 >= m.t
                        let r: CGFloat = reached ? 2.4 : 1.8
                        ctx.fill(
                            Path(ellipseIn: CGRect(x: mp.x - r, y: mp.y - r, width: r * 2, height: r * 2)),
                            with: .color(.white.opacity(reached ? 0.92 : 0.30))
                        )
                    }

                    // Playhead glow dot
                    let cur = pt(p)
                    ctx.fill(Path(ellipseIn: CGRect(x: cur.x - 6, y: cur.y - 6, width: 12, height: 12)), with: .color(.white.opacity(0.24)))
                    ctx.fill(Path(ellipseIn: CGRect(x: cur.x - 3.2, y: cur.y - 3.2, width: 6.4, height: 6.4)), with: .color(.white))
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            onScrub(max(0, min(1, value.location.x / w)))
                        }
                )
            }
            .frame(height: 28)

            HStack(spacing: 8) {
                Text(activeMilestoneLabel)
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .tracking(1.1)
                    .foregroundStyle(.white.opacity(0.95))
                    .lineLimit(1)
                if let next = nextMilestoneLabel {
                    Text("· NEXT \(next)")
                        .font(.system(size: 8.5, weight: .medium, design: .monospaced))
                        .tracking(0.8)
                        .foregroundStyle(.white.opacity(0.38))
                        .lineLimit(1)
                }
            }
        }
    }
}
