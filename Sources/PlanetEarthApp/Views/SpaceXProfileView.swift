import SwiftUI
import AtlasCore

/// SpaceX Flight Architecture panel:
/// 1) Live 3D PBR SceneKit flight animation layered over a subtle technical Flight Profile blueprint & dynamic sky
/// 2) Interactive 3D PBR Rocket Fleet Explorer with continuous exploded view, component isolation & true-to-scale 3D lineup
struct SpaceXProfileView: View {
    @Bindable var vm: AtlasViewModel

    // Live 3D Flight Profile playback & camera controller (auto-plays & loops seamlessly)
    @State private var flightController = FlightViewportController(vehicle: .starship)
    @State private var hoveredMilestoneID: String?

    // 3D Rocket Studio state
    @State private var selectedPartID: String?
    @State private var isolatedPartID: String?
    @State private var explodeAmount: Double = 0.0
    @State private var scaleCompareMode: Bool = false
    @State private var showAssembledLabels: Bool = true
    @State private var inspectorTab: ComponentInspectorTab = .overview
    @State private var viewportController = RocketViewportController()

    private enum ComponentInspectorTab: String, CaseIterable {
        case overview = "Overview"
        case inFlight = "In flight"
    }

    private let accentBlue = Color(red: 0.34, green: 0.62, blue: 1.0)
    private let marsAccent = Color(red: 0.96, green: 0.56, blue: 0.30)

