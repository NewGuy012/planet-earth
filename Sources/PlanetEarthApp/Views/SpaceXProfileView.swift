import SwiftUI
import AppKit
import AtlasCore

@MainActor
private enum SpaceXFlightImageCache {
    private static var cache: [SpaceXFlightVehicle: NSImage] = [:]

    static func image(for vehicle: SpaceXFlightVehicle, repository: AtlasRepository) -> NSImage? {
        if let cached = cache[vehicle] { return cached }
        guard let url = repository.spaceXFlightImageURL(vehicle: vehicle),
              let img = NSImage(contentsOf: url) else {
            return nil
        }
        cache[vehicle] = img
        return img
    }
}

/// Full-window SpaceX theater experience:
/// 1) High-resolution 2D technical mission profile schematics (default)
/// 2) Live 3D HDR launch webcast with authentic dual-stage telemetry, engine dot matrices & curved timeline arc
/// 3) Decluttered full-bleed 3D Rocket Fleet & Engine Studios with collapsible floating glass inspector & hairline specs
struct SpaceXProfileView: View {
    @Environment(\.uiUpScale) private var upScale
    @Bindable var vm: AtlasViewModel

    @State private var flightController: FlightViewportController

    init(vm: AtlasViewModel) {
        self.vm = vm
        self._flightController = State(initialValue: FlightViewportController(vehicle: vm.activeSpaceXFlightVehicle))
    }

    // Rocket Fleet & Engine Studio state
    @State private var selectedPartID: String?
    @State private var isolatedPartID: String?
    @State private var explodeAmount: Double = 0.0
    @State private var scaleCompareMode: Bool = false
    @State private var engineCompareMode: SpaceXEngineCompareMode? = nil
    @State private var showAssembledLabels: Bool = true
    @State private var showInspector: Bool = true
    @State private var inspectorTab: ComponentInspectorTab = .overview
    @State private var viewportController = RocketViewportController()

    private enum ComponentInspectorTab: String, CaseIterable {
        case overview = "Overview"
        case inFlight = "In flight"
        case evolution = "Evolution"
    }

