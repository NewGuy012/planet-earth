import SwiftUI
import AtlasCore

enum FloatingToolbarAnchor {
    case top(inset: CGFloat)
    case bottom(inset: CGFloat)

    var edge: Edge.Set {
        switch self {
        case .top: .top
        case .bottom: .bottom
        }
    }

    var inset: CGFloat {
        switch self {
        case .top(let inset), .bottom(let inset): inset
        }
    }

    func clampedOffset(
        _ offset: CGSize,
        toolbarSize: CGSize,
        containerSize: CGSize,
        margin: CGFloat = 12
    ) -> CGSize {
        guard containerSize.width > 0, containerSize.height > 0,
              toolbarSize.width > 0, toolbarSize.height > 0 else {
            return offset
        }

        let maxX = max(0, (containerSize.width - toolbarSize.width) / 2 - margin)
        let clampedX = min(max(offset.width, -maxX), maxX)

        let minY: CGFloat
        let maxY: CGFloat
        switch self {
        case .top(let inset):
            minY = margin - inset
            maxY = max(minY, containerSize.height - margin - inset - toolbarSize.height)
        case .bottom(let inset):
            maxY = inset - margin
            minY = min(maxY, -(containerSize.height - inset - margin - toolbarSize.height))
        }
        let clampedY = min(max(offset.height, minY), maxY)
        return CGSize(width: clampedX, height: clampedY)
    }
}

struct ToolbarDragHandle: View {
    let isDragging: Bool
    let onReset: () -> Void
    @State private var isHovering = false

    var body: some View {
        VStack(spacing: 2.5) {
            ForEach(0..<3, id: \.self) { _ in
                HStack(spacing: 2.5) {
                    Circle().frame(width: 2.2, height: 2.2)
                    Circle().frame(width: 2.2, height: 2.2)
                }
            }
        }
        .foregroundStyle(.white.opacity(isDragging ? 0.85 : (isHovering ? 0.65 : 0.30)))
        .padding(.horizontal, 3)
        .padding(.vertical, 5)
        .contentShape(Rectangle())
        .onHover { isHovering = $0 }
        .pointerStyle(isDragging ? .grabActive : .grabIdle)
        .onTapGesture(count: 2, perform: onReset)
        .help("Drag to move · Double-click to reset position")
        .accessibilityLabel("Drag toolbar")
        .accessibilityHint("Drag to reposition, or double-click to reset position")
    }
}

struct DraggableFloatingToolbar<Content: View>: View {
    let anchor: FloatingToolbarAnchor
    let containerSize: CGSize
    let coordinateSpace: String
    let trailingPadding: CGFloat
    let verticalPadding: CGFloat
    let onBringToFront: () -> Void
    var onSizeChange: ((CGSize) -> Void)? = nil
    @ViewBuilder let content: () -> Content

    @State private var storedOffset: CGSize = .zero
    @GestureState private var liveTranslation: CGSize? = nil
    @State private var toolbarSize: CGSize = .zero

    private var isDragging: Bool { liveTranslation != nil }

    private var effectiveOffset: CGSize {
        let delta = liveTranslation ?? .zero
        return anchor.clampedOffset(
            CGSize(width: storedOffset.width + delta.width, height: storedOffset.height + delta.height),
            toolbarSize: toolbarSize,
            containerSize: containerSize
        )
    }

    var body: some View {
        VStack {
            if case .bottom = anchor { Spacer() }
            HStack(spacing: 4) {
                ToolbarDragHandle(isDragging: isDragging, onReset: resetPosition)
                content()
            }
            .fixedSize()
            .padding(.leading, 9)
            .padding(.trailing, trailingPadding)
            .padding(.vertical, verticalPadding)
            .atlasGlassCapsule()
            .foregroundStyle(.white)
            .contentShape(Capsule())
            .onGeometryChange(for: CGSize.self) { $0.size } action: { newSize in
                toolbarSize = newSize
                onSizeChange?(newSize)
                clampStoredOffset()
            }
            .pointerStyle(isDragging ? .grabActive : nil)
            .gesture(dragGesture)
            .offset(effectiveOffset)
            .padding(anchor.edge, anchor.inset)
            if case .top = anchor { Spacer() }
        }
        .onChange(of: containerSize) { _, _ in
            clampStoredOffset()
        }
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 5, coordinateSpace: .named(coordinateSpace))
            .updating($liveTranslation) { value, state, _ in
                state = value.translation
            }
            .onChanged { _ in
                onBringToFront()
            }
            .onEnded { value in
                storedOffset = anchor.clampedOffset(
                    CGSize(width: storedOffset.width + value.translation.width, height: storedOffset.height + value.translation.height),
                    toolbarSize: toolbarSize,
                    containerSize: containerSize
                )
            }
    }

    private func clampStoredOffset() {
        let clamped = anchor.clampedOffset(storedOffset, toolbarSize: toolbarSize, containerSize: containerSize)
        if clamped != storedOffset {
            storedOffset = clamped
        }
    }

    private func resetPosition() {
        guard storedOffset != .zero else { return }
        withAnimation(.spring(response: 0.30, dampingFraction: 0.85)) {
            storedOffset = .zero
        }
    }
}

struct TopFloatingCapsule: View {
    @Bindable var vm: AtlasViewModel
    @State private var showBodyPicker: Bool = false
    @State private var isHoveringSearch: Bool = false

    var body: some View {
        HStack(spacing: 10) {
            // Solar System Picker (clicking any planet goes straight to it; moons sit cleanly inline)
            Button {
                showBodyPicker.toggle()
            } label: {
                HStack(spacing: 6) {
                    if vm.isSolarSystemView {
                        Image(systemName: "sparkles")
                            .scaledFont(size: 10.5, weight: .semibold)
                            .foregroundStyle(.cyan)
                    } else {
                        Circle()
                            .fill(Color(rgb: vm.activeBody.accentTint))
                            .frame(width: 8, height: 8)
                    }
                    Text(vm.isSolarSystemView ? "Solar System" : vm.activeBody.name)
                        .scaledFont(size: 12.5, weight: .semibold, design: .rounded)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                    Image(systemName: "chevron.down")
                        .scaledFont(size: 9, weight: .semibold)
                        .foregroundStyle(.secondary)
                }
                .fixedSize()
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(.white.opacity(showBodyPicker ? 0.16 : 0.08), in: Capsule())
            }
            .buttonStyle(.plain)
            .popover(isPresented: $showBodyPicker, arrowEdge: .bottom) {
                SolarSystemPickerPopover(vm: vm, isPresented: $showBodyPicker)
            }

            if !vm.isSolarSystemView {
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
                                .scaledFont(size: 11)
                            Text(vm.projection.title)
                                .scaledFont(size: 12, weight: .medium)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                            Image(systemName: "chevron.down")
                                .scaledFont(size: 9, weight: .semibold)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.white.opacity(0.07), in: Capsule())
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                }
            }

