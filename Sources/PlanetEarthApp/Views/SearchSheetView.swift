import SwiftUI
import AtlasCore

struct SearchSheetView: View {
    @Environment(\.uiUpScale) private var upScale
    let vm: AtlasViewModel
    @State private var query: String = ""
    @State private var filter: SearchFilter = .all
    @State private var wonderEraFilter: WonderEra? = nil
    @State private var cachedResults: [SearchResult] = []
    @State private var selectedIndex: Int = 0
    @FocusState private var focused: Bool

    private enum SearchFilter: String, CaseIterable, Identifiable {
        case all = "All"
        case missions = "Missions"
        case worlds = "Worlds"
        case wonders = "Wonders"
        var id: String { rawValue }
    }

    private enum SearchResult: Identifiable {
        case body(PlanetaryBody)
        case country(Country)
        case landmark(PlanetaryLandmark)
        case mission(SpaceMission)
        case constellation(Constellation)
        case solarZone(SolarSystemZone)
        case marsWindow
        case solarEvent(SolarSystemEventPreset)
        case sizeLineup
        case plutoEasterEgg
        case halleyEasterEgg
        case spaceX(SpaceXMission)
        case rocket(SpaceXRocket)
        case engine(SpaceXEngine)

        var id: String {
            switch self {
            case .body(let b): "b-\(b.id)"
            case .country(let c): "c-\(c.isoA3)"
            case .landmark(let l): "l-\(l.id)"
            case .mission(let m): "m-\(m.id)"
            case .constellation(let k): "k-\(k.id)"
            case .solarZone(let z): "z-\(z.id)"
            case .marsWindow: "mars-window"
            case .solarEvent(let p): "ev-\(p.id)"
            case .sizeLineup: "size-lineup"
            case .plutoEasterEgg: "egg-pluto"
            case .halleyEasterEgg: "egg-halley"
            case .spaceX(let sx): "sx-\(sx.id)"
            case .rocket(let r): "r-\(r.id.rawValue)"
            case .engine(let e): "e-\(e.id.rawValue)"
            }
        }
    }

    private func computeResults() -> [SearchResult] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        func has(_ text: String) -> Bool { text.localizedCaseInsensitiveContains(q) }
        let visibleMissions = SpaceMissionCatalog.visibleMissions(
            plutoUnlocked: vm.progress.plutoUnlocked,
            halleyUnlocked: vm.progress.halleyUnlocked
        )
        var items: [SearchResult] = []
        var seenIDs = Set<String>()
        func appendUnique(_ result: SearchResult) {
            if seenIDs.insert(result.id).inserted {
                items.append(result)
            }
        }

        if q.isEmpty {
            switch filter {
            case .all:
                SolarSystemCatalog.primaryBodies.prefix(5).forEach { appendUnique(.body($0)) }
                LandmarkCatalog.earthWonders.prefix(4).forEach { appendUnique(.landmark($0)) }
                visibleMissions.prefix(5).forEach { appendUnique(.mission($0)) }
            case .missions:
                visibleMissions.forEach { appendUnique(.mission($0)) }
            case .worlds:
                SolarSystemCatalog.primaryBodies.forEach { appendUnique(.body($0)) }
                if vm.progress.plutoUnlocked {
                    SolarSystemCatalog.dwarfPlanets.forEach { appendUnique(.body($0)) }
                }
            case .wonders:
                LandmarkCatalog.allLandmarks.filter { lm in
                    if !vm.progress.plutoUnlocked && lm.bodyID == "pluto" { return false }
                    if let era = wonderEraFilter, lm.era != era { return false }
                    return true
                }.forEach { appendUnique(.landmark($0)) }
            }
            return filter == .wonders ? items : Array(items.prefix(18))
        }