    var body: some View {
        ZStack {
            switch vm.spaceXTab {
            case .flight2D:
                flight2DStage
            case .flight3D:
                flightCinemaStage
            case .rocketFleet:
                studioStage(isEngine: false)
            case .engines:
                studioStage(isEngine: true)
            }

            // Single Unified Floating Top Bar (clears macOS hidden-titlebar traffic lights)
            VStack(spacing: 8) {
                unifiedTopBar
                if vm.spaceXTab == .engines, let cmp = engineCompareMode {
                    HStack(spacing: 2) {
                        ForEach(SpaceXEngineCompareMode.allCases) { mode in
                            let sel = (cmp == mode)
                            Button {
                                withAnimation(.easeOut(duration: 0.18)) {
                                    engineCompareMode = mode
                                }
                            } label: {
                                Text(mode.rawValue)
                                    .scaledFont(size: 10.5, weight: sel ? .semibold : .medium)
                                    .foregroundStyle(sel ? .black : .white.opacity(0.74))
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 4.5)
                                    .background(sel ? Color.white : Color.clear, in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(3)
                    .atlasGlassCapsule()
                }
                Spacer()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 0.016, green: 0.019, blue: 0.026))
        .foregroundStyle(.white)
        .onAppear {
            syncSelectedPart(for: vm.spaceXTab)
            flightController.resetForVehicle(vm.activeSpaceXFlightVehicle)
            flightController.setPlaying(vm.spaceXTab == .flight3D)
        }
        .onDisappear {
            flightController.stop()
        }
        .onChange(of: vm.spaceXTab) { _, newTab in
            flightController.setPlaying(newTab == .flight3D)
            isolatedPartID = nil
            explodeAmount = 0.0
            syncSelectedPart(for: newTab)
        }
        .onChange(of: vm.activeSpaceXRocket.id) { _, _ in
            isolatedPartID = nil
            if vm.spaceXTab == .rocketFleet {
                selectedPartID = vm.activeSpaceXRocket.hotspots.first?.id
            }
        }
        .onChange(of: vm.activeSpaceXEngine.id) { _, _ in
            isolatedPartID = nil
            if vm.spaceXTab == .engines {
                selectedPartID = vm.activeSpaceXEngine.hotspots.first?.id
                if inspectorTab == .evolution && vm.activeSpaceXEngine.evolution.isEmpty {
                    inspectorTab = .overview
                }
            }
        }
        .onChange(of: vm.activeSpaceXFlightVehicle) { _, newVehicle in
            flightController.resetForVehicle(newVehicle)
            flightController.setPlaying(vm.spaceXTab == .flight3D)
        }
        .onKeyPress(.space) {
            if vm.spaceXTab == .flight3D {
                flightController.togglePlayPause()
                return .handled
            }
            return .ignored
        }
        .onKeyPress(.leftArrow) {
            if vm.spaceXTab == .rocketFleet {
                if scaleCompareMode { vm.cycleSpaceXRocket(delta: -1) } else { stepSelectedComponent(delta: -1) }
                return .handled
            }
            if vm.spaceXTab == .engines {
                if engineCompareMode != nil { vm.cycleSpaceXEngine(delta: -1) } else { stepSelectedComponent(delta: -1) }
                return .handled
            }
            return .ignored
        }
        .onKeyPress(.rightArrow) {
            if vm.spaceXTab == .rocketFleet {
                if scaleCompareMode { vm.cycleSpaceXRocket(delta: 1) } else { stepSelectedComponent(delta: 1) }
                return .handled
            }
            if vm.spaceXTab == .engines {
                if engineCompareMode != nil { vm.cycleSpaceXEngine(delta: 1) } else { stepSelectedComponent(delta: 1) }
                return .handled
            }
            return .ignored
        }
        .onKeyPress(.escape) {
            if vm.spaceXTab == .rocketFleet || vm.spaceXTab == .engines {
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
        let isFlight3D = (vm.spaceXTab == .flight3D)
        let title: String = switch vm.spaceXTab {
        case .flight2D, .flight3D:
            vm.activeSpaceXFlightVehicle.displayTitle
        case .rocketFleet:
            scaleCompareMode ? "SpaceX Fleet · Scale" : vm.activeSpaceXRocket.name
        case .engines:
            if let cmp = engineCompareMode {
                cmp == .raptorEvolution ? "Raptor 1 · 2 · 3" : "SpaceX Engines · Scale"
            } else {
                vm.activeSpaceXEngine.name
            }
        }

        return ViewThatFits(in: .horizontal) {
            // Single-row unified bar when all three groups fit comfortably
            HStack(spacing: 10) {
                topBarBrand(title: title, isFlight3D: isFlight3D)
                Spacer(minLength: 6)
                centerSelectorPill
                Spacer(minLength: 6)
                topBarModeControls
            }

            // Two-row fallback on narrow windows or 140% font scale (keeps every button visible)
            VStack(spacing: 8) {
                HStack(spacing: 10) {
                    topBarBrand(title: title, isFlight3D: isFlight3D)
                    Spacer(minLength: 8)
                    topBarModeControls
                }
                centerSelectorPill
            }
        }
        .padding(.leading, 84)
        .padding(.trailing, 18)
        .padding(.top, 12)
    }

    private func topBarBrand(title: String, isFlight3D: Bool) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 5) {
                if isFlight3D {
                    Circle()
                        .fill(flightController.isPlaying ? Color(red: 0.94, green: 0.28, blue: 0.24) : Color.white.opacity(0.35))
                        .frame(width: 5, height: 5)
                }
                Text("SPACEX")
                    .scaledFont(size: 8.5, weight: .bold, design: .monospaced)
                    .tracking(1.6)
                    .foregroundStyle(.white.opacity(0.54))
            }
            Text(title)
                .scaledFont(size: 14, weight: .semibold, design: .rounded)
                .foregroundStyle(.white.opacity(0.96))
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
        }
        .excludeFromTitlebarDoubleClick()
    }

    private var centerSelectorPill: some View {
        centerSelectorContent
            .padding(3)
            .atlasGlassCapsule()
            .excludeFromTitlebarDoubleClick()
    }

    private var topBarModeControls: some View {
        HStack(spacing: 8) {
            // Flight 2D | Flight 3D | Fleet | Engine toggle
            HStack(spacing: 2) {
                modePillButton("Flight 2D", tab: .flight2D)
                modePillButton("Flight 3D", tab: .flight3D)
                modePillButton("Fleet", tab: .rocketFleet)
                modePillButton("Engine", tab: .engines)
            }
            .padding(3)
            .atlasGlassCapsule()

            Button {
                vm.showSpaceX = false
            } label: {
                Image(systemName: "xmark")
                    .scaledFont(size: 11, weight: .semibold)
                    .foregroundStyle(.white.opacity(0.80))
                    .frame(width: 28 * upScale, height: 28 * upScale)
                    .atlasGlassCapsule()
            }
            .buttonStyle(.plain)
            .help("Close (Esc)")
        }
        .excludeFromTitlebarDoubleClick()
    }

    @ViewBuilder
    private var centerSelectorContent: some View {
        switch vm.spaceXTab {
        case .flight2D, .flight3D:
            flightVehicleSelector
        case .rocketFleet:
            fleetVehicleSelector
        case .engines:
            engineSelector
        }
    }

    private var engineSelector: some View {
        HStack(spacing: 2) {
            ForEach(SpaceXEngineCatalog.engines) { eng in
                let active = (engineCompareMode == nil && eng.id == vm.activeSpaceXEngine.id)
                let label = eng.id == .methoxRCS ? "Methox" : eng.shortName
                Button {
                    vm.activeSpaceXEngine = eng
                    engineCompareMode = nil
                    isolatedPartID = nil
                } label: {
                    Text(label)
                        .scaledFont(size: 10.5, weight: active ? .semibold : .medium)
                        .foregroundStyle(active ? .white : .white.opacity(0.64))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 7.5)
                        .padding(.vertical, 5)
                        .background(active ? Color.white.opacity(0.18) : Color.clear, in: Capsule())
                }
                .buttonStyle(.plain)
            }

            Divider()
                .frame(height: 14)
                .overlay(.white.opacity(0.18))
                .padding(.horizontal, 3)

            let comparing = (engineCompareMode != nil)
            Button {
                withAnimation(.easeOut(duration: 0.18)) {
                    engineCompareMode = comparing ? nil : .raptorEvolution
                    isolatedPartID = nil
                }
            } label: {
                Label("Compare", systemImage: "ruler")
                    .scaledFont(size: 10.5, weight: comparing ? .semibold : .medium)
                    .foregroundStyle(comparing ? .black : .white.opacity(0.76))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 9.5)
                    .padding(.vertical, 5)
                    .background(comparing ? Color.white : Color.clear, in: Capsule())
            }
            .buttonStyle(.plain)
        }
    }