            Divider().frame(height: 16).background(.white.opacity(0.2))

            // Quick Search Bar Trigger
            Button {
                vm.showSearch = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .scaledFont(size: 11, weight: .medium)
                        .foregroundStyle(.white.opacity(isHoveringSearch ? 0.88 : 0.65))
                    Text("Search…")
                        .scaledFont(size: 11.5, weight: .regular)
                        .foregroundStyle(.white.opacity(isHoveringSearch ? 0.72 : 0.48))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: 16)
                    Text("⌘K")
                        .scaledFont(size: 9.5, weight: .semibold, design: .rounded)
                        .foregroundStyle(.white.opacity(isHoveringSearch ? 0.75 : 0.55))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(.white.opacity(0.08), in: Capsule())
                }
                .padding(.leading, 9)
                .padding(.trailing, 5)
                .padding(.vertical, 4)
                .frame(width: 168)
                .background(.white.opacity(isHoveringSearch ? 0.11 : 0.065), in: Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(.white.opacity(isHoveringSearch ? 0.24 : 0.13), lineWidth: 0.6)
                )
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                withAnimation(.easeOut(duration: 0.15)) {
                    isHoveringSearch = hovering
                }
            }
            .help("Search countries, planets, wonders, NASA missions & constellations (⌘K)")
            .accessibilityLabel("Quick Search")

            // Compact Discovery Progress Chip
            if !vm.isSolarSystemView && vm.activeBody.isEarth && !isQuiz {
                Text("\(vm.progress.discoveredCountryISOs.count)/195")
                    .scaledFont(size: 10.5, weight: .semibold, design: .monospaced)
                    .foregroundStyle(.cyan.opacity(0.9))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 6)
            }
        }
    }

    private var isExplore: Bool { if case .explore = vm.mode { true } else { false } }
    private var isMeasure: Bool { if case .measure = vm.mode { true } else { false } }
    private var isQuiz: Bool { if case .quiz = vm.mode { true } else { false } }

    private func modeButton(_ title: String, systemImage: String, isActive: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: systemImage)
                    .scaledFont(size: 10.5)
                Text(title)
                    .scaledFont(size: 11.5, weight: isActive ? .semibold : .medium)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .fixedSize()
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(isActive ? Color.white.opacity(0.20) : Color.clear, in: Capsule())
            .foregroundStyle(isActive ? .white : .white.opacity(0.72))
        }
        .buttonStyle(.plain)
    }
}

struct BottomLayerDock: View {
    private enum DockGroup: Equatable { case map, space, orrery }

    @Environment(\.uiFontScale) private var fontScale
    @Bindable var vm: AtlasViewModel
    @State private var openGroup: DockGroup?

    private var upScale: CGFloat { max(1.0, fontScale) }

    private var hasMapControls: Bool {
        let caps = vm.activeBody.capabilities
        return caps.contains(.borders) || caps.contains(.countries) || caps.contains(.terrain) || caps.contains(.weather)
            || caps.contains(.timeZones) || caps.contains(.landmarks)
    }

    private var hasLocalMissions: Bool {
        !SpaceMissionCatalog.missions(for: vm.activeBody.id, includeSecondary: false).isEmpty
    }

    private var activeParentBody: PlanetaryBody? {
        guard vm.activeBody.kind == .moon, let parentID = vm.activeBody.parentID else { return nil }
        return SolarSystemCatalog.byID[parentID]
    }

    private var mapActiveCount: Int {
        let caps = vm.activeBody.capabilities
        return [
            caps.contains(.borders) && vm.overlays.borders,
            caps.contains(.countries) && vm.overlays.countryMap,
            caps.contains(.terrain) && vm.overlays.terrain,
            caps.contains(.weather) && vm.overlays.weather,
            caps.contains(.timeZones) && vm.overlays.timeZones,
            caps.contains(.landmarks) && vm.overlays.wonders
        ].filter { $0 }.count
    }

    private var spaceActiveCount: Int {
        if vm.isSolarSystemView {
            return [vm.overlays.missions, vm.overlays.constellations, vm.overlays.dayNight].filter { $0 }.count
        }
        return [
            vm.activeBody.capabilities.contains(.moons) && vm.overlays.moons,
            vm.activeBody.capabilities.contains(.moons) && vm.overlays.moons && vm.overlays.moonLabels,
            activeParentBody != nil && vm.overlays.parentBody,
            activeParentBody != nil && vm.overlays.parentBody && vm.overlays.moonLabels,
            hasLocalMissions && vm.overlays.missions,
            vm.overlays.constellations,
            vm.overlays.interiorCutaway,
            vm.isEarthEclipseActive
        ].filter { $0 }.count
    }

    private var orreryActiveCount: Int {
        [
            vm.overlays.solarZones,
            vm.overlays.marsLaunchWindow,
            vm.isSolarEventActive,
            vm.isSizeLineupActive
        ].filter { $0 }.count
    }

    private var solarPlaybackPill: (title: String, icon: String, isOn: Bool) {
        if vm.isSolarEventActive {
            return (
                vm.solarEventState.isSweeping ? "Pause Sweep" : "Play Sweep",
                vm.solarEventState.isSweeping ? "pause.fill" : "play.fill",
                vm.solarEventState.isSweeping
            )
        }
        if vm.isSizeLineupActive {
            return ("Play Orbits", "play.fill", false)
        }
        return (
            vm.isSolarSystemPaused ? "Play Orbits" : "Pause Orbits",
            vm.isSolarSystemPaused ? "play.fill" : "pause.fill",
            !vm.isSolarSystemPaused
        )
    }