        if filter == .all,
           has("spacex") || has("starship") || has("falcon") || has("dragon") || has("boca") || has("mechazilla") || has("mars landing") {
            SpaceXCatalog.missions.forEach { appendUnique(.spaceX($0)) }
            SpaceXCatalog.rockets.forEach { appendUnique(.rocket($0)) }
        }
        if filter == .all {
            let genericEngineQuery = has("spacex") || has("rocket engine") || q.caseInsensitiveCompare("engine") == .orderedSame || q.caseInsensitiveCompare("engines") == .orderedSame
            for eng in SpaceXEngineCatalog.engines where genericEngineQuery || has(eng.name) || has(eng.shortName) || has(eng.family) || has(eng.propellants) {
                appendUnique(.engine(eng))
            }
        }
        let matchesPlutoEgg = ["pluto", "9th planet", "ninth planet", "dwarf planet", "charon", "tombaugh", "new horizons"].contains { q.localizedCaseInsensitiveContains($0) }
        if matchesPlutoEgg {
            if filter == .all || filter == .worlds {
                appendUnique(vm.progress.plutoUnlocked ? .body(SolarSystemCatalog.pluto) : .plutoEasterEgg)
            }
            if (filter == .all || filter == .missions), let nh = SpaceMissionCatalog.mission(id: "new-horizons") {
                appendUnique(.mission(nh))
            }
        }
        let matchesHalleyEgg = ["halley", "comet", "1p/halley", "2061", "1986", "giotto", "orionids", "aquariids"].contains { q.localizedCaseInsensitiveContains($0) }
        if matchesHalleyEgg {
            if filter == .all || filter == .worlds { appendUnique(.halleyEasterEgg) }
            if (filter == .all || filter == .missions), let giotto = SpaceMissionCatalog.mission(id: "giotto") {
                appendUnique(.mission(giotto))
            }
        }
        if filter == .all {
            if ["hohmann", "mars window", "launch window"].contains(where: { q.localizedCaseInsensitiveContains($0) }) { appendUnique(.marsWindow) }
            if ["eclipse", "solar eclipse", "totality"].contains(where: { q.localizedCaseInsensitiveContains($0) }) { appendUnique(.solarEvent(.solarEclipse)) }
            if ["eclipse", "lunar", "blood moon"].contains(where: { q.localizedCaseInsensitiveContains($0) }) { appendUnique(.solarEvent(.lunarEclipse)) }
            if ["parade", "align", "syzygy", "line up", "eclipse"].contains(where: { q.localizedCaseInsensitiveContains($0) }) { appendUnique(.solarEvent(.planetParade)) }
            if ["size", "scale", "lineup", "compare"].contains(where: { q.localizedCaseInsensitiveContains($0) }) { appendUnique(.sizeLineup) }
            SolarSystemPhenomenaCatalog.zones.filter {
                has($0.name) || has($0.subtitle) || (q.localizedCaseInsensitiveContains("goldilocks") && $0.id == "habitable-zone")
            }.forEach { appendUnique(.solarZone($0)) }
        }

