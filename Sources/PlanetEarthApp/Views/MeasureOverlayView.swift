import SwiftUI
import AtlasCore

struct MeasureOverlayView: View {
    @Environment(\.uiUpScale) private var upScale
    let vm: AtlasViewModel
    let tool: MeasurementTool

    private var availableTools: [MeasurementTool] {
        vm.activeBody.isEarth ? MeasurementTool.allCases : [.distanceFlight, .area]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Picker("", selection: Binding(
                    get: { tool },
                    set: { vm.setMode(.measure($0)); vm.clearMeasurements() }
                )) {
                    ForEach(availableTools) { t in
                        Label(t.title, systemImage: t.systemImage).tag(t)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .accessibilityLabel("Measurement tool")
                .frame(width: min(440, (vm.activeBody.isEarth ? 340 : 240) * upScale))

                Spacer()

                if !vm.measureWaypoints.isEmpty {
                    Button("Clear") { vm.clearMeasurements() }
                        .scaledFont(size: 11)
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                }
            }

            switch tool {
            case .distanceFlight:
                distanceContent
            case .area:
                areaContent
            case .elevation:
                elevationContent
            }
        }
        .padding(14)
        .frame(width: min(780, 610 * upScale))
        .atlasGlassCard(cornerRadius: 20)
        .foregroundStyle(.white)
    }

