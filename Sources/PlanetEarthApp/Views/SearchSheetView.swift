import SwiftUI
import AtlasCore

struct SearchSheetView: View {
    @Bindable var vm: AtlasViewModel
    @State private var query: String = ""
    @FocusState private var focused: Bool

    private enum SearchResult: Identifiable {
        case body(PlanetaryBody)
        case country(Country)
        case landmark(PlanetaryLandmark)
        case mission(SpaceMission)
        case constellation(Constellation)
        case spaceX(SpaceXMission)
        case rocket(SpaceXRocket)

        var id: String {
            switch self {
            case .body(let b): "b-\(b.id)"
            case .country(let c): "c-\(c.isoA3)"
            case .landmark(let l): "l-\(l.id)"
            case .mission(let m): "m-\(m.id)"
            case .constellation(let k): "k-\(k.id)"
            case .spaceX(let sx): "sx-\(sx.id)"
            case .rocket(let r): "r-\(r.id.rawValue)"
            }
        }
    }

    private var results: [SearchResult] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        var items: [SearchResult] = []
        if q.isEmpty {
            items.append(contentsOf: SolarSystemCatalog.primaryBodies.prefix(5).map { .body($0) })
            items.append(contentsOf: LandmarkCatalog.earthWonders.prefix(4).map { .landmark($0) })
            items.append(contentsOf: SpaceMissionCatalog.allMissions.prefix(4).map { .mission($0) })
            return items
        }

        // Hidden SpaceX Easter Egg trigger in Search
        if q.contains("spacex") || q.contains("starship") || q.contains("falcon") || q.contains("dragon") || q.contains("boca") || q.contains("mechazilla") || q.contains("mars landing") {
            items.append(contentsOf: SpaceXCatalog.missions.map { .spaceX($0) })
            items.append(contentsOf: SpaceXCatalog.rockets.map { .rocket($0) })
        }

        items.append(contentsOf: SolarSystemCatalog.allBodies.filter { $0.name.lowercased().contains(q) }.map { .body($0) })
        items.append(contentsOf: vm.repository.countries.filter {
            $0.name.lowercased().contains(q) || $0.capital.lowercased().contains(q) || $0.acceptedAliases.contains { $0.lowercased() == q }
        }.prefix(8).map { .country($0) })
        items.append(contentsOf: LandmarkCatalog.allLandmarks.filter { $0.name.lowercased().contains(q) || $0.locationName.lowercased().contains(q) }.prefix(6).map { .landmark($0) })
        items.append(contentsOf: SpaceMissionCatalog.allMissions.filter { $0.name.lowercased().contains(q) || $0.shortLabel.lowercased().contains(q) }.prefix(6).map { .mission($0) })
        items.append(contentsOf: vm.repository.constellations.filter { $0.name.lowercased().contains(q) || $0.englishName.lowercased().contains(q) }.prefix(5).map { .constellation($0) })
        return Array(items.prefix(14))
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
                    .fill(Color(red: Double(b.accentTint.x), green: Double(b.accentTint.y), blue: Double(b.accentTint.z)))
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
                Image(systemName: l.era == .ancient ? "sparkle" : "diamond.fill").foregroundStyle(.yellow)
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
        case .spaceX(let sx): vm.openSpaceX(missionID: sx.id, tab: .flightProfile)
        case .rocket(let r): vm.openSpaceX(rocketID: r.id, tab: .rocketFleet)
        }
    }
}