    var body: some View {
        HStack(spacing: 4) {
            if vm.isSolarSystemView {
                let playback = solarPlaybackPill
                layerPill(
                    playback.title,
                    icon: playback.icon,
                    isOn: playback.isOn
                ) {
                    vm.toggleSolarSystemPlayback()
                }
                groupDropdown(
                    .orrery,
                    title: "Orrery",
                    icon: "circle.dotted.circle",
                    activeCount: orreryActiveCount
                ) {
                    orreryPopoverContent
                }
                groupDropdown(
                    .space,
                    title: "Space",
                    icon: "sparkles",
                    activeCount: spaceActiveCount
                ) {
                    solarSpacePopoverContent
                }
            } else {
                if hasMapControls {
                    groupDropdown(
                        .map,
                        title: "Map",
                        icon: "map",
                        activeCount: mapActiveCount
                    ) {
                        mapPopoverContent
                    }
                }
                groupDropdown(
                    .space,
                    title: "Space",
                    icon: "sparkles",
                    activeCount: spaceActiveCount
                ) {
                    bodySpacePopoverContent
                }
                if vm.activeBody.capabilities.contains(.dayNight) {
                    lightingDropdownButton
                }
            }
            Divider().frame(height: 16).background(.white.opacity(0.18))
            if !vm.isSolarSystemView && vm.projection == .globe3D {
                layerPill("Rotate", icon: "arrow.trianglehead.2.clockwise.rotate.90", isOn: vm.overlays.autoRotate) {
                    vm.toggleAutoRotate()
                }
                .help("Toggle axial auto-rotation")
            }
            HStack(spacing: 2) {
                zoomIconButton("minus", label: "Zoom out") { vm.zoomOut() }
                zoomIconButton("plus", label: "Zoom in") { vm.zoomIn() }
            }
            .padding(2)
            .background(.white.opacity(0.06), in: Capsule())
            Button {
                vm.resetView()
            } label: {
                Image(systemName: "pin")
                    .scaledFont(size: 11, weight: .medium)
                    .padding(6)
                    .background(.white.opacity(0.06), in: Circle())
            }
            .buttonStyle(.plain)
            .help("Reset camera view (⌘R)")
        }
        .onChange(of: vm.isSolarSystemView) { _, _ in
            openGroup = nil
        }
    }

    // MARK: - Dropdown Triggers

    private func groupDropdown<Content: View>(
        _ group: DockGroup,
        title: String,
        icon: String,
        activeCount: Int,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        let isPresented = Binding<Bool>(
            get: { openGroup == group },
            set: { open in
                if open {
                    vm.showSolarScrubber = false
                    openGroup = group
                } else if openGroup == group {
                    openGroup = nil
                }
            }
        )
        let isHighlighted = openGroup == group || activeCount > 0
        return Button {
            isPresented.wrappedValue.toggle()
        } label: {
            dropdownLabel(title: title, icon: icon, activeCount: activeCount, isOpen: openGroup == group, isHighlighted: isHighlighted)
        }
        .buttonStyle(.plain)
        .popover(isPresented: isPresented, arrowEdge: .top) {
            VStack(alignment: .leading, spacing: 3) {
                popoverHeader(title.uppercased())
                content()
            }
            .padding(10)
            .frame(width: 232 * upScale)
        }
    }

    private var lightingDropdownButton: some View {
        let isOpen = vm.showSolarScrubber
        let isOn = vm.overlays.dayNight
        return Button {
            openGroup = nil
            vm.showSolarScrubber.toggle()
        } label: {
            dropdownLabel(title: "Lighting", icon: "circle.lefthalf.filled", activeCount: isOn ? 1 : 0, isOpen: isOpen, isHighlighted: isOpen || isOn)
        }
        .buttonStyle(.plain)
        .help("Day/Night lighting & solar time scrubber")
        .popover(isPresented: $vm.showSolarScrubber, arrowEdge: .top) {
            SolarScrubberPopover(vm: vm)
        }
    }

