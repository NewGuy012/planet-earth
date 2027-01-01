import SwiftUI
import AtlasCore

struct SearchSheetView: View {
    @Bindable var vm: AtlasViewModel
    @State private var query: String = ""
    @State private var filter: SearchFilter = .all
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
        case plutoEasterEgg
        case halleyEasterEgg
        case spaceX(SpaceXMission)
        case rocket(SpaceXRocket)

        var id: String {
            switch self {
            case .body(let b): "b-\(b.id)"
            case .country(let c): "c-\(c.isoA3)"
            case .landmark(let l): "l-\(l.id)"
            case .mission(let m): "m-\(m.id)"
            case .constellation(let k): "k-\(k.id)"
            case .solarZone(let z): "z-\(z.id)"
            case .marsWindow: "mars-window"
            case .plutoEasterEgg: "egg-pluto"
            case .halleyEasterEgg: "egg-halley"
            case .spaceX(let sx): "sx-\(sx.id)"
            case .rocket(let r): "r-\(r.id.rawValue)"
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
        if q.isEmpty {
            switch filter {
            case .all:
                items.append(contentsOf: SolarSystemCatalog.primaryBodies.prefix(5).map { .body($0) })
                items.append(contentsOf: LandmarkCatalog.earthWonders.prefix(4).map { .landmark($0) })
                items.append(contentsOf: visibleMissions.prefix(5).map { .mission($0) })
            case .missions:
                items.append(contentsOf: visibleMissions.map { .mission($0) })
            case .worlds:
                items.append(contentsOf: SolarSystemCatalog.primaryBodies.map { .body($0) })
                if vm.progress.plutoUnlocked {
                    items.append(contentsOf: SolarSystemCatalog.dwarfPlanets.map { .body($0) })
                }
            case .wonders:
                items.append(contentsOf: LandmarkCatalog.allLandmarks.prefix(14).map { .landmark($0) })
            }
            return Array(items.prefix(18))
        }

        // Hidden Easter Egg triggers in Search
        if q.contains("spacex") || q.contains("starship") || q.contains("falcon") || q.contains("dragon") || q.contains("boca") || q.contains("mechazilla") || q.contains("mars landing") {
            items.append(contentsOf: SpaceXCatalog.missions.map { .spaceX($0) })
            items.append(contentsOf: SpaceXCatalog.rockets.map { .rocket($0) })
        }
        if q.contains("pluto") || q.contains("9th planet") || q.contains("ninth planet") || q.contains("dwarf planet") || q.contains("charon") || q.contains("tombaugh") || q.contains("new horizons") {
            items.append(.plutoEasterEgg)
            if let nh = SpaceMissionCatalog.mission(id: "new-horizons") {
                items.append(.mission(nh))
            }
        }
        if q.contains("halley") || q.contains("comet") || q.contains("1p/halley") || q.contains("2061") || q.contains("1986") || q.contains("giotto") || q.contains("orionids") || q.contains("aquariids") {
            items.append(.halleyEasterEgg)
            if let giotto = SpaceMissionCatalog.mission(id: "giotto") {
                items.append(.mission(giotto))
            }
        }
        if q.contains("hohmann") || q.contains("mars window") || q.contains("launch window") {
            items.append(.marsWindow)
        }
        let zoneMatches = SolarSystemPhenomenaCatalog.zones.filter {
            $0.name.lowercased().contains(q) || $0.subtitle.lowercased().contains(q) || (q.contains("goldilocks") && $0.id == "habitable-zone")
        }
        items.append(contentsOf: zoneMatches.map { .solarZone($0) })

        if filter == .all || filter == .worlds {
            let worldPool = SolarSystemCatalog.allBodies.filter { b in
                if !vm.progress.plutoUnlocked && (b.id == "pluto" || b.id == "charon") { return false }
                return b.name.lowercased().contains(q)
            }
            items.append(contentsOf: worldPool.map { .body($0) })
        }
        if filter == .all {
            items.append(contentsOf: vm.repository.countries.filter {
                $0.name.lowercased().contains(q) || $0.capital.lowercased().contains(q) || $0.acceptedAliases.contains { $0.lowercased() == q }
            }.prefix(8).map { .country($0) })
        }
        if filter == .all || filter == .wonders {
            items.append(contentsOf: LandmarkCatalog.allLandmarks.filter {
                if !vm.progress.plutoUnlocked && $0.bodyID == "pluto" { return false }
                return $0.name.lowercased().contains(q) || $0.locationName.lowercased().contains(q)
            }.prefix(6).map { .landmark($0) })
        }
        if filter == .all || filter == .missions {
            items.append(contentsOf: visibleMissions.filter { m in
                m.name.lowercased().contains(q) ||
                m.shortLabel.lowercased().contains(q) ||
                m.agency.lowercased().contains(q) ||
                m.instruments.contains {
                    $0.name.lowercased().contains(q) ||
                    $0.category.lowercased().contains(q) ||
                    $0.role.lowercased().contains(q)
                }
            }.prefix(10).map { .mission($0) })
        }
        if filter == .all {
            items.append(contentsOf: vm.repository.constellations.filter { $0.name.lowercased().contains(q) || $0.englishName.lowercased().contains(q) }.prefix(5).map { .constellation($0) })
        }
        return Array(items.prefix(16))
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 16))
                    .foregroundStyle(.secondary)
                TextField("Search countries, planets, moons, wonders, JWST, constellations…", text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 15))
                    .focused($focused)
                    .onSubmit {
                        if let first = results.first { activate(first) }
                    }
                Button {
                    vm.showSearch = false
                } label: {
                    Text("ESC")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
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
                            .font(.system(size: 10.5, weight: active ? .semibold : .medium))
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
            .padding(.bottom, 10)

            Divider().background(.white.opacity(0.14))

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(results) { res in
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
            .frame(maxHeight: 340)
        }
        .frame(width: 520)
        .atlasGlassCard(cornerRadius: 22)
        .foregroundStyle(.white)
        .onAppear { focused = true }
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
                Text(b.kind.rawValue.uppercased()).font(.system(size: 9, weight: .bold)).foregroundStyle(.secondary)
            case .country(let c):
                Text(c.flagEmoji)
                Text(c.name).fontWeight(.semibold)
                Text(c.capital).font(.system(size: 11)).foregroundStyle(.secondary)
                Spacer()
                Text(c.region).font(.system(size: 10)).foregroundStyle(.secondary)
            case .landmark(let l):
                Image(systemName: l.era.markerIcon).foregroundStyle(l.era.markerColor)
                Text(l.name).fontWeight(.semibold)
                Spacer()
                Text(l.era.rawValue).font(.system(size: 10)).foregroundStyle(.secondary)
            case .mission(let m):
                Image(systemName: "antenna.radiowaves.left.and.right").foregroundStyle(.cyan)
                Text(m.name).fontWeight(.semibold)
                Spacer()
                Text(m.agency).font(.system(size: 10)).foregroundStyle(.secondary)
            case .constellation(let k):
                Image(systemName: "star.fill").foregroundStyle(.indigo)
                Text(k.name).fontWeight(.semibold)
                Spacer()
                Text("CONSTELLATION").font(.system(size: 9, weight: .bold)).foregroundStyle(.secondary)
            case .solarZone(let z):
                Circle().fill(Color(rgb: z.accentColor)).frame(width: 9, height: 9)
                Text(z.name).fontWeight(.semibold)
                Spacer()
                Text("ORRERY ZONE").font(.system(size: 9, weight: .bold)).foregroundStyle(Color(rgb: z.accentColor))
            case .marsWindow:
                Image(systemName: "arrow.triangle.swap").foregroundStyle(.green)
                Text("Earth → Mars Hohmann Window").fontWeight(.semibold)
                Spacer()
                Text("SIMULATOR").font(.system(size: 9, weight: .bold)).foregroundStyle(.green)
            case .plutoEasterEgg:
                Image(systemName: "sparkles").foregroundStyle(.orange)
                Text("Pluto & Charon").fontWeight(.semibold)
                Spacer()
                Text(vm.progress.plutoUnlocked ? "DWARF PLANET" : "DISCOVER").font(.system(size: 9, weight: .bold, design: .monospaced)).foregroundStyle(.orange)
            case .halleyEasterEgg:
                Image(systemName: "sparkle").foregroundStyle(.cyan)
                Text("Halley's Comet (1P/Halley)").fontWeight(.semibold)
                Spacer()
                Text(vm.progress.halleyUnlocked ? "COMET" : "DISCOVER").font(.system(size: 9, weight: .bold, design: .monospaced)).foregroundStyle(.cyan)
            case .spaceX(let sx):
                Image(systemName: "arrow.up.forward.circle.fill").foregroundStyle(.white)
                Text(sx.title).fontWeight(.semibold)
                Spacer()
                Text("SPACEX PROFILE").font(.system(size: 9, weight: .bold, design: .monospaced)).foregroundStyle(.orange)
            case .rocket(let r):
                Image(systemName: "paperplane.circle.fill").foregroundStyle(.white)
                Text(r.name).fontWeight(.semibold)
                Spacer()
                Text("ROCKET FLEET").font(.system(size: 9, weight: .bold, design: .monospaced)).foregroundStyle(.cyan)
            }
        }
        .font(.system(size: 13))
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
        case .plutoEasterEgg: vm.unlockAndVisitPluto(visitBody: false)
        case .halleyEasterEgg: vm.unlockAndInspectHalley(jumpToPerihelion: true)
        case .spaceX(let sx): vm.openSpaceX(missionID: sx.id, tab: .flightProfile)
        case .rocket(let r): vm.openSpaceX(rocketID: r.id, tab: .rocketFleet)
        }
    }
}
