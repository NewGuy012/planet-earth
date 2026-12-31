import SwiftUI
import AtlasCore

struct InspectorCardView: View {
    @Bindable var vm: AtlasViewModel
    let target: SelectionTarget

    var body: some View {
        ViewThatFits(in: .vertical) {
            cardContent
            ScrollView(.vertical, showsIndicators: false) {
                cardContent
            }
        }
        .frame(width: 318)
        .atlasGlassCard(cornerRadius: 22)
        .foregroundStyle(.white)
    }

    private var cardContent: some View {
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
            }
        }
        .padding(16)
    }

    // MARK: - Country Inspector

    @ViewBuilder
    private func countryContent(_ c: Country) -> some View {
        header(
            badge: c.region,
            title: "\(c.flagEmoji) \(c.name)",
            subtitle: c.officialName == c.name ? c.subregion : c.officialName
        )

        HStack(spacing: 8) {
            Label(c.currentLocalTimeString(), systemImage: "clock")
                .font(.system(size: 11, weight: .medium, design: .monospaced))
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
                .font(.system(size: 11))
            } else {
                Text(c.capital)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))

        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
            StatTile(label: "Capital", value: c.capital)
            StatTile(label: "Population", value: c.formattedPopulation)
            StatTile(label: "Area", value: c.formattedArea)
            StatTile(label: "Currency", value: c.currency)
        }

        if !c.languages.isEmpty {
            Text("Languages: \(c.languages.prefix(3).joined(separator: ", "))")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }

        Text(c.summary)
            .font(.system(size: 12))
            .foregroundStyle(.white.opacity(0.86))
            .fixedSize(horizontal: false, vertical: true)

        HStack(spacing: 8) {
            Button {
                vm.startMeasureFrom(point: GeoPoint(lat: c.capitalLat, lon: c.capitalLon))
            } label: {
                Label("Measure", systemImage: "ruler")
                    .font(.system(size: 11, weight: .semibold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .tint(.cyan)

            if let region = QuizRegion.allCases.first(where: { $0.rawValue.caseInsensitiveCompare(c.region) == .orderedSame }) {
                Button {
                    vm.startQuiz(region: region, mode: .locateOnGlobe)
                } label: {
                    Label("Quiz \(region.rawValue)", systemImage: "scope")
                        .font(.system(size: 11, weight: .semibold))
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
        let kindLabel = b.kind == .star ? "STAR" : (b.kind == .moon ? "MOON" : "PLANET")
        header(badge: kindLabel, title: b.name, subtitle: b.subtitle)

        if vm.isSolarSystemView {
            Button {
                vm.switchBody(b)
            } label: {
                Label("Explore \(b.name)", systemImage: "scope")
                    .font(.system(size: 11.5, weight: .semibold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.cyan)
            .controlSize(.small)
        } else if let parentID = b.parentID, b.kind == .moon {
            let parent = SolarSystemCatalog.body(id: parentID)
            Button {
                vm.switchBody(parent)
            } label: {
                Label("Back to \(parent.name)", systemImage: "arrow.uturn.backward")
                    .font(.system(size: 11, weight: .medium))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .tint(.cyan)
        }

        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
            StatTile(label: "Diameter", value: "\(Int(b.diameterKm.rounded()).formatted()) km")
            StatTile(label: "Gravity", value: String(format: "%.2f m/s²", b.gravityMS2))
            StatTile(label: "Mean Temp", value: "\(Int(b.meanTempC.rounded())) °C")
            StatTile(label: "Axial Tilt", value: String(format: "%.1f°", b.axialTiltDeg))
            StatTile(label: "Day Length", value: String(format: "%.1f h", abs(b.rotationPeriodHours)))
            StatTile(label: "Orbit", value: b.orbitalPeriodDays == 0 ? "Barycenter" : "\(Int(abs(b.orbitalPeriodDays).rounded())) d")
        }

        Text(b.atmosphereSummary)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(.cyan.opacity(0.9))

        Text(b.overview)
            .font(.system(size: 12))
            .foregroundStyle(.white.opacity(0.86))
            .fixedSize(horizontal: false, vertical: true)

        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Image(systemName: b.isEarth ? "sun.max.fill" : "figure.stand")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(.cyan)
                Text("ON THE SURFACE")
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .tracking(0.7)
                    .foregroundStyle(.cyan.opacity(0.92))
            }

            HStack(spacing: 5) {
                pill(b.surfaceExperience.feelTag, color: .cyan)
                pill(b.surfaceExperience.survivalTime, color: b.isEarth ? .green : .orange)
            }

            Text(b.surfaceExperience.summary)
                .font(.system(size: 11.5))
                .foregroundStyle(.white.opacity(0.88))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(.cyan.opacity(0.18), lineWidth: 0.6)
        )

        let moons = SolarSystemCatalog.moons(of: b.id)
        if !moons.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("ORBITING MOONS & SATELLITES")
                    .font(.system(size: 9, weight: .semibold, design: .rounded))
                    .tracking(0.6)
                    .foregroundStyle(.secondary)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 5) {
                    ForEach(moons) { moon in
                        Button {
                            vm.switchBody(moon)
                        } label: {
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(Color(red: Double(moon.accentTint.x), green: Double(moon.accentTint.y), blue: Double(moon.accentTint.z)))
                                    .frame(width: 6, height: 6)
                                Text(moon.name)
                                    .font(.system(size: 11, weight: .medium))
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
                    .font(.system(size: 11, weight: .semibold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.orange)
        }
    }

    // MARK: - Wonders & Planetary Landmarks

    @ViewBuilder
    private func landmarkContent(_ lm: PlanetaryLandmark) -> some View {
        header(badge: lm.era.rawValue, title: lm.name, subtitle: lm.locationName)

        HStack(spacing: 6) {
            pill(lm.status.rawValue, color: lm.status == .lost ? .orange : (lm.status == .standing ? .green : .cyan))
            pill(lm.yearBuilt, color: .white.opacity(0.75))
        }

        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
            StatTile(label: "Scale", value: lm.dimensions)
            StatTile(label: "Elevation", value: "\(Int(lm.elevationMeters.rounded()).formatted()) m")
        }

        Text(lm.summary)
            .font(.system(size: 12))
            .foregroundStyle(.white.opacity(0.86))
            .fixedSize(horizontal: false, vertical: true)

        Text("“\(lm.highlightFact)”")
            .font(.system(size: 11).italic())
            .foregroundStyle(.yellow.opacity(0.9))

        HStack {
            Button { vm.stepLandmark(delta: -1) } label: {
                Label("Prev", systemImage: "chevron.left")
            }
            Spacer()
            Button { vm.stepLandmark(delta: 1) } label: {
                HStack(spacing: 4) { Text("Next"); Image(systemName: "chevron.right") }
            }
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
    }

    // MARK: - NASA Missions & Instruments

    @ViewBuilder
    private func missionContent(_ m: SpaceMission) -> some View {
        header(badge: m.agency, title: m.name, subtitle: m.status)

        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
            StatTile(label: "Launched", value: m.launched)
            StatTile(label: "Altitude", value: m.altitudeLabel)
            StatTile(label: "Velocity", value: m.speedLabel)
            StatTile(label: "Target Body", value: SolarSystemCatalog.body(id: m.bodyID).name)
        }

        VStack(alignment: .leading, spacing: 3) {
            Text("KEY INSTRUMENTS")
                .font(.system(size: 9, weight: .semibold, design: .rounded))
                .tracking(0.6)
                .foregroundStyle(.secondary)
            Text(m.keyInstruments)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.yellow.opacity(0.92))
                .fixedSize(horizontal: false, vertical: true)
        }

        Text(m.summary)
            .font(.system(size: 12))
            .foregroundStyle(.white.opacity(0.86))
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Constellation

    @ViewBuilder
    private func constellationContent(_ con: Constellation) -> some View {
        header(badge: "IAU · \(con.id)", title: con.name, subtitle: con.englishName)
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
            StatTile(label: "Brightest Star", value: con.brightestStar)
            StatTile(label: "Best Season", value: con.season)
        }
        Text(con.mythology)
            .font(.system(size: 12))
            .foregroundStyle(.white.opacity(0.86))
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Shared Chrome

    private func header(badge: String, title: String, subtitle: String) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text(badge.uppercased())
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .tracking(0.9)
                    .foregroundStyle(.cyan.opacity(0.92))
                Text(title)
                    .font(.system(size: 19, weight: .semibold, design: .rounded))
                    .fixedSize(horizontal: false, vertical: true)
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 6)
            Button {
                vm.selection = nil
                vm.renderer.selectedCountryID = 0
                vm.renderer.selectedConstellationID = nil
                vm.renderer.selectedSolarBodyID = nil
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(.white.opacity(0.45))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close inspector")
        }
    }

    private func pill(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.82)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color.opacity(0.14), in: Capsule())
    }
}
