import SwiftUI
import AtlasCore

struct InspectorCardView: View {
    private static let trailingInset: CGFloat = 20
    private static let topInset: CGFloat = 72
    private static let edgeMargin: CGFloat = 12
    private static let cardCornerRadius: CGFloat = 22
    private static let defaultWidth: CGFloat = 318
    private static let minWidth: CGFloat = 260
    private static let maxWidthCap: CGFloat = 620
    private static let minHeight: CGFloat = 180

    @Environment(\.uiUpScale) private var upScale
    @Bindable var vm: AtlasViewModel
    let target: SelectionTarget
    let containerSize: CGSize
    let bottomInset: CGFloat
    let coordinateSpace: String
    let onBringToFront: () -> Void

    private enum ResizeCorner { case bottomLeading, bottomTrailing }

    @State private var storedOffset: CGSize = .zero
    @GestureState private var liveTranslation: CGSize? = nil
    @State private var cardSize: CGSize = .zero
    @State private var customWidth: CGFloat? = nil
    @State private var customHeight: CGFloat? = nil
    @State private var resizeStart: (corner: ResizeCorner, size: CGSize, offset: CGSize)? = nil
    @State private var hoveredResizeCorner: ResizeCorner? = nil
    @State private var isPinHovering = false
    @State private var hoveredInteriorLayerIndex: Int? = nil
    @State private var isSurfaceExpanded = true
    @State private var isFunFactsExpanded = true
    @State private var isInteriorExpanded = false

    private var isDragging: Bool { liveTranslation != nil }

    private var effectiveDefaultWidth: CGFloat {
        Self.defaultWidth * (1.0 + (upScale - 1.0) * 0.6)
    }

    private var maxWidthLimit: CGFloat {
        guard containerSize.width > 0 else { return Self.maxWidthCap }
        return min(Self.maxWidthCap, max(Self.minWidth, containerSize.width - Self.edgeMargin * 2))
    }

    private var maxHeightLimit: CGFloat {
        guard containerSize.height > 0 else { return 900 }
        return max(Self.minHeight, containerSize.height - Self.topInset - bottomInset)
    }

    private var effectiveWidth: CGFloat {
        min(max(customWidth ?? effectiveDefaultWidth, Self.minWidth), maxWidthLimit)
    }

    private var effectiveHeight: CGFloat? {
        customHeight.map { min(max($0, Self.minHeight), maxHeightLimit) }
    }

    private var effectiveOffset: CGSize {
        let delta = liveTranslation ?? .zero
        return clampedOffset(
            CGSize(width: storedOffset.width + delta.width, height: storedOffset.height + delta.height)
        )
    }

    private var isDisplaced: Bool {
        abs(effectiveOffset.width) > 0.5 || abs(effectiveOffset.height) > 0.5
    }

    var body: some View {
        HStack {
            Spacer()
            VStack {
                cardBody
                    .frame(width: effectiveWidth, height: effectiveHeight, alignment: .top)
                    .atlasGlassCard(cornerRadius: Self.cardCornerRadius)
                    .foregroundStyle(.white)
                    .contentShape(RoundedRectangle(cornerRadius: Self.cardCornerRadius, style: .continuous))
                    .onGeometryChange(for: CGSize.self) { $0.size } action: { newSize in
                        cardSize = newSize
                        clampStoredOffset()
                    }
                    .pointerStyle(isDragging ? .grabActive : nil)
                    .gesture(dragGesture)
                    .overlay(alignment: .bottomLeading) {
                        resizeHandle(for: .bottomLeading)
                    }
                    .overlay(alignment: .bottomTrailing) {
                        resizeHandle(for: .bottomTrailing)
                    }
                    .offset(effectiveOffset)
                    .padding(.trailing, Self.trailingInset)
                    .padding(.top, Self.topInset)
                    .padding(.bottom, bottomInset)
                Spacer(minLength: 0)
            }
        }
        .onChange(of: containerSize) { _, _ in
            clampCustomSize()
            clampStoredOffset()
        }
        .onChange(of: bottomInset) { _, _ in
            clampCustomSize()
            clampStoredOffset()
        }
        .onChange(of: target) { _, _ in
            hoveredInteriorLayerIndex = nil
            isSurfaceExpanded = true
            isFunFactsExpanded = true
            isInteriorExpanded = false
            syncInteriorHighlight()
        }
        .onDisappear {
            resizeStart = nil
            hoveredInteriorLayerIndex = nil
            syncInteriorHighlight()
        }
    }

    private var cardBody: some View {
        let info = headerInfo
        return VStack(alignment: .leading, spacing: 12) {
            header(badge: info.badge, title: info.title, subtitle: info.subtitle)
                .padding(.horizontal, 16)
                .padding(.top, 16)

            ViewThatFits(in: .vertical) {
                detailContent
                ScrollView(.vertical, showsIndicators: true) {
                    detailContent
                }
                .scrollIndicators(.visible)
            }
        }
    }

