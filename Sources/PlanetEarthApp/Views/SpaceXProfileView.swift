import SwiftUI
import AtlasCore

/// SpaceX Flight Architecture panel:
/// 1) Collapsed static/playable Flight Profile diagrams (Orbital Launch & Return + Mars EDL) — never auto-plays
/// 2) Interactive 3D PBR Rocket Fleet Explorer with continuous exploded view, component isolation & true-to-scale 3D lineup
struct SpaceXProfileView: View {
    @Bindable var vm: AtlasViewModel

    // Flight Profile playback state (never auto-plays; starts showing complete diagram at 1.0)
    @State private var progress: Double = 1.0
    @State private var isPlaying: Bool = false

    // 3D Rocket Studio state
    @State private var selectedPartID: String?
    @State private var isolatedPartID: String?
    @State private var explodeAmount: Double = 0.0
    @State private var scaleCompareMode: Bool = false
    @State private var inspectorTab: ComponentInspectorTab = .overview
    @State private var viewportController = RocketViewportController()

    private enum ComponentInspectorTab: String, CaseIterable {
        case overview = "Overview"
        case inFlight = "In flight"
    }

    private let accentBlue = Color(red: 0.34, green: 0.62, blue: 1.0)

    var body: some View {
        VStack(spacing: 14) {
            // Top Header Bar
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("SPACEX · FLIGHT ARCHITECTURE")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .tracking(1.4)
                        .foregroundStyle(.white.opacity(0.52))
                    Text(vm.spaceXTab == .flightProfile ? vm.activeSpaceXMission.title : vm.activeSpaceXRocket.name)
                        .font(.system(size: 18, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                }
                Spacer()
                Picker("", selection: $vm.spaceXTab) {
                    ForEach(AtlasViewModel.SpaceXPanelTab.allCases) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 240)
                .onChange(of: vm.spaceXTab) { _, _ in
                    isPlaying = false
                }

                Button {
                    vm.showSpaceX = false
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(.white.opacity(0.55))
                }
                .buttonStyle(.plain)
            }

            if vm.spaceXTab == .flightProfile {
                flightProfileTab
            } else {
                rocketFleetTab
            }
        }
        .padding(20)
        .frame(minWidth: 940, maxWidth: 1080, minHeight: 610, maxHeight: 710)
        .background(Color(red: 0.04, green: 0.045, blue: 0.06).opacity(0.96), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(.white.opacity(0.18), lineWidth: 0.8)
        )
        .shadow(color: .black.opacity(0.75), radius: 44, y: 22)
        .foregroundStyle(.white)
        .padding(28)
        .onAppear {
            if selectedPartID == nil {
                selectedPartID = vm.activeSpaceXRocket.hotspots.last?.id ?? vm.activeSpaceXRocket.hotspots.first?.id
            }
        }
        .onChange(of: vm.activeSpaceXRocket.id) { _, _ in
            isolatedPartID = nil
            selectedPartID = vm.activeSpaceXRocket.hotspots.last?.id ?? vm.activeSpaceXRocket.hotspots.first?.id
        }
        .onKeyPress(.leftArrow) {
            if vm.spaceXTab == .rocketFleet {
                if scaleCompareMode {
                    vm.cycleSpaceXRocket(delta: -1)
                } else {
                    stepSelectedComponent(delta: -1)
                }
                return .handled
            }
            return .ignored
        }
        .onKeyPress(.rightArrow) {
            if vm.spaceXTab == .rocketFleet {
                if scaleCompareMode {
                    vm.cycleSpaceXRocket(delta: 1)
                } else {
                    stepSelectedComponent(delta: 1)
                }
                return .handled
            }
            return .ignored
        }
        .onKeyPress(.escape) {
            if isolatedPartID != nil {
                isolatedPartID = nil
                return .handled
            }
            return .ignored
        }
    }

    // MARK: - Tab 1: Flight Profile (Collapsed Profiles, Never Auto-Plays)

