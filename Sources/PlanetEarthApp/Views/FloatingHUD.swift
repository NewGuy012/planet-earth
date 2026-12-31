import SwiftUI
import AtlasCore

struct TopFloatingCapsule: View {
    @Bindable var vm: AtlasViewModel

    var body: some View {
        HStack(spacing: 10) {
            // Solar System Picker (Sun, 8 Planets, and nested Moons)
            Menu {
                ForEach(SolarSystemCatalog.primaryBodies) { body in
                    let moons = SolarSystemCatalog.moons(of: body.id)
                    if moons.isEmpty {
                        Button {
                            vm.switchBody(body)
                        } label: {
                            Label(body.name, systemImage: body.isStar ? "sun.max.fill" : "globe")
                        }
                    } else {
                        Menu(body.name) {
                            Button("Explore \(body.name)") { vm.switchBody(body) }
                            Divider()
                            ForEach(moons) { moon in
                                Button("◦ \(moon.name)") { vm.switchBody(moon) }
                            }
                        }
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color(red: Double(vm.activeBody.accentTint.x), green: Double(vm.activeBody.accentTint.y), blue: Double(vm.activeBody.accentTint.z)))
                        .frame(width: 8, height: 8)
                    Text(vm.activeBody.name)
                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(.white.opacity(0.08), in: Capsule())
            }
            .menuStyle(.borderlessButton)
            .fixedSize()

            Divider().frame(height: 16).background(.white.opacity(0.2))

            // Mode Switcher
            HStack(spacing: 3) {
                modeButton("Explore", systemImage: "globe.americas", isActive: isExplore) {
                    vm.setMode(.explore)
                }
                modeButton("Measure", systemImage: "ruler", isActive: isMeasure) {
                    vm.setMode(.measure(.distanceFlight))
                }
                if vm.activeBody.isEarth {
                    modeButton("Quiz", systemImage: "scope", isActive: isQuiz) {
                        vm.setMode(.quiz(vm.quizMode))
                    }
                }
            }

            // Map Projection Picker
            if vm.activeBody.supportsFlatProjections {
                Divider().frame(height: 16).background(.white.opacity(0.2))
                Menu {
                    ForEach(MapProjection.allCases) { proj in
                        Button {
                            vm.setProjection(proj)
                        } label: {
                            HStack {
                                Text("\(proj.title) — \(proj.badge)")
                                if proj == vm.projection {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: vm.projection == .globe3D ? "globe" : "map")
                            .font(.system(size: 11))
                        Text(vm.projection.title)
                            .font(.system(size: 12, weight: .medium))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.white.opacity(0.07), in: Capsule())
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }

            Divider().frame(height: 16).background(.white.opacity(0.2))

            // Quick Search Trigger
            Button {
                vm.showSearch = true
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11.5, weight: .medium))
                    Text("⌘K")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(.white.opacity(0.06), in: Capsule())
            }
            .buttonStyle(.plain)
            .help("Search countries, planets, wonders, NASA missions & constellations (⌘K)")

            // Compact Discovery Progress Chip
            if vm.activeBody.isEarth && !isQuiz {
                Text("\(vm.progress.discoveredCountryISOs.count)/195")
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.cyan.opacity(0.9))
                    .padding(.horizontal, 6)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .atlasGlassCapsule()
        .foregroundStyle(.white)
    }

    private var isExplore: Bool { if case .explore = vm.mode { true } else { false } }
    private var isMeasure: Bool { if case .measure = vm.mode { true } else { false } }
    private var isQuiz: Bool { if case .quiz = vm.mode { true } else { false } }

    private func modeButton(_ title: String, systemImage: String, isActive: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: 10.5))
                Text(title)
                    .font(.system(size: 11.5, weight: isActive ? .semibold : .medium))
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(isActive ? Color.white.opacity(0.20) : Color.clear, in: Capsule())
            .foregroundStyle(isActive ? .white : .white.opacity(0.72))
        }
        .buttonStyle(.plain)
    }
}

struct BottomLayerDock: View {
    @Bindable var vm: AtlasViewModel