    private var detailContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch target {
            case .country(let country):
                countryContent(country)
            case .body(let body):
                bodyContent(body)
            case .landmark(let landmark):
                landmarkContent(landmark)
            case .mission(let mission):
                missionContent(mission)
            case .constellation(let constellation):
                constellationContent(constellation)
            case .solarZone(let zone):
                solarZoneContent(zone)
            case .halleyComet:
                halleyContent()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.bottom, 16)
    }

    private var headerInfo: (badge: String, title: String, subtitle: String) {
        switch target {
        case .country(let c):
            return (c.region, "\(c.flagEmoji) \(c.name)", c.officialName == c.name ? c.subregion : c.officialName)
        case .body(let b):
            let kindLabel: String = switch b.kind {
            case .star: "STAR"
            case .planet: "PLANET"
            case .dwarfPlanet: "DWARF PLANET"
            case .moon: "MOON"
            }
            return (kindLabel, b.name, b.subtitle)
        case .landmark(let lm):
            return (lm.era.rawValue, lm.name, lm.locationName)
        case .mission(let m):
            return (m.agency, m.name, m.status)
        case .constellation(let con):
            return ("IAU · \(con.id)", con.name, con.englishName)
        case .solarZone(let zone):
            return ("SOLAR SYSTEM ZONE", zone.name, zone.subtitle)
        case .halleyComet:
            return ("PERIODIC COMET · \(HalleyCometInfo.designation)", HalleyCometInfo.name, "Retrograde Eccentric Orbit")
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
                var clamped = clampedOffset(
                    CGSize(width: storedOffset.width + value.translation.width, height: storedOffset.height + value.translation.height)
                )
                if hypot(clamped.width, clamped.height) < 2 {
                    clamped = .zero
                }
                storedOffset = clamped
            }
    }

    private func clampedOffset(_ offset: CGSize) -> CGSize {
        guard containerSize.width > 0, containerSize.height > 0,
              cardSize.width > 0, cardSize.height > 0 else {
            return offset
        }

        let maxX = Self.trailingInset - Self.edgeMargin
        let minX = min(maxX, -(containerSize.width - Self.trailingInset - Self.edgeMargin - cardSize.width))
        let clampedX = min(max(offset.width, minX), maxX)

        let minY = Self.edgeMargin - Self.topInset
        let maxY = max(minY, containerSize.height - bottomInset - Self.topInset - cardSize.height)
        let clampedY = min(max(offset.height, minY), maxY)

        return CGSize(width: clampedX, height: clampedY)
    }

    private func clampStoredOffset() {
        guard storedOffset != .zero else { return }
        var clamped = clampedOffset(storedOffset)
        if hypot(clamped.width, clamped.height) < 2 {
            clamped = .zero
        }
        if clamped != storedOffset {
            storedOffset = clamped
        }
    }

    private func resizeHandle(for corner: ResizeCorner) -> some View {
        let isLeading = corner == .bottomLeading
        let isActive = resizeStart?.corner == corner
        let isHovering = hoveredResizeCorner == corner

        return Path { path in
            if isLeading {
                path.move(to: CGPoint(x: 2, y: 1))
                path.addLine(to: CGPoint(x: 10, y: 9))
                path.move(to: CGPoint(x: 1, y: 5))
                path.addLine(to: CGPoint(x: 6, y: 10))
            } else {
                path.move(to: CGPoint(x: 9, y: 1))
                path.addLine(to: CGPoint(x: 1, y: 9))
                path.move(to: CGPoint(x: 10, y: 5))
                path.addLine(to: CGPoint(x: 5, y: 10))
            }
        }
        .stroke(
            Color.white.opacity(isActive ? 0.90 : (isHovering ? 0.68 : 0.32)),
            style: StrokeStyle(lineWidth: 1.4, lineCap: .round)
        )
        .frame(width: 11, height: 11)
        .padding(isLeading ? .leading : .trailing, 7)
        .padding(.bottom, 7)
        .frame(width: 24, height: 24, alignment: isLeading ? .bottomLeading : .bottomTrailing)
        .contentShape(Rectangle())
        .onHover { hovering in
            if hovering {
                hoveredResizeCorner = corner
            } else if hoveredResizeCorner == corner {
                hoveredResizeCorner = nil
            }
        }
        .pointerStyle(.frameResize(position: isLeading ? .bottomLeading : .bottomTrailing))
        .onTapGesture(count: 2, perform: resetSize)
        .highPriorityGesture(resizeGesture(for: corner))
        .help("Drag to resize · Double-click to reset size")
        .accessibilityLabel("Resize inspector")
        .accessibilityHint("Drag to resize panel, or double-click to reset size")
    }

    private func resizeGesture(for corner: ResizeCorner) -> some Gesture {
        DragGesture(minimumDistance: 3, coordinateSpace: .named(coordinateSpace))
            .onChanged { value in
                if resizeStart == nil {
                    onBringToFront()
                    resizeStart = (corner: corner, size: cardSize, offset: storedOffset)
                }
                guard let start = resizeStart else { return }

                let widthMoved = customWidth != nil || abs(value.translation.width) >= 4
                let heightMoved = customHeight != nil || abs(value.translation.height) >= 4

                let nextWidth: CGFloat
                if widthMoved {
                    let deltaW = corner == .bottomLeading ? -value.translation.width : value.translation.width
                    nextWidth = min(max(start.size.width + deltaW, Self.minWidth), maxWidthLimit)
                    customWidth = nextWidth
                } else {
                    nextWidth = start.size.width
                }

                if heightMoved {
                    customHeight = min(max(start.size.height + value.translation.height, Self.minHeight), maxHeightLimit)
                }

                // Bottom-trailing shifts X with width so the left edge stays anchored; bottom-leading keeps the right edge anchored (clamped to window margins).
                if widthMoved {
                    let maxX = Self.trailingInset - Self.edgeMargin
                    let minX = min(maxX, -(containerSize.width - Self.trailingInset - Self.edgeMargin - nextWidth))
                    let targetOffsetX = corner == .bottomLeading
                        ? start.offset.width
                        : start.offset.width + (nextWidth - start.size.width)
                    storedOffset.width = min(max(targetOffsetX, minX), maxX)
                }
            }
            .onEnded { _ in
                resizeStart = nil
            }
    }

    private func clampCustomSize() {
        if let w = customWidth {
            let clamped = min(max(w, Self.minWidth), maxWidthLimit)
            if clamped != w { customWidth = clamped }
        }
        if let h = customHeight {
            let clamped = min(max(h, Self.minHeight), maxHeightLimit)
            if clamped != h { customHeight = clamped }
        }
    }

    private func resetSize() {
        guard customWidth != nil || customHeight != nil else { return }
        withAnimation(.spring(response: 0.30, dampingFraction: 0.85)) {
            customWidth = nil
            customHeight = nil
        }
    }

    private func resetPosition() {
        isPinHovering = false
        guard storedOffset != .zero else { return }
        withAnimation(.spring(response: 0.30, dampingFraction: 0.85)) {
            storedOffset = .zero
        }
    }

    // MARK: - Country Inspector

    @ViewBuilder
    private func countryContent(_ c: Country) -> some View {
        HStack(spacing: 8) {
            Label(c.currentLocalTimeString(), systemImage: "clock")
                .scaledFont(size: 11, weight: .medium, design: .monospaced)
                .foregroundStyle(.cyan.opacity(0.95))
            Spacer()
            if let cw = vm.selectedCapitalWeather {
                HStack(spacing: 5) {
                    Image(systemName: cw.symbolName)
                        .foregroundStyle(.yellow)
                    Text("\(Int(cw.temperatureC.rounded()))°C")
                        .fontWeight(.semibold)
                    Text("\(Int(cw.windSpeedKmh.rounded())) km/h")
                        .foregroundStyle(.secondary)
                }
                .scaledFont(size: 11)
                .help("Weather near \(c.name) geographic center")
            } else {
                Text(c.capital)
                    .scaledFont(size: 11)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))

        LazyVGrid(columns: AtlasLayout.twoColumns, spacing: 8) {
            StatTile(label: "Capital", value: c.capital)
            StatTile(label: "Population", value: c.formattedPopulation)
            StatTile(label: "Area", value: c.formattedArea)
            StatTile(label: "Currency", value: c.currency)
        }

        if !c.languages.isEmpty {
            Text("Languages: \(c.languages.prefix(3).joined(separator: ", "))")
                .scaledFont(size: 11)
                .foregroundStyle(.secondary)
        }

        Text(c.summary)
            .scaledFont(size: 12)
            .foregroundStyle(.white.opacity(0.86))
            .fixedSize(horizontal: false, vertical: true)

        HStack(spacing: 8) {
            Button {
                vm.startMeasureFrom(point: GeoPoint(lat: c.capitalLat, lon: c.capitalLon))
            } label: {
                Label("Measure", systemImage: "ruler")
                    .scaledFont(size: 11, weight: .semibold)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .tint(.cyan)

            if let region = QuizRegion.allCases.first(where: { $0.rawValue.caseInsensitiveCompare(c.region) == .orderedSame }) {
                Button {
                    vm.startQuiz(region: region, mode: .locateOnGlobe)
                } label: {
                    Label("Quiz \(region.rawValue)", systemImage: "scope")
                        .scaledFont(size: 11, weight: .semibold)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(.white)
            }
        }
    }

    // MARK: - Sun / Planet / Moon Inspector

    @ViewBuilder
    private func bodyContent(_ b: PlanetaryBody) -> some View {
        if vm.isSolarSystemView {
            Button {
                vm.switchBody(b)
            } label: {
                Label("Explore \(b.name)", systemImage: "scope")
                    .scaledFont(size: 11.5, weight: .semibold)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.cyan)
            .controlSize(.small)
        } else if let parentID = b.parentID, b.kind == .moon {
            let parent = SolarSystemCatalog.body(id: parentID)
            HStack(spacing: 6) {
                Button {
                    vm.switchBody(parent)
                } label: {
                    Label("Back to \(parent.name)", systemImage: "arrow.uturn.backward")
                        .scaledFont(size: 11, weight: .medium)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .tint(.cyan)

                if vm.projection == .globe3D {
                    Button {
                        vm.frameParentBody()
                    } label: {
                        Label(b.id == "moon" ? "Earthrise" : "View \(parent.name)", systemImage: "eye")
                            .scaledFont(size: 11, weight: .medium)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .tint(.white)
                }
            }
        }

        signatureRecordBanner(b.signatureRecord)

        LazyVGrid(columns: AtlasLayout.twoColumns, spacing: 8) {
            StatTile(label: "Diameter", value: "\(Int(b.diameterKm.rounded()).formatted()) km")
            StatTile(label: "Gravity", value: String(format: "%.2f m/s²", b.gravityMS2))
            StatTile(label: "Mean Temp", value: "\(Int(b.meanTempC.rounded())) °C")
            StatTile(label: "Axial Tilt", value: String(format: "%.1f°", b.axialTiltDeg))
            StatTile(label: "Day Length", value: String(format: "%.1f h", abs(b.rotationPeriodHours)))
            StatTile(label: "Orbit", value: b.orbitalPeriodDays == 0 ? "Barycenter" : "\(Int(abs(b.orbitalPeriodDays).rounded())) d")
        }

        Text(b.atmosphereSummary)
            .scaledFont(size: 11, weight: .medium)
            .foregroundStyle(.cyan.opacity(0.9))

        Text(b.overview)
            .scaledFont(size: 12)
            .foregroundStyle(.white.opacity(0.86))
            .fixedSize(horizontal: false, vertical: true)

        if let note = b.reclassificationNote {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 5) {
                    Image(systemName: "info.circle.fill")
                        .scaledFont(size: 9.5)
                        .foregroundStyle(.orange)
                    Text("WHY A DWARF PLANET? (IAU 2006)")
                        .scaledFont(size: 9, weight: .bold, design: .rounded)
                        .tracking(0.6)
                        .foregroundStyle(.orange.opacity(0.95))
                }
                Text(note)
                    .scaledFont(size: 11)
                    .foregroundStyle(.white.opacity(0.86))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.orange.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.orange.opacity(0.28), lineWidth: 0.6))
        }

        VStack(alignment: .leading, spacing: isSurfaceExpanded ? 6 : 0) {
            Button {
                withAnimation(.spring(response: 0.26, dampingFraction: 0.86)) {
                    isSurfaceExpanded.toggle()
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: b.isEarth ? "sun.max.fill" : "figure.stand")
                        .scaledFont(size: 9.5, weight: .semibold)
                        .foregroundStyle(.cyan)
                    Text("ON THE SURFACE")
                        .scaledFont(size: 9, weight: .bold, design: .rounded)
                        .tracking(0.7)
                        .foregroundStyle(.cyan.opacity(0.92))
                    Spacer()
                    Image(systemName: "chevron.right")
                        .scaledFont(size: 9, weight: .semibold)
                        .foregroundStyle(.cyan.opacity(0.7))
                        .rotationEffect(.degrees(isSurfaceExpanded ? 90 : 0))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isSurfaceExpanded ? "Collapse surface details" : "Expand surface details")

            if isSurfaceExpanded {
                HStack(spacing: 5) {
                    pill(b.surfaceExperience.feelTag, color: .cyan)
                    pill(b.surfaceExperience.survivalTime, color: b.isEarth ? .green : .orange)
                }

                Text(b.surfaceExperience.summary)
                    .scaledFont(size: 11.5)
                    .foregroundStyle(.white.opacity(0.88))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(.cyan.opacity(0.18), lineWidth: 0.6)
        )

        funFactsSection(b.funFacts)

        if vm.overlays.interiorCutaway && !vm.isSolarSystemView && vm.activeBody.id == b.id {
            interiorLayersSection(b)
        }

        let moons = SolarSystemCatalog.moons(of: b.id)
        if !moons.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text(b.kind == .dwarfPlanet ? "BINARY COMPANION" : "ORBITING MOONS & SATELLITES")
                    .scaledFont(size: 9, weight: .semibold, design: .rounded)
                    .tracking(0.6)
                    .foregroundStyle(.secondary)
                LazyVGrid(columns: AtlasLayout.twoColumns, spacing: 5) {
                    ForEach(moons) { moon in
                        Button {
                            vm.switchBody(moon)
                        } label: {
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(Color(rgb: moon.accentTint))
                                    .frame(width: 6, height: 6)
                                Text(moon.name)
                                    .scaledFont(size: 11, weight: .medium)
                                Spacer()
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 7))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }

        let bodyMissions = SpaceMissionCatalog.missions(for: b.id, includeSecondary: true).filter { m in
            if m.bodyID == "pluto" && !vm.progress.plutoUnlocked { return false }
            if m.bodyID == "halley" && !vm.progress.halleyUnlocked { return false }
            return true
        }
        if !bodyMissions.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("ACTIVE & HISTORIC MISSIONS")
                    .scaledFont(size: 9, weight: .semibold, design: .rounded)
                    .tracking(0.6)
                    .foregroundStyle(.secondary)
                LazyVGrid(columns: AtlasLayout.twoColumns, spacing: 5) {
                    ForEach(bodyMissions) { m in
                        Button {
                            vm.selectMission(m)
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: m.surfaceCoord != nil ? "figure.walk" : "antenna.radiowaves.left.and.right")
                                    .scaledFont(size: 9.5)
                                    .foregroundStyle(.cyan)
                                Text(m.shortLabel)
                                    .scaledFont(size: 10.5, weight: .medium)
                                    .lineLimit(1)
                                Spacer()
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 7))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }

        if b.id == "mars" {
            Button {
                vm.openSpaceX(missionID: "starship-mars")
            } label: {
                Label("SpaceX Mars Landing Plan", systemImage: "paperplane.fill")
                    .scaledFont(size: 11, weight: .semibold)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.orange)
        }
    }

    // MARK: - Wonders & Planetary Landmarks

    @ViewBuilder
    private func landmarkContent(_ lm: PlanetaryLandmark) -> some View {
        LandmarkHeroPhotoView(landmark: lm, repository: vm.repository) {
            vm.lightboxLandmark = lm
        }

        HStack(spacing: 6) {
            pill(lm.status.rawValue, color: lm.status == .lost ? .orange : (lm.status == .standing ? .green : .cyan))
            pill(lm.yearBuilt, color: .white.opacity(0.75))
        }

        signatureRecordBanner(lm.signatureRecord)

        LazyVGrid(columns: AtlasLayout.twoColumns, spacing: 8) {
            StatTile(label: "Scale", value: lm.dimensions)
            StatTile(label: "Elevation", value: "\(Int(lm.elevationMeters.rounded()).formatted()) m")
        }

        Text(lm.summary)
            .scaledFont(size: 12)
            .foregroundStyle(.white.opacity(0.86))
            .fixedSize(horizontal: false, vertical: true)

        funFactsSection(lm.funFacts)

        if LandmarkCatalog.landmarks(for: lm.bodyID).count > 1 {
            StepNavigationButtons(
                onPrev: { vm.stepLandmark(delta: -1) },
                onNext: { vm.stepLandmark(delta: 1) }
            )
        }
    }

    // MARK: - Planetary Interior Interactive Layers

    @ViewBuilder
    private func interiorLayersSection(_ b: PlanetaryBody) -> some View {
        let layers = b.interiorLayers
        VStack(alignment: .leading, spacing: isInteriorExpanded ? 6 : 0) {
            HStack(spacing: 8) {
                Button {
                    withAnimation(.spring(response: 0.26, dampingFraction: 0.86)) {
                        isInteriorExpanded.toggle()
                        if !isInteriorExpanded {
                            hoveredInteriorLayerIndex = nil
                            syncInteriorHighlight()
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "circle.dashed.inset.filled")
                            .scaledFont(size: 9.5, weight: .semibold)
                            .foregroundStyle(.orange)
                        Text("PLANETARY INTERIOR")
                            .scaledFont(size: 9, weight: .bold, design: .rounded)
                            .tracking(0.7)
                            .foregroundStyle(.orange.opacity(0.92))
                        Spacer()
                        Image(systemName: "chevron.right")
                            .scaledFont(size: 9, weight: .semibold)
                            .foregroundStyle(.orange.opacity(0.7))
                            .rotationEffect(.degrees(isInteriorExpanded ? 90 : 0))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isInteriorExpanded ? "Collapse planetary interior" : "Expand planetary interior")

                if isInteriorExpanded && vm.highlightedInteriorLayerIndex != nil {
                    Button("Clear") {
                        hoveredInteriorLayerIndex = nil
                        vm.highlightedInteriorLayerIndex = nil
                        syncInteriorHighlight()
                    }
                    .buttonStyle(.plain)
                    .scaledFont(size: 9, weight: .semibold)
                    .foregroundStyle(.cyan)
                    .accessibilityLabel("Clear highlighted interior layer")
                }
            }

            if isInteriorExpanded {
                ForEach(Array(layers.enumerated()), id: \.element.id) { idx, layer in
                    interiorLayerRow(idx: idx, layer: layer)
                }
            }
        }
        .padding(10)
        .background(.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.orange.opacity(0.22), lineWidth: 0.6))
    }

    private func interiorLayerRow(idx: Int, layer: PlanetaryLayer) -> some View {
        let isPinned = vm.highlightedInteriorLayerIndex == idx
        let isHovered = hoveredInteriorLayerIndex == idx
        let fillColor: Color = isPinned
            ? Color.cyan.opacity(0.18)
            : (isHovered ? Color.white.opacity(0.10) : Color.white.opacity(0.05))
        let borderColor: Color = isPinned
            ? Color.cyan.opacity(0.6)
            : (isHovered ? Color.cyan.opacity(0.32) : .clear)

        return Button {
            vm.highlightedInteriorLayerIndex = isPinned ? nil : idx
            syncInteriorHighlight()
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 7) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color(rgb: layer.color))
                        .frame(width: 10, height: 10)
                    Text(layer.name)
                        .scaledFont(size: 11, weight: .semibold)
                    Spacer()
                    Text(layer.tempLabel)
                        .scaledFont(size: 9.5, weight: .medium, design: .monospaced)
                        .foregroundStyle(.cyan.opacity(0.9))
                }
                HStack(spacing: 5) {
                    Text(layer.stateLabel)
                        .foregroundStyle(.secondary)
                    Text("·")
                        .foregroundStyle(.secondary)
                    Text(layer.depthLabel)
                        .foregroundStyle(.secondary)
                }
                .scaledFont(size: 9.5)
                if isPinned {
                    Text(layer.composition)
                        .scaledFont(size: 10.5)
                        .foregroundStyle(.white.opacity(0.9))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 2)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(fillColor, in: RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(borderColor, lineWidth: 0.7))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            if hovering {
                hoveredInteriorLayerIndex = idx
            } else if hoveredInteriorLayerIndex == idx {
                hoveredInteriorLayerIndex = nil
            }
            syncInteriorHighlight()
        }
    }

    private func syncInteriorHighlight() {
        vm.renderer.highlightedInteriorLayerIndex = Int32(hoveredInteriorLayerIndex ?? vm.highlightedInteriorLayerIndex ?? -1)
    }

    // MARK: - NASA Missions & Instruments

    @ViewBuilder
    private func missionContent(_ m: SpaceMission) -> some View {
        let hostName = m.bodyID == "halley" ? HalleyCometInfo.name : SolarSystemCatalog.body(id: m.bodyID).name
        if m.bodyID == "halley" {
            Button {
                vm.selectHalleyComet()
            } label: {
                Label("Inspect \(HalleyCometInfo.name)", systemImage: "sparkle")
                    .scaledFont(size: 11, weight: .semibold)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.cyan)
            .controlSize(.small)
        } else {
            Button {
                vm.switchBody(SolarSystemCatalog.body(id: m.bodyID))
            } label: {
                Label("Explore \(hostName)", systemImage: "scope")
                    .scaledFont(size: 11, weight: .semibold)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .tint(.cyan)
            .controlSize(.small)
        }

        LazyVGrid(columns: AtlasLayout.twoColumns, spacing: 8) {
            StatTile(label: "Launched", value: m.launched)
            StatTile(label: "One-Way Signal", value: m.lightTimeLabel)
            StatTile(label: "Altitude", value: m.altitudeLabel)
            StatTile(label: "Velocity", value: m.speedLabel)
        }

        Text(m.summary)
            .scaledFont(size: 12)
            .foregroundStyle(.white.opacity(0.86))
            .fixedSize(horizontal: false, vertical: true)

        VStack(alignment: .leading, spacing: 6) {
            Text("INSTRUMENTS & PAYLOADS")
                .scaledFont(size: 9, weight: .semibold, design: .rounded)
                .tracking(0.6)
                .foregroundStyle(.secondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 5) {
                    ForEach(m.instruments) { inst in
                        let isSel = (vm.selectedInstrumentID ?? m.instruments.first?.id) == inst.id
                        AtlasChipButton(
                            title: inst.name,
                            isActive: isSel,
                            tint: .yellow,
                            inactiveFill: .white.opacity(0.08),
                            verticalPadding: 4
                        ) {
                            vm.selectedInstrumentID = inst.id
                        }
                    }
                }
            }

            if let inst = m.instruments.first(where: { $0.id == vm.selectedInstrumentID }) ?? m.instruments.first {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(inst.name)
                            .scaledFont(size: 11.5, weight: .semibold)
                            .foregroundStyle(.yellow)
                        Spacer()
                        pill(inst.category, color: .yellow)
                    }
                    Text(inst.role)
                        .scaledFont(size: 11)
                        .foregroundStyle(.white.opacity(0.86))
                        .fixedSize(horizontal: false, vertical: true)
                    Text("“\(inst.discovery)”")
                        .scaledFont(size: 10.5)
                        .italic()
                        .foregroundStyle(.cyan.opacity(0.9))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(.yellow.opacity(0.22), lineWidth: 0.6))
            }
        }

        StepNavigationButtons(
            onPrev: { vm.stepMission(delta: -1) },
            onNext: { vm.stepMission(delta: 1) }
        )
    }

    // MARK: - Solar System Zone Inspector

    @ViewBuilder
    private func solarZoneContent(_ zone: SolarSystemZone) -> some View {
        StatTile(label: "Distance from Sun", value: zone.distanceLabel)
        Text(zone.summary)
            .scaledFont(size: 12)
            .foregroundStyle(.white.opacity(0.88))
            .fixedSize(horizontal: false, vertical: true)

        VStack(alignment: .leading, spacing: 6) {
            Text("KEY ASTROPHYSICS")
                .scaledFont(size: 9, weight: .bold, design: .rounded)
                .tracking(0.6)
                .foregroundStyle(Color(rgb: zone.accentColor))
            ForEach(zone.keyFacts, id: \.self) { fact in
                HStack(alignment: .top, spacing: 6) {
                    Circle()
                        .fill(Color(rgb: zone.accentColor))
                        .frame(width: 5, height: 5)
                        .padding(.top, 5)
                    Text(fact)
                        .scaledFont(size: 11)
                        .foregroundStyle(.white.opacity(0.84))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(10)
        .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 11))

        if zone.id == "kuiper-belt" && vm.progress.plutoUnlocked {
            Button {
                vm.switchBody(SolarSystemCatalog.pluto)
            } label: {
                Label("Visit Pluto", systemImage: "scope")
                    .scaledFont(size: 11, weight: .semibold)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.cyan)
            .controlSize(.small)
        }
    }

    // MARK: - Halley's Comet Inspector

    @ViewBuilder
    private func halleyContent() -> some View {
        Button {
            vm.jumpHalleyToPerihelion()
        } label: {
            Label("Jump to Perihelion", systemImage: "flame.fill")
                .scaledFont(size: 11.5, weight: .semibold)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .tint(.cyan)
        .controlSize(.small)

        LazyVGrid(columns: AtlasLayout.twoColumns, spacing: 8) {
            StatTile(label: "Period", value: "\(HalleyCometInfo.orbitalPeriodYears) yr")
            StatTile(label: "Inclination", value: String(format: "%.1f° (Retro)", HalleyCometInfo.inclinationDeg))
            StatTile(label: "Last Visit", value: HalleyCometInfo.lastPerihelion)
            StatTile(label: "Next Visit", value: HalleyCometInfo.nextPerihelion)
            StatTile(label: "Nucleus", value: HalleyCometInfo.nucleusDimensions)
            StatTile(label: "Eccentricity", value: String(format: "%.3f", HalleyCometInfo.eccentricity))
        }

        Text(HalleyCometInfo.overview)
            .scaledFont(size: 12)
            .foregroundStyle(.white.opacity(0.86))
            .fixedSize(horizontal: false, vertical: true)

        VStack(alignment: .leading, spacing: 5) {
            Text("TWO TAILS AWAY FROM THE SUN")
                .scaledFont(size: 9, weight: .bold, design: .rounded)
                .tracking(0.6)
                .foregroundStyle(.cyan)
            Text(HalleyCometInfo.tailPhysics)
                .scaledFont(size: 11)
                .foregroundStyle(.white.opacity(0.86))
                .fixedSize(horizontal: false, vertical: true)
            Text("Earth meteor showers: \(HalleyCometInfo.meteorShowers)")
                .scaledFont(size: 10.5)
                .foregroundStyle(.yellow.opacity(0.92))
        }
        .padding(10)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 11))

        if let giotto = SpaceMissionCatalog.mission(id: HalleyCometInfo.linkedMissionID) {
            Button {
                vm.selectMission(giotto)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "antenna.radiowaves.left.and.right")
                        .foregroundStyle(.cyan)
                    Text("Inspect ESA Giotto Probe (1986 Flyby)")
                        .scaledFont(size: 11, weight: .semibold)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .scaledFont(size: 9.5)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 9))
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Constellation

    @ViewBuilder
    private func constellationContent(_ con: Constellation) -> some View {
        ConstellationDiagramView(constellation: con)
        LazyVGrid(columns: AtlasLayout.twoColumns, spacing: 8) {
            StatTile(label: "Brightest Star", value: con.brightestStar)
            StatTile(label: "Best Season", value: con.season)
        }
        Text(con.mythology)
            .scaledFont(size: 12)
            .foregroundStyle(.white.opacity(0.86))
            .fixedSize(horizontal: false, vertical: true)
    }

    private struct ConstellationDiagramView: View {
        private struct PrecomputedDiagram {
            let hasArtwork: Bool
            let strokes: [(points: [ConstellationArtwork.Point2], closed: Bool)]
            let starSegments: [(ConstellationArtwork.Point2, ConstellationArtwork.Point2)]
            let uniqueStars: [ConstellationArtwork.Point2]
        }

        let constellation: Constellation
        private let diagram: PrecomputedDiagram

        init(constellation: Constellation) {
            self.constellation = constellation
            let frame = ConstellationArtwork.tangentFrame(for: constellation)
            let artwork = ConstellationArtwork.strokes(for: constellation.id)
            let strokes: [(points: [ConstellationArtwork.Point2], closed: Bool)] = artwork?.compactMap { stroke in
                let sampled = ConstellationArtwork.sampledPoints(for: stroke)
                return sampled.count >= 2 ? (sampled, stroke.closed) : nil
            } ?? []

            let segs = constellation.segments
            var starSegments: [(ConstellationArtwork.Point2, ConstellationArtwork.Point2)] = []
            starSegments.reserveCapacity(segs.count / 4)
            var uniqueStars: [ConstellationArtwork.Point2] = []
            var seenKeys = Set<Int64>()
            var i = 0
            while i + 3 < segs.count {
                let p1 = frame.normalized(fromUnitXYZ: SphereMath.raDecToUnitXYZ(raDeg: Double(segs[i]), decDeg: Double(segs[i + 1])))
                let p2 = frame.normalized(fromUnitXYZ: SphereMath.raDecToUnitXYZ(raDeg: Double(segs[i + 2]), decDeg: Double(segs[i + 3])))
                starSegments.append((p1, p2))
                for p in [p1, p2] {
                    let key = (Int64((p.x * 1000).rounded()) << 32) ^ (Int64((p.y * 1000).rounded()) & 0xFFFF_FFFF)
                    if seenKeys.insert(key).inserted {
                        uniqueStars.append(p)
                    }
                }
                i += 4
            }
            self.diagram = PrecomputedDiagram(
                hasArtwork: artwork != nil,
                strokes: strokes,
                starSegments: starSegments,
                uniqueStars: uniqueStars
            )
        }

        var body: some View {
            ZStack(alignment: .bottomTrailing) {
                Canvas { context, size in
                    let center = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
                    let scale = min(size.width, size.height) * 0.36
                    func toPt(_ np: ConstellationArtwork.Point2) -> CGPoint {
                        CGPoint(x: center.x + CGFloat(np.x) * scale, y: center.y - CGFloat(np.y) * scale)
                    }

                    // Illustrated figure outline & subtle translucent fill
                    for stroke in diagram.strokes {
                        var path = Path()
                        path.move(to: toPt(stroke.points[0]))
                        for pt in stroke.points.dropFirst() { path.addLine(to: toPt(pt)) }
                        if stroke.closed {
                            path.closeSubpath()
                            context.fill(path, with: .color(Color(red: 0.34, green: 0.68, blue: 1.0, opacity: 0.14)))
                        }
                        context.stroke(
                            path,
                            with: .color(Color(red: 0.48, green: 0.82, blue: 1.0, opacity: 0.72)),
                            style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round)
                        )
                    }

                    // Real star-pattern segments overlaid in warm gold
                    var starLines = Path()
                    for (a, b) in diagram.starSegments {
                        starLines.move(to: toPt(a))
                        starLines.addLine(to: toPt(b))
                    }
                    context.stroke(
                        starLines,
                        with: .color(Color(red: 1.0, green: 0.87, blue: 0.50, opacity: 0.85)),
                        style: StrokeStyle(lineWidth: 1.1, lineCap: .round)
                    )
                    for np in diagram.uniqueStars {
                        let sp = toPt(np)
                        let halo = CGRect(x: sp.x - 4.0, y: sp.y - 4.0, width: 8.0, height: 8.0)
                        context.fill(Path(ellipseIn: halo), with: .color(Color(red: 1.0, green: 0.92, blue: 0.68, opacity: 0.25)))
                        let dot = CGRect(x: sp.x - 1.9, y: sp.y - 1.9, width: 3.8, height: 3.8)
                        context.fill(Path(ellipseIn: dot), with: .color(Color(red: 1.0, green: 0.97, blue: 0.88, opacity: 1.0)))
                    }
                }
                .frame(height: 184)
                .background(
                    RadialGradient(
                        colors: [Color(red: 0.08, green: 0.14, blue: 0.26, opacity: 0.85), Color(red: 0.02, green: 0.035, blue: 0.075, opacity: 0.92)],
                        center: .center,
                        startRadius: 8,
                        endRadius: 140
                    ),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(.white.opacity(0.12), lineWidth: 0.6)
                )

                Text(diagram.hasArtwork ? "OUTLINE + STARS" : "STAR PATTERN")
                    .scaledFont(size: 8.5, weight: .bold, design: .rounded)
                    .tracking(0.7)
                    .foregroundStyle(.cyan.opacity(0.80))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2.5)
                    .background(.black.opacity(0.45), in: Capsule())
                    .padding(8)
            }
        }
    }

    // MARK: - Shared Chrome

    private func header(badge: String, title: String, subtitle: String) -> some View {
        HStack(alignment: .top, spacing: 6) {
            VStack(alignment: .leading, spacing: 3) {
                Text(badge.uppercased())
                    .scaledFont(size: 9, weight: .bold, design: .rounded)
                    .tracking(0.9)
                    .foregroundStyle(.cyan.opacity(0.92))
                Text(title)
                    .scaledFont(size: 19, weight: .semibold, design: .rounded)
                    .fixedSize(horizontal: false, vertical: true)
                Text(subtitle)
                    .scaledFont(size: 11)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .pointerStyle(isDragging ? .grabActive : .grabIdle)

            HStack(spacing: 6) {
                if isDisplaced {
                    Button(action: resetPosition) {
                        Image(systemName: "pin.circle.fill")
                            .scaledFont(size: 18)
                            .foregroundStyle(.cyan.opacity(isPinHovering ? 1.0 : 0.78))
                    }
                    .buttonStyle(.plain)
                    .onHover { isPinHovering = $0 }
                    .help("Reset position")
                    .accessibilityLabel("Reset position")
                    .transition(.scale(scale: 0.7).combined(with: .opacity))
                }

                Button {
                    vm.clearSelection()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .scaledFont(size: 18)
                        .foregroundStyle(.white.opacity(0.45))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close inspector")
            }
            .animation(.spring(response: 0.24, dampingFraction: 0.85), value: isDisplaced)
        }
    }

    private func signatureRecordBanner(_ record: String) -> some View {
        HStack(spacing: 7) {
            Image(systemName: "trophy.fill")
                .scaledFont(size: 10.5, weight: .semibold)
                .foregroundStyle(.yellow)
            Text(record)
                .scaledFont(size: 11.5, weight: .semibold, design: .rounded)
                .foregroundStyle(.yellow.opacity(0.95))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.yellow.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(.yellow.opacity(0.26), lineWidth: 0.6)
        )
    }

    @ViewBuilder
    private func funFactsSection(_ facts: [String]) -> some View {
        if !facts.isEmpty {
            VStack(alignment: .leading, spacing: isFunFactsExpanded ? 7 : 0) {
                Button {
                    withAnimation(.spring(response: 0.26, dampingFraction: 0.86)) {
                        isFunFactsExpanded.toggle()
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "sparkles")
                            .scaledFont(size: 9.5, weight: .semibold)
                            .foregroundStyle(.yellow)
                        Text("DID YOU KNOW?")
                            .scaledFont(size: 9, weight: .bold, design: .rounded)
                            .tracking(0.7)
                            .foregroundStyle(.yellow.opacity(0.92))
                        Spacer()
                        Image(systemName: "chevron.right")
                            .scaledFont(size: 9, weight: .semibold)
                            .foregroundStyle(.yellow.opacity(0.7))
                            .rotationEffect(.degrees(isFunFactsExpanded ? 90 : 0))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isFunFactsExpanded ? "Collapse fun facts" : "Expand fun facts")

                if isFunFactsExpanded {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(facts, id: \.self) { fact in
                            HStack(alignment: .top, spacing: 7) {
                                Circle()
                                    .fill(Color.yellow.opacity(0.85))
                                    .frame(width: 4.5, height: 4.5)
                                    .padding(.top, 5.5)
                                Text(fact)
                                    .scaledFont(size: 11.5)
                                    .foregroundStyle(.white.opacity(0.88))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(.yellow.opacity(0.20), lineWidth: 0.6)
            )
        }
    }

    private func pill(_ text: String, color: Color) -> some View {
        Text(text)
            .scaledFont(size: 10, weight: .semibold)
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.82)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color.opacity(0.14), in: Capsule())
    }
}