    private func dropdownLabel(title: String, icon: String, activeCount: Int, isOpen: Bool, isHighlighted: Bool) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .scaledFont(size: 10.5)
            Text(title)
                .scaledFont(size: 11, weight: isHighlighted ? .semibold : .medium)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
            if activeCount > 0 {
                Text("\(activeCount)")
                    .scaledFont(size: 9.5, weight: .bold, design: .monospaced)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 4.5)
                    .padding(.vertical, 1)
                    .background(Color.cyan.opacity(0.28), in: Capsule())
            }
            Image(systemName: "chevron.up")
                .scaledFont(size: 8.5, weight: .semibold)
                .foregroundStyle(isHighlighted ? Color.cyan.opacity(0.85) : .secondary)
                .rotationEffect(.degrees(isOpen ? 180 : 0))
        }
        .fixedSize()
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(isOpen ? Color.cyan.opacity(0.28) : (isHighlighted ? Color.cyan.opacity(0.16) : Color.clear), in: Capsule())
        .foregroundStyle(isHighlighted ? .cyan : .white.opacity(0.78))
    }

    // MARK: - Popover Groups

    @ViewBuilder
    private var mapPopoverContent: some View {
        let caps = vm.activeBody.capabilities
        if caps.contains(.borders) {
            popoverToggleRow("Borders", icon: "map.circle", shortcut: "⌘1", isOn: vm.overlays.borders) { vm.toggleBorders() }
        }
        if caps.contains(.countries) {
            popoverToggleRow("Country", icon: "map.fill", shortcut: nil, isOn: vm.overlays.countryMap) { vm.toggleCountryMap() }
        }
        if caps.contains(.terrain) {
            popoverToggleRow("Terrain", icon: "mountain.2", shortcut: "⌘2", isOn: vm.overlays.terrain) { vm.toggleTerrain() }
        }
        if caps.contains(.weather) {
            popoverToggleRow("Weather", icon: "cloud.sun", shortcut: "⌘3", isOn: vm.overlays.weather) { vm.toggleWeather() }
        }
        if caps.contains(.timeZones) {
            popoverToggleRow("Time Zones", icon: "clock.badge.checkmark", shortcut: "⌘4", isOn: vm.overlays.timeZones) { vm.toggleTimeZones() }
        }
        if caps.contains(.landmarks) {
            popoverToggleRow(vm.activeBody.isEarth ? "Wonders" : "Sites", icon: "sparkles", shortcut: "⌘5", isOn: vm.overlays.wonders) { vm.toggleWonders() }
        }
    }

    @ViewBuilder
    private var bodySpacePopoverContent: some View {
        if vm.activeBody.capabilities.contains(.moons) {
            popoverToggleRow("Moons", icon: "moon.circle", shortcut: nil, isOn: vm.overlays.moons) { vm.toggleMoons() }
            if vm.overlays.moons {
                popoverToggleRow("Moon Labels", icon: "tag", shortcut: nil, isOn: vm.overlays.moonLabels) { vm.toggleMoonLabels() }
            }
        }
        if let parent = activeParentBody {
            popoverToggleRow(
                parent.name,
                icon: parent.isEarth ? "globe.americas" : "circle.circle",
                shortcut: nil,
                isOn: vm.overlays.parentBody
            ) { vm.toggleParentBody() }
            if vm.overlays.parentBody {
                popoverToggleRow("\(parent.name) Label", icon: "tag", shortcut: nil, isOn: vm.overlays.moonLabels) { vm.toggleMoonLabels() }
            }
        }
        if hasLocalMissions {
            popoverToggleRow("Satellites", icon: "antenna.radiowaves.left.and.right", shortcut: "⌘8", isOn: vm.overlays.missions) { vm.toggleMissions() }
        }
        popoverToggleRow("Constellations", icon: "sparkle", shortcut: "⌘6", isOn: vm.overlays.constellations) { vm.toggleConstellations() }
        popoverToggleRow("Planetary Interior", icon: "circle.dashed.inset.filled", shortcut: "⌘9", isOn: vm.overlays.interiorCutaway) { vm.toggleInteriorCutaway() }
        if vm.activeBody.isEarth {
            Divider().background(.white.opacity(0.12)).padding(.vertical, 3)
            popoverToggleRow(
                "Solar Eclipse",
                icon: "circle.circle.fill",
                shortcut: nil,
                isOn: vm.isEarthEclipseActive && vm.solarEventState.preset == .solarEclipse
            ) { vm.toggleEarthEclipse(.solarEclipse) }
            popoverToggleRow(
                "Lunar Eclipse",
                icon: "moon.fill",
                shortcut: nil,
                isOn: vm.isEarthEclipseActive && vm.solarEventState.preset == .lunarEclipse
            ) { vm.toggleEarthEclipse(.lunarEclipse) }
        }
    }

    @ViewBuilder
    private var orreryPopoverContent: some View {
        popoverToggleRow("Zones & Belts", icon: "circle.dotted.circle", shortcut: nil, isOn: vm.overlays.solarZones) { vm.toggleSolarZones() }
        Divider().background(.white.opacity(0.12)).padding(.vertical, 3)
        popoverToggleRow("Eclipses & Alignments", icon: "circle.circle.fill", shortcut: nil, isOn: vm.isSolarEventActive) { vm.toggleSolarEvent() }
        popoverToggleRow("Size Lineup", icon: "circle.grid.2x2.fill", shortcut: nil, isOn: vm.isSizeLineupActive) { vm.toggleSizeLineup() }
        popoverToggleRow("Mars Window", icon: "arrow.triangle.swap", shortcut: nil, isOn: vm.overlays.marsLaunchWindow) { vm.toggleMarsLaunchWindow() }
    }

    @ViewBuilder
    private var solarSpacePopoverContent: some View {
        popoverToggleRow("Satellites", icon: "antenna.radiowaves.left.and.right", shortcut: "⌘8", isOn: vm.overlays.missions) { vm.toggleMissions() }
        popoverToggleRow("Constellations", icon: "sparkle", shortcut: "⌘6", isOn: vm.overlays.constellations) { vm.toggleConstellations() }
        popoverToggleRow("Day / Night", icon: "circle.lefthalf.filled", shortcut: "⌘7", isOn: vm.overlays.dayNight) { vm.toggleDayNight() }
    }

    private func popoverHeader(_ title: String) -> some View {
        Text(title)
            .scaledFont(size: 9, weight: .bold, design: .rounded)
            .tracking(0.9)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 8)
            .padding(.bottom, 3)
    }

    private func popoverToggleRow(
        _ title: String,
        icon: String,
        shortcut: String?,
        isOn: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .scaledFont(size: 11.5)
                    .foregroundStyle(isOn ? .cyan : .secondary)
                    .frame(width: 16 * upScale)
                Text(title)
                    .scaledFont(size: 12.5, weight: isOn ? .semibold : .medium)
                    .foregroundStyle(isOn ? .white : .white.opacity(0.84))
                Spacer()
                if let shortcut {
                    Text(shortcut)
                        .scaledFont(size: 9.5, weight: .semibold, design: .rounded)
                        .foregroundStyle(.secondary)
                }
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .scaledFont(size: 12)
                    .foregroundStyle(isOn ? .cyan : .white.opacity(0.28))
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(isOn ? Color.cyan.opacity(0.14) : Color.white.opacity(0.03), in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func layerPill(_ title: String, icon: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .scaledFont(size: 10.5)
                Text(title)
                    .scaledFont(size: 11, weight: isOn ? .semibold : .regular)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .fixedSize()
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(isOn ? Color.cyan.opacity(0.24) : Color.clear, in: Capsule())
            .foregroundStyle(isOn ? .cyan : .white.opacity(0.72))
        }
        .buttonStyle(.plain)
    }

    private func zoomIconButton(_ systemImage: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .scaledFont(size: 10.5, weight: .semibold)
                .foregroundStyle(.white.opacity(0.78))
                .frame(width: 22 * upScale, height: 22 * upScale)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel(label)
    }
}

struct PlanetCycleButton: View {
    enum Direction { case previous, next }
    let direction: Direction
    let targetBody: PlanetaryBody
    let action: () -> Void
    @State private var isHovering = false