    var body: some View {
        HStack(spacing: 4) {
            if vm.activeBody.capabilities.contains(.borders) {
                layerPill("Borders", icon: "map.circle", isOn: vm.overlays.borders) { vm.toggleBorders() }
            }
            if vm.activeBody.capabilities.contains(.terrain) {
                layerPill("Terrain", icon: "mountain.2", isOn: vm.overlays.terrain) { vm.toggleTerrain() }
            }
            if vm.activeBody.capabilities.contains(.weather) {
                layerPill("Weather", icon: "cloud.sun", isOn: vm.overlays.weather) { vm.toggleWeather() }
            }
            if vm.activeBody.capabilities.contains(.timeZones) {
                layerPill("Zones", icon: "clock.badge.checkmark", isOn: vm.overlays.timeZones) { vm.toggleTimeZones() }
            }
            if vm.activeBody.capabilities.contains(.wonders) || vm.activeBody.capabilities.contains(.landmarks) {
                let label = vm.activeBody.isEarth ? "Wonders" : "Sites"
                layerPill(label, icon: "sparkles", isOn: vm.overlays.wonders) { vm.toggleWonders() }
            }
            if vm.activeBody.capabilities.contains(.moons) {
                layerPill("Moons", icon: "moon.circle", isOn: vm.overlays.moons) { vm.toggleMoons() }
            }
            if vm.activeBody.capabilities.contains(.spaceMissions) {
                layerPill("Missions", icon: "antenna.radiowaves.left.and.right", isOn: vm.overlays.spaceMissions) { vm.toggleSpaceMissions() }
            }
            layerPill("Stars", icon: "sparkle", isOn: vm.overlays.constellations) { vm.toggleConstellations() }
            if vm.activeBody.capabilities.contains(.dayNight) {
                layerPill("Day/Night", icon: "circle.lefthalf.filled", isOn: vm.overlays.dayNight) { vm.toggleDayNight() }
                Button {
                    vm.showSolarScrubber.toggle()
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 11))
                        .padding(6)
                        .background(vm.showSolarScrubber ? .white.opacity(0.22) : .white.opacity(0.06), in: Circle())
                }
                .buttonStyle(.plain)
                .help("Scrub Solar Time (Day/Night terminator)")
                .popover(isPresented: $vm.showSolarScrubber, arrowEdge: .top) {
                    SolarScrubberPopover(vm: vm)
                }
            }
            Divider().frame(height: 16).background(.white.opacity(0.18))
            Button {
                vm.resetView()
            } label: {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 11, weight: .medium))
                    .padding(6)
                    .background(.white.opacity(0.06), in: Circle())
            }
            .buttonStyle(.plain)
            .help("Reset camera view (⌘R)")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .atlasGlassCapsule()
        .foregroundStyle(.white)
    }

    private func layerPill(_ title: String, icon: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10.5))
                Text(title)
                    .font(.system(size: 11, weight: isOn ? .semibold : .regular))
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(isOn ? Color.cyan.opacity(0.24) : Color.clear, in: Capsule())
            .foregroundStyle(isOn ? .cyan : .white.opacity(0.72))
        }
        .buttonStyle(.plain)
    }
}

struct SolarScrubberPopover: View {
    @Bindable var vm: AtlasViewModel
    @State private var offsetHours: Double = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("SOLAR TIME")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(0.8)
                    .foregroundStyle(.secondary)
                Spacer()
                Text((vm.overlays.solarTimeOverride ?? .now).formatted(date: .abbreviated, time: .shortened))
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
            }
            Slider(value: $offsetHours, in: -12...12, step: 0.25) { _ in
                vm.setSolarOffsetHours(offsetHours)
            }
            HStack(spacing: 8) {
                Button(vm.isSolarPlaying ? "Pause" : "Play 24h") {
                    vm.toggleSolarPlayback()
                }
                .controlSize(.small)
                Button("Live UTC") {
                    offsetHours = 0
                    vm.setSolarOffsetHours(nil)
                }
                .controlSize(.small)
            }
        }
        .padding(14)
        .frame(width: 260)
    }
}

struct HoverStatusPill: View {
    @Bindable var vm: AtlasViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if vm.overlays.weather && vm.activeBody.capabilities.contains(.weather) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(weatherDotColor)
                        .frame(width: 6, height: 6)
                    Text(vm.weatherStatus.label)
                        .font(.system(size: 10.5, weight: .medium))
                    Text("· NASA IMERG + Open-Meteo")
                        .font(.system(size: 9.5))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .atlasGlassCapsule()
            }

            if let label = vm.hoverLabel {
                HStack(spacing: 6) {
                    Text(label)
                        .font(.system(size: 12, weight: .semibold))
                    if let sub = vm.hoverSublabel {
                        Text(sub)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.cyan.opacity(0.92))
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .atlasGlassCapsule()
            }
        }
        .foregroundStyle(.white)
        .allowsHitTesting(false)
    }

    private var weatherDotColor: Color {
        switch vm.weatherStatus {
        case .live: .green
        case .loading: .yellow
        case .offlineFallback: .orange
        case .idle: .gray
        }
    }
}