    private var flightProfileTab: some View {
        let mission = vm.activeSpaceXMission
        return VStack(spacing: 12) {
            // Distinct flight profile selector (collapsed to Earth Launch & Return vs Mars EDL)
            HStack(spacing: 8) {
                ForEach(SpaceXCatalog.missions) { m in
                    let active = m.id == mission.id
                    Button {
                        vm.selectSpaceXMission(m, updateRocket: false)
                        isPlaying = false
                        progress = 1.0
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: m.isMarsEDL ? "globe.desk.fill" : "arrow.up.right.circle.fill")
                                .font(.system(size: 10.5))
                            Text(m.shortLabel.uppercased())
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(active ? Color.white : Color.white.opacity(0.08), in: Capsule())
                        .foregroundStyle(active ? .black : .white.opacity(0.82))
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                Text(mission.isMarsEDL ? "STARSHIP MARS ARCHITECTURE" : "FALCON 9 · FALCON HEAVY · STARSHIP")
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .tracking(0.9)
                    .foregroundStyle(.white.opacity(0.45))
            }

            // Monochrome mission diagram canvas (paused by default; animates only when user hits Play)
            TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !isPlaying)) { timeline in
                Canvas { ctx, size in
                    if mission.isMarsEDL {
                        drawMarsEDLProfile(ctx: &ctx, size: size, t: progress)
                    } else {
                        drawEarthLaunchProfile(ctx: &ctx, size: size, t: progress)
                    }
                }
                .onChange(of: timeline.date) { oldDate, newDate in
                    guard isPlaying else { return }
                    let dt = min(0.05, max(0, newDate.timeIntervalSince(oldDate)))
                    progress += dt * 0.252
                    if progress >= 1.0 {
                        progress = 1.0
                        isPlaying = false
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                RadialGradient(
                    colors: [Color(red: 0.055, green: 0.065, blue: 0.09), Color.black],
                    center: .center,
                    startRadius: 20,
                    endRadius: 520
                ),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.white.opacity(0.12), lineWidth: 0.7))

            // Synchronized telemetry bar + manual playback scrubber
            let clampedT = max(0, min(1, progress))
            let tSec = Int(clampedT * Double(mission.durationSeconds))
            let phaseText = currentPhaseName(for: mission, t: clampedT)
            let altKm = Int(sin(min(1, clampedT * 1.12) * .pi) * Double(mission.peakAltitudeKm))
            let velKmh = Int((clampedT < 0.05 ? clampedT * 20 : sin(min(1, clampedT * 0.92) * .pi * 0.72 + 0.12)) * Double(mission.peakVelocityKmh))

            HStack(spacing: 16) {
                Button {
                    if isPlaying {
                        isPlaying = false
                    } else {
                        if progress >= 0.99 { progress = 0.0 }
                        isPlaying = true
                    }
                } label: {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 13))
                        .frame(width: 30, height: 30)
                        .background(.white.opacity(0.13), in: Circle())
                }
                .buttonStyle(.plain)
                .help(isPlaying ? "Pause flight profile" : "Play flight profile")

                Slider(value: Binding(
                    get: { max(0, min(1, progress)) },
                    set: { isPlaying = false; progress = $0 }
                ), in: 0...1)
                .tint(.white)

                telemetryStat("TIME", String(format: "T+%02d:%02d", tSec / 60, tSec % 60))
                telemetryStat("ALT", "\(altKm) km")
                telemetryStat("VEL", "\(velKmh.formatted()) km/h")
                telemetryStat("PHASE", phaseText)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            HStack(spacing: 12) {
                Text(mission.summary)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.white.opacity(0.68))
                    .lineLimit(2)
                Spacer()
                Button {
                    isPlaying = false
                    if mission.isMarsEDL {
                        vm.activeSpaceXRocket = SpaceXCatalog.rocket(id: .starshipMars)
                    }
                    vm.spaceXTab = .rocketFleet
                } label: {
                    Label("Inspect 3D Vehicle", systemImage: "cube.transparent")
                        .font(.system(size: 11, weight: .semibold))
                }
                .buttonStyle(.bordered)
                .tint(.white)
                .controlSize(.small)
            }
        }
    }

    private func telemetryStat(_ label: String, _ value: String) -> some View {
        VStack(alignment: .trailing, spacing: 1) {
            Text(label)
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.45))
            Text(value)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(.white)
                .lineLimit(1)
        }
    }

    private func currentPhaseName(for m: SpaceXMission, t: Double) -> String {
        if m.isMarsEDL {
            switch t {
            case ..<0.18: return "ORBITAL REFUEL"
            case ..<0.38: return "TRANS-MARS INJ"
            case ..<0.58: return "MARS ENTRY"
            case ..<0.74: return "AERO DESCENT"
            case ..<0.86: return "SUPERSONIC FLIP"
            case ..<0.97: return "LANDING BURN"
            default:      return "ARCADIA TOUCHDOWN"
            }
        }
        switch t {
        case ..<0.12: return "LAUNCH"
        case ..<0.28: return "ASCENT"
        case ..<0.36: return "STAGE SEP"
        case ..<0.50: return "FLIP / BOOSTBACK"
        case ..<0.62: return "GRID FINS"
        case ..<0.74: return "ENTRY BURN"
        case ..<0.86: return "AERO GUIDANCE"
        case ..<0.97: return "VERTICAL LANDING"
        default:      return "LANDING ZONE"
        }
    }

    // MARK: - Monochrome Earth Orbital Launch & Booster Return Renderer

    private func drawEarthLaunchProfile(ctx: inout GraphicsContext, size: CGSize, t rawT: Double) {
        let t = max(0, min(1, rawT))
        let w = size.width
        let h = size.height
        func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * w, y: y * h) }

        // Subtle altitude reference ticks on left margin
        for (frac, lbl) in [(0.88, "0 km"), (0.62, "70 km"), (0.36, "140 km"), (0.12, "210 km")] as [(Double, String)] {
            let y = frac * h
            let tick = Path { p in
                p.move(to: CGPoint(x: 16, y: y))
                p.addLine(to: CGPoint(x: 24, y: y))
            }
            ctx.stroke(tick, with: .color(.white.opacity(0.20)), lineWidth: 0.8)
            ctx.draw(
                Text(lbl).font(.system(size: 7.5, weight: .medium, design: .monospaced)).foregroundStyle(.white.opacity(0.28)),
                at: CGPoint(x: 28, y: y), anchor: .leading
            )
        }

        // Dotted launch & landing zone ellipses
        drawDottedEllipse(ctx: &ctx, center: pt(0.14, 0.90), rx: w * 0.085, ry: h * 0.022)
        drawDottedEllipse(ctx: &ctx, center: pt(0.47, 0.90), rx: w * 0.105, ry: h * 0.025)

        // Plume cloud at launch pad
        let plumeAlpha = max(0.24, 1.0 - t * 2.0)
        let plumePath = Path { p in
            p.addEllipse(in: CGRect(x: w * 0.095, y: h * 0.858, width: w * 0.09, height: h * 0.05))
            p.addEllipse(in: CGRect(x: w * 0.08, y: h * 0.875, width: w * 0.05, height: h * 0.028))
            p.addEllipse(in: CGRect(x: w * 0.15, y: h * 0.875, width: w * 0.05, height: h * 0.028))
        }
        ctx.fill(plumePath, with: .color(.white.opacity(plumeAlpha * 0.36)))

        // Ascent trajectory curve (Launch -> Stage Separation)
        let ascentCurve = Path { p in
            p.move(to: pt(0.14, 0.88))
            p.addQuadCurve(to: pt(0.45, 0.39), control: pt(0.16, 0.48))
        }
        ctx.stroke(ascentCurve, with: .color(.white.opacity(0.26)), lineWidth: 1.0)
        ctx.stroke(ascentCurve.trimmedPath(from: 0, to: min(1, t / 0.32)), with: .color(.white), lineWidth: 1.8)

        // Upper stage orbital arc (Stage Sep -> Fairing Sep -> Payload Deploy)
        let upperCurve = Path { p in
            p.move(to: pt(0.45, 0.39))
            p.addQuadCurve(to: pt(0.84, 0.22), control: pt(0.65, 0.29))
        }
        ctx.stroke(upperCurve, with: .color(.white.opacity(0.22)), style: StrokeStyle(lineWidth: 1.0, dash: [4, 4]))
        if t > 0.32 {
            let ut = min(1, (t - 0.32) / 0.56)
            ctx.stroke(upperCurve.trimmedPath(from: 0, to: ut), with: .color(.white.opacity(0.95)), lineWidth: 1.5)
        }

        // Booster flip / boostback / entry / vertical landing curve
        let boosterCurve = Path { p in
            p.move(to: pt(0.45, 0.39))
            p.addCurve(to: pt(0.64, 0.11), control1: pt(0.55, 0.34), control2: pt(0.69, 0.22))
            p.addCurve(to: pt(0.45, 0.54), control1: pt(0.55, 0.03), control2: pt(0.46, 0.29))
            p.addLine(to: pt(0.47, 0.89))
        }
        ctx.stroke(boosterCurve, with: .color(.white.opacity(0.26)), lineWidth: 1.0)
        if t > 0.32 {
            let bt = min(1, (t - 0.32) / 0.68)
            ctx.stroke(boosterCurve.trimmedPath(from: 0, to: bt), with: .color(.white), lineWidth: 1.7)
        }

        // Flip maneuver curved rotation indicator arc
        let flipArrow = Path { p in
            p.addArc(center: pt(0.615, 0.26), radius: 20, startAngle: .degrees(20), endAngle: .degrees(-195), clockwise: true)
        }
        ctx.stroke(flipArrow, with: .color(.white.opacity(t > 0.36 && t < 0.52 ? 0.95 : 0.42)), lineWidth: 1.1)

        // Entry burn parabolic atmospheric bow-shock waves
        let bowAlpha = (t > 0.64 && t < 0.80) ? 0.95 : 0.40
        let bow1 = Path { p in
            p.move(to: pt(0.395, 0.47))
            p.addQuadCurve(to: pt(0.505, 0.47), control: pt(0.45, 0.59))
        }
        let bow2 = Path { p in
            p.move(to: pt(0.415, 0.49))
            p.addQuadCurve(to: pt(0.485, 0.49), control: pt(0.45, 0.575))
        }
        ctx.stroke(bow1, with: .color(.white.opacity(bowAlpha)), lineWidth: 1.3)
        ctx.stroke(bow2, with: .color(.white.opacity(bowAlpha * 0.7)), lineWidth: 1.0)

        // Clean non-overlapping callouts (left-aligned or right-aligned explicitly)
        let callouts: [(text: String, anchor: CGPoint, elbow: CGPoint, alignRight: Bool, thr: Double)] = [
            ("LAUNCH",               pt(0.155, 0.80), pt(0.24, 0.80), false, 0.00),
            ("ASCENT",               pt(0.255, 0.52), pt(0.33, 0.52), false, 0.14),
            ("STAGE SEPARATION",     pt(0.445, 0.39), pt(0.37, 0.31), true,  0.32),
            ("GRID FINS DEPLOY",     pt(0.515, 0.18), pt(0.41, 0.14), true,  0.54),
            ("FLIP MANEUVER",        pt(0.625, 0.25), pt(0.71, 0.21), false, 0.40),
            ("BOOSTBACK BURN",       pt(0.655, 0.11), pt(0.74, 0.10), false, 0.46),
            ("FAIRING SEPARATION",   pt(0.715, 0.28), pt(0.73, 0.37), false, 0.48),
            ("PAYLOAD DEPLOYMENT",   pt(0.840, 0.22), pt(0.82, 0.15), true,  0.64),
            ("ENTRY BURN",           pt(0.470, 0.54), pt(0.59, 0.54), false, 0.68),
            ("AERODYNAMIC GUIDANCE", pt(0.465, 0.66), pt(0.59, 0.66), false, 0.78),
            ("VERTICAL LANDING",     pt(0.475, 0.77), pt(0.59, 0.77), false, 0.88),
            ("LANDING ZONE / CATCH", pt(0.510, 0.89), pt(0.61, 0.89), false, 0.96)
        ]
        for c in callouts {
            drawCalloutLabel(ctx: &ctx, text: c.text, anchor: c.anchor, elbow: c.elbow, alignRight: c.alignRight, active: t >= c.thr)
        }

        // Static milestone vehicle silhouettes along trajectory
        drawMiniRocket(ctx: &ctx, at: pt(0.14, 0.80), angleDeg: 0,   length: 32, flame: t < 0.08, legs: false, alpha: 0.94)
        drawMiniRocket(ctx: &ctx, at: pt(0.255, 0.52), angleDeg: 55, length: 28, flame: t >= 0.08 && t < 0.26, legs: false, alpha: t >= 0.14 ? 0.95 : 0.32)
        drawMiniRocket(ctx: &ctx, at: pt(0.45, 0.39), angleDeg: 68,  length: 26, flame: false, legs: false, alpha: t >= 0.32 ? 0.95 : 0.32)
        drawMiniRocket(ctx: &ctx, at: pt(0.615, 0.26), angleDeg: 132, length: 22, flame: false, legs: false, alpha: t >= 0.38 ? 0.95 : 0.30)
        drawMiniRocket(ctx: &ctx, at: pt(0.64, 0.115), angleDeg: 28, length: 24, flame: t >= 0.44 && t < 0.54, legs: false, alpha: t >= 0.44 ? 0.95 : 0.30)
        drawMiniRocket(ctx: &ctx, at: pt(0.52, 0.18), angleDeg: 20,  length: 22, flame: false, legs: false, alpha: t >= 0.54 ? 0.95 : 0.30)
        drawMiniRocket(ctx: &ctx, at: pt(0.45, 0.51), angleDeg: 4,   length: 24, flame: t >= 0.65 && t < 0.76, legs: false, alpha: t >= 0.64 ? 0.95 : 0.30)
        drawMiniRocket(ctx: &ctx, at: pt(0.455, 0.66), angleDeg: 0,  length: 24, flame: false, legs: false, alpha: t >= 0.76 ? 0.95 : 0.30)
        drawMiniRocket(ctx: &ctx, at: pt(0.465, 0.77), angleDeg: -8, length: 24, flame: t >= 0.86 && t < 0.97, legs: true, alpha: t >= 0.86 ? 0.95 : 0.30)
        drawMiniRocket(ctx: &ctx, at: pt(0.47, 0.855), angleDeg: 0,  length: 27, flame: false, legs: true, alpha: t >= 0.96 ? 1.0 : 0.42)

        // Fairing clamshell separation + satellite deployment icon
        let fairingP = Path { p in
            p.move(to: pt(0.695, 0.275)); p.addLine(to: pt(0.720, 0.255))
            p.move(to: pt(0.700, 0.290)); p.addLine(to: pt(0.726, 0.305))
        }
        ctx.stroke(fairingP, with: .color(.white.opacity(t >= 0.48 ? 0.95 : 0.30)), lineWidth: 1.5)
        let satCenter = pt(0.84, 0.22)
        let satRect = CGRect(x: satCenter.x - 7, y: satCenter.y - 5, width: 14, height: 10)
        ctx.stroke(Path(satRect), with: .color(.white.opacity(t >= 0.64 ? 0.95 : 0.30)), lineWidth: 1.2)
        let satWings = Path { p in
            p.move(to: CGPoint(x: satCenter.x - 15, y: satCenter.y)); p.addLine(to: CGPoint(x: satCenter.x - 7, y: satCenter.y))
            p.move(to: CGPoint(x: satCenter.x + 7, y: satCenter.y)); p.addLine(to: CGPoint(x: satCenter.x + 15, y: satCenter.y))
        }
        ctx.stroke(satWings, with: .color(.white.opacity(t >= 0.64 ? 0.85 : 0.25)), lineWidth: 1.0)

        // Active glowing telemetry pulse along active curve tip when scrubbing or playing
        if t > 0.005 && t < 0.995 {
            let activePath: Path
            if t <= 0.32 {
                activePath = ascentCurve.trimmedPath(from: 0, to: min(1, t / 0.32))
            } else {
                activePath = boosterCurve.trimmedPath(from: 0, to: min(1, (t - 0.32) / 0.68))
            }
            if let tip = activePath.currentPoint {
                drawActivePulse(ctx: &ctx, at: tip)
            }
        }
    }

    // MARK: - Monochrome Mars EDL Profile Renderer

    private func drawMarsEDLProfile(ctx: inout GraphicsContext, size: CGSize, t rawT: Double) {
        let t = max(0, min(1, rawT))
        let w = size.width
        let h = size.height
        func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * w, y: y * h) }

        // Mars horizon arc & Arcadia Planitia dotted landing target
        let marsHorizon = Path { p in
            p.addArc(center: pt(0.55, 2.38), radius: h * 1.50, startAngle: .degrees(-116), endAngle: .degrees(-64), clockwise: false)
        }
        ctx.stroke(marsHorizon, with: .color(.white.opacity(0.36)), lineWidth: 1.2)
        drawDottedEllipse(ctx: &ctx, center: pt(0.76, 0.87), rx: w * 0.10, ry: h * 0.025)

        // Earth departure reference on upper-left
        let earthCenter = pt(0.11, 0.20)
        ctx.stroke(Path(ellipseIn: CGRect(x: earthCenter.x - 14, y: earthCenter.y - 14, width: 28, height: 28)), with: .color(.white.opacity(0.68)), lineWidth: 1.2)
        ctx.draw(Text("EARTH").font(.system(size: 8, weight: .bold, design: .monospaced)).foregroundStyle(.white.opacity(0.6)), at: CGPoint(x: earthCenter.x, y: earthCenter.y + 24))

        // Hyperbolic transfer & atmospheric entry curve
        let curve = Path { p in
            p.move(to: pt(0.13, 0.20))
            p.addCurve(to: pt(0.52, 0.44), control1: pt(0.28, 0.13), control2: pt(0.43, 0.25))
            p.addCurve(to: pt(0.73, 0.64), control1: pt(0.58, 0.56), control2: pt(0.66, 0.60))
            p.addQuadCurve(to: pt(0.76, 0.855), control: pt(0.75, 0.72))
        }
        ctx.stroke(curve, with: .color(.white.opacity(0.25)), lineWidth: 1.0)
        let activeCurve = curve.trimmedPath(from: 0, to: t)
        ctx.stroke(activeCurve, with: .color(.white), lineWidth: 1.8)

        // Entry plasma bow-shock beneath belly-flop Starship
        let shock = Path { p in
            p.move(to: pt(0.45, 0.44))
            p.addQuadCurve(to: pt(0.58, 0.49), control: pt(0.49, 0.56))
        }
        ctx.stroke(shock, with: .color(.white.opacity(t >= 0.45 ? 0.95 : 0.35)), lineWidth: 1.5)

        let callouts: [(text: String, anchor: CGPoint, elbow: CGPoint, alignRight: Bool, thr: Double)] = [
            ("ORBITAL REFUEL",         pt(0.20, 0.16), pt(0.28, 0.10), false, 0.10),
            ("TRANS-MARS INJECTION",   pt(0.35, 0.22), pt(0.45, 0.18), false, 0.26),
            ("MARS ENTRY · 7.5 KM/S",  pt(0.53, 0.43), pt(0.63, 0.36), false, 0.46),
            ("AERODYNAMIC DESCENT",    pt(0.67, 0.60), pt(0.54, 0.61), true,  0.64),
            ("SUPERSONIC FLIP",        pt(0.74, 0.71), pt(0.62, 0.71), true,  0.78),
            ("VERTICAL LANDING BURN",  pt(0.75, 0.79), pt(0.62, 0.79), true,  0.88),
            ("ARCADIA PLANITIA BASE",  pt(0.71, 0.88), pt(0.59, 0.88), true,  0.96)
        ]
        for c in callouts {
            drawCalloutLabel(ctx: &ctx, text: c.text, anchor: c.anchor, elbow: c.elbow, alignRight: c.alignRight, active: t >= c.thr)
        }

        drawMiniRocket(ctx: &ctx, at: pt(0.32, 0.20), angleDeg: 102, length: 24, flame: t > 0.20 && t < 0.34, legs: false, alpha: 0.88)
        drawMiniRocket(ctx: &ctx, at: pt(0.52, 0.44), angleDeg: 118, length: 28, flame: false, legs: false, alpha: t >= 0.44 ? 0.95 : 0.32)
        drawMiniRocket(ctx: &ctx, at: pt(0.70, 0.62), angleDeg: 95,  length: 26, flame: false, legs: false, alpha: t >= 0.62 ? 0.95 : 0.32)
        drawMiniRocket(ctx: &ctx, at: pt(0.745, 0.74), angleDeg: 18, length: 26, flame: t >= 0.78 && t < 0.96, legs: true, alpha: t >= 0.78 ? 0.95 : 0.32)
        drawMiniRocket(ctx: &ctx, at: pt(0.76, 0.835), angleDeg: 0,  length: 30, flame: false, legs: true, alpha: t >= 0.95 ? 1.0 : 0.42)

        if t > 0.005 && t < 0.995, let tip = activeCurve.currentPoint {
            drawActivePulse(ctx: &ctx, at: tip)
        }
    }

    private func drawActivePulse(ctx: inout GraphicsContext, at pt: CGPoint) {
        ctx.fill(Path(ellipseIn: CGRect(x: pt.x - 7, y: pt.y - 7, width: 14, height: 14)), with: .color(accentBlue.opacity(0.32)))
        ctx.fill(Path(ellipseIn: CGRect(x: pt.x - 3.2, y: pt.y - 3.2, width: 6.4, height: 6.4)), with: .color(.white))
    }

    private func drawDottedEllipse(ctx: inout GraphicsContext, center: CGPoint, rx: CGFloat, ry: CGFloat) {
        let path = Path(ellipseIn: CGRect(x: center.x - rx, y: center.y - ry, width: rx * 2, height: ry * 2))
        ctx.stroke(path, with: .color(.white.opacity(0.62)), style: StrokeStyle(lineWidth: 1.1, dash: [2, 3.5]))
    }

    private func drawCalloutLabel(ctx: inout GraphicsContext, text: String, anchor: CGPoint, elbow: CGPoint, alignRight: Bool, active: Bool) {
        let opacity = active ? 0.95 : 0.34
        let dot = Path(ellipseIn: CGRect(x: anchor.x - 2, y: anchor.y - 2, width: 4, height: 4))
        ctx.fill(dot, with: .color(.white.opacity(opacity * 0.85)))

        let line = Path { p in
            p.move(to: anchor)
            p.addLine(to: elbow)
        }
        ctx.stroke(line, with: .color(.white.opacity(opacity * 0.65)), style: StrokeStyle(lineWidth: 0.8, dash: [2.5, 2.5]))

        let textPt = CGPoint(x: elbow.x + (alignRight ? -6 : 6), y: elbow.y)
        ctx.draw(
            Text(text)
                .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(.white.opacity(opacity)),
            at: textPt,
            anchor: alignRight ? .trailing : .leading
        )
    }

    private func drawMiniRocket(ctx: inout GraphicsContext, at center: CGPoint, angleDeg: Double, length: CGFloat, flame: Bool, legs: Bool, alpha: Double) {
        ctx.drawLayer { layer in
            layer.opacity = alpha
            layer.translateBy(x: center.x, y: center.y)
            layer.rotate(by: .degrees(angleDeg))
            let bodyW: CGFloat = max(3.5, length * 0.14)
            let rect = CGRect(x: -bodyW / 2, y: -length / 2, width: bodyW, height: length)
            layer.fill(Path(roundedRect: rect, cornerRadius: bodyW * 0.4), with: .color(.white))
            if legs {
                let lp = Path { p in
                    p.move(to: CGPoint(x: -bodyW / 2, y: length * 0.32))
                    p.addLine(to: CGPoint(x: -bodyW * 1.45, y: length * 0.56))
                    p.move(to: CGPoint(x: bodyW / 2, y: length * 0.32))
                    p.addLine(to: CGPoint(x: bodyW * 1.45, y: length * 0.56))
                }
                layer.stroke(lp, with: .color(.white), lineWidth: 1.0)
            }
            if flame {
                let fp = Path { p in
                    p.move(to: CGPoint(x: -bodyW * 0.36, y: length / 2))
                    p.addLine(to: CGPoint(x: 0, y: length / 2 + 12))
                    p.addLine(to: CGPoint(x: bodyW * 0.36, y: length / 2))
                    p.closeSubpath()
                }
                layer.fill(fp, with: .color(.white.opacity(0.92)))
            }
        }
    }

    // MARK: - Tab 2: Interactive 3D Rocket Fleet & Exploded View Studio

    private var rocketFleetTab: some View {
        let rocket = vm.activeSpaceXRocket
        let activePart = rocket.hotspots.first { $0.id == selectedPartID } ?? rocket.hotspots.last ?? rocket.hotspots.first

        return VStack(spacing: 12) {
            // Rocket selector strip + True-to-Scale 3D Lineup toggle
            HStack(spacing: 6) {
                Button {
                    vm.cycleSpaceXRocket(delta: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 10.5, weight: .semibold))
                        .frame(width: 24, height: 24)
                        .background(.white.opacity(0.1), in: Circle())
                }
                .buttonStyle(.plain)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 5) {
                        ForEach(SpaceXCatalog.rockets) { r in
                            let sel = r.id == rocket.id && !scaleCompareMode
                            Button {
                                vm.activeSpaceXRocket = r
                                scaleCompareMode = false
                                isolatedPartID = nil
                            } label: {
                                Text(r.shortName)
                                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(sel ? Color.white : Color.white.opacity(0.08), in: Capsule())
                                    .foregroundStyle(sel ? .black : .white.opacity(0.82))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Button {
                    vm.cycleSpaceXRocket(delta: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10.5, weight: .semibold))
                        .frame(width: 24, height: 24)
                        .background(.white.opacity(0.1), in: Circle())
                }
                .buttonStyle(.plain)

                Divider().frame(height: 16).background(.white.opacity(0.2))

                Button {
                    scaleCompareMode.toggle()
                    isolatedPartID = nil
                } label: {
                    Label("3D Scale Lineup", systemImage: "ruler")
                        .font(.system(size: 10.5, weight: .semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(scaleCompareMode ? accentBlue : Color.white.opacity(0.09), in: Capsule())
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            }

            // Main Studio Stage + Floating Right Component Inspector
            HStack(spacing: 14) {
                // Interactive 3D SceneKit Stage
                ZStack {
                    // Radial graphite studio backdrop (high contrast for both stainless steel & dark ceramic tiles)
                    RadialGradient(
                        colors: [
                            Color(red: 0.135, green: 0.155, blue: 0.205),
                            Color(red: 0.068, green: 0.078, blue: 0.105),
                            Color(red: 0.032, green: 0.038, blue: 0.052)
                        ],
                        center: .center,
                        startRadius: 24,
                        endRadius: 430
                    )

                    // Live interactive 3D PBR rocket viewport
                    SpaceXRocket3DView(
                        rocket: rocket,
                        scaleCompareMode: scaleCompareMode,
                        explodeAmount: explodeAmount,
                        selectedPartID: activePart?.id,
                        isolatedPartID: isolatedPartID,
                        controller: viewportController,
                        onSelectPart: { pid in
                            withAnimation(.easeOut(duration: 0.18)) {
                                selectedPartID = pid
                            }
                        },
                        onToggleIsolate: { pid in
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                                isolatedPartID = (isolatedPartID == pid) ? nil : pid
                            }
                        },
                        onClearIsolation: {
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                                isolatedPartID = nil
                            }
                        },
                        onSelectFleetRocket: { rid in
                            vm.activeSpaceXRocket = SpaceXCatalog.rocket(id: rid)
                            scaleCompareMode = false
                            isolatedPartID = nil
                        }
                    )

                    // Projected 3D->2D component / fleet labels
                    GeometryReader { geo in
                        ForEach(viewportController.projectedLabels) { lbl in
                            let isSel = !scaleCompareMode && (lbl.id == activePart?.id)
                            let isHov = !scaleCompareMode && (lbl.id == viewportController.hoveredPartID)
                            Button {
                                if scaleCompareMode, let rid = SpaceXRocketID(rawValue: lbl.id) {
                                    vm.activeSpaceXRocket = SpaceXCatalog.rocket(id: rid)
                                    scaleCompareMode = false
                                } else {
                                    withAnimation(.easeOut(duration: 0.18)) {
                                        selectedPartID = lbl.id
                                    }
                                }
                            } label: {
                                VStack(spacing: 1) {
                                    Text(lbl.text)
                                        .font(.system(size: 10.5, weight: isSel ? .semibold : .medium, design: .rounded))
                                        .foregroundStyle(isSel ? Color(red: 0.66, green: 0.84, blue: 1.0) : .white.opacity(isHov ? 0.96 : 0.78))
                                    if let sub = lbl.subtext {
                                        Text(sub)
                                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                                            .foregroundStyle(.white.opacity(0.55))
                                    }
                                }
                                .padding(.horizontal, isSel ? 9 : 6)
                                .padding(.vertical, 3)
                                .background(
                                    Capsule()
                                        .fill(isSel ? accentBlue.opacity(0.24) : Color.black.opacity(isHov ? 0.55 : 0.34))
                                )
                                .overlay(
                                    Capsule()
                                        .strokeBorder(isSel ? accentBlue.opacity(0.75) : .white.opacity(isHov ? 0.25 : 0.08), lineWidth: isSel ? 1.0 : 0.5)
                                )
                            }
                            .buttonStyle(.plain)
                            .position(
                                x: max(54, min(geo.size.width - 54, lbl.point.x)),
                                y: max(36, min(geo.size.height - 62, lbl.point.y))
                            )
                        }
                    }

                    // Top subtle hint pill & isolation banner
                    VStack {
                        HStack {
                            Spacer()
                            if let isoID = isolatedPartID, let isoPart = rocket.hotspots.first(where: { $0.id == isoID }) {
                                HStack(spacing: 8) {
                                    Circle().fill(accentBlue).frame(width: 6, height: 6)
                                    Text("Isolating \(isoPart.label)")
                                        .font(.system(size: 10.5, weight: .semibold))
                                    Button {
                                        withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                                            isolatedPartID = nil
                                        }
                                    } label: {
                                        Text("Show all")
                                            .font(.system(size: 10, weight: .bold))
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 2.5)
                                            .background(.white.opacity(0.16), in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 5)
                                .background(Color.black.opacity(0.62), in: Capsule())
                                .overlay(Capsule().strokeBorder(accentBlue.opacity(0.5), lineWidth: 0.8))
                            } else {
                                Text(scaleCompareMode
                                     ? "Drag to orbit · Scroll to zoom · Click any vehicle to inspect"
                                     : "Drag to orbit · Scroll to zoom · Click component · Double-click to isolate")
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.55))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 5)
                                    .background(Color.black.opacity(0.35), in: Capsule())
                            }
                            Spacer()
                        }
                        .padding(.top, 10)
                        Spacer()

                        // Bottom Floating Exploded-View & Camera Control Pill
                        bottomViewportControlPill
                            .padding(.bottom, 12)
                            .padding(.horizontal, 14)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(.white.opacity(0.14), lineWidth: 0.7)
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                // Right Component & Vehicle Inspector Panel (hidden in Scale Lineup for wide fleet panorama)
                if !scaleCompareMode {
                    vehicleAndComponentInspector(rocket: rocket, activePart: activePart)
                        .frame(width: 312)
                }
            }
        }
    }

    private var bottomViewportControlPill: some View {
        HStack(spacing: 10) {
            if !scaleCompareMode {
                let isExploded = explodeAmount >= 0.5
                Button {
                    withAnimation(.easeInOut(duration: 0.35)) {
                        isolatedPartID = nil
                        explodeAmount = isExploded ? 0.0 : 1.0
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: isExploded ? "square.3.layers.3d.down.right" : "square.3.layers.3d")
                            .font(.system(size: 12, weight: .semibold))
                        Text(isExploded ? "Assemble" : "Explode")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(isExploded ? accentBlue.opacity(0.24) : Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(isExploded ? accentBlue.opacity(0.65) : .white.opacity(0.14), lineWidth: 0.7)
                    )
                    .foregroundStyle(.white)
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text("Exploded view")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.75))
                        Spacer()
                        Text("\(Int((explodeAmount * 100).rounded()))%")
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(accentBlue)
                    }
                    Slider(value: Binding(
                        get: { explodeAmount },
                        set: { newVal in
                            if isolatedPartID != nil { isolatedPartID = nil }
                            explodeAmount = newVal
                        }
                    ), in: 0...1)
                    .tint(accentBlue)
                    .controlSize(.mini)
                }
                .frame(minWidth: 150, maxWidth: 215)

                Divider().frame(height: 20).background(.white.opacity(0.18))
            }

            // Camera Zoom, Rotate, Turntable & Reset buttons
            HStack(spacing: 4) {
                cameraIconButton("minus", help: "Zoom out") { viewportController.zoomOut() }
                cameraIconButton("plus", help: "Zoom in") { viewportController.zoomIn() }
                cameraIconButton("rotate.right", help: "Rotate 45°") { viewportController.rotateRight() }
                cameraIconButton(
                    "arrow.trianglehead.2.clockwise.rotate.90",
                    active: viewportController.isAutoSpinning,
                    help: viewportController.isAutoSpinning ? "Stop turntable spin" : "Start turntable spin"
                ) {
                    viewportController.toggleAutoSpin()
                }
                cameraIconButton("arrow.counterclockwise", help: "Reset camera") { viewportController.resetCamera() }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .background(Color.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(.white.opacity(0.18), lineWidth: 0.7)
        )
        .shadow(color: .black.opacity(0.45), radius: 18, y: 8)
    }

    private func cameraIconButton(_ systemImage: String, active: Bool = false, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 11.5, weight: .semibold))
                .frame(width: 26, height: 26)
                .background(active ? accentBlue.opacity(0.32) : Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .foregroundStyle(active ? Color(red: 0.72, green: 0.88, blue: 1.0) : .white.opacity(0.85))
        }
        .buttonStyle(.plain)
        .help(help)
    }

    // MARK: - Right Inspector Panel (Vehicle Specs + Overview / In-Flight Component Card)

    private func vehicleAndComponentInspector(rocket: SpaceXRocket, activePart: SpaceXStageHotspot?) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            // Compact Vehicle Header & Core Specs
            VStack(alignment: .leading, spacing: 6) {
                Text(rocket.era.uppercased())
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.48))

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                    monoStat("HEIGHT", String(format: "%.1f m", rocket.heightMeters))
                    monoStat("DIAMETER", String(format: "%.1f m", rocket.diameterMeters))
                    monoStat("THRUST", rocket.thrustKN)
                    monoStat("PAYLOAD", rocket.payloadLEO)
                }

                HStack(spacing: 6) {
                    metaBadge(rocket.propellant)
                    metaBadge(rocket.reusability)
                }
            }

            // Component Detail Card (with Stage badge, Overview | In flight tabs, Metrics & Isolate button)
            if let part = activePart {
                let partIdx = rocket.hotspots.firstIndex(of: part) ?? 0
                let isIsolated = (isolatedPartID == part.id)

                VStack(alignment: .leading, spacing: 10) {
                    // Section badge + component stepper
                    HStack(spacing: 6) {
                        Circle()
                            .fill(accentBlue)
                            .frame(width: 6, height: 6)
                        Text(part.section)
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .tracking(1.0)
                            .foregroundStyle(accentBlue)
                        Spacer()
                        Text("\(partIdx + 1)/\(rocket.hotspots.count)")
                            .font(.system(size: 9, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.42))
                        Button { stepSelectedComponent(delta: -1) } label: {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 9, weight: .bold))
                                .frame(width: 20, height: 20)
                                .background(.white.opacity(0.08), in: Circle())
                        }
                        .buttonStyle(.plain)
                        Button { stepSelectedComponent(delta: 1) } label: {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 9, weight: .bold))
                                .frame(width: 20, height: 20)
                                .background(.white.opacity(0.08), in: Circle())
                        }
                        .buttonStyle(.plain)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(part.label)
                            .font(.system(size: 17, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                        Text(part.subtitle)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.white.opacity(0.55))
                    }

                    // Overview | In flight underline tabs
                    HStack(spacing: 16) {
                        ForEach(ComponentInspectorTab.allCases, id: \.self) { tab in
                            let sel = (inspectorTab == tab)
                            Button {
                                withAnimation(.easeOut(duration: 0.16)) {
                                    inspectorTab = tab
                                }
                            } label: {
                                VStack(spacing: 5) {
                                    Text(tab.rawValue)
                                        .font(.system(size: 11.5, weight: sel ? .semibold : .medium))
                                        .foregroundStyle(sel ? .white : .white.opacity(0.50))
                                    Rectangle()
                                        .fill(sel ? accentBlue : Color.clear)
                                        .frame(height: 2)
                                }
                                .fixedSize(horizontal: true, vertical: false)
                            }
                            .buttonStyle(.plain)
                        }
                        Spacer()
                    }
                    .overlay(alignment: .bottom) {
                        Rectangle().fill(.white.opacity(0.10)).frame(height: 1)
                    }

                    // Tab Body
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(inspectorTab == .overview ? part.specs : part.inFlight)
                                .font(.system(size: 11.5))
                                .lineSpacing(2.5)
                                .foregroundStyle(.white.opacity(0.84))
                                .fixedSize(horizontal: false, vertical: true)

                            if !part.metrics.isEmpty {
                                HStack(spacing: 6) {
                                    ForEach(part.metrics, id: \.label) { m in
                                        monoStat(m.label.uppercased(), m.value)
                                    }
                                }
                            }
                        }
                    }

                    // Isolate Component Toggle Button
                    Button {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                            isolatedPartID = isIsolated ? nil : part.id
                        }
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: isIsolated ? "square.grid.2x2" : "cube")
                                .font(.system(size: 12, weight: .semibold))
                            Text(isIsolated ? "Show all components" : "Isolate component")
                                .font(.system(size: 11.5, weight: .semibold))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(isIsolated ? accentBlue.opacity(0.28) : Color.white.opacity(0.08))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(isIsolated ? accentBlue.opacity(0.80) : .white.opacity(0.16), lineWidth: 0.8)
                        )
                        .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                }
                .padding(14)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(.white.opacity(0.14), lineWidth: 0.7)
                )
            }

            // Secondary navigation to Flight Profile (never auto-plays)
            Button {
                isPlaying = false
                progress = 1.0
                vm.selectSpaceXMission(SpaceXCatalog.mission(id: rocket.linkedMissionID), updateRocket: false)
                vm.spaceXTab = .flightProfile
            } label: {
                Label("View Flight Profile", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                    .font(.system(size: 11.5, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .foregroundStyle(.black)
            }
            .buttonStyle(.plain)
        }
    }

    private func stepSelectedComponent(delta: Int) {
        let spots = vm.activeSpaceXRocket.hotspots
        guard !spots.isEmpty else { return }
        let idx = spots.firstIndex { $0.id == selectedPartID } ?? 0
        let next = spots[(idx + delta + spots.count) % spots.count]
        withAnimation(.easeOut(duration: 0.18)) {
            selectedPartID = next.id
            if isolatedPartID != nil {
                isolatedPartID = next.id
            }
        }
    }

    private func metaBadge(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
            .foregroundStyle(.white.opacity(0.72))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(.white.opacity(0.06), in: Capsule())
    }

    private func monoStat(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.45))
            Text(value)
                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}