    var body: some View {
        let isPrev = direction == .previous
        Button(action: action) {
            HStack(spacing: 6) {
                if isPrev {
                    chevron
                }
                if isHovering {
                    Circle()
                        .fill(Color(rgb: targetBody.accentTint))
                        .frame(width: 6, height: 6)
                    Text(targetBody.name)
                        .scaledFont(size: 11, weight: .semibold, design: .rounded)
                        .foregroundStyle(.white.opacity(0.92))
                        .lineLimit(1)
                }
                if !isPrev {
                    chevron
                }
            }
            .padding(.horizontal, isHovering ? 12 : 0)
            .frame(minWidth: 34, minHeight: 34)
            .background(
                Color.white.opacity(isHovering ? 0.14 : 0.05),
                in: Capsule()
            )
            .overlay(
                Capsule()
                    .strokeBorder(Color.white.opacity(isHovering ? 0.28 : 0.12), lineWidth: 0.6)
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.18)) {
                isHovering = hovering
            }
        }
        .help("\(isPrev ? "Previous" : "Next"): \(targetBody.name)")
        .accessibilityLabel("\(isPrev ? "Previous" : "Next") planet, \(targetBody.name)")
    }

    private var chevron: some View {
        Image(systemName: direction == .previous ? "chevron.left" : "chevron.right")
            .scaledFont(size: 13, weight: .semibold)
            .foregroundStyle(.white.opacity(isHovering ? 0.94 : 0.42))
    }
}