    private func modePillButton(_ label: String, tab: AtlasViewModel.SpaceXPanelTab) -> some View {
        let active = vm.spaceXTab == tab
        return Button {
            withAnimation(.easeOut(duration: 0.18)) {
                vm.spaceXTab = tab
            }
        } label: {
            Text(label)
                .scaledFont(size: 11, weight: active ? .semibold : .medium)
                .foregroundStyle(active ? .black : .white.opacity(0.76))
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, 10.5)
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
                        .scaledFont(size: 10.5, weight: active ? .semibold : .medium)
                        .foregroundStyle(active ? .white : .white.opacity(0.64))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 10)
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
                        .scaledFont(size: 10.5, weight: active ? .semibold : .medium)
                        .foregroundStyle(active ? .white : .white.opacity(0.64))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 9)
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
                    .scaledFont(size: 10.5, weight: scaleCompareMode ? .semibold : .medium)
                    .foregroundStyle(scaleCompareMode ? .black : .white.opacity(0.76))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(scaleCompareMode ? Color.white : Color.clear, in: Capsule())
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Mode 1: High-Quality 2D Flight Profile Schematic

    private var flight2DStage: some View {
        let vehicle = vm.activeSpaceXFlightVehicle
        return ZStack {
            Color.black.ignoresSafeArea()
            if let image = SpaceXFlightImageCache.image(for: vehicle, repository: vm.repository) {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .antialiased(true)
                    .scaledToFit()
                    .padding(.top, 54 * upScale)
                    .padding(.bottom, 16)
                    .padding(.horizontal, 16)
                    .accessibilityLabel("\(vehicle.displayTitle) 2D flight profile")
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "photo")
                        .scaledFont(size: 28)
                        .foregroundStyle(.white.opacity(0.35))
                    Text("Flight schematic unavailable")
                        .scaledFont(size: 13, weight: .medium)
                        .foregroundStyle(.white.opacity(0.65))
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Mode 2: Full-Window Live 3D Launch Webcast Stage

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

    // MARK: - Mode 3 & 4: Full-Bleed Decluttered 3D Rocket Fleet & Engine Studio

    private func studioStage(isEngine: Bool) -> some View {
        let rocket = vm.activeSpaceXRocket
        let engine = vm.activeSpaceXEngine
        let hotspots = isEngine ? engine.hotspots : rocket.hotspots
        let activePart = hotspots.first { $0.id == selectedPartID } ?? hotspots.first
        let isComparing = isEngine ? (engineCompareMode != nil) : scaleCompareMode
        let inspectorVisible = showInspector && !isComparing
        let subject: SpaceXStudioSubject = if isEngine {
            if let cmp = engineCompareMode { .engineCompare(cmp) } else { .engine(engine.id) }
        } else {
            scaleCompareMode ? .rocketScale : .rocket(rocket.id)
        }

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

            // Live 3D PBR Studio
            SpaceXRocket3DView(
                subject: subject,
                explodeAmount: explodeAmount,
                selectedPartID: activePart?.id,
                isolatedPartID: isolatedPartID,
                showAssembledLabels: showAssembledLabels,
                inspectorOpen: inspectorVisible,
                inspectorMargin: min(360, 296 * upScale) + 36,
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
                onSelectLineupItem: { rawID in
                    selectLineupItem(rawID, isEngine: isEngine)
                }
            )

            // Isolated 60 Hz overlay so auto-spin label projection doesn't invalidate SpaceXProfileView.
            SpaceXProjectedLabelsOverlay(
                controller: viewportController,
                activePartID: activePart?.id,
                isComparing: isComparing,
                onSelectLabel: { rawID in
                    if isComparing {
                        let cleanID = rawID.split(separator: ":").last.map(String.init) ?? rawID
                        selectLineupItem(cleanID, isEngine: isEngine)
                    } else {
                        withAnimation(.easeOut(duration: 0.16)) {
                            selectedPartID = rawID
                        }
                    }
                }
            )

            // Isolation status pill (only shown when actually isolating a component)
            if let isoID = isolatedPartID, let isoPart = hotspots.first(where: { $0.id == isoID }) {
                VStack {
                    HStack(spacing: 8) {
                        Text(isoPart.label.uppercased())
                            .scaledFont(size: 9.5, weight: .bold, design: .monospaced)
                            .tracking(1.0)
                        Button {
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                                isolatedPartID = nil
                            }
                        } label: {
                            Text("Show all")
                                .scaledFont(size: 10, weight: .semibold)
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
            if !isComparing {
                HStack {
                    Spacer()
                    if showInspector {
                        Group {
                            if isEngine {
                                engineInspectorCard(engine: engine, activePart: activePart)
                            } else {
                                fleetInspectorCard(rocket: rocket, activePart: activePart)
                            }
                        }
                        .frame(width: min(360, 296 * upScale))
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                    } else {
                        Button {
                            withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
                                showInspector = true
                            }
                        } label: {
                            Image(systemName: "sidebar.right")
                                .scaledFont(size: 12, weight: .semibold)
                                .foregroundStyle(.white.opacity(0.82))
                                .frame(width: 32 * upScale, height: 32 * upScale)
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

            // Streamlined Floating Bottom Studio Dock (isolated from auto-spin label churn)
            VStack {
                Spacer()
                SpaceXStudioBottomDock(
                    controller: viewportController,
                    explodeAmount: $explodeAmount,
                    isolatedPartID: $isolatedPartID,
                    showAssembledLabels: $showAssembledLabels,
                    activePartID: activePart?.id,
                    isComparing: isComparing
                )
                .padding(.bottom, 18)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func selectLineupItem(_ rawID: String, isEngine: Bool) {
        if isEngine, let eid = SpaceXEngineID(rawValue: rawID) {
            vm.activeSpaceXEngine = SpaceXEngineCatalog.engine(id: eid)
            engineCompareMode = nil
            isolatedPartID = nil
        } else if !isEngine, let rid = SpaceXRocketID(rawValue: rawID) {
            vm.activeSpaceXRocket = SpaceXCatalog.rocket(id: rid)
            scaleCompareMode = false
            isolatedPartID = nil
        }
    }

    private func engineInspectorCard(engine: SpaceXEngine, activePart: SpaceXStageHotspot?) -> some View {
        let tabs: [ComponentInspectorTab] = engine.evolution.isEmpty ? [.overview, .inFlight] : [.overview, .inFlight, .evolution]
        let effectiveTab = tabs.contains(inspectorTab) ? inspectorTab : .overview

        return VStack(alignment: .leading, spacing: 13) {
            // Header + collapse button
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(engine.era.uppercased())
                        .scaledFont(size: 8.5, weight: .semibold, design: .monospaced)
                        .tracking(1.0)
                        .foregroundStyle(.white.opacity(0.45))
                    Text("\(engine.propellants) · \(engine.cycle)")
                        .scaledFont(size: 10.5, weight: .medium)
                        .foregroundStyle(.white.opacity(0.68))
                        .lineLimit(2)
                }
                Spacer()
                Button {
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
                        showInspector = false
                    }
                } label: {
                    Image(systemName: "chevron.right")
                        .scaledFont(size: 10, weight: .bold)
                        .foregroundStyle(.white.opacity(0.55))
                        .frame(width: 24 * upScale, height: 24 * upScale)
                        .background(.white.opacity(0.08), in: Circle())
                }
                .buttonStyle(.plain)
                .help("Collapse inspector")
            }

            // Hairline-separated 2×2 audited specs
            VStack(spacing: 9) {
                HStack(spacing: 14) {
                    hairlineStat("THRUST", engine.thrust)
                    hairlineStat("SPECIFIC IMPULSE", engine.specificImpulse)
                }
                Rectangle().fill(.white.opacity(0.10)).frame(height: 0.5)
                HStack(spacing: 14) {
                    hairlineStat("CHAMBER PRESSURE", engine.chamberPressure)
                    hairlineStat("DRY MASS", engine.dryMass)
                }
                Rectangle().fill(.white.opacity(0.10)).frame(height: 0.5)
                HStack(spacing: 14) {
                    hairlineStat("VEHICLES", engine.vehicles)
                }
            }

            Rectangle().fill(.white.opacity(0.16)).frame(height: 0.5)

            if let part = activePart {
                let partIdx = engine.hotspots.firstIndex(of: part) ?? 0
                let isIsolated = (isolatedPartID == part.id)

                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        Text(part.section)
                            .scaledFont(size: 8.5, weight: .bold, design: .monospaced)
                            .tracking(1.1)
                            .foregroundStyle(.white.opacity(0.52))
                        Spacer()
                        Text("\(partIdx + 1)/\(engine.hotspots.count)")
                            .scaledFont(size: 9, weight: .medium, design: .monospaced)
                            .monospacedDigit()
                            .foregroundStyle(.white.opacity(0.42))
                        Button { stepSelectedComponent(delta: -1) } label: {
                            Image(systemName: "chevron.left")
                                .scaledFont(size: 9, weight: .bold)
                                .frame(width: 20 * upScale, height: 20 * upScale)
                                .background(.white.opacity(0.08), in: Circle())
                        }
                        .buttonStyle(.plain)
                        Button { stepSelectedComponent(delta: 1) } label: {
                            Image(systemName: "chevron.right")
                                .scaledFont(size: 9, weight: .bold)
                                .frame(width: 20 * upScale, height: 20 * upScale)
                                .background(.white.opacity(0.08), in: Circle())
                        }
                        .buttonStyle(.plain)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(part.label)
                            .scaledFont(size: 16, weight: .semibold, design: .rounded)
                            .foregroundStyle(.white)
                        Text(part.subtitle)
                            .scaledFont(size: 11)
                            .foregroundStyle(.white.opacity(0.52))
                    }

                    // Minimal underline tabs
                    HStack(spacing: 14) {
                        ForEach(tabs, id: \.self) { tab in
                            let sel = (effectiveTab == tab)
                            Button {
                                withAnimation(.easeOut(duration: 0.14)) {
                                    inspectorTab = tab
                                }
                            } label: {
                                VStack(spacing: 4) {
                                    Text(tab.rawValue)
                                        .scaledFont(size: 11, weight: sel ? .semibold : .regular)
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
                        VStack(alignment: .leading, spacing: 11) {
                            if effectiveTab == .evolution {
                                ForEach(engine.evolution) { row in
                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack {
                                            Text(row.name)
                                                .scaledFont(size: 11.5, weight: .semibold, design: .rounded)
                                                .foregroundStyle(.white)
                                            Spacer()
                                            Text("\(row.thrust) · \(row.pressure)")
                                                .scaledFont(size: 9.5, weight: .semibold, design: .monospaced)
                                                .foregroundStyle(.white.opacity(0.75))
                                        }
                                        Text("\(row.mass) — \(row.note)")
                                            .scaledFont(size: 10.5)
                                            .lineSpacing(2)
                                            .foregroundStyle(.white.opacity(0.68))
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    .padding(.bottom, 4)
                                    if row.id != engine.evolution.last?.id {
                                        Rectangle().fill(.white.opacity(0.08)).frame(height: 0.5)
                                    }
                                }
                                if engine.id == .raptor3 {
                                    Button {
                                        withAnimation(.easeOut(duration: 0.18)) {
                                            engineCompareMode = .raptorEvolution
                                            isolatedPartID = nil
                                        }
                                    } label: {
                                        HStack(spacing: 5) {
                                            Text("Compare Raptor 1–3 in 3D")
                                            Image(systemName: "arrow.up.right")
                                                .scaledFont(size: 9, weight: .bold)
                                        }
                                        .scaledFont(size: 10.5, weight: .semibold)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 6)
                                        .background(.white.opacity(0.10), in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            } else {
                                Text(effectiveTab == .overview ? part.specs : part.inFlight)
                                    .scaledFont(size: 11.5)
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
                                .scaledFont(size: 11, weight: .semibold)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 7)
                                .background(isIsolated ? Color.white : Color.white.opacity(0.10), in: Capsule())
                                .foregroundStyle(isIsolated ? .black : .white)
                        }
                        .buttonStyle(.plain)

                        Button {
                            vm.activeSpaceXRocket = SpaceXCatalog.rocket(id: engine.linkedRocketID)
                            scaleCompareMode = false
                            vm.spaceXTab = .rocketFleet
                        } label: {
                            HStack(spacing: 4) {
                                Text("Rocket")
                                Image(systemName: "arrow.up.right")
                                    .scaledFont(size: 9, weight: .bold)
                            }
                            .scaledFont(size: 11, weight: .medium)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 7)
                            .background(.white.opacity(0.08), in: Capsule())
                            .overlay(Capsule().strokeBorder(.white.opacity(0.16), lineWidth: 0.6))
                            .foregroundStyle(.white.opacity(0.88))
                        }
                        .buttonStyle(.plain)
                        .help("Inspect linked rocket in Fleet")
                    }
                }
            }
        }
        .padding(18)
        .atlasGlassCard(cornerRadius: 20)
    }

    private func fleetInspectorCard(rocket: SpaceXRocket, activePart: SpaceXStageHotspot?) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header + collapse button
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(rocket.era.uppercased())
                        .scaledFont(size: 8.5, weight: .semibold, design: .monospaced)
                        .tracking(1.0)
                        .foregroundStyle(.white.opacity(0.45))
                    Text("\(rocket.propellant) · \(rocket.reusability)")
                        .scaledFont(size: 10.5, weight: .medium)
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
                        .scaledFont(size: 10, weight: .bold)
                        .foregroundStyle(.white.opacity(0.55))
                        .frame(width: 24 * upScale, height: 24 * upScale)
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
                            .scaledFont(size: 8.5, weight: .bold, design: .monospaced)
                            .tracking(1.1)
                            .foregroundStyle(.white.opacity(0.52))
                        Spacer()
                        Text("\(partIdx + 1)/\(rocket.hotspots.count)")
                            .scaledFont(size: 9, weight: .medium, design: .monospaced)
                            .monospacedDigit()
                            .foregroundStyle(.white.opacity(0.42))
                        Button { stepSelectedComponent(delta: -1) } label: {
                            Image(systemName: "chevron.left")
                                .scaledFont(size: 9, weight: .bold)
                                .frame(width: 20 * upScale, height: 20 * upScale)
                                .background(.white.opacity(0.08), in: Circle())
                        }
                        .buttonStyle(.plain)
                        Button { stepSelectedComponent(delta: 1) } label: {
                            Image(systemName: "chevron.right")
                                .scaledFont(size: 9, weight: .bold)
                                .frame(width: 20 * upScale, height: 20 * upScale)
                                .background(.white.opacity(0.08), in: Circle())
                        }
                        .buttonStyle(.plain)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(part.label)
                            .scaledFont(size: 16, weight: .semibold, design: .rounded)
                            .foregroundStyle(.white)
                        Text(part.subtitle)
                            .scaledFont(size: 11)
                            .foregroundStyle(.white.opacity(0.52))
                    }

                    // Minimal underline tabs
                    HStack(spacing: 16) {
                        ForEach([ComponentInspectorTab.overview, .inFlight], id: \.self) { tab in
                            let sel = ((inspectorTab == .inFlight ? .inFlight : .overview) == tab)
                            Button {
                                withAnimation(.easeOut(duration: 0.14)) {
                                    inspectorTab = tab
                                }
                            } label: {
                                VStack(spacing: 4) {
                                    Text(tab.rawValue)
                                        .scaledFont(size: 11, weight: sel ? .semibold : .regular)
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
                            Text(inspectorTab == .inFlight ? part.inFlight : part.specs)
                                .scaledFont(size: 11.5)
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
                                .scaledFont(size: 11, weight: .semibold)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 7)
                                .background(isIsolated ? Color.white : Color.white.opacity(0.10), in: Capsule())
                                .foregroundStyle(isIsolated ? .black : .white)
                        }
                        .buttonStyle(.plain)

                        Button {
                            vm.selectSpaceXFlightVehicle(SpaceXFlightVehicle.from(rocketID: rocket.id))
                            flightController.scrub(to: 0.0)
                            vm.spaceXTab = .flight2D
                        } label: {
                            HStack(spacing: 4) {
                                Text("Flight")
                                Image(systemName: "arrow.up.right")
                                    .scaledFont(size: 9, weight: .bold)
                            }
                            .scaledFont(size: 11, weight: .medium)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 7)
                            .background(.white.opacity(0.08), in: Capsule())
                            .overlay(Capsule().strokeBorder(.white.opacity(0.16), lineWidth: 0.6))
                            .foregroundStyle(.white.opacity(0.88))
                        }
                        .buttonStyle(.plain)
                        .help("Open flight profile")
                    }
                }
            }
        }
        .padding(18)
        .atlasGlassCard(cornerRadius: 20)
    }

    private func hairlineStat(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .scaledFont(size: 8, weight: .bold, design: .monospaced)
                .tracking(0.8)
                .foregroundStyle(.white.opacity(0.42))
            Text(value)
                .scaledFont(size: 12, weight: .semibold, design: .monospaced)
                .monospacedDigit()
                .foregroundStyle(.white.opacity(0.95))
                .lineLimit(1)
                .minimumScaleFactor(0.78)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func syncSelectedPart(for tab: AtlasViewModel.SpaceXPanelTab) {
        switch tab {
        case .rocketFleet:
            selectedPartID = vm.activeSpaceXRocket.hotspots.first?.id
        case .engines:
            selectedPartID = vm.activeSpaceXEngine.hotspots.first?.id
            if inspectorTab == .evolution && vm.activeSpaceXEngine.evolution.isEmpty {
                inspectorTab = .overview
            }
        case .flight2D, .flight3D:
            break
        }
    }

    private func stepSelectedComponent(delta: Int) {
        let spots = (vm.spaceXTab == .engines) ? vm.activeSpaceXEngine.hotspots : vm.activeSpaceXRocket.hotspots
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
    @Environment(\.uiFontScale) private var fontScale
    let vehicle: SpaceXFlightVehicle
    let controller: FlightViewportController

    private var upScale: CGFloat { max(1.0, fontScale) }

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
                                .scaledFont(size: 10, weight: .semibold)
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
                                    .scaledFont(size: 10, weight: active ? .semibold : .medium)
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
            .frame(minWidth: 260, maxWidth: min(390, 320 * upScale), alignment: .leading)

            // Center Pod: Tabular Mission Elapsed Clock & Curved Milestone Arc Scrubber
            VStack(spacing: 4) {
                Text(clockStr)
                    .scaledFont(size: 28, weight: .semibold, design: .rounded)
                    .monospacedDigit()
                    .tracking(1.2)
                    .foregroundStyle(.white)

                Text(vehicle.siteLabel)
                    .scaledFont(size: 8.5, weight: .bold, design: .monospaced)
                    .tracking(1.5)
                    .foregroundStyle(.white.opacity(0.45))

                SpaceXCurvedTimelineArc(
                    milestones: vehicle.milestones,
                    progress: controller.progress,
                    activeMilestoneLabel: state.phaseTitle,
                    nextMilestoneLabel: nextMilestone?.tickLabel,
                    onScrub: { controller.scrub(to: $0) }
                )
                .frame(minHeight: 50)

                // Minimal playback controls beneath arc
                HStack(spacing: 10) {
                    Button {
                        controller.togglePlayPause()
                    } label: {
                        Image(systemName: controller.isPlaying ? "pause.fill" : "play.fill")
                            .scaledFont(size: 10.5)
                            .foregroundStyle(.white.opacity(0.90))
                            .frame(width: 24 * upScale, height: 24 * upScale)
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
                                    .scaledFont(size: 9.5, weight: sel ? .bold : .medium, design: .monospaced)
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
                            .scaledFont(size: 10, weight: controller.autoRepeat ? .bold : .medium)
                            .foregroundStyle(controller.autoRepeat ? .white : .white.opacity(0.42))
                            .frame(width: 24 * upScale, height: 24 * upScale)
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
            .frame(minWidth: 260, maxWidth: min(390, 320 * upScale), alignment: .trailing)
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
    @Environment(\.uiFontScale) private var fontScale
    let title: String
    let speedKmh: Double
    let altitudeKm: Double
    let fuelLabel: String
    let loxFraction: Double
    let fuelFraction: Double
    let clusterKind: SpaceXEngineClusterCanvas.Kind
    let activeEngines: Int
    let alignment: HorizontalAlignment

    private var upScale: CGFloat { max(1.0, fontScale) }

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
                        .scaledFont(size: 8.5, weight: .bold, design: .monospaced)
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
            .frame(maxWidth: 236 * upScale)
        }
    }

    private var clusterWidth: CGFloat {
        clusterKind == .falconHeavyTwin9 ? 94 : 64
    }

    private func metricColumn(label: String, value: String, unit: String) -> some View {
        VStack(alignment: alignment, spacing: 0) {
            Text(label)
                .scaledFont(size: 7.5, weight: .bold, design: .monospaced)
                .tracking(1.0)
                .foregroundStyle(.white.opacity(0.42))
            HStack(alignment: .lastTextBaseline, spacing: 3) {
                Text(value)
                    .scaledFont(size: 19, weight: .medium, design: .rounded)
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                Text(unit)
                    .scaledFont(size: 7.5, weight: .semibold, design: .monospaced)
                    .foregroundStyle(.white.opacity(0.42))
            }
        }
    }

    private func propellantBar(label: String, fraction: Double) -> some View {
        let clamped = max(0, min(1, fraction))
        return HStack(spacing: 7) {
            Text(label)
                .scaledFont(size: 7.5, weight: .bold, design: .monospaced)
                .foregroundStyle(.white.opacity(0.46))
                .frame(width: 28 * upScale, alignment: .leading)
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
                    .scaledFont(size: 8.5, weight: .bold, design: .monospaced)
                    .tracking(1.6)
                    .foregroundStyle(.white.opacity(0.50))

                HStack(alignment: .lastTextBaseline, spacing: 14) {
                    marsStat(label: "TPS TEMP", value: tempStr, unit: "°C")
                    marsStat(label: "G-LOAD", value: gStr, unit: "G")
                }

                Text(String(format: "PITCH %.0f°", pitchDeg))
                    .scaledFont(size: 8, weight: .semibold, design: .monospaced)
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.42))
            }
        }
    }

    private func marsStat(label: String, value: String, unit: String) -> some View {
        VStack(alignment: .trailing, spacing: 0) {
            Text(label)
                .scaledFont(size: 7.5, weight: .bold, design: .monospaced)
                .tracking(1.0)
                .foregroundStyle(.white.opacity(0.42))
            HStack(alignment: .lastTextBaseline, spacing: 2.5) {
                Text(value)
                    .scaledFont(size: 19, weight: .medium, design: .rounded)
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(unit)
                    .scaledFont(size: 7.5, weight: .semibold, design: .monospaced)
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
                        for i in 1...96 {
                            path.addLine(to: pt(Double(i) / 96.0))
                        }
                    }
                    ctx.stroke(bgArc, with: .color(.white.opacity(0.20)), style: StrokeStyle(lineWidth: 1.2, lineCap: .round, lineJoin: .round))

                    // Lit progress arc
                    if p > 0.002 {
                        let steps = max(2, Int((p * 96).rounded()))
                        let progArc = Path { path in
                            path.move(to: pt(0))
                            for i in 1...steps {
                                path.addLine(to: pt(p * Double(i) / Double(steps)))
                            }
                        }
                        ctx.stroke(progArc, with: .color(.white.opacity(0.95)), style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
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
                    .scaledFont(size: 9.5, weight: .bold, design: .monospaced)
                    .tracking(1.1)
                    .foregroundStyle(.white.opacity(0.95))
                    .lineLimit(1)
                if let next = nextMilestoneLabel {
                    Text("· NEXT \(next)")
                        .scaledFont(size: 8.5, weight: .medium, design: .monospaced)
                        .tracking(0.8)
                        .foregroundStyle(.white.opacity(0.38))
                        .lineLimit(1)
                }
            }
        }
    }
}

private struct SpaceXProjectedLabelsOverlay: View {
    let controller: RocketViewportController
    let activePartID: String?
    let isComparing: Bool
    let onSelectLabel: (String) -> Void

    var body: some View {
        let labels = controller.projectedLabels
        ZStack {
            if !isComparing {
                Canvas { ctx, size in
                    for lbl in labels where lbl.isAssembledCallout {
                        guard let anchor = lbl.anchorPoint else { continue }
                        let isSel = (lbl.id == activePartID)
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
                        ctx.stroke(path, with: .color(lineColor), style: StrokeStyle(lineWidth: isSel ? 1.0 : 0.7, lineCap: .round, lineJoin: .round))
                        ctx.fill(
                            Path(ellipseIn: CGRect(x: anchor.x - 2.2, y: anchor.y - 2.2, width: 4.4, height: 4.4)),
                            with: .color(.white.opacity(isSel ? 0.95 : 0.65))
                        )
                    }
                }
                .allowsHitTesting(false)
            }

            GeometryReader { geo in
                ForEach(labels) { lbl in
                    let isSel = !isComparing && (lbl.id == activePartID)
                    Button {
                        onSelectLabel(lbl.id)
                    } label: {
                        VStack(spacing: 1) {
                            Text(lbl.text)
                                .scaledFont(size: lbl.isAssembledCallout ? 10 : 10.5, weight: isSel ? .semibold : .medium, design: .rounded)
                                .foregroundStyle(.white.opacity(isSel ? 0.98 : 0.80))
                                .lineLimit(1)
                            if let sub = lbl.subtext {
                                Text(sub)
                                    .scaledFont(size: 8.5, weight: .semibold, design: .monospaced)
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
        }
    }
}

private struct SpaceXStudioBottomDock: View {
    @Environment(\.uiUpScale) private var upScale
    let controller: RocketViewportController
    @Binding var explodeAmount: Double
    @Binding var isolatedPartID: String?
    @Binding var showAssembledLabels: Bool
    let activePartID: String?
    let isComparing: Bool

    var body: some View {
        HStack(spacing: 10) {
            if !isComparing {
                let isExploded = explodeAmount >= 0.5
                Button {
                    withAnimation(.easeInOut(duration: 0.34)) {
                        isolatedPartID = nil
                        explodeAmount = isExploded ? 0.0 : 1.0
                    }
                } label: {
                    Text(isExploded ? "Assemble" : "Explode")
                        .scaledFont(size: 11, weight: .semibold)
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
                .accessibilityLabel("Explode amount")

                Text("\(Int((explodeAmount * 100).rounded()))%")
                    .scaledFont(size: 9.5, weight: .semibold, design: .monospaced)
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.55))
                    .frame(width: 30 * upScale, alignment: .trailing)

                Divider()
                    .frame(height: 16)
                    .overlay(.white.opacity(0.16))
            }

            HStack(spacing: 4) {
                if !isComparing {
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
                            active: controller.isFocusedOnPart,
                            help: controller.isFocusedOnPart ? "Unfocus component" : "Focus component"
                        ) {
                            if controller.isFocusedOnPart {
                                controller.clearFocus()
                            } else {
                                controller.focusPart(id: activePartID)
                            }
                        }
                    }
                }
                dockIconButton(
                    "arrow.trianglehead.2.clockwise.rotate.90",
                    active: controller.isAutoSpinning,
                    help: controller.isAutoSpinning ? "Stop turntable" : "Turntable spin"
                ) {
                    controller.toggleAutoSpin()
                }
                dockIconButton("arrow.counterclockwise", help: "Reset camera") {
                    controller.resetCamera()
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
                .scaledFont(size: 11, weight: .semibold)
                .frame(width: 26 * upScale, height: 26 * upScale)
                .background(active ? Color.white : Color.clear, in: Circle())
                .foregroundStyle(active ? .black : .white.opacity(0.78))
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(help)
    }
}