    @ViewBuilder
    private var distanceContent: some View {
        if vm.activeBody.isEarth || (vm.activeRoute != nil && vm.activeBody.supportsFlatProjections) {
            HStack(spacing: 6) {
                if vm.activeBody.isEarth {
                    Text("Presets:")
                        .scaledFont(size: 10, weight: .semibold)
                        .foregroundStyle(.secondary)
                    ForEach(FlightPreset.presets) { preset in
                        Button(preset.label) {
                            vm.selectFlightPreset(preset)
                        }
                        .scaledFont(size: 10)
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                        .tint(.cyan)
                    }
                }
                Spacer()
                if vm.activeRoute != nil && vm.activeBody.supportsFlatProjections {
                    Button("Compare Mercator") { vm.setProjection(.mercator) }
                        .buttonStyle(.plain)
                        .scaledFont(size: 10, weight: .semibold)
                        .foregroundStyle(.orange)
                }
            }
        }

        if let route = vm.activeRoute {
            HStack(spacing: 10) {
                StatTile(label: "Great Circle", value: "\(Int(route.greatCircleKm.rounded()).formatted()) km")
                StatTile(label: "Rhumb (Mercator)", value: "\(Int(route.rhumbLineKm.rounded()).formatted()) km")
                StatTile(label: "Saved", value: "\(Int(route.distanceSavedKm.rounded()).formatted()) km")
                if vm.activeBody.isEarth {
                    StatTile(label: "Commercial", value: fmtMinutes(route.commercialMinutes))
                    StatTile(label: "Supersonic", value: fmtMinutes(route.supersonicMinutes))
                    StatTile(label: "Starship P2P", value: fmtMinutes(route.starshipMinutes))
                }
            }

            if vm.activeBody.isEarth {
                HStack(spacing: 12) {
                    Text(route.windNote)
                        .scaledFont(size: 10)
                        .foregroundStyle(.cyan.opacity(0.9))
                    let delta = route.tzDeltaHours
                    Text(String(format: "UTC shift: %+.1f h", delta))
                        .scaledFont(size: 10, design: .monospaced)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("Cyan = Great-Circle · Amber dashed = Rhumb")
                        .scaledFont(size: 9.5)
                        .foregroundStyle(.secondary)
                }
            }

            if vm.activeBody.isEarth && vm.elevationSamples.count >= 2 {
                ElevationSparkline(samples: vm.elevationSamples)
                    .frame(height: 44)
            }
        } else {
            Text(
                vm.activeBody.isEarth
                    ? "Click two points on \(vm.activeBody.name) (or pick a flight preset above) to compare great-circle distance, rhumb line, flight times, and elevation."
                    : "Click two points on \(vm.activeBody.name) to compare great-circle distance and rhumb line."
            )
                .scaledFont(size: 11.5)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var areaContent: some View {
        if vm.measureWaypoints.count >= 3 {
            let mi2 = vm.areaKm2 * 0.386102
            HStack(spacing: 10) {
                StatTile(label: "Geodesic Area", value: "\(Int(vm.areaKm2.rounded()).formatted()) km²")
                StatTile(label: "Square Miles", value: "\(Int(mi2.rounded()).formatted()) mi²")
                StatTile(label: "Perimeter", value: "\(Int(vm.areaPerimeterKm.rounded()).formatted()) km")
                if vm.activeBody.isEarth, let comp = vm.areaComparison {
                    StatTile(label: "Comparison", value: String(format: "≈ %.1f× %@", comp.ratio, comp.country.name))
                }
            }
        } else {
            Text("Click \(3 - vm.measureWaypoints.count) more point\(vm.measureWaypoints.count == 2 ? "" : "s") on \(vm.activeBody.name) to close a geodesic polygon (scaled to R = \(Int(vm.activeBody.meanRadiusKm)) km).")
                .scaledFont(size: 11.5)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var elevationContent: some View {
        if let e = vm.lastClickedElevation {
            let feet = e.meters * 3.28084
            HStack(spacing: 10) {
                StatTile(label: e.meters >= 0 ? "Elevation" : "Ocean Depth", value: "\(Int(e.meters.rounded()).formatted()) m")
                StatTile(label: "Feet", value: "\(Int(feet.rounded()).formatted()) ft")
                StatTile(label: "Coords", value: String(format: "%.2f°, %.2f°", e.point.lat, e.point.lon))
                if vm.activeBody.isEarth {
                    StatTile(label: "Time Zone", value: vm.repository.formattedUTCOffset(at: e.point))
                }
            }
        } else {
            Text("Click anywhere on Earth to inspect elevation / ocean bathymetry (offline DEM upgraded to 90m Copernicus DEM online).")
                .scaledFont(size: 11.5)
                .foregroundStyle(.secondary)
        }
    }

    private func fmtMinutes(_ mins: Int) -> String {
        mins >= 60 ? "\(mins / 60)h \(mins % 60)m" : "\(mins)m"
    }
}

struct ElevationSparkline: View {
    let samples: [Double]

    var body: some View {
        let bounds = samples.reduce((min: samples.first ?? 0, max: samples.first ?? 100)) {
            (min($0.min, $1), max($0.max, $1))
        }
        let minE = bounds.min
        let maxE = bounds.max
        let span = max(50.0, maxE - minE)

        ZStack(alignment: .topTrailing) {
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                let zeroY = h * CGFloat(1.0 - (0.0 - minE) / span)

                // Sea level reference line
                if minE < 0 && maxE > 0 {
                    Path { p in
                        p.move(to: CGPoint(x: 0, y: zeroY))
                        p.addLine(to: CGPoint(x: w, y: zeroY))
                    }
                    .stroke(.white.opacity(0.22), style: StrokeStyle(lineWidth: 0.7, dash: [3, 3]))
                }

                Path { p in
                    for (idx, s) in samples.enumerated() {
                        let x = w * CGFloat(idx) / CGFloat(max(1, samples.count - 1))
                        let y = h * CGFloat(1.0 - (s - minE) / span)
                        if idx == 0 { p.move(to: CGPoint(x: x, y: y)) }
                        else { p.addLine(to: CGPoint(x: x, y: y)) }
                    }
                }
                .stroke(.cyan, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
            }
            Text("Peak \(Int(maxE.rounded())) m  ·  Min \(Int(minE.rounded())) m")
                .scaledFont(size: 8.5, weight: .semibold, design: .monospaced)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
        }
        .padding(6)
        .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Elevation profile, peak \(Int(maxE.rounded())) meters, minimum \(Int(minE.rounded())) meters")
    }
}
