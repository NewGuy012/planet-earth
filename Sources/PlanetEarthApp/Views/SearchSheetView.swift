import SwiftUI
import AtlasCore

struct SearchSheetView: View {
    @Environment(\.uiFontScale) private var fontScale
    @Bindable var vm: AtlasViewModel
    @State private var query: String = ""
    @State private var filter: SearchFilter = .all
    @State private var wonderEraFilter: WonderEra? = nil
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

    private var results: [SearchResult] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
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

        // Hidden Easter Egg triggers in Search (respecting active filter & deduplicating unlocked entries)
        if filter == .all,
           q.contains("spacex") || q.contains("starship") || q.contains("falcon") || q.contains("dragon") || q.contains("boca") || q.contains("mechazilla") || q.contains("mars landing") {
            SpaceXCatalog.missions.forEach { appendUnique(.spaceX($0)) }
            SpaceXCatalog.rockets.forEach { appendUnique(.rocket($0)) }
        }
        if filter == .all {
            let genericEngineQuery = q.contains("spacex") || q.contains("rocket engine") || q == "engine" || q == "engines"
            for eng in SpaceXEngineCatalog.engines {
                if genericEngineQuery
                    || eng.name.lowercased().contains(q)
                    || eng.shortName.lowercased().contains(q)
                    || eng.family.lowercased().contains(q)
                    || eng.propellants.lowercased().contains(q) {
                    appendUnique(.engine(eng))
                }
            }
        }
        let matchesPlutoEgg = q.contains("pluto") || q.contains("9th planet") || q.contains("ninth planet") || q.contains("dwarf planet") || q.contains("charon") || q.contains("tombaugh") || q.contains("new horizons")
        if matchesPlutoEgg {
            if filter == .all || filter == .worlds {
                if vm.progress.plutoUnlocked {
                    appendUnique(.body(SolarSystemCatalog.pluto))
                } else {
                    appendUnique(.plutoEasterEgg)
                }
            }
            if (filter == .all || filter == .missions), let nh = SpaceMissionCatalog.mission(id: "new-horizons") {
                appendUnique(.mission(nh))
            }
        }
        let matchesHalleyEgg = q.contains("halley") || q.contains("comet") || q.contains("1p/halley") || q.contains("2061") || q.contains("1986") || q.contains("giotto") || q.contains("orionids") || q.contains("aquariids")
        if matchesHalleyEgg {
            if filter == .all || filter == .worlds {
                appendUnique(.halleyEasterEgg)
            }
            if (filter == .all || filter == .missions), let giotto = SpaceMissionCatalog.mission(id: "giotto") {
                appendUnique(.mission(giotto))
            }
        }
        if filter == .all {
            if q.contains("hohmann") || q.contains("mars window") || q.contains("launch window") {
                appendUnique(.marsWindow)
            }
            if q.contains("eclipse") || q.contains("solar eclipse") || q.contains("totality") {
                appendUnique(.solarEvent(.solarEclipse))
            }
            if q.contains("eclipse") || q.contains("lunar") || q.contains("blood moon") {
                appendUnique(.solarEvent(.lunarEclipse))
            }
            if q.contains("parade") || q.contains("align") || q.contains("syzygy") || q.contains("line up") || q.contains("eclipse") {
                appendUnique(.solarEvent(.planetParade))
            }
            if q.contains("size") || q.contains("scale") || q.contains("lineup") || q.contains("compare") {
                appendUnique(.sizeLineup)
            }
            SolarSystemPhenomenaCatalog.zones.filter {
                $0.name.lowercased().contains(q) || $0.subtitle.lowercased().contains(q) || (q.contains("goldilocks") && $0.id == "habitable-zone")
            }.forEach { appendUnique(.solarZone($0)) }
        }