    var body: some View {
        VStack(spacing: 12) {
            // Top Header Bar
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("SPACEX · FLIGHT ARCHITECTURE")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .tracking(1.4)
                        .foregroundStyle(.white.opacity(0.52))
                    Text(vm.spaceXTab == .flightProfile ? vm.activeSpaceXFlightVehicle.displayTitle : vm.activeSpaceXRocket.name)
                        .font(.system(size: 18, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                }
                Spacer()
                Picker("", selection: $vm.spaceXTab) {
                    ForEach(AtlasViewModel.SpaceXPanelTab.allCases) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 240)
                .onChange(of: vm.spaceXTab) { _, newTab in
                    flightController.setPlaying(newTab == .flightProfile)
                }

                Button {
                    vm.showSpaceX = false
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(.white.opacity(0.55))
                }
                .buttonStyle(.plain)
            }

            if vm.spaceXTab == .flightProfile {
                flightProfileTab
            } else {
                rocketFleetTab
            }
        }
        .padding(18)
        .frame(minWidth: 960, maxWidth: 1360, minHeight: 620, maxHeight: 840)
        .background(Color(red: 0.032, green: 0.038, blue: 0.052).opacity(0.96), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(.white.opacity(0.18), lineWidth: 0.8)
        )
        .shadow(color: .black.opacity(0.75), radius: 44, y: 22)
        .foregroundStyle(.white)
        .padding(20)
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
            if isolatedPartID != nil {
                isolatedPartID = nil
                return .handled
            }
            if viewportController.isFocusedOnPart {
                viewportController.clearFocus()
                return .handled
            }
            return .ignored
        }
    }

    // MARK: - Tab 1: Live 3D Flight Profile Cinema Stage + Webcast HUD

    private var flightProfileTab: some View {
        let vehicle = vm.activeSpaceXFlightVehicle
        let state = flightController.currentState
        let accent = vehicle.isMarsEDL ? marsAccent : accentBlue

        return VStack(spacing: 10) {
            // Mission & Earth Vehicle Selector Bar
            HStack(spacing: 8) {
                ForEach(SpaceXCatalog.missions) { m in
                    let active = (m.isMarsEDL == vehicle.isMarsEDL)
                    Button {
                        let target: SpaceXFlightVehicle = m.isMarsEDL
                            ? .starshipMars
                            : (vehicle.isMarsEDL ? .starship : vehicle)
                        vm.selectSpaceXFlightVehicle(target)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: m.isMarsEDL ? "globe.desk.fill" : "arrow.up.right.circle.fill")
                                .font(.system(size: 10.5))
                            Text(m.shortLabel.uppercased())
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(active ? Color.white : Color.white.opacity(0.08), in: Capsule())
                        .foregroundStyle(active ? .black : .white.opacity(0.82))
                    }
                    .buttonStyle(.plain)
                }

                if !vehicle.isMarsEDL {
                    Divider().frame(height: 16).background(.white.opacity(0.18))
                    ForEach([SpaceXFlightVehicle.starship, .falcon9, .falconHeavy]) { v in
                        let active = (vehicle == v)
                        Button {
                            vm.selectSpaceXFlightVehicle(v)
                        } label: {
                            Text(v.shortLabel)
                                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(active ? accentBlue.opacity(0.28) : Color.white.opacity(0.06), in: Capsule())
                                .overlay(Capsule().strokeBorder(active ? accentBlue.opacity(0.8) : .white.opacity(0.10), lineWidth: 0.7))
                                .foregroundStyle(active ? .white : .white.opacity(0.75))
                        }
                        .buttonStyle(.plain)
                    }
                }

                Spacer()

                Button {
                    flightController.isPlaying = false
                    vm.activeSpaceXRocket = SpaceXCatalog.rocket(id: vehicle.linkedRocketID)
                    vm.spaceXTab = .rocketFleet
                } label: {
                    Label("Inspect 3D Vehicle", systemImage: "cube.transparent")
                        .font(.system(size: 11, weight: .semibold))
                }
                .buttonStyle(.bordered)
                .tint(.white)
                .controlSize(.small)
            }

            // 4-Layer Live Composite Cinema Stage
            ZStack {
                // Layers 1 & 2: Altitude-Reactive Sky + Subtle Flight Profile Blueprint
                SpaceXFlightBackdropView(vehicle: vehicle, state: state)

                // Layer 3: Live Transparent HDR 3D PBR SceneKit Viewport
                SpaceXFlight3DView(
                    vehicle: vehicle,
                    repository: vm.repository,
                    controller: flightController
                )

                // Layer 4: Sleek SpaceX Webcast Floating HUD
                VStack {
                    // Top overlay pills: Live Status + Camera Mode Switcher
                    HStack(alignment: .top) {
                        HStack(spacing: 8) {
                            Circle()
                                .fill(flightController.isPlaying ? Color(red: 0.96, green: 0.28, blue: 0.24) : Color.white.opacity(0.4))
                                .frame(width: 7, height: 7)
                                .shadow(color: flightController.isPlaying ? .red.opacity(0.8) : .clear, radius: 5)
                            Text(flightController.isPlaying ? "LIVE" : "PAUSED")
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                .tracking(1.1)
                            Text("·")
                                .foregroundStyle(.white.opacity(0.35))
                            Text(vehicle.siteLabel)
                                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.75))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(.ultraThinMaterial, in: Capsule())
                        .background(Color.black.opacity(0.48), in: Capsule())
                        .overlay(Capsule().strokeBorder(.white.opacity(0.16), lineWidth: 0.6))

                        Spacer()

                        HStack(spacing: 6) {
                            if flightController.hasManualCameraOverride {
                                Button {
                                    flightController.resetCameraOverride()
                                } label: {
                                    Label("Re-lock", systemImage: "viewfinder")
                                        .font(.system(size: 10, weight: .semibold))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(accent.opacity(0.28), in: Capsule())
                                        .overlay(Capsule().strokeBorder(accent.opacity(0.75), lineWidth: 0.7))
                                }
                                .buttonStyle(.plain)
                                .transition(.scale(scale: 0.9).combined(with: .opacity))
                            }

                            HStack(spacing: 2) {
                                ForEach(SpaceXCameraMode.allCases) { mode in
                                    let active = (flightController.cameraMode == mode && !flightController.hasManualCameraOverride)
                                    Button {
                                        flightController.setCameraMode(mode)
                                    } label: {
                                        Text(mode.rawValue)
                                            .font(.system(size: 10, weight: active ? .bold : .medium))
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 5)
                                            .background(active ? Color.white.opacity(0.22) : Color.clear, in: Capsule())
                                            .foregroundStyle(active ? .white : .white.opacity(0.70))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(3)
                            .background(.ultraThinMaterial, in: Capsule())
                            .background(Color.black.opacity(0.48), in: Capsule())
                            .overlay(Capsule().strokeBorder(.white.opacity(0.16), lineWidth: 0.6))
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 12)

                    Spacer()

                    // Bottom Floating Webcast Telemetry & Phase-Ticked Timeline Scrubber
                    webcastBottomHUD(vehicle: vehicle, state: state, accent: accent)
                        .padding(.horizontal, 14)
                        .padding(.bottom, 12)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(.white.opacity(0.15), lineWidth: 0.8)
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func webcastBottomHUD(vehicle: SpaceXFlightVehicle, state: SpaceXFlightState, accent: Color) -> some View {
        let tSec = state.missionSeconds
        let altStr = state.altitudeKm >= 10 ? "\(Int(state.altitudeKm.rounded())) km" : String(format: "%.1f km", state.altitudeKm)
        let velStr = "\(Int(state.velocityKmh.rounded()).formatted()) km/h"
        let machStr = String(format: "M %.1f", state.machNumber)
        let gStr = String(format: "%.1f g", state.gLoad)

        return VStack(spacing: 8) {
            // Live telemetry strip
            HStack(spacing: 14) {
                telemetryStat("TIME", String(format: "T+%02d:%02d", tSec / 60, tSec % 60), align: .leading)
                telemetryStat("ALT", altStr)
                telemetryStat("VEL", velStr)
                telemetryStat("MACH", machStr)
                telemetryStat("LOAD", gStr)

                Spacer(minLength: 10)

                HStack(spacing: 6) {
                    Circle().fill(accent).frame(width: 6, height: 6)
                    Text(state.phaseTitle)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(0.8)
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(accent.opacity(0.18), in: Capsule())
                .overlay(Capsule().strokeBorder(accent.opacity(0.55), lineWidth: 0.7))
            }

            // Playback controls + interactive milestone-ticked scrubber + speed toggle
            HStack(spacing: 12) {
                Button {
                    flightController.togglePlayPause()
                } label: {
                    Image(systemName: flightController.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 12))
                        .frame(width: 28, height: 28)
                        .background(.white.opacity(0.14), in: Circle())
                }
                .buttonStyle(.plain)
                .help(flightController.isPlaying ? "Pause (Space)" : "Play (Space)")

                milestoneScrubber(vehicle: vehicle, accent: accent)

                HStack(spacing: 3) {
                    ForEach([0.5, 1.0, 2.0], id: \.self) { spd in
                        let sel = abs(flightController.playbackSpeed - spd) < 0.01
                        Button {
                            flightController.playbackSpeed = spd
                        } label: {
                            Text(spd == 0.5 ? "0.5×" : (spd == 1.0 ? "1×" : "2×"))
                                .font(.system(size: 9.5, weight: sel ? .bold : .medium, design: .monospaced))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 4)
                                .background(sel ? accent.opacity(0.32) : Color.white.opacity(0.06), in: Capsule())
                                .foregroundStyle(sel ? .white : .white.opacity(0.70))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .background(Color.black.opacity(0.56), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(.white.opacity(0.16), lineWidth: 0.7)
        )
        .shadow(color: .black.opacity(0.45), radius: 20, y: 10)
    }

    private func milestoneScrubber(vehicle: SpaceXFlightVehicle, accent: Color) -> some View {
        VStack(spacing: 2) {
            GeometryReader { geo in
                let w = max(1, geo.size.width)
                let p = max(0, min(1, flightController.progress))

                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.14)).frame(height: 4)
                    Capsule().fill(accent).frame(width: w * p, height: 4)

                    // Clickable milestone phase ticks
                    ForEach(vehicle.milestones) { m in
                        let reached = p + 0.004 >= m.t
                        let hovered = hoveredMilestoneID == m.id
                        Button {
                            flightController.scrub(to: m.t)
                        } label: {
                            Circle()
                                .fill(hovered ? .white : (reached ? accent : .white.opacity(0.40)))
                                .frame(width: hovered ? 9 : 6, height: hovered ? 9 : 6)
                                .padding(6)
                        }
                        .buttonStyle(.plain)
                        .onHover { inside in
                            hoveredMilestoneID = inside ? m.id : (hoveredMilestoneID == m.id ? nil : hoveredMilestoneID)
                        }
                        .help(m.calloutLabel)
                        .position(x: w * m.t, y: geo.size.height * 0.5)
                    }

                    // Active thumb indicator
                    Circle()
                        .fill(.white)
                        .frame(width: 11, height: 11)
                        .shadow(color: accent.opacity(0.9), radius: 5)
                        .position(x: w * p, y: geo.size.height * 0.5)
                        .allowsHitTesting(false)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let frac = max(0, min(1, value.location.x / w))
                            flightController.scrub(to: frac)
                        }
                )
            }
            .frame(height: 18)

            // Compact tick labels underneath (skip tightly packed neighbors unless active/hovered)
            GeometryReader { geo in
                let w = max(1, geo.size.width)
                let visibleIDs = visibleMilestoneLabelIDs(for: vehicle, width: w)
                ForEach(vehicle.milestones) { m in
                    let isActive = m.id == flightController.currentState.activeMilestoneID
                    let isHov = hoveredMilestoneID == m.id
                    if visibleIDs.contains(m.id) || isActive || isHov {
                        Text(m.tickLabel)
                            .font(.system(size: 7.0, weight: isActive ? .bold : .medium, design: .monospaced))
                            .foregroundStyle(isActive ? .white : .white.opacity(isHov ? 0.90 : 0.40))
                            .position(x: min(w - 22, max(22, w * m.t)), y: 6)
                            .allowsHitTesting(false)
                    }
                }
            }
            .frame(height: 12)
        }
    }

    private func visibleMilestoneLabelIDs(for vehicle: SpaceXFlightVehicle, width: CGFloat) -> Set<String> {
        let minGap: CGFloat = 56
        var accepted: [CGFloat] = []
        var ids = Set<String>()
        for m in vehicle.milestones {
            let x = min(width - 22, max(22, width * m.t))
            if accepted.allSatisfy({ abs($0 - x) >= minGap }) {
                accepted.append(x)
                ids.insert(m.id)
            }
        }
        return ids
    }

    private func telemetryStat(_ label: String, _ value: String, align: HorizontalAlignment = .trailing) -> some View {
        VStack(alignment: align, spacing: 1) {
            Text(label)
                .font(.system(size: 7.5, weight: .bold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.46))
            Text(value)
                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(.white)
                .lineLimit(1)
        }
    }

    // MARK: - Tab 2: Interactive 3D Rocket Fleet & Exploded View Studio

    private var rocketFleetTab: some View {
        let rocket = vm.activeSpaceXRocket
        let activePart = rocket.hotspots.first { $0.id == selectedPartID } ?? rocket.hotspots.first

        return VStack(spacing: 12) {
            // Rocket selector strip + True-to-Scale 3D Lineup toggle
            HStack(spacing: 6) {
                Button {
                    vm.cycleSpaceXRocket(delta: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 10.5, weight: .semibold))
                        .frame(width: 24, height: 24)
                        .background(.white.opacity(0.1), in: Circle())
                }
                .buttonStyle(.plain)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 5) {
                        ForEach(SpaceXCatalog.rockets) { r in
                            let sel = r.id == rocket.id && !scaleCompareMode
                            Button {
                                vm.activeSpaceXRocket = r
                                scaleCompareMode = false
                                isolatedPartID = nil
                            } label: {
                                Text(r.shortName)
                                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(sel ? Color.white : Color.white.opacity(0.08), in: Capsule())
                                    .foregroundStyle(sel ? .black : .white.opacity(0.82))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Button {
                    vm.cycleSpaceXRocket(delta: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10.5, weight: .semibold))
                        .frame(width: 24, height: 24)
                        .background(.white.opacity(0.1), in: Circle())
                }
                .buttonStyle(.plain)

                Divider().frame(height: 16).background(.white.opacity(0.2))

                Button {
                    scaleCompareMode.toggle()
                    isolatedPartID = nil
                } label: {
                    Label("3D Scale Lineup", systemImage: "ruler")
                        .font(.system(size: 10.5, weight: .semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(scaleCompareMode ? accentBlue : Color.white.opacity(0.09), in: Capsule())
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            }

            // Main Studio Stage + Floating Right Component Inspector
            HStack(spacing: 14) {
                // Interactive 3D SceneKit Stage
                ZStack {
                    // Calibrated mid-dark graphite studio cyclorama (clear silhouette contrast for both white hulls & black tiles)
                    RadialGradient(
                        colors: [
                            Color(red: 0.18, green: 0.205, blue: 0.255),
                            Color(red: 0.085, green: 0.098, blue: 0.128),
                            Color(red: 0.045, green: 0.052, blue: 0.070)
                        ],
                        center: .center,
                        startRadius: 28,
                        endRadius: 480
                    )

                    // Live interactive 3D PBR rocket viewport
                    SpaceXRocket3DView(
                        rocket: rocket,
                        scaleCompareMode: scaleCompareMode,
                        explodeAmount: explodeAmount,
                        selectedPartID: activePart?.id,
                        isolatedPartID: isolatedPartID,
                        showAssembledLabels: showAssembledLabels,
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

                    // Technical leader lines beneath assembled-view callout pills
                    if !scaleCompareMode {
                        Canvas { ctx, size in
                            for lbl in viewportController.projectedLabels where lbl.isAssembledCallout {
                                guard let anchor = lbl.anchorPoint else { continue }
                                let isSel = (lbl.id == activePart?.id)
                                let isHov = (lbl.id == viewportController.hoveredPartID)
                                let edgeX = lbl.point.x + (lbl.side < 0 ? 52 : -52)
                                let clampedEnd = CGPoint(
                                    x: max(20, min(size.width - 20, edgeX)),
                                    y: max(36, min(size.height - 62, lbl.point.y))
                                )
                                let elbowX = lbl.side < 0 ? max(anchor.x - 18, clampedEnd.x + 14) : min(anchor.x + 18, clampedEnd.x - 14)
                                let lineColor: Color = isSel
                                    ? Color(red: 0.42, green: 0.72, blue: 1.0, opacity: 0.92)
                                    : Color.white.opacity(isHov ? 0.78 : 0.28)
                                let path = Path { p in
                                    p.move(to: anchor)
                                    p.addLine(to: CGPoint(x: elbowX, y: clampedEnd.y))
                                    p.addLine(to: clampedEnd)
                                }
                                ctx.stroke(path, with: .color(lineColor), lineWidth: isSel ? 1.2 : 0.8)
                                let dotR: CGFloat = isSel ? 3.2 : 2.1
                                ctx.fill(
                                    Path(ellipseIn: CGRect(x: anchor.x - dotR, y: anchor.y - dotR, width: dotR * 2, height: dotR * 2)),
                                    with: .color(isSel ? Color(red: 0.48, green: 0.78, blue: 1.0) : Color.white.opacity(isHov ? 0.92 : 0.55))
                                )
                            }
                        }
                        .allowsHitTesting(false)
                    }

                    // Projected 3D->2D component / fleet labels
                    GeometryReader { geo in
                        ForEach(viewportController.projectedLabels) { lbl in
                            let isSel = !scaleCompareMode && (lbl.id == activePart?.id)
                            let isHov = !scaleCompareMode && (lbl.id == viewportController.hoveredPartID)
                            Button {
                                if scaleCompareMode, let rid = SpaceXRocketID(rawValue: lbl.id) {
                                    vm.activeSpaceXRocket = SpaceXCatalog.rocket(id: rid)
                                    scaleCompareMode = false
                                } else {
                                    withAnimation(.easeOut(duration: 0.18)) {
                                        selectedPartID = lbl.id
                                    }
                                }
                            } label: {
                                VStack(spacing: 1) {
                                    Text(lbl.text)
                                        .font(.system(size: lbl.isAssembledCallout ? 10 : 10.5, weight: isSel ? .semibold : .medium, design: .rounded))
                                        .foregroundStyle(isSel ? Color(red: 0.70, green: 0.87, blue: 1.0) : .white.opacity(isHov ? 0.96 : 0.80))
                                        .lineLimit(1)
                                    if let sub = lbl.subtext {
                                        Text(sub)
                                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                                            .foregroundStyle(.white.opacity(0.55))
                                    }
                                }
                                .padding(.horizontal, isSel ? 9 : 7)
                                .padding(.vertical, 3)
                                .background(
                                    Capsule()
                                        .fill(isSel ? accentBlue.opacity(0.24) : Color.black.opacity(isHov ? 0.62 : 0.42))
                                )
                                .overlay(
                                    Capsule()
                                        .strokeBorder(isSel ? accentBlue.opacity(0.80) : .white.opacity(isHov ? 0.30 : 0.12), lineWidth: isSel ? 1.0 : 0.5)
                                )
                            }
                            .buttonStyle(.plain)
                            .position(
                                x: max(68, min(geo.size.width - 68, lbl.point.x)),
                                y: max(36, min(geo.size.height - 62, lbl.point.y))
                            )
                        }
                    }

                    // Top subtle hint pill & isolation banner
                    VStack {
                        HStack {
                            Spacer()
                            if let isoID = isolatedPartID, let isoPart = rocket.hotspots.first(where: { $0.id == isoID }) {
                                HStack(spacing: 8) {
                                    Circle().fill(accentBlue).frame(width: 6, height: 6)
                                    Text("Isolating \(isoPart.label)")
                                        .font(.system(size: 10.5, weight: .semibold))
                                    Button {
                                        withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                                            isolatedPartID = nil
                                        }
                                    } label: {
                                        Text("Show all")
                                            .font(.system(size: 10, weight: .bold))
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 2.5)
                                            .background(.white.opacity(0.16), in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 5)
                                .background(Color.black.opacity(0.62), in: Capsule())
                                .overlay(Capsule().strokeBorder(accentBlue.opacity(0.5), lineWidth: 0.8))
                            } else {
                                Text(scaleCompareMode
                                     ? "Drag to orbit · Scroll to zoom · Click any vehicle to inspect"
                                     : "Drag to orbit · Scroll to zoom · Click component · Double-click to isolate")
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.55))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 5)
                                    .background(Color.black.opacity(0.35), in: Capsule())
                            }
                            Spacer()
                        }
                        .padding(.top, 10)
                        Spacer()

                        // Bottom Floating Exploded-View & Camera Control Pill
                        bottomViewportControlPill(activePartID: activePart?.id)
                            .padding(.bottom, 12)
                            .padding(.horizontal, 14)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(.white.opacity(0.14), lineWidth: 0.7)
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                // Right Component & Vehicle Inspector Panel (hidden in Scale Lineup for wide fleet panorama)
                if !scaleCompareMode {
                    vehicleAndComponentInspector(rocket: rocket, activePart: activePart)
                        .frame(width: 312)
                }
            }
        }
    }

    private func bottomViewportControlPill(activePartID: String?) -> some View {
        HStack(spacing: 10) {
            if !scaleCompareMode {
                let isExploded = explodeAmount >= 0.5
                Button {
                    withAnimation(.easeInOut(duration: 0.35)) {
                        isolatedPartID = nil
                        explodeAmount = isExploded ? 0.0 : 1.0
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: isExploded ? "square.3.layers.3d.down.right" : "square.3.layers.3d")
                            .font(.system(size: 12, weight: .semibold))
                        Text(isExploded ? "Assemble" : "Explode")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(isExploded ? accentBlue.opacity(0.24) : Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(isExploded ? accentBlue.opacity(0.65) : .white.opacity(0.14), lineWidth: 0.7)
                    )
                    .foregroundStyle(.white)
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text("Exploded view")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.75))
                        Spacer()
                        Text("\(Int((explodeAmount * 100).rounded()))%")
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(accentBlue)
                    }
                    Slider(value: Binding(
                        get: { explodeAmount },
                        set: { newVal in
                            if isolatedPartID != nil { isolatedPartID = nil }
                            explodeAmount = newVal
                        }
                    ), in: 0...1)
                    .tint(accentBlue)
                    .controlSize(.mini)
                }
                .frame(minWidth: 150, maxWidth: 215)

                Divider().frame(height: 20).background(.white.opacity(0.18))
            }

            // Labels toggle, Focus component & Camera controls
            HStack(spacing: 4) {
                if !scaleCompareMode {
                    cameraIconButton(
                        showAssembledLabels ? "tag.fill" : "tag",
                        active: showAssembledLabels,
                        help: showAssembledLabels ? "Hide component callouts" : "Show component callouts"
                    ) {
                        showAssembledLabels.toggle()
                    }
                    if explodeAmount < 0.08 && isolatedPartID == nil {
                        cameraIconButton(
                            "scope",
                            active: viewportController.isFocusedOnPart,
                            help: viewportController.isFocusedOnPart ? "Unfocus component" : "Focus selected component"
                        ) {
                            if viewportController.isFocusedOnPart {
                                viewportController.clearFocus()
                            } else {
                                viewportController.focusPart(id: activePartID)
                            }
                        }
                    }
                    Divider().frame(height: 16).background(.white.opacity(0.14)).padding(.horizontal, 2)
                }
                cameraIconButton("minus", help: "Zoom out") { viewportController.zoomOut() }
                cameraIconButton("plus", help: "Zoom in") { viewportController.zoomIn() }
                cameraIconButton("rotate.right", help: "Rotate 45°") { viewportController.rotateRight() }
                cameraIconButton(
                    "arrow.trianglehead.2.clockwise.rotate.90",
                    active: viewportController.isAutoSpinning,
                    help: viewportController.isAutoSpinning ? "Stop turntable spin" : "Start turntable spin"
                ) {
                    viewportController.toggleAutoSpin()
                }
                cameraIconButton("arrow.counterclockwise", help: "Reset camera") { viewportController.resetCamera() }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .background(Color.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(.white.opacity(0.18), lineWidth: 0.7)
        )
        .shadow(color: .black.opacity(0.45), radius: 18, y: 8)
    }

    private func cameraIconButton(_ systemImage: String, active: Bool = false, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 11.5, weight: .semibold))
                .frame(width: 26, height: 26)
                .background(active ? accentBlue.opacity(0.32) : Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .foregroundStyle(active ? Color(red: 0.72, green: 0.88, blue: 1.0) : .white.opacity(0.85))
        }
        .buttonStyle(.plain)
        .help(help)
    }

    // MARK: - Right Inspector Panel (Vehicle Specs + Overview / In-Flight Component Card)

    private func vehicleAndComponentInspector(rocket: SpaceXRocket, activePart: SpaceXStageHotspot?) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            // Compact Vehicle Header & Core Specs
            VStack(alignment: .leading, spacing: 6) {
                Text(rocket.era.uppercased())
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.48))

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                    monoStat("HEIGHT", String(format: "%.1f m", rocket.heightMeters))
                    monoStat(rocket.widthLabel, String(format: "%.1f m", rocket.diameterMeters))
                    monoStat("THRUST", rocket.thrustKN)
                    monoStat("PAYLOAD", rocket.payloadLEO)
                }

                HStack(spacing: 6) {
                    metaBadge(rocket.propellant)
                    metaBadge(rocket.reusability)
                }
            }

            // Component Detail Card (with Stage badge, Overview | In flight tabs, Metrics & Isolate button)
            if let part = activePart {
                let partIdx = rocket.hotspots.firstIndex(of: part) ?? 0
                let isIsolated = (isolatedPartID == part.id)

                VStack(alignment: .leading, spacing: 10) {
                    // Section badge + component stepper
                    HStack(spacing: 6) {
                        Circle()
                            .fill(accentBlue)
                            .frame(width: 6, height: 6)
                        Text(part.section)
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .tracking(1.0)
                            .foregroundStyle(accentBlue)
                        Spacer()
                        Text("\(partIdx + 1)/\(rocket.hotspots.count)")
                            .font(.system(size: 9, weight: .semibold, design: .monospaced))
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
                            .font(.system(size: 17, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                        Text(part.subtitle)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.white.opacity(0.55))
                    }

                    // Overview | In flight underline tabs
                    HStack(spacing: 16) {
                        ForEach(ComponentInspectorTab.allCases, id: \.self) { tab in
                            let sel = (inspectorTab == tab)
                            Button {
                                withAnimation(.easeOut(duration: 0.16)) {
                                    inspectorTab = tab
                                }
                            } label: {
                                VStack(spacing: 5) {
                                    Text(tab.rawValue)
                                        .font(.system(size: 11.5, weight: sel ? .semibold : .medium))
                                        .foregroundStyle(sel ? .white : .white.opacity(0.50))
                                    Rectangle()
                                        .fill(sel ? accentBlue : Color.clear)
                                        .frame(height: 2)
                                }
                                .fixedSize(horizontal: true, vertical: false)
                            }
                            .buttonStyle(.plain)
                        }
                        Spacer()
                    }
                    .overlay(alignment: .bottom) {
                        Rectangle().fill(.white.opacity(0.10)).frame(height: 1)
                    }

                    // Tab Body
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(inspectorTab == .overview ? part.specs : part.inFlight)
                                .font(.system(size: 11.5))
                                .lineSpacing(2.5)
                                .foregroundStyle(.white.opacity(0.84))
                                .fixedSize(horizontal: false, vertical: true)

                            if !part.metrics.isEmpty {
                                HStack(spacing: 6) {
                                    ForEach(part.metrics, id: \.label) { m in
                                        monoStat(m.label.uppercased(), m.value)
                                    }
                                }
                            }
                        }
                    }

                    // Focus + Isolate Component Action Row
                    HStack(spacing: 8) {
                        if explodeAmount < 0.08 && isolatedPartID == nil {
                            Button {
                                if viewportController.isFocusedOnPart {
                                    viewportController.clearFocus()
                                } else {
                                    viewportController.focusPart(id: part.id)
                                }
                            } label: {
                                Image(systemName: "scope")
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .frame(width: 34, height: 32)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(viewportController.isFocusedOnPart ? accentBlue.opacity(0.28) : Color.white.opacity(0.08))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .strokeBorder(viewportController.isFocusedOnPart ? accentBlue.opacity(0.80) : .white.opacity(0.16), lineWidth: 0.8)
                                    )
                                    .foregroundStyle(.white)
                            }
                            .buttonStyle(.plain)
                            .help(viewportController.isFocusedOnPart ? "Unfocus component" : "Focus component in assembled view")
                        }

                        Button {
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                                isolatedPartID = isIsolated ? nil : part.id
                            }
                        } label: {
                            HStack(spacing: 7) {
                                Image(systemName: isIsolated ? "square.grid.2x2" : "cube")
                                    .font(.system(size: 12, weight: .semibold))
                                Text(isIsolated ? "Show all components" : "Isolate component")
                                    .font(.system(size: 11.5, weight: .semibold))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(isIsolated ? accentBlue.opacity(0.28) : Color.white.opacity(0.08))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(isIsolated ? accentBlue.opacity(0.80) : .white.opacity(0.16), lineWidth: 0.8)
                            )
                            .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(.white.opacity(0.14), lineWidth: 0.7)
                )
            }

            // Secondary navigation to live 3D Flight Profile
            Button {
                vm.selectSpaceXFlightVehicle(SpaceXFlightVehicle.from(rocketID: rocket.id))
                flightController.scrub(to: 0.0)
                flightController.isPlaying = true
                vm.spaceXTab = .flightProfile
            } label: {
                Label("Watch Live Flight Profile", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                    .font(.system(size: 11.5, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .foregroundStyle(.black)
            }
            .buttonStyle(.plain)
        }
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

    private func metaBadge(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
            .foregroundStyle(.white.opacity(0.72))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(.white.opacity(0.06), in: Capsule())
    }

    private func monoStat(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.45))
            Text(value)
                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}