        if filter == .all || filter == .worlds {
            SolarSystemCatalog.allBodies.filter { b in
                if !vm.progress.plutoUnlocked && (b.id == "pluto" || b.id == "charon") { return false }
                return has(b.name)
            }.forEach { appendUnique(.body($0)) }
        }
        if filter == .all {
            vm.repository.countries.filter {
                has($0.name) || has($0.capital) || $0.acceptedAliases.contains { $0.caseInsensitiveCompare(q) == .orderedSame }
            }.prefix(8).forEach { appendUnique(.country($0)) }
        }
        if filter == .all || filter == .wonders {
            let matching = LandmarkCatalog.allLandmarks.filter { lm in
                if !vm.progress.plutoUnlocked && lm.bodyID == "pluto" { return false }
                if filter == .wonders, let era = wonderEraFilter, lm.era != era { return false }
                return has(lm.name) || has(lm.locationName) || has(lm.era.rawValue)
            }
            (filter == .wonders ? matching : Array(matching.prefix(6))).forEach { appendUnique(.landmark($0)) }
        }
        if filter == .all || filter == .missions {
            visibleMissions.filter { m in
                has(m.name) || has(m.shortLabel) || has(m.agency) || m.instruments.contains {
                    has($0.name) || has($0.category) || has($0.role)
                }
            }.prefix(10).forEach { appendUnique(.mission($0)) }
        }
        if filter == .all {
            vm.repository.constellations.filter {
                has($0.name) || has($0.englishName)
            }.prefix(5).forEach { appendUnique(.constellation($0)) }
        }
        return filter == .wonders ? items : Array(items.prefix(16))
    }

    private func refreshResults() {
        cachedResults = computeResults()
        selectedIndex = 0
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .scaledFont(size: 16)
                    .foregroundStyle(.secondary)
                TextField("Search countries, planets, moons, wonders, JWST, constellations…", text: $query)
                    .textFieldStyle(.plain)
                    .scaledFont(size: 15)
                    .focused($focused)
                    .onSubmit {
                        if cachedResults.indices.contains(selectedIndex) {
                            activate(cachedResults[selectedIndex])
                        }
                    }
                    .onKeyPress(.downArrow) {
                        if !cachedResults.isEmpty { selectedIndex = min(cachedResults.count - 1, selectedIndex + 1) }
                        return .handled
                    }
                    .onKeyPress(.upArrow) {
                        if !cachedResults.isEmpty { selectedIndex = max(0, selectedIndex - 1) }
                        return .handled
                    }
                Button {
                    vm.showSearch = false
                } label: {
                    Text("ESC")
                        .scaledFont(size: 9, weight: .bold, design: .monospaced)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 5))
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
                .accessibilityLabel("Close search")
            }
            .padding(14)

            HStack(spacing: 6) {
                ForEach(SearchFilter.allCases) { f in
                    AtlasChipButton(title: f.rawValue, isActive: filter == f, horizontalPadding: 10, verticalPadding: 4) {
                        filter = f
                    }
                }
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.bottom, filter == .wonders ? 8 : 10)

            if filter == .wonders {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 5) {
                        AtlasChipButton(title: "All", isActive: wonderEraFilter == nil, fontSize: 10, horizontalPadding: 8, verticalPadding: 3.5) {
                            wonderEraFilter = nil
                        }
                        ForEach(WonderEra.allCases, id: \.self) { era in
                            AtlasChipButton(
                                title: era.shortLabel,
                                icon: era.markerIcon,
                                isActive: wonderEraFilter == era,
                                tint: era.markerColor,
                                inactiveFill: .white.opacity(0.06),
                                fontSize: 10,
                                horizontalPadding: 8,
                                verticalPadding: 3.5
                            ) {
                                wonderEraFilter = era
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                }
                .padding(.bottom, 10)
            }

            Divider().background(.white.opacity(0.14))

            ScrollViewReader { proxy in
                ScrollView {
                    if cachedResults.isEmpty {
                        Text("No matches for “\(query)”")
                            .scaledFont(size: 12.5)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 28)
                    } else {
                        LazyVStack(alignment: .leading, spacing: 2) {
                            ForEach(Array(cachedResults.enumerated()), id: \.element.id) { idx, res in
                                Button { activate(res) } label: {
                                    resultRow(res)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(idx == selectedIndex ? Color.cyan.opacity(0.16) : Color.clear, in: RoundedRectangle(cornerRadius: 8))
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .id(res.id)
                            }
                        }
                        .padding(.horizontal, 4)
                        .padding(.vertical, 6)
                    }
                }
                .frame(maxHeight: min(440, 340 * upScale))
                .onChange(of: selectedIndex) { _, idx in
                    if cachedResults.indices.contains(idx) {
                        proxy.scrollTo(cachedResults[idx].id, anchor: .center)
                    }
                }
            }
        }
        .frame(width: min(660, 520 * upScale))
        .atlasGlassCard(cornerRadius: 22)
        .foregroundStyle(.white)
        .onAppear {
            refreshResults()
            focused = true
        }
        .onChange(of: query) { _, _ in refreshResults() }
        .onChange(of: filter) { _, _ in refreshResults() }
        .onChange(of: wonderEraFilter) { _, _ in refreshResults() }
    }

    private func row(_ title: String, badge: String, badgeColor: Color = .secondary, badgeMono: Bool = false, @ViewBuilder icon: () -> some View) -> some View {
        HStack(spacing: 10) {
            icon()
            Text(title).fontWeight(.semibold)
            Spacer()
            Text(badge)
                .scaledFont(size: badgeMono || badge == badge.uppercased() ? 9 : 10, weight: badgeMono || badge == badge.uppercased() ? .bold : .regular, design: badgeMono ? .monospaced : nil)
                .foregroundStyle(badgeColor)
        }
        .scaledFont(size: 13)
    }

    @ViewBuilder
    private func resultRow(_ res: SearchResult) -> some View {
        switch res {
        case .body(let b):
            row(b.name, badge: b.kind.rawValue.uppercased()) { Circle().fill(Color(rgb: b.accentTint)).frame(width: 10, height: 10) }
        case .country(let c):
            HStack(spacing: 10) {
                Text(c.flagEmoji)
                Text(c.name).fontWeight(.semibold)
                Text(c.capital).scaledFont(size: 11).foregroundStyle(.secondary)
                Spacer()
                Text(c.region).scaledFont(size: 10).foregroundStyle(.secondary)
            }
            .scaledFont(size: 13)
        case .landmark(let l):
            row(l.name, badge: l.era.rawValue) { Image(systemName: l.era.markerIcon).foregroundStyle(l.era.markerColor) }
        case .mission(let m):
            row(m.name, badge: m.agency) { Image(systemName: "antenna.radiowaves.left.and.right").foregroundStyle(.cyan) }
        case .constellation(let k):
            row(k.name, badge: "CONSTELLATION") { Image(systemName: "star.fill").foregroundStyle(.indigo) }
        case .solarZone(let z):
            row(z.name, badge: "ORRERY ZONE", badgeColor: Color(rgb: z.accentColor)) { Circle().fill(Color(rgb: z.accentColor)).frame(width: 9, height: 9) }
        case .marsWindow:
            row("Earth → Mars Hohmann Window", badge: "SIMULATOR", badgeColor: .green) { Image(systemName: "arrow.triangle.swap").foregroundStyle(.green) }
        case .solarEvent(let preset):
            row(preset.title, badge: preset.badgeLabel, badgeColor: .yellow) { Image(systemName: preset.icon).foregroundStyle(.yellow) }
        case .sizeLineup:
            row("True 1:1 Size Comparison Lineup", badge: "SCALE", badgeColor: .cyan) { Image(systemName: "circle.grid.2x2.fill").foregroundStyle(.cyan) }
        case .plutoEasterEgg:
            row("Pluto & Charon", badge: "DISCOVER", badgeColor: .orange, badgeMono: true) { Image(systemName: "sparkles").foregroundStyle(.orange) }
        case .halleyEasterEgg:
            row("Halley's Comet (1P/Halley)", badge: vm.progress.halleyUnlocked ? "COMET" : "DISCOVER", badgeColor: .cyan, badgeMono: true) { Image(systemName: "sparkle").foregroundStyle(.cyan) }
        case .spaceX(let sx):
            row(sx.title, badge: "SPACEX PROFILE", badgeColor: .orange, badgeMono: true) { Image(systemName: "arrow.up.forward.circle.fill").foregroundStyle(.white) }
        case .rocket(let r):
            row(r.name, badge: "ROCKET FLEET", badgeColor: .cyan, badgeMono: true) { Image(systemName: "paperplane.circle.fill").foregroundStyle(.white) }
        case .engine(let e):
            row(e.name, badge: "SPACEX ENGINE", badgeColor: .orange, badgeMono: true) { Image(systemName: "flame.circle.fill").foregroundStyle(.orange) }
        }
    }

    private func activate(_ res: SearchResult) {
        vm.showSearch = false
        switch res {
        case .body(let b): vm.switchBody(b)
        case .country(let c): vm.selectCountry(c, zoomIn: true)
        case .landmark(let l): vm.selectLandmark(l)
        case .mission(let m): vm.selectMission(m)
        case .constellation(let k): vm.selectConstellation(k)
        case .solarZone(let z): vm.selectSolarZone(z)
        case .marsWindow:
            if !vm.isSolarSystemView { vm.enterSolarSystemView() }
            if !vm.overlays.marsLaunchWindow { vm.toggleMarsLaunchWindow() }
        case .solarEvent(let preset):
            if !vm.isSolarSystemView && vm.activeBody.isEarth && (preset == .solarEclipse || preset == .lunarEclipse) {
                vm.activateEarthEclipse(preset)
            } else {
                vm.activateSolarEvent(preset: preset)
            }
        case .sizeLineup:
            vm.activateSizeLineup(focus: .allWithSun)
        case .plutoEasterEgg: vm.unlockAndVisitPluto(visitBody: false)
        case .halleyEasterEgg: vm.unlockAndInspectHalley(jumpToPerihelion: true)
        case .spaceX(let sx): vm.openSpaceX(missionID: sx.id, tab: .flight2D)
        case .rocket(let r): vm.openSpaceX(rocketID: r.id, tab: .rocketFleet)
        case .engine(let e): vm.openSpaceX(engineID: e.id, tab: .engines)
        }
    }
}
