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

    private static let posixLocale = Locale(identifier: "en_US_POSIX")

    private static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: posixLocale)
    }

    @MainActor
    private struct StaticCatalogIndex {
        let bodies: [(body: PlanetaryBody, name: String)]
        let landmarks: [(landmark: PlanetaryLandmark, searchable: String)]
        let missions: [(mission: SpaceMission, searchable: String)]
        let solarZones: [(zone: SolarSystemZone, searchable: String)]
        let spaceXMissions: [(mission: SpaceXMission, searchable: String)]
        let spaceXRockets: [(rocket: SpaceXRocket, searchable: String)]
        let spaceXEngines: [(engine: SpaceXEngine, searchable: String)]

        static let shared: StaticCatalogIndex = {
            let bodies = SolarSystemCatalog.allBodies.map { ($0, SearchSheetView.fold($0.name)) }
            let landmarks = LandmarkCatalog.allLandmarks.map {
                ($0, SearchSheetView.fold("\($0.name) \($0.locationName) \($0.era.rawValue)"))
            }
            let missions = SpaceMissionCatalog.allMissions.map { m in
                let instText = m.instruments.map { "\($0.name) \($0.category) \($0.role)" }.joined(separator: " ")
                return (m, SearchSheetView.fold("\(m.name) \(m.shortLabel) \(m.agency) \(instText)"))
            }
            let zones = SolarSystemPhenomenaCatalog.zones.map {
                ($0, SearchSheetView.fold("\($0.name) \($0.subtitle)"))
            }
            let sxMissions = SpaceXCatalog.missions.map {
                ($0, SearchSheetView.fold("\($0.title) \($0.id)"))
            }
            let sxRockets = SpaceXCatalog.rockets.map {
                ($0, SearchSheetView.fold("\($0.name) \($0.id.rawValue)"))
            }
            let sxEngines = SpaceXEngineCatalog.engines.map {
                ($0, SearchSheetView.fold("\($0.name) \($0.shortName) \($0.family) \($0.propellants)"))
            }
            return StaticCatalogIndex(
                bodies: bodies,
                landmarks: landmarks,
                missions: missions,
                solarZones: zones,
                spaceXMissions: sxMissions,
                spaceXRockets: sxRockets,
                spaceXEngines: sxEngines
            )
        }()
    }

    @MainActor
    private final class RepositorySearchCache {
        static var cachedCounts: (Int, Int)?
        static var countries: [(country: Country, nameAndCapital: String, aliases: [String])] = []
        static var constellations: [(constellation: Constellation, searchable: String)] = []

        static func ensureLoaded(for repo: AtlasRepository) {
            let counts = (repo.countries.count, repo.constellations.count)
            if let existing = cachedCounts, existing == counts { return }
            cachedCounts = counts
            countries = repo.countries.map { c in
                (c, SearchSheetView.fold("\(c.name) \(c.capital)"), c.acceptedAliases.map(SearchSheetView.fold))
            }
            constellations = repo.constellations.map { k in
                (k, SearchSheetView.fold("\(k.name) \(k.englishName)"))
            }
        }
    }

    private func computeResults() -> [SearchResult] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let fq = Self.fold(q)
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

        if fq.isEmpty {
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

        let idx = StaticCatalogIndex.shared
        RepositorySearchCache.ensureLoaded(for: vm.repository)

        func matchesKeyword(_ keywords: [String], minPrefix: Int = 3) -> Bool {
            keywords.contains { kw in
                fq.contains(kw) || (fq.count >= minPrefix && kw.hasPrefix(fq))
            }
        }

        let isExplicitSpaceX = matchesKeyword(["spacex", "boca chica", "mechazilla", "super heavy"], minPrefix: 3)
            || fq.contains("mars landing")
        let isSpaceXVehicleQuery = isExplicitSpaceX
            || matchesKeyword(["starship", "falcon", "dragon", "raptor", "merlin", "draco"], minPrefix: 3)

        func appendSpaceXMatches() {
            guard filter == .all else { return }
            for entry in idx.spaceXMissions where isExplicitSpaceX || (fq.count >= 3 && entry.searchable.contains(fq)) {
                appendUnique(.spaceX(entry.mission))
            }
            for entry in idx.spaceXRockets where isExplicitSpaceX || (fq.count >= 3 && entry.searchable.contains(fq)) {
                appendUnique(.rocket(entry.rocket))
            }
            let genericEngineQuery = isExplicitSpaceX || fq == "engine" || fq == "engines" || fq.contains("rocket engine")
            for entry in idx.spaceXEngines where genericEngineQuery || (fq.count >= 2 && entry.searchable.contains(fq)) {
                appendUnique(.engine(entry.engine))
            }
        }

        // Only lead with SpaceX when the user actually typed a SpaceX/vehicle/engine keyword.
        if isSpaceXVehicleQuery {
            appendSpaceXMatches()
        }

        let matchesPlutoEgg = matchesKeyword(["pluto", "9th planet", "ninth planet", "dwarf planet", "charon", "tombaugh", "new horizons"])
        if matchesPlutoEgg {
            if filter == .all || filter == .worlds {
                appendUnique(vm.progress.plutoUnlocked ? .body(SolarSystemCatalog.pluto) : .plutoEasterEgg)
            }
            if (filter == .all || filter == .missions), let nh = SpaceMissionCatalog.mission(id: "new-horizons") {
                appendUnique(.mission(nh))
            }
        }
        let matchesHalleyEgg = matchesKeyword(["halley", "comet", "1p/halley", "2061", "1986", "giotto", "orionids", "aquariids"])
        if matchesHalleyEgg {
            if filter == .all || filter == .worlds { appendUnique(.halleyEasterEgg) }
            if (filter == .all || filter == .missions), let giotto = SpaceMissionCatalog.mission(id: "giotto") {
                appendUnique(.mission(giotto))
            }
        }

        if filter == .all || filter == .worlds {
            for entry in idx.bodies {
                if !vm.progress.plutoUnlocked && (entry.body.id == "pluto" || entry.body.id == "charon") { continue }
                if entry.name.contains(fq) { appendUnique(.body(entry.body)) }
            }
        }
        if filter == .all {
            var count = 0
            for entry in RepositorySearchCache.countries {
                if entry.nameAndCapital.contains(fq) || entry.aliases.contains(fq) {
                    appendUnique(.country(entry.country))
                    count += 1
                    if count == 8 { break }
                }
            }
        }
        if filter == .all || filter == .wonders {
            var count = 0
            for entry in idx.landmarks {
                if !vm.progress.plutoUnlocked && entry.landmark.bodyID == "pluto" { continue }
                if filter == .wonders, let era = wonderEraFilter, entry.landmark.era != era { continue }
                if entry.searchable.contains(fq) {
                    appendUnique(.landmark(entry.landmark))
                    count += 1
                    if filter != .wonders && count == 6 { break }
                }
            }
        }
        if filter == .all || filter == .missions {
            var count = 0
            for entry in idx.missions {
                if !vm.progress.plutoUnlocked && entry.mission.bodyID == "pluto" { continue }
                if !vm.progress.halleyUnlocked && entry.mission.bodyID == "halley" { continue }
                if entry.searchable.contains(fq) {
                    appendUnique(.mission(entry.mission))
                    count += 1
                    if count == 10 { break }
                }
            }
        }
        if filter == .all {
            if matchesKeyword(["hohmann", "mars window", "launch window"], minPrefix: 4) { appendUnique(.marsWindow) }
            if matchesKeyword(["eclipse", "solar eclipse", "totality"], minPrefix: 4) { appendUnique(.solarEvent(.solarEclipse)) }
            if matchesKeyword(["eclipse", "lunar", "blood moon"], minPrefix: 4) { appendUnique(.solarEvent(.lunarEclipse)) }
            if matchesKeyword(["parade", "align", "syzygy", "line up", "eclipse"], minPrefix: 4) { appendUnique(.solarEvent(.planetParade)) }
            if matchesKeyword(["size", "scale", "lineup", "compare"], minPrefix: 4) { appendUnique(.sizeLineup) }
            for entry in idx.solarZones where entry.searchable.contains(fq) || (fq.contains("goldilocks") && entry.zone.id == "habitable-zone") {
                appendUnique(.solarZone(entry.zone))
            }
            var constCount = 0
            for entry in RepositorySearchCache.constellations where entry.searchable.contains(fq) {
                appendUnique(.constellation(entry.constellation))
                constCount += 1
                if constCount == 5 { break }
            }
            if !isSpaceXVehicleQuery {
                appendSpaceXMatches()
            }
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
        .excludeFromTitlebarDoubleClick()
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
        if case .explore = vm.mode {
        } else {
            vm.setMode(.explore)
        }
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