struct ProjectedMarkersOverlay: View {
    @Bindable var vm: AtlasViewModel

    var body: some View {
        ZStack {
            ForEach(vm.markers) { marker in
                markerView(marker)
                    .position(marker.screenPoint)
            }
        }
        .allowsHitTesting(true)
    }

    @ViewBuilder
    private func markerView(_ m: ProjectedMarker) -> some View {
        switch m.kind {
        case .microstate:
            Button { vm.selectMarker(m) } label: {
                Circle()
                    .fill(.cyan.opacity(0.85))
                    .frame(width: 5.5, height: 5.5)
                    .padding(4)
            }
            .buttonStyle(.plain)
            .help(m.label)

        case .landmark(let lm):
            Button { vm.selectMarker(m) } label: {
                HStack(spacing: 3) {
                    Image(systemName: lm.era == .ancient ? "sparkle" : (lm.era == .modern ? "diamond.fill" : "mappin.circle.fill"))
                        .font(.system(size: 8.5))
                        .foregroundStyle(lm.era == .ancient ? .yellow : (lm.era == .modern ? .mint : .orange))
                    if vm.renderer.distance < 2.15 || !vm.activeBody.isEarth {
                        Text(lm.name.components(separatedBy: " (").first ?? lm.name)
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.92))
                            .lineLimit(1)
                    }
                }
                .padding(.horizontal, vm.renderer.distance < 2.15 || !vm.activeBody.isEarth ? 5 : 3.5)
                .padding(.vertical, vm.renderer.distance < 2.15 || !vm.activeBody.isEarth ? 2 : 3.5)
                .background(.black.opacity(0.62), in: Capsule())
            }
            .buttonStyle(.plain)
            .help(lm.name)

        case .moon(let moon):
            Button { vm.selectMarker(m) } label: {
                HStack(spacing: 4) {
                    Circle()
                        .fill(Color(red: Double(moon.accentTint.x), green: Double(moon.accentTint.y), blue: Double(moon.accentTint.z)))
                        .frame(width: 6, height: 6)
                    Text(moon.name)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.9))
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 2.5)
                .background(.black.opacity(0.62), in: Capsule())
                .overlay(Capsule().strokeBorder(.white.opacity(0.18), lineWidth: 0.5))
            }
            .buttonStyle(.plain)

        case .mission(let msn):
            Button { vm.selectMarker(m) } label: {
                HStack(spacing: 4) {
                    Image(systemName: msn.id == "jwst" ? "hexagon.fill" : (msn.orbitKind == .deepSpaceVector ? "paperplane.fill" : "dot.radiowaves.left.and.right"))
                        .font(.system(size: 8.5))
                        .foregroundStyle(Color(red: Double(msn.accentColor.x), green: Double(msn.accentColor.y), blue: Double(msn.accentColor.z)))
                    Text(msn.shortLabel)
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.92))
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 2.5)
                .background(.black.opacity(0.68), in: Capsule())
                .overlay(Capsule().strokeBorder(.white.opacity(0.22), lineWidth: 0.5))
            }
            .buttonStyle(.plain)

        case .constellation:
            Button { vm.selectMarker(m) } label: {
                Text(m.label)
                    .font(.system(size: 8.5, weight: .medium, design: .rounded))
                    .tracking(1.6)
                    .foregroundStyle(.white.opacity(0.42))
            }
            .buttonStyle(.plain)

        case .spaceXPad:
            Button { vm.selectMarker(m) } label: {
                HStack(spacing: 3) {
                    Image(systemName: "arrow.up.forward")
                        .font(.system(size: 8, weight: .bold))
                    Text(m.label)
                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                }
                .foregroundStyle(.white.opacity(0.92))
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(.black.opacity(0.75), in: Capsule())
                .overlay(Capsule().strokeBorder(.white.opacity(0.45), lineWidth: 0.6))
            }
            .buttonStyle(.plain)

        case .measurePoint(let idx):
            Text("\(idx + 1)")
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .foregroundStyle(.black)
                .frame(width: 18, height: 18)
                .background(Color.cyan, in: Circle())
                .overlay(Circle().stroke(.white, lineWidth: 1))
        }
    }
}