        if filter == .all || filter == .worlds {
            SolarSystemCatalog.allBodies.filter { b in
                if !vm.progress.plutoUnlocked && (b.id == "pluto" || b.id == "charon") { return false }
                return b.name.lowercased().contains(q)
            }.forEach { appendUnique(.body($0)) }
        }
        if filter == .all {
            vm.repository.countries.filter {
                $0.name.lowercased().contains(q) || $0.capital.lowercased().contains(q) || $0.acceptedAliases.contains { $0.lowercased() == q }
            }.prefix(8).forEach { appendUnique(.country($0)) }
        }
        if filter == .all || filter == .wonders {
            let matching = LandmarkCatalog.allLandmarks.filter { lm in
                if !vm.progress.plutoUnlocked && lm.bodyID == "pluto" { return false }
                if filter == .wonders, let era = wonderEraFilter, lm.era != era { return false }
                return lm.name.lowercased().contains(q) || lm.locationName.lowercased().contains(q) || lm.era.rawValue.lowercased().contains(q)
            }
            (filter == .wonders ? matching : Array(matching.prefix(6))).forEach { appendUnique(.landmark($0)) }
        }
        if filter == .all || filter == .missions {
            visibleMissions.filter { m in
                m.name.lowercased().contains(q) ||
                m.shortLabel.lowercased().contains(q) ||
                m.agency.lowercased().contains(q) ||
                m.instruments.contains {
                    $0.name.lowercased().contains(q) ||
                    $0.category.lowercased().contains(q) ||
                    $0.role.lowercased().contains(q)
                }
            }.prefix(10).forEach { appendUnique(.mission($0)) }
        }
        if filter == .all {
            vm.repository.constellations.filter {
                $0.name.lowercased().contains(q) || $0.englishName.lowercased().contains(q)
            }.prefix(5).forEach { appendUnique(.constellation($0)) }
        }
        return filter == .wonders ? items : Array(items.prefix(16))
    }

    var body: some View {
        let currentResults = results
        let upScale = max(1.0, fontScale)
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
                        if let first = currentResults.first { activate(first) }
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
            }
            .padding(14)

            HStack(spacing: 6) {
                ForEach(SearchFilter.allCases) { f in
                    let active = filter == f
                    Button {
                        filter = f
                    } label: {
                        Text(f.rawValue)
                            .scaledFont(size: 10.5, weight: active ? .semibold : .medium)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(active ? Color.cyan.opacity(0.24) : Color.white.opacity(0.07), in: Capsule())
                            .foregroundStyle(active ? .cyan : .white.opacity(0.75))
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.bottom, filter == .wonders ? 8 : 10)

            if filter == .wonders {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 5) {
                        wonderChip(title: "All", era: nil)
                        ForEach(WonderEra.allCases, id: \.self) { era in
                            wonderChip(title: era.shortLabel, era: era)
                        }
                    }
                    .padding(.horizontal, 14)
                }
                .padding(.bottom, 10)
            }

            Divider().background(.white.opacity(0.14))

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(currentResults) { res in
                        Button { activate(res) } label: {
                            resultRow(res)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 6)
            }
            .frame(maxHeight: min(440, 340 * upScale))
        }
        .frame(width: min(660, 520 * upScale))
        .atlasGlassCard(cornerRadius: 22)
        .foregroundStyle(.white)
        .onAppear { focused = true }
    }

    private func wonderChip(title: String, era: WonderEra?) -> some View {
        let active = wonderEraFilter == era
        let tint: Color = era?.markerColor ?? .cyan
        return Button {
            wonderEraFilter = era
        } label: {
            HStack(spacing: 4) {
                if let era {
                    Image(systemName: era.markerIcon)
                        .scaledFont(size: 8.5)
                }
                Text(title)
                    .scaledFont(size: 10, weight: active ? .semibold : .medium)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3.5)
            .background(active ? tint.opacity(0.24) : Color.white.opacity(0.06), in: Capsule())
            .foregroundStyle(active ? tint : .white.opacity(0.75))
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func resultRow(_ res: SearchResult) -> some View {
        HStack(spacing: 10) {
            switch res {
            case .body(let b):
                Circle()
                    .fill(Color(rgb: b.accentTint))
                    .frame(width: 10, height: 10)
                Text(b.name).fontWeight(.semibold)
                Spacer()
                Text(b.kind.rawValue.uppercased()).scaledFont(size: 9, weight: .bold).foregroundStyle(.secondary)
            case .country(let c):
                Text(c.flagEmoji)
                Text(c.name).fontWeight(.semibold)
                Text(c.capital).scaledFont(size: 11).foregroundStyle(.secondary)
                Spacer()
                Text(c.region).scaledFont(size: 10).foregroundStyle(.secondary)
            case .landmark(let l):
                Image(systemName: l.era.markerIcon).foregroundStyle(l.era.markerColor)
                Text(l.name).fontWeight(.semibold)
                Spacer()
                Text(l.era.rawValue).scaledFont(size: 10).foregroundStyle(.secondary)
            case .mission(let m):
                Image(systemName: "antenna.radiowaves.left.and.right").foregroundStyle(.cyan)
                Text(m.name).fontWeight(.semibold)
                Spacer()
                Text(m.agency).scaledFont(size: 10).foregroundStyle(.secondary)
            case .constellation(let k):
                Image(systemName: "star.fill").foregroundStyle(.indigo)
                Text(k.name).fontWeight(.semibold)
                Spacer()
                Text("CONSTELLATION").scaledFont(size: 9, weight: .bold).foregroundStyle(.secondary)
            case .solarZone(let z):
                Circle().fill(Color(rgb: z.accentColor)).frame(width: 9, height: 9)
                Text(z.name).fontWeight(.semibold)
                Spacer()
                Text("ORRERY ZONE").scaledFont(size: 9, weight: .bold).foregroundStyle(Color(rgb: z.accentColor))
            case .marsWindow:
                Image(systemName: "arrow.triangle.swap").foregroundStyle(.green)
                Text("Earth → Mars Hohmann Window").fontWeight(.semibold)
                Spacer()
                Text("SIMULATOR").scaledFont(size: 9, weight: .bold).foregroundStyle(.green)
            case .solarEvent(let preset):
                Image(systemName: preset.icon).foregroundStyle(.yellow)
                Text(preset.title).fontWeight(.semibold)
                Spacer()
                Text(preset.badgeLabel).scaledFont(size: 9, weight: .bold).foregroundStyle(.yellow)
            case .sizeLineup:
                Image(systemName: "circle.grid.2x2.fill").foregroundStyle(.cyan)
                Text("True 1:1 Size Comparison Lineup").fontWeight(.semibold)
                Spacer()
                Text("SCALE").scaledFont(size: 9, weight: .bold).foregroundStyle(.cyan)
            case .plutoEasterEgg:
                Image(systemName: "sparkles").foregroundStyle(.orange)
                Text("Pluto & Charon").fontWeight(.semibold)
                Spacer()
                Text(vm.progress.plutoUnlocked ? "DWARF PLANET" : "DISCOVER").scaledFont(size: 9, weight: .bold, design: .monospaced).foregroundStyle(.orange)
            case .halleyEasterEgg:
                Image(systemName: "sparkle").foregroundStyle(.cyan)
                Text("Halley's Comet (1P/Halley)").fontWeight(.semibold)
                Spacer()
                Text(vm.progress.halleyUnlocked ? "COMET" : "DISCOVER").scaledFont(size: 9, weight: .bold, design: .monospaced).foregroundStyle(.cyan)
            case .spaceX(let sx):
                Image(systemName: "arrow.up.forward.circle.fill").foregroundStyle(.white)
                Text(sx.title).fontWeight(.semibold)
                Spacer()
                Text("SPACEX PROFILE").scaledFont(size: 9, weight: .bold, design: .monospaced).foregroundStyle(.orange)
            case .rocket(let r):
                Image(systemName: "paperplane.circle.fill").foregroundStyle(.white)
                Text(r.name).fontWeight(.semibold)
                Spacer()
                Text("ROCKET FLEET").scaledFont(size: 9, weight: .bold, design: .monospaced).foregroundStyle(.cyan)
            case .engine(let e):
                Image(systemName: "flame.circle.fill").foregroundStyle(.orange)
                Text(e.name).fontWeight(.semibold)
                Spacer()
                Text("SPACEX ENGINE").scaledFont(size: 9, weight: .bold, design: .monospaced).foregroundStyle(.orange)
            }
        }
        .scaledFont(size: 13)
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