struct SolarSystemPickerPopover: View {
    @Environment(\.uiFontScale) private var fontScale
    @Bindable var vm: AtlasViewModel
    @Binding var isPresented: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("SOLAR SYSTEM")
                .scaledFont(size: 9, weight: .bold, design: .rounded)
                .tracking(0.9)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)
                .padding(.bottom, 4)

            // Full Solar System Orrery Overview
            Button {
                vm.enterSolarSystemView()
                isPresented = false
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "sparkles")
                        .scaledFont(size: 11, weight: .semibold)
                        .foregroundStyle(.cyan)
                        .frame(width: 9)
                    Text("Solar System")
                        .scaledFont(size: 13, weight: vm.isSolarSystemView ? .semibold : .medium)
                    Text("All Planets")
                        .scaledFont(size: 10, weight: .medium)
                        .foregroundStyle(.secondary)
                    Spacer()
                    if vm.isSolarSystemView {
                        Image(systemName: "checkmark")
                            .scaledFont(size: 10, weight: .bold)
                            .foregroundStyle(.cyan)
                    } else {
                        Text("⌘0")
                            .scaledFont(size: 9.5, weight: .semibold, design: .rounded)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(vm.isSolarSystemView ? Color.cyan.opacity(0.18) : Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Divider()
                .background(.white.opacity(0.12))
                .padding(.vertical, 4)

            ForEach(SolarSystemCatalog.primaryBodies) { body in
                bodyRow(body)
            }

            if vm.progress.plutoUnlocked {
                Divider().background(.white.opacity(0.12)).padding(.vertical, 4)
                Text("DWARF PLANETS")
                    .scaledFont(size: 8.5, weight: .bold, design: .rounded)
                    .tracking(0.8)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                ForEach(SolarSystemCatalog.dwarfPlanets) { body in
                    bodyRow(body)
                }
            }
        }
        .padding(10)
        .frame(width: 310 * max(1.0, fontScale))
    }

    private func bodyRow(_ body: PlanetaryBody) -> some View {
        let isSelected = !vm.isSolarSystemView && vm.activeBody.id == body.id
        let moons = SolarSystemCatalog.moons(of: body.id)
        return VStack(alignment: .leading, spacing: 4) {
            Button {
                vm.switchBody(body)
                isPresented = false
            } label: {
                HStack(spacing: 8) {
                    Circle()
                        .fill(Color(rgb: body.accentTint))
                        .frame(width: 9, height: 9)
                    Text(body.name)
                        .scaledFont(size: 13, weight: isSelected ? .semibold : .medium)
                    Spacer()
                    if isSelected {
                        Image(systemName: "checkmark")
                            .scaledFont(size: 10, weight: .bold)
                            .foregroundStyle(.cyan)
                    } else if body.isStar {
                        Image(systemName: "sun.max.fill")
                            .scaledFont(size: 10)
                            .foregroundStyle(.orange.opacity(0.8))
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(isSelected ? Color.white.opacity(0.12) : Color.clear, in: RoundedRectangle(cornerRadius: 8))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if !moons.isEmpty {
                HStack(spacing: 4) {
                    ForEach(moons) { moon in
                        let moonSel = !vm.isSolarSystemView && vm.activeBody.id == moon.id
                        Button {
                            vm.switchBody(moon)
                            isPresented = false
                        } label: {
                            Text(moon.name)
                                .scaledFont(size: 9.5, weight: moonSel ? .semibold : .medium)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2.5)
                                .background(moonSel ? Color.cyan.opacity(0.28) : Color.white.opacity(0.07), in: Capsule())
                                .foregroundStyle(moonSel ? .cyan : .secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.leading, 22)
                .padding(.bottom, 2)
            }
        }
    }
}

struct SolarScrubberPopover: View {
    @Environment(\.uiFontScale) private var fontScale
    @Bindable var vm: AtlasViewModel
    @State private var offsetHours: Double = 0

    private var upScale: CGFloat { max(1.0, fontScale) }

    private var sliderBinding: Binding<Double> {
        Binding(
            get: { offsetHours },
            set: { newValue in
                offsetHours = newValue
                vm.setSolarOffsetHours(newValue)
            }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("LIGHTING")
                .scaledFont(size: 9, weight: .bold, design: .rounded)
                .tracking(0.9)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 2)
            Button {
                vm.toggleDayNight()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "circle.lefthalf.filled")
                        .scaledFont(size: 11.5)
                        .foregroundStyle(vm.overlays.dayNight ? .cyan : .secondary)
                        .frame(width: 16 * upScale)
                    Text("Day / Night")
                        .scaledFont(size: 12.5, weight: vm.overlays.dayNight ? .semibold : .medium)
                        .foregroundStyle(vm.overlays.dayNight ? .white : .white.opacity(0.84))
                    Spacer()
                    Text("⌘7")
                        .scaledFont(size: 9.5, weight: .semibold, design: .rounded)
                        .foregroundStyle(.secondary)
                    Image(systemName: vm.overlays.dayNight ? "checkmark.circle.fill" : "circle")
                        .scaledFont(size: 12)
                        .foregroundStyle(vm.overlays.dayNight ? .cyan : .white.opacity(0.28))
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(vm.overlays.dayNight ? Color.cyan.opacity(0.14) : Color.white.opacity(0.03), in: RoundedRectangle(cornerRadius: 8))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Divider().background(.white.opacity(0.12))

            HStack {
                Text("SOLAR TIME")
                    .scaledFont(size: 10, weight: .bold, design: .rounded)
                    .tracking(0.8)
                    .foregroundStyle(.secondary)
                Spacer()
                Text((vm.solarTimeOverride ?? .now).formatted(date: .abbreviated, time: .shortened))
                    .scaledFont(size: 10.5, weight: .semibold, design: .monospaced)
            }
            Slider(value: sliderBinding, in: -12...12, step: 0.25)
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
            .scaledFont(size: 11)
        }
        .padding(14)
        .frame(width: 264 * upScale)
        .onAppear {
            syncOffsetFromOverride(vm.solarTimeOverride)
        }
        .onChange(of: vm.solarTimeOverride) { _, newOverride in
            syncOffsetFromOverride(newOverride)
        }
    }

    private func syncOffsetFromOverride(_ override: Date?) {
        if let override {
            let hours = override.timeIntervalSinceNow / 3600.0
            let snapped = min(12, max(-12, (hours * 4).rounded() / 4))
            if abs(snapped - offsetHours) >= 0.25 {
                offsetHours = snapped
            }
        } else {
            offsetHours = 0
        }
    }
}

struct HoverStatusPill: View {
    @Bindable var vm: AtlasViewModel
    var maxWidth: CGFloat? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !vm.isSolarSystemView && vm.overlays.weather && vm.activeBody.capabilities.contains(.weather) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(weatherDotColor)
                        .frame(width: 6, height: 6)
                    Text(vm.weatherStatus.label)
                        .scaledFont(size: 10.5, weight: .medium)
                        .lineLimit(1)
                    Text("· NASA IMERG + Open-Meteo")
                        .scaledFont(size: 9.5)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .atlasGlassCapsule()
            }

            if let label = vm.hoverLabel {
                HStack(spacing: 6) {
                    Text(label)
                        .scaledFont(size: 12, weight: .semibold)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                    if let sub = vm.hoverSublabel {
                        Text(sub)
                            .scaledFont(size: 11, design: .monospaced)
                            .foregroundStyle(.cyan.opacity(0.92))
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .atlasGlassCapsule()
            }
        }
        .frame(maxWidth: maxWidth, alignment: .leading)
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
    @Environment(\.uiFontScale) private var fontScale
    @Bindable var vm: AtlasViewModel

    private var upScale: CGFloat { max(1.0, fontScale) }

    var body: some View {
        ZStack {
            ForEach(vm.markers) { marker in
                markerView(marker)
                    .opacity(marker.opacity)
                    .position(marker.screenPoint)
            }
        }
        .allowsHitTesting(true)
    }

    @ViewBuilder
    private func markerView(_ m: ProjectedMarker) -> some View {
        switch m.kind {
        case .moon(let moon):
            // Non-hit-tested hover callout so the underlying 3D moon keeps hover/click tracking without flicker
            HStack(spacing: 4) {
                Circle()
                    .fill(Color(rgb: moon.accentTint))
                    .frame(width: 6, height: 6)
                Text(moon.name)
                    .scaledFont(size: 10, weight: .semibold)
                    .foregroundStyle(.white.opacity(0.9))
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 2.5)
            .background(.black.opacity(0.62), in: Capsule())
            .overlay(Capsule().strokeBorder(.white.opacity(0.18), lineWidth: 0.5))
            .offset(y: m.labelOffsetY != 0 ? m.labelOffsetY : -24 * upScale)
            .allowsHitTesting(false)

        case .solarBody(let body):
            let isSelected: Bool = {
                if case .body(let sel) = vm.selection { return sel.id == body.id }
                return false
            }()
            let isHot = isSelected || vm.hoveredSolarBodyID == body.id
            HStack(spacing: 4) {
                Circle()
                    .fill(Color(rgb: body.accentTint))
                    .frame(width: 5.5, height: 5.5)
                Text(body.name)
                    .scaledFont(size: 9.5, weight: isHot ? .semibold : .medium, design: .rounded)
                    .foregroundStyle(.white.opacity(isHot ? 0.98 : 0.78))
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(.black.opacity(isHot ? 0.72 : 0.45), in: Capsule())
            .overlay(Capsule().strokeBorder(isHot ? Color.cyan.opacity(0.75) : .white.opacity(0.14), lineWidth: 0.6))
            .offset(y: m.labelOffsetY)
            .onHover { hovering in
                if hovering {
                    vm.setHoveredSolarBody(body)
                } else if vm.hoveredSolarBodyID == body.id {
                    vm.setHoveredSolarBody(nil)
                }
            }
            .onTapGesture(count: 2) { vm.switchBody(body) }
            .onTapGesture(count: 1) { vm.inspectSolarSystemBody(body) }

        case .constellation:
            Button { vm.selectMarker(m) } label: {
                Text(m.label)
                    .scaledFont(size: 8.5, weight: .medium, design: .rounded)
                    .tracking(1.6)
                    .foregroundStyle(.white.opacity(0.42))
            }
            .buttonStyle(.plain)

        case .spaceXPad:
            Button { vm.selectMarker(m) } label: {
                HStack(spacing: 3) {
                    Image(systemName: "arrow.up.forward")
                        .scaledFont(size: 8, weight: .bold)
                    Text(m.label)
                        .scaledFont(size: 8.5, weight: .bold, design: .monospaced)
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
                .scaledFont(size: 9.5, weight: .bold, design: .monospaced)
                .foregroundStyle(.black)
                .frame(width: 18 * upScale, height: 18 * upScale)
                .background(Color.cyan, in: Circle())
                .overlay(Circle().stroke(.white, lineWidth: 1))

        case .mission(let mission):
            let isHot: Bool = {
                if case .mission(let sel) = vm.selection { return sel.id == mission.id }
                return false
            }()
            Button { vm.selectMarker(m) } label: {
                HStack(spacing: 3.5) {
                    Image(systemName: mission.surfaceCoord != nil ? "figure.walk" : "antenna.radiowaves.left.and.right")
                        .scaledFont(size: 8.5, weight: .semibold)
                        .foregroundStyle(isHot ? .yellow : .cyan)
                    Text(mission.shortLabel)
                        .scaledFont(size: 8.5, weight: .semibold, design: .rounded)
                        .foregroundStyle(.white.opacity(isHot ? 1.0 : 0.88))
                        .lineLimit(1)
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 2.5)
                .background(.black.opacity(isHot ? 0.82 : 0.62), in: Capsule())
                .overlay(Capsule().strokeBorder(isHot ? Color.yellow.opacity(0.85) : Color.cyan.opacity(0.45), lineWidth: 0.7))
            }
            .buttonStyle(.plain)
            .help(mission.name)

        case .solarZone(let zone):
            Button { vm.selectMarker(m) } label: {
                HStack(spacing: 3.5) {
                    Circle()
                        .fill(Color(rgb: zone.accentColor))
                        .frame(width: 5, height: 5)
                    Text(zone.name)
                        .scaledFont(size: 8.5, weight: .semibold, design: .rounded)
                        .foregroundStyle(Color(rgb: zone.accentColor).opacity(0.95))
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(.black.opacity(0.50), in: Capsule())
                .overlay(Capsule().strokeBorder(Color(rgb: zone.accentColor).opacity(0.35), lineWidth: 0.5))
            }
            .buttonStyle(.plain)

        case .halleyComet:
            let isHot: Bool = {
                if case .halleyComet = vm.selection { return true }
                return false
            }()
            Button { vm.selectMarker(m) } label: {
                HStack(spacing: 3.5) {
                    Image(systemName: "sparkle")
                        .scaledFont(size: 8.5, weight: .bold)
                        .foregroundStyle(.cyan)
                    Text("1P/Halley")
                        .scaledFont(size: 9, weight: .semibold, design: .rounded)
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 2.5)
                .background(.black.opacity(isHot ? 0.82 : 0.60), in: Capsule())
                .overlay(Capsule().strokeBorder(isHot ? Color.cyan : Color.cyan.opacity(0.5), lineWidth: 0.7))
            }
            .buttonStyle(.plain)

        case .transferProbe(let day):
            HStack(spacing: 3.5) {
                Image(systemName: "paperplane.fill")
                    .scaledFont(size: 8, weight: .bold)
                    .foregroundStyle(.mint)
                Text("Day \(day)")
                    .scaledFont(size: 8.5, weight: .bold, design: .monospaced)
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(.black.opacity(0.76), in: Capsule())
            .overlay(Capsule().strokeBorder(Color.mint.opacity(0.7), lineWidth: 0.7))
            .allowsHitTesting(false)

        case .hiddenSignal:
            Button { vm.selectMarker(m) } label: {
                HStack(spacing: 3) {
                    Circle().fill(.purple.opacity(0.9)).frame(width: 5, height: 5)
                    Text("???")
                        .scaledFont(size: 9, weight: .bold, design: .monospaced)
                        .foregroundStyle(.white.opacity(0.88))
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(.black.opacity(0.65), in: Capsule())
                .overlay(Capsule().strokeBorder(Color.purple.opacity(0.65), lineWidth: 0.7))
            }
            .buttonStyle(.plain)
            .help("Faint deep-space signal — click to investigate")
        }
    }
}

struct MarsLaunchWindowHUD: View {
    @Bindable var vm: AtlasViewModel

    var body: some View {
        let s = vm.marsTransferState
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Circle()
                        .fill(s.isWindowOpen ? Color.green : Color.orange)
                        .frame(width: 6.5, height: 6.5)
                    Text(s.isWindowOpen ? "MARS WINDOW OPEN" : "EARTH → MARS TRANSFER")
                        .scaledFont(size: 9, weight: .bold, design: .rounded)
                        .tracking(0.8)
                        .foregroundStyle(s.isWindowOpen ? .green : .orange)
                }
                if let outcome = s.outcomeLabel {
                    Text(outcome)
                        .scaledFont(size: 11, weight: .semibold)
                        .foregroundStyle(outcome.contains("Achieved") ? .green : .orange)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                } else {
                    Text(String(format: "Phase %+.1f°  ·  Opt +%.1f°  ·  %.2f AU  ·  %.1f min radio", s.phaseAngleDeg, MarsTransferState.optimalPhaseDeg, s.earthMarsDistanceAU, s.oneWayLightMinutes))
                        .scaledFont(size: 10.5, weight: .medium, design: .monospaced)
                        .foregroundStyle(.white.opacity(0.88))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
            }

            Divider().frame(height: 24).background(.white.opacity(0.18))

            VStack(alignment: .leading, spacing: 1) {
                Text("Δv ≈ \(String(format: "%.1f", MarsTransferState.deltaVTotalKmS)) km/s")
                    .scaledFont(size: 10, weight: .semibold, design: .monospaced)
                Text("\(MarsTransferState.cruiseDays)-day cruise")
                    .scaledFont(size: 9.5)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 6) {
                Button("Align 44° Window") {
                    vm.alignMarsLaunchWindow()
                }
                .buttonStyle(.bordered)
                .tint(.green)
                .controlSize(.small)

                if s.transferProgress != nil {
                    Button("Reset") { vm.resetMarsTransfer() }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                } else {
                    Button("Launch Probe") { vm.launchMarsTransfer() }
                        .buttonStyle(.borderedProminent)
                        .tint(s.isWindowOpen ? .green : .cyan)
                        .controlSize(.small)
                }
            }
            .scaledFont(size: 11)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .atlasGlassCard(cornerRadius: 16)
        .foregroundStyle(.white)
    }
}

struct SolarEventHUD: View {
    @Environment(\.uiFontScale) private var fontScale
    @Bindable var vm: AtlasViewModel

    private var upScale: CGFloat { max(1.0, fontScale) }

    private var availablePresets: [SolarSystemEventPreset] {
        vm.isSolarSystemView ? SolarSystemEventPreset.allCases : [.solarEclipse, .lunarEclipse]
    }

    private var accentColor: Color {
        switch vm.solarEventState.preset {
        case .planetParade: .cyan
        case .solarEclipse: .yellow
        case .lunarEclipse: .orange
        }
    }

    private var phaseBinding: Binding<Double> {
        Binding(
            get: { vm.solarEventPhase },
            set: { newVal in
                if vm.solarEventState.isSweeping { vm.toggleSolarEventSweep() }
                vm.setSolarEventPhase(newVal)
            }
        )
    }

    var body: some View {
        let state = vm.solarEventState
        let displayPhase = vm.solarEventPhase
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(accentColor)
                        .frame(width: 6.5, height: 6.5)
                    Text(state.preset.badgeLabel)
                        .scaledFont(size: 9, weight: .bold, design: .rounded)
                        .tracking(0.8)
                        .foregroundStyle(accentColor)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                    Text("· \(SolarEventState(preset: state.preset, phase: displayPhase, isSweeping: state.isSweeping).phaseStatusLabel)")
                        .scaledFont(size: 10, weight: .semibold, design: .rounded)
                        .foregroundStyle(.white.opacity(0.88))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                }

                Spacer(minLength: 14)

                HStack(spacing: 4) {
                    ForEach(availablePresets) { preset in
                        let active = state.preset == preset
                        Button {
                            vm.setSolarEventPreset(preset)
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: preset.icon)
                                    .scaledFont(size: 9.5)
                                Text(preset.shortTitle)
                                    .scaledFont(size: 10.5, weight: active ? .semibold : .medium)
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                            }
                            .fixedSize()
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(active ? accentColor.opacity(0.24) : Color.white.opacity(0.06), in: Capsule())
                            .foregroundStyle(active ? accentColor : .white.opacity(0.78))
                        }
                        .buttonStyle(.plain)
                    }
                }

                Button {
                    vm.toggleSolarEvent()
                } label: {
                    Image(systemName: "xmark")
                        .scaledFont(size: 9.5, weight: .bold)
                        .foregroundStyle(.white.opacity(0.65))
                        .frame(width: 20 * upScale, height: 20 * upScale)
                        .background(.white.opacity(0.08), in: Circle())
                }
                .buttonStyle(.plain)
                .help(vm.isSolarSystemView ? "Exit Eclipses & Alignments" : "Exit Eclipse Mode")
            }

            HStack(spacing: 12) {
                HStack(spacing: 6) {
                    Text("−")
                        .scaledFont(size: 10, weight: .bold, design: .monospaced)
                        .foregroundStyle(.secondary)
                    Slider(value: phaseBinding, in: -1.0...1.0)
                        .frame(width: 156)
                        .tint(accentColor)
                    Text("+")
                        .scaledFont(size: 10, weight: .bold, design: .monospaced)
                        .foregroundStyle(.secondary)
                }

                Button(state.preset == .planetParade ? "Exact Align" : "Totality") {
                    if state.isSweeping { vm.toggleSolarEventSweep() }
                    vm.setSolarEventPhase(0.0)
                }
                .scaledFont(size: 11)
                .buttonStyle(.bordered)
                .tint(accentColor)
                .controlSize(.small)
                .fixedSize()

                Button {
                    vm.toggleSolarEventSweep()
                } label: {
                    Label(state.isSweeping ? "Pause" : "Sweep", systemImage: state.isSweeping ? "pause.fill" : "play.fill")
                        .fixedSize()
                }
                .scaledFont(size: 11)
                .buttonStyle(.borderedProminent)
                .tint(accentColor)
                .controlSize(.small)
                .fixedSize()

                Divider().frame(height: 18).background(.white.opacity(0.18))

                Text(state.preset.scienceFact)
                    .scaledFont(size: 10)
                    .foregroundStyle(.white.opacity(0.76))
                    .lineLimit(3)
                    .minimumScaleFactor(0.85)
                    .frame(width: min(360, 308 * upScale), alignment: .leading)
            }
        }
        .fixedSize(horizontal: true, vertical: false)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .atlasGlassCard(cornerRadius: 16)
        .foregroundStyle(.white)
    }
}

struct SizeLineupHUD: View {
    @Environment(\.uiFontScale) private var fontScale
    @Bindable var vm: AtlasViewModel

    private var upScale: CGFloat { max(1.0, fontScale) }

    private var activeComparedBody: PlanetaryBody? {
        if let hoveredID = vm.hoveredSolarBodyID {
            return SolarSystemCatalog.body(id: hoveredID)
        }
        if case .body(let b) = vm.selection {
            return b
        }
        return nil
    }

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Circle()
                        .fill(Color.cyan)
                        .frame(width: 6.5, height: 6.5)
                    Text("TRUE 1:1 DIAMETER SCALE")
                        .scaledFont(size: 9, weight: .bold, design: .rounded)
                        .tracking(0.8)
                        .foregroundStyle(.cyan)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
                if let body = activeComparedBody {
                    Text("\(body.name)  ·  \(SizeLineupEntry.comparisonSubtitle(for: body))")
                        .scaledFont(size: 10.5, weight: .semibold, design: .monospaced)
                        .foregroundStyle(.white.opacity(0.92))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                } else {
                    Text("Sun = 109.3× Earth  ·  Jupiter = 11.0× Earth  ·  Hover or click any world")
                        .scaledFont(size: 10.5, weight: .medium, design: .monospaced)
                        .foregroundStyle(.white.opacity(0.82))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                }
            }
            .frame(minWidth: 340, maxWidth: 440, alignment: .leading)

            Divider().frame(height: 24).background(.white.opacity(0.18))

            HStack(spacing: 4) {
                ForEach(SizeLineupFocus.allCases) { focus in
                    let active = vm.sizeLineupFocus == focus
                    Button {
                        vm.setSizeLineupFocus(focus)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: focus.icon)
                                .scaledFont(size: 9.5)
                            Text(focus.title)
                                .scaledFont(size: 10.5, weight: active ? .semibold : .medium)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        .fixedSize()
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4.5)
                        .background(active ? Color.cyan.opacity(0.24) : Color.white.opacity(0.06), in: Capsule())
                        .foregroundStyle(active ? .cyan : .white.opacity(0.80))
                    }
                    .buttonStyle(.plain)
                }
            }

            Button {
                vm.toggleSizeLineup()
            } label: {
                Image(systemName: "xmark")
                    .scaledFont(size: 9.5, weight: .bold)
                    .foregroundStyle(.white.opacity(0.65))
                    .frame(width: 20 * upScale, height: 20 * upScale)
                    .background(.white.opacity(0.08), in: Circle())
            }
            .buttonStyle(.plain)
            .help("Exit Size Lineup")
        }
        .fixedSize(horizontal: true, vertical: false)
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .atlasGlassCard(cornerRadius: 16)
        .foregroundStyle(.white)
    }
}
