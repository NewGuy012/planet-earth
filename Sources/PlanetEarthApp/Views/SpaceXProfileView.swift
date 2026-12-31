import SwiftUI
import AtlasCore

/// Monochrome white-on-black SpaceX Easter Egg panel:
/// 1) Animated Flight Profile diagram matching classic SpaceX mission line art (Earth + Mars EDL)
/// 2) Interactive Rocket Fleet blueprint explorer with clickable stage hotspots & true-to-scale height lineup
struct SpaceXProfileView: View {
    @Bindable var vm: AtlasViewModel
    @State private var progress: Double = 0.0
    @State private var isPlaying: Bool = true
    @State private var selectedHotspotID: String?
    @State private var explodedView: Bool = false
    @State private var scaleCompareMode: Bool = false

    var body: some View {
        VStack(spacing: 14) {
            // Top bar
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("SPACEX · FLIGHT ARCHITECTURE")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .tracking(1.4)
                        .foregroundStyle(.white.opacity(0.55))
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
        .frame(width: 780, height: 590)
        .background(Color.black.opacity(0.94), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(.white.opacity(0.20), lineWidth: 0.8)
        )
        .shadow(color: .black.opacity(0.72), radius: 40, y: 20)
        .foregroundStyle(.white)
        .onKeyPress(.leftArrow) {
            if vm.spaceXTab == .rocketFleet {
                vm.cycleSpaceXRocket(delta: -1)
                selectedHotspotID = nil
                return .handled
            }
            return .ignored
        }
        .onKeyPress(.rightArrow) {
            if vm.spaceXTab == .rocketFleet {
                vm.cycleSpaceXRocket(delta: 1)
                selectedHotspotID = nil
                return .handled
            }
            return .ignored
        }
    }

    // MARK: - Tab 1: Animated Monochrome Flight Profile

    private var flightProfileTab: some View {
        let mission = vm.activeSpaceXMission
        return VStack(spacing: 12) {
            // Mission selector chips
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(SpaceXCatalog.missions) { m in
                        let active = m.id == mission.id
                        Button {
                            vm.selectSpaceXMission(m)
                            progress = 0
                            isPlaying = true
                        } label: {
                            Text(m.shortLabel.uppercased())
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(active ? Color.white : Color.white.opacity(0.08), in: Capsule())
                                .foregroundStyle(active ? .black : .white.opacity(0.8))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // 60fps monochrome mission diagram canvas
            TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !isPlaying)) { timeline in
                Canvas { ctx, size in
                    if mission.isMarsEDL {
                        drawMarsEDLProfile(ctx: &ctx, size: size, t: progress)
                    } else {
                        drawEarthLaunchProfile(ctx: &ctx, size: size, mission: mission, t: progress)
                    }
                }
                .onChange(of: timeline.date) { _, _ in
                    if isPlaying {
                        progress += 0.0042
                        if progress > 1.06 { progress = 0.0 }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.black, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.white.opacity(0.12), lineWidth: 0.6))

            // Synchronized telemetry bar + playback scrubber
            let clampedT = max(0, min(1, progress))
            let tSec = Int(clampedT * Double(mission.durationSeconds))
            let phaseText = currentPhaseName(for: mission, t: clampedT)
            let altKm = Int(sin(min(1, clampedT * 1.15) * .pi) * Double(mission.peakAltitudeKm))
            let velKmh = Int((clampedT < 0.05 ? clampedT * 20 : sin(min(1, clampedT * 0.92) * .pi * 0.72 + 0.12)) * Double(mission.peakVelocityKmh))

            HStack(spacing: 16) {
                Button {
                    isPlaying.toggle()
                } label: {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 13))
                        .frame(width: 28, height: 28)
                        .background(.white.opacity(0.12), in: Circle())
                }
                .buttonStyle(.plain)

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
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))

            HStack {
                Text(mission.summary)
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.66))
                    .lineLimit(2)
                Spacer()
                Button {
                    vm.activeSpaceXRocket = SpaceXCatalog.rocket(id: mission.linkedRocketID)
                    vm.spaceXTab = .rocketFleet
                    selectedHotspotID = nil
                } label: {
                    Label("Inspect Vehicle", systemImage: "arrow.right")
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
            case ..<0.86: return "FLIP MANEUVER"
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
        default:      return m.isMechazillaCatch ? "TOWER CATCH" : "LANDING ZONE"
        }
    }

    // MARK: - Monochrome Earth Launch & Landing Profile Renderer (matches uploaded SpaceX diagram)

    private func drawEarthLaunchProfile(ctx: inout GraphicsContext, size: CGSize, mission: SpaceXMission, t rawT: Double) {
        let t = max(0, min(1, rawT))
        let w = size.width
        let h = size.height

        func pt(_ x: Double, _ y: Double) -> CGPoint {
            CGPoint(x: x * w, y: y * h)
        }

        // Dotted launch & landing zone ellipses
        drawDottedEllipse(ctx: &ctx, center: pt(0.14, 0.90), rx: w * 0.095, ry: h * 0.022)
        drawDottedEllipse(ctx: &ctx, center: pt(0.49, 0.90), rx: w * 0.115, ry: h * 0.026)

        // Plume cloud at launch pad
        let plumeAlpha = max(0.28, 1.0 - t * 2.2)
        let plumePath = Path { p in
            p.addEllipse(in: CGRect(x: w * 0.09, y: h * 0.855, width: w * 0.10, height: h * 0.055))
            p.addEllipse(in: CGRect(x: w * 0.075, y: h * 0.875, width: w * 0.055, height: h * 0.03))
            p.addEllipse(in: CGRect(x: w * 0.155, y: h * 0.875, width: w * 0.055, height: h * 0.03))
        }
        ctx.fill(plumePath, with: .color(.white.opacity(plumeAlpha * 0.42)))

        // Mechazilla tower silhouette on landing zone for Starship Catch
        if mission.isMechazillaCatch {
            let tower = Path { p in
                p.move(to: pt(0.455, 0.90))
                p.addLine(to: pt(0.455, 0.72))
                p.addLine(to: pt(0.470, 0.72))
                p.addLine(to: pt(0.470, 0.90))
                // Catch arms
                p.move(to: pt(0.470, 0.76))
                p.addLine(to: pt(0.505, 0.76))
            }
            ctx.stroke(tower, with: .color(.white.opacity(0.7)), lineWidth: 1.4)
        }

        // Ascent trajectory curve (Launch -> Stage Separation)
        let ascentCurve = Path { p in
            p.move(to: pt(0.14, 0.88))
            p.addQuadCurve(to: pt(0.49, 0.37), control: pt(0.16, 0.46))
        }
        ctx.stroke(ascentCurve, with: .color(.white.opacity(0.28)), lineWidth: 1.0)
        ctx.stroke(ascentCurve.trimmedPath(from: 0, to: min(1, t / 0.32)), with: .color(.white), lineWidth: 1.6)

        // Upper stage orbital arc (Stage Sep -> Fairing Sep -> Payload Sep)
        let upperCurve = Path { p in
            p.move(to: pt(0.49, 0.37))
            p.addQuadCurve(to: pt(0.89, 0.21), control: pt(0.68, 0.27))
        }
        ctx.stroke(upperCurve, with: .color(.white.opacity(0.22)), style: StrokeStyle(lineWidth: 1.0, dash: [4, 4]))
        if t > 0.32 {
            let ut = min(1, (t - 0.32) / 0.56)
            ctx.stroke(upperCurve.trimmedPath(from: 0, to: ut), with: .color(.white.opacity(0.95)), lineWidth: 1.4)
        }

        // Booster flip / boostback / entry / vertical landing curve
        let boosterCurve = Path { p in
            p.move(to: pt(0.49, 0.37))
            p.addCurve(to: pt(0.69, 0.09), control1: pt(0.59, 0.32), control2: pt(0.74, 0.20))
            p.addCurve(to: pt(0.465, 0.55), control1: pt(0.59, 0.01), control2: pt(0.48, 0.28))
            p.addLine(to: pt(0.49, 0.89))
        }
        ctx.stroke(boosterCurve, with: .color(.white.opacity(0.28)), lineWidth: 1.0)
        if t > 0.32 {
            let bt = min(1, (t - 0.32) / 0.68)
            ctx.stroke(boosterCurve.trimmedPath(from: 0, to: bt), with: .color(.white), lineWidth: 1.5)
        }

        // Flip maneuver curved rotation indicator loop
        let flipArrow = Path { p in
            p.addArc(center: pt(0.66, 0.25), radius: 22, startAngle: .degrees(20), endAngle: .degrees(-195), clockwise: true)
        }
        ctx.stroke(flipArrow, with: .color(.white.opacity(t > 0.36 && t < 0.52 ? 0.95 : 0.45)), lineWidth: 1.1)

        // Entry burn parabolic atmospheric bow-shock waves
        let bowAlpha = (t > 0.64 && t < 0.80) ? 0.95 : 0.42
        let bow1 = Path { p in
            p.move(to: pt(0.41, 0.47))
            p.addQuadCurve(to: pt(0.525, 0.47), control: pt(0.468, 0.60))
        }
        let bow2 = Path { p in
            p.move(to: pt(0.43, 0.49))
            p.addQuadCurve(to: pt(0.505, 0.49), control: pt(0.468, 0.585))
        }
        ctx.stroke(bow1, with: .color(.white.opacity(bowAlpha)), lineWidth: 1.3)
        ctx.stroke(bow2, with: .color(.white.opacity(bowAlpha * 0.72)), lineWidth: 1.0)

        // Labels + dashed leader lines matching classic SpaceX layout
        let labels: [(String, CGPoint, CGPoint, Double)] = [
            ("LAUNCH",               pt(0.15, 0.80), pt(0.24, 0.80), 0.00),
            ("ASCENT",               pt(0.22, 0.48), pt(0.32, 0.48), 0.14),
            ("STAGE SEPARATION",     pt(0.36, 0.33), pt(0.48, 0.36), 0.32),
            ("FAIRING SEPARATION",   pt(0.75, 0.31), pt(0.79, 0.25), 0.48),
            ("PAYLOAD SEPARATION",   pt(0.84, 0.29), pt(0.87, 0.22), 0.62),
            ("FLIP MANEUVER",        pt(0.47, 0.24), pt(0.62, 0.24), 0.40),
            ("BOOSTBACK BURN",       pt(0.73, 0.08), pt(0.84, 0.08), 0.46),
            ("GRID FINS DEPLOY",     pt(0.44, 0.16), pt(0.56, 0.16), 0.56),
            ("ENTRY BURN",           pt(0.51, 0.54), pt(0.65, 0.54), 0.68),
            ("AERODYNAMIC GUIDANCE", pt(0.50, 0.65), pt(0.63, 0.65), 0.78),
            ("VERTICAL LANDING",     pt(0.51, 0.77), pt(0.63, 0.77), 0.88),
            (mission.isMechazillaCatch ? "TOWER CATCH" : "LANDING ZONE", pt(0.53, 0.88), pt(0.66, 0.88), 0.96)
        ]
        for (text, a, b, threshold) in labels {
            let active = t >= threshold
            drawCalloutLabel(ctx: &ctx, text: text, from: a, to: b, active: active)
        }

        // Draw static ghost rocket milestones + glowing active vehicle silhouette
        drawMiniRocket(ctx: &ctx, at: pt(0.14, 0.80), angleDeg: 0, length: 34, flame: t < 0.08, legs: false, alpha: 0.92)
        drawMiniRocket(ctx: &ctx, at: pt(0.29, 0.49), angleDeg: 58, length: 30, flame: t >= 0.08 && t < 0.25, legs: false, alpha: t >= 0.12 ? 0.95 : 0.35)
        drawMiniRocket(ctx: &ctx, at: pt(0.49, 0.37), angleDeg: 68, length: 28, flame: false, legs: false, alpha: t >= 0.32 ? 0.95 : 0.35)
        drawMiniRocket(ctx: &ctx, at: pt(0.69, 0.095), angleDeg: 28, length: 24, flame: t >= 0.44 && t < 0.52, legs: false, alpha: t >= 0.44 ? 0.95 : 0.32)
        drawMiniRocket(ctx: &ctx, at: pt(0.57, 0.18), angleDeg: 22, length: 22, flame: false, legs: false, alpha: t >= 0.54 ? 0.95 : 0.32)
        drawMiniRocket(ctx: &ctx, at: pt(0.66, 0.25), angleDeg: 132, length: 22, flame: false, legs: false, alpha: t >= 0.38 ? 0.95 : 0.32)
        drawMiniRocket(ctx: &ctx, at: pt(0.47, 0.50), angleDeg: 4, length: 25, flame: t >= 0.65 && t < 0.76, legs: false, alpha: t >= 0.64 ? 0.95 : 0.32)
        drawMiniRocket(ctx: &ctx, at: pt(0.47, 0.65), angleDeg: 0, length: 24, flame: false, legs: false, alpha: t >= 0.76 ? 0.95 : 0.32)
        drawMiniRocket(ctx: &ctx, at: pt(0.48, 0.77), angleDeg: -10, length: 24, flame: t >= 0.86 && t < 0.97, legs: true, alpha: t >= 0.86 ? 0.95 : 0.32)
        drawMiniRocket(ctx: &ctx, at: pt(0.49, 0.855), angleDeg: 0, length: 28, flame: false, legs: !mission.isMechazillaCatch, alpha: t >= 0.95 ? 1.0 : 0.45)

        // Falcon Heavy side-booster mirror silhouette
        if mission.isTripleCore {
            drawMiniRocket(ctx: &ctx, at: pt(0.43, 0.855), angleDeg: 0, length: 26, flame: false, legs: true, alpha: t >= 0.95 ? 0.9 : 0.3)
        }

        // Fairing clamshell separation + satellite payload deployment
        let fairingP = Path { p in
            p.move(to: pt(0.73, 0.255)); p.addLine(to: pt(0.755, 0.235))
            p.move(to: pt(0.735, 0.27)); p.addLine(to: pt(0.762, 0.285))
        }
        ctx.stroke(fairingP, with: .color(.white.opacity(t >= 0.48 ? 0.95 : 0.32)), lineWidth: 1.5)
        let satRect = CGRect(x: w * 0.875, y: h * 0.185, width: 16, height: 12)
        ctx.stroke(Path(satRect), with: .color(.white.opacity(t >= 0.60 ? 0.95 : 0.32)), lineWidth: 1.2)
    }

    // MARK: - Monochrome SpaceX Mars Landing Plan Profile (EDL)

    private func drawMarsEDLProfile(ctx: inout GraphicsContext, size: CGSize, t rawT: Double) {
        let t = max(0, min(1, rawT))
        let w = size.width
        let h = size.height
        func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * w, y: y * h) }

        // Mars horizon arc & Arcadia Planitia dotted landing target
        let marsHorizon = Path { p in
            p.addArc(center: pt(0.55, 2.35), radius: h * 1.48, startAngle: .degrees(-116), endAngle: .degrees(-64), clockwise: false)
        }
        ctx.stroke(marsHorizon, with: .color(.white.opacity(0.35)), lineWidth: 1.1)
        drawDottedEllipse(ctx: &ctx, center: pt(0.78, 0.87), rx: w * 0.11, ry: h * 0.025)

        // Earth dot on upper-left
        ctx.stroke(Path(ellipseIn: CGRect(x: w * 0.09, y: h * 0.16, width: 28, height: 28)), with: .color(.white.opacity(0.65)), lineWidth: 1.2)
        ctx.draw(Text("EARTH").font(.system(size: 8, weight: .bold, design: .monospaced)).foregroundStyle(.white.opacity(0.6)), at: pt(0.108, 0.25))

        // Hyperbolic transfer & atmospheric entry curve
        let curve = Path { p in
            p.move(to: pt(0.125, 0.18))
            p.addCurve(to: pt(0.54, 0.44), control1: pt(0.28, 0.12), control2: pt(0.45, 0.24))
            p.addCurve(to: pt(0.75, 0.64), control1: pt(0.60, 0.56), control2: pt(0.68, 0.60))
            p.addQuadCurve(to: pt(0.78, 0.855), control: pt(0.77, 0.72))
        }
        ctx.stroke(curve, with: .color(.white.opacity(0.25)), lineWidth: 1.0)
        ctx.stroke(curve.trimmedPath(from: 0, to: t), with: .color(.white), lineWidth: 1.6)

        // Entry plasma bow-shock beneath belly-flop Starship
        let shock = Path { p in
            p.move(to: pt(0.47, 0.44))
            p.addQuadCurve(to: pt(0.60, 0.49), control: pt(0.51, 0.56))
        }
        ctx.stroke(shock, with: .color(.white.opacity(t >= 0.45 ? 0.95 : 0.35)), lineWidth: 1.4)

        let labels: [(String, CGPoint, CGPoint, Double)] = [
            ("ORBITAL REFUEL", pt(0.18, 0.12), pt(0.30, 0.12), 0.10),
            ("TRANS-MARS INJECTION", pt(0.31, 0.22), pt(0.45, 0.22), 0.26),
            ("MARS ENTRY · 7.5 KM/S", pt(0.56, 0.41), pt(0.72, 0.41), 0.46),
            ("AERODYNAMIC DESCENT", pt(0.62, 0.57), pt(0.78, 0.57), 0.64),
            ("SUPERSONIC FLIP", pt(0.56, 0.69), pt(0.71, 0.69), 0.78),
            ("VERTICAL LANDING BURN", pt(0.56, 0.79), pt(0.72, 0.79), 0.88),
            ("ARCADIA PLANITIA BASE", pt(0.56, 0.88), pt(0.70, 0.88), 0.96)
        ]
        for (text, a, b, thr) in labels {
            drawCalloutLabel(ctx: &ctx, text: text, from: a, to: b, active: t >= thr)
        }

        // Starship silhouettes along Mars EDL profile
        drawMiniRocket(ctx: &ctx, at: pt(0.32, 0.18), angleDeg: 102, length: 24, flame: t > 0.2 && t < 0.34, legs: false, alpha: 0.85)
        drawMiniRocket(ctx: &ctx, at: pt(0.54, 0.44), angleDeg: 118, length: 28, flame: false, legs: false, alpha: t >= 0.44 ? 0.95 : 0.35)
        drawMiniRocket(ctx: &ctx, at: pt(0.72, 0.62), angleDeg: 95, length: 26, flame: false, legs: false, alpha: t >= 0.62 ? 0.95 : 0.35)
        drawMiniRocket(ctx: &ctx, at: pt(0.76, 0.74), angleDeg: 20, length: 26, flame: t >= 0.78 && t < 0.96, legs: true, alpha: t >= 0.78 ? 0.95 : 0.35)
        drawMiniRocket(ctx: &ctx, at: pt(0.78, 0.835), angleDeg: 0, length: 30, flame: false, legs: true, alpha: t >= 0.95 ? 1.0 : 0.45)
    }

    private func drawDottedEllipse(ctx: inout GraphicsContext, center: CGPoint, rx: CGFloat, ry: CGFloat) {
        let path = Path(ellipseIn: CGRect(x: center.x - rx, y: center.y - ry, width: rx * 2, height: ry * 2))
        ctx.stroke(path, with: .color(.white.opacity(0.65)), style: StrokeStyle(lineWidth: 1.1, dash: [2, 3.5]))
    }

    private func drawCalloutLabel(ctx: inout GraphicsContext, text: String, from: CGPoint, to: CGPoint, active: Bool) {
        let opacity = active ? 0.95 : 0.36
        let line = Path { p in
            p.move(to: from)
            p.addLine(to: to)
        }
        ctx.stroke(line, with: .color(.white.opacity(opacity * 0.7)), style: StrokeStyle(lineWidth: 0.8, dash: [2.5, 2.5]))
        let labelPoint = CGPoint(x: max(from.x, to.x) + 6, y: to.y)
        ctx.draw(
            Text(text)
                .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(.white.opacity(opacity)),
            at: labelPoint,
            anchor: .leading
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
                layer.fill(fp, with: .color(.white.opacity(0.9)))
            }
        }
    }

    // MARK: - Tab 2: Interactive Rocket Fleet Blueprint Explorer

    private var rocketFleetTab: some View {
        let rocket = vm.activeSpaceXRocket
        let activeSpot = rocket.hotspots.first { $0.id == selectedHotspotID } ?? rocket.hotspots.first

        return VStack(spacing: 12) {
            // Rocket selector bar + View toggles
            HStack(spacing: 6) {
                Button {
                    vm.cycleSpaceXRocket(delta: -1); selectedHotspotID = nil
                } label: {
                    Image(systemName: "chevron.left")
                        .frame(width: 24, height: 24)
                        .background(.white.opacity(0.1), in: Circle())
                }
                .buttonStyle(.plain)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 5) {
                        ForEach(SpaceXCatalog.rockets) { r in
                            let sel = r.id == rocket.id
                            Button {
                                vm.activeSpaceXRocket = r
                                selectedHotspotID = nil
                                scaleCompareMode = false
                            } label: {
                                Text(r.name.replacingOccurrences(of: " Architecture", with: "").replacingOccurrences(of: " Block 5", with: "").replacingOccurrences(of: " & Super Heavy", with: ""))
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5)
                                    .background(sel ? Color.white : Color.white.opacity(0.08), in: Capsule())
                                    .foregroundStyle(sel ? .black : .white.opacity(0.8))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Button {
                    vm.cycleSpaceXRocket(delta: 1); selectedHotspotID = nil
                } label: {
                    Image(systemName: "chevron.right")
                        .frame(width: 24, height: 24)
                        .background(.white.opacity(0.1), in: Circle())
                }
                .buttonStyle(.plain)

                Divider().frame(height: 16).background(.white.opacity(0.2))

                Toggle("Exploded", isOn: $explodedView)
                    .toggleStyle(.button)
                    .controlSize(.small)
                    .tint(.white)
                    .disabled(scaleCompareMode)

                Toggle("Scale", isOn: $scaleCompareMode)
                    .toggleStyle(.button)
                    .controlSize(.small)
                    .tint(.white)
            }

            if scaleCompareMode {
                scaleComparisonView
            } else {
                HStack(spacing: 16) {
                    // Interactive vector blueprint canvas with clickable stage hotspots
                    GeometryReader { geo in
                        ZStack {
                            Canvas { ctx, size in
                                drawRocketBlueprint(ctx: &ctx, size: size, rocket: rocket, exploded: explodedView, activeID: activeSpot?.id)
                            }
                            ForEach(rocket.hotspots) { spot in
                                let isSel = spot.id == activeSpot?.id
                                let xPos = geo.size.width * spot.anchorX
                                let yPos = geo.size.height * spot.anchorY + (explodedView && spot.anchorY > 0.45 ? 14 : 0)
                                Button {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        selectedHotspotID = spot.id
                                    }
                                } label: {
                                    HStack(spacing: 5) {
                                        Circle()
                                            .fill(isSel ? Color.white : Color.white.opacity(0.5))
                                            .frame(width: isSel ? 9 : 7, height: isSel ? 9 : 7)
                                            .overlay(Circle().stroke(.white.opacity(isSel ? 0.9 : 0.2), lineWidth: isSel ? 3 : 1))
                                        Text(spot.label)
                                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                            .foregroundStyle(.white.opacity(isSel ? 1.0 : 0.55))
                                    }
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 3)
                                    .background(Color.black.opacity(isSel ? 0.85 : 0.45), in: Capsule())
                                }
                                .buttonStyle(.plain)
                                .position(x: min(geo.size.width - 70, max(70, xPos + 76)), y: max(18, min(geo.size.height - 18, yPos)))
                            }
                        }
                    }
                    .frame(width: 380)
                    .background(Color.black, in: RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.white.opacity(0.12), lineWidth: 0.6))

                    // Vehicle & selected stage specification inspector
                    VStack(alignment: .leading, spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(rocket.era.uppercased())
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.5))
                            Text(rocket.name)
                                .font(.system(size: 20, weight: .semibold, design: .rounded))
                        }

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                            monoStat("HEIGHT", String(format: "%.1f m", rocket.heightMeters))
                            monoStat("DIAMETER", String(format: "%.1f m", rocket.diameterMeters))
                            monoStat("THRUST", rocket.thrustKN)
                            monoStat("PAYLOAD", rocket.payloadLEO)
                            monoStat("PROPELLANT", rocket.propellant)
                            monoStat("REUSE", rocket.reusability)
                        }

                        Text(rocket.summary)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.white.opacity(0.76))
                            .fixedSize(horizontal: false, vertical: true)

                        if let spot = activeSpot {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("SELECTED STAGE · \(spot.label)")
                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.55))
                                Text(spot.subtitle)
                                    .font(.system(size: 13, weight: .semibold))
                                Text(spot.specs)
                                    .font(.system(size: 11))
                                    .foregroundStyle(.white.opacity(0.78))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(11)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.white.opacity(0.18), lineWidth: 0.6))
                        }

                        Spacer()

                        Button {
                            vm.selectSpaceXMission(SpaceXCatalog.mission(id: rocket.linkedMissionID))
                            vm.spaceXTab = .flightProfile
                        } label: {
                            Label("Simulate Launch Profile", systemImage: "play.fill")
                                .font(.system(size: 11, weight: .semibold))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.white)
                        .foregroundStyle(.black)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    private var scaleComparisonView: some View {
        let maxHeight = 123.0
        return VStack(spacing: 10) {
            HStack(alignment: .bottom, spacing: 26) {
                ForEach(SpaceXCatalog.rockets) { r in
                    let hFrac = max(0.08, r.heightMeters / maxHeight)
                    Button {
                        vm.activeSpaceXRocket = r
                        selectedHotspotID = nil
                        scaleCompareMode = false
                    } label: {
                        VStack(spacing: 8) {
                            Spacer(minLength: 0)
                            Canvas { ctx, size in
                                drawRocketBlueprint(ctx: &ctx, size: size, rocket: r, exploded: false, activeID: nil)
                            }
                            .frame(width: r.id == .falconHeavy ? 96 : 64, height: CGFloat(hFrac) * 290)
                            Text(String(format: "%.0f m", r.heightMeters))
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundStyle(.white)
                            Text(r.name.replacingOccurrences(of: " Architecture", with: "").replacingOccurrences(of: " Block 5", with: "").replacingOccurrences(of: " & Super Heavy", with: ""))
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundStyle(.white.opacity(0.68))
                                .lineLimit(1)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(24)
            .background(Color.black, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.white.opacity(0.14), lineWidth: 0.6))
            Text("TRUE-TO-SCALE HEIGHT COMPARISON · CLICK ANY VEHICLE TO INSPECT BLUEPRINT")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.45))
        }
    }

    private func drawRocketBlueprint(ctx: inout GraphicsContext, size: CGSize, rocket: SpaceXRocket, exploded: Bool, activeID: String?) {
        let cx = size.width * (activeID == nil ? 0.5 : 0.42)
        let h = size.height * 0.84
        let topY = size.height * 0.08
        let gap: CGFloat = exploded ? 18 : 0

        // Subtle technical baseline + measurement ruler ticks
        if activeID != nil {
            let axis = Path { p in
                p.move(to: CGPoint(x: 24, y: topY))
                p.addLine(to: CGPoint(x: 24, y: topY + h))
            }
            ctx.stroke(axis, with: .color(.white.opacity(0.22)), style: StrokeStyle(lineWidth: 0.8, dash: [3, 4]))
        }

        func fillStroke(_ path: Path, highlighted: Bool = false) {
            ctx.fill(path, with: .color(.white.opacity(highlighted ? 0.98 : 0.82)))
            ctx.stroke(path, with: .color(.white), lineWidth: 1.0)
        }

        switch rocket.id {
        case .dragon2:
            let w = min(size.width * 0.42, 68)
            let nose = Path { p in
                p.move(to: CGPoint(x: cx, y: topY + h * 0.06))
                p.addQuadCurve(to: CGPoint(x: cx + w * 0.48, y: topY + h * 0.52), control: CGPoint(x: cx + w * 0.45, y: topY + h * 0.24))
                p.addLine(to: CGPoint(x: cx - w * 0.48, y: topY + h * 0.52))
                p.addQuadCurve(to: CGPoint(x: cx, y: topY + h * 0.06), control: CGPoint(x: cx - w * 0.45, y: topY + h * 0.24))
                p.closeSubpath()
            }
            fillStroke(nose, highlighted: activeID == "d2-cap")
            let trunk = Path(CGRect(x: cx - w * 0.48, y: topY + h * 0.54 + gap * 0.4, width: w * 0.96, height: h * 0.36))
            ctx.stroke(trunk, with: .color(.white.opacity(0.9)), lineWidth: 1.4)
            ctx.fill(trunk, with: .color(.white.opacity(0.18)))

        case .falconHeavy:
            let coreW: CGFloat = min(size.width * 0.10, 22)
            drawFalconCore(ctx: &ctx, cx: cx, topY: topY, coreW: coreW, totalH: h, gap: gap, hasFairing: true, legs: true)
            drawFalconCore(ctx: &ctx, cx: cx - coreW * 1.38, topY: topY + h * 0.30, coreW: coreW * 0.92, totalH: h * 0.70, gap: gap * 0.4, hasFairing: false, legs: true)
            drawFalconCore(ctx: &ctx, cx: cx + coreW * 1.38, topY: topY + h * 0.30, coreW: coreW * 0.92, totalH: h * 0.70, gap: gap * 0.4, hasFairing: false, legs: true)

        case .starship, .starshipMars:
            let w: CGFloat = min(size.width * 0.16, 36)
            let shipH = rocket.id == .starshipMars ? h * 0.88 : h * 0.42
            let ship = Path { p in
                p.move(to: CGPoint(x: cx, y: topY))
                p.addQuadCurve(to: CGPoint(x: cx + w * 0.5, y: topY + shipH * 0.32), control: CGPoint(x: cx + w * 0.48, y: topY + shipH * 0.08))
                p.addLine(to: CGPoint(x: cx + w * 0.5, y: topY + shipH))
                p.addLine(to: CGPoint(x: cx - w * 0.5, y: topY + shipH))
                p.addLine(to: CGPoint(x: cx - w * 0.5, y: topY + shipH * 0.32))
                p.addQuadCurve(to: CGPoint(x: cx, y: topY), control: CGPoint(x: cx - w * 0.48, y: topY + shipH * 0.08))
                p.closeSubpath()
            }
            fillStroke(ship, highlighted: true)
            // Forward & aft flaps
            let flaps = Path { p in
                p.move(to: CGPoint(x: cx - w * 0.5, y: topY + shipH * 0.18)); p.addLine(to: CGPoint(x: cx - w * 0.92, y: topY + shipH * 0.28)); p.addLine(to: CGPoint(x: cx - w * 0.5, y: topY + shipH * 0.30))
                p.move(to: CGPoint(x: cx + w * 0.5, y: topY + shipH * 0.18)); p.addLine(to: CGPoint(x: cx + w * 0.92, y: topY + shipH * 0.28)); p.addLine(to: CGPoint(x: cx + w * 0.5, y: topY + shipH * 0.30))
                p.move(to: CGPoint(x: cx - w * 0.5, y: topY + shipH * 0.72)); p.addLine(to: CGPoint(x: cx - w * 1.02, y: topY + shipH * 0.88)); p.addLine(to: CGPoint(x: cx - w * 0.5, y: topY + shipH * 0.98))
                p.move(to: CGPoint(x: cx + w * 0.5, y: topY + shipH * 0.72)); p.addLine(to: CGPoint(x: cx + w * 1.02, y: topY + shipH * 0.88)); p.addLine(to: CGPoint(x: cx + w * 0.5, y: topY + shipH * 0.98))
            }
            ctx.fill(flaps, with: .color(.white.opacity(0.65)))
            if rocket.id == .starship {
                let boosterTop = topY + shipH + 4 + gap
                let boosterH = h * 0.54
                let booster = Path(CGRect(x: cx - w * 0.5, y: boosterTop, width: w, height: boosterH))
                ctx.fill(booster, with: .color(.white.opacity(0.80)))
                // Grid fins + dark hot-stage ring
                ctx.fill(Path(CGRect(x: cx - w * 0.82, y: boosterTop + 6, width: w * 1.64, height: 6)), with: .color(.white.opacity(0.55)))
                // Raptor nozzles
                let nozzles = Path(CGRect(x: cx - w * 0.44, y: boosterTop + boosterH, width: w * 0.88, height: 7))
                ctx.fill(nozzles, with: .color(.white.opacity(0.55)))
            }

        default: // Falcon 1 & Falcon 9
            let coreW: CGFloat = rocket.id == .falcon1 ? min(size.width * 0.08, 16) : min(size.width * 0.11, 22)
            drawFalconCore(ctx: &ctx, cx: cx, topY: topY, coreW: coreW, totalH: h, gap: gap, hasFairing: true, legs: rocket.id == .falcon9)
        }
    }

    private func drawFalconCore(ctx: inout GraphicsContext, cx: CGFloat, topY: CGFloat, coreW: CGFloat, totalH: CGFloat, gap: CGFloat, hasFairing: Bool, legs: Bool) {
        let s1Start: CGFloat
        if hasFairing {
            let fH = totalH * 0.18
            let fairing = Path { p in
                p.move(to: CGPoint(x: cx, y: topY))
                p.addQuadCurve(to: CGPoint(x: cx + coreW * 0.72, y: topY + fH * 0.72), control: CGPoint(x: cx + coreW * 0.72, y: topY + fH * 0.18))
                p.addLine(to: CGPoint(x: cx + coreW * 0.5, y: topY + fH))
                p.addLine(to: CGPoint(x: cx - coreW * 0.5, y: topY + fH))
                p.addLine(to: CGPoint(x: cx - coreW * 0.72, y: topY + fH * 0.72))
                p.addQuadCurve(to: CGPoint(x: cx, y: topY), control: CGPoint(x: cx - coreW * 0.72, y: topY + fH * 0.18))
                p.closeSubpath()
            }
            ctx.fill(fairing, with: .color(.white.opacity(0.95)))
            let s2 = Path(CGRect(x: cx - coreW * 0.5, y: topY + fH + 1, width: coreW, height: totalH * 0.16))
            ctx.fill(s2, with: .color(.white.opacity(0.86)))
            s1Start = topY + fH + totalH * 0.16 + 3 + gap
        } else {
            let cone = Path { p in
                p.move(to: CGPoint(x: cx, y: topY))
                p.addQuadCurve(to: CGPoint(x: cx + coreW * 0.5, y: topY + totalH * 0.11), control: CGPoint(x: cx + coreW * 0.45, y: topY + totalH * 0.03))
                p.addLine(to: CGPoint(x: cx - coreW * 0.5, y: topY + totalH * 0.11))
                p.addQuadCurve(to: CGPoint(x: cx, y: topY), control: CGPoint(x: cx - coreW * 0.45, y: topY + totalH * 0.03))
                p.closeSubpath()
            }
            ctx.fill(cone, with: .color(.white.opacity(0.90)))
            s1Start = topY + totalH * 0.11
        }
        let s1H = topY + totalH - s1Start - 6
        // Dark interstage band
        ctx.fill(Path(CGRect(x: cx - coreW * 0.5, y: s1Start, width: coreW, height: max(4, s1H * 0.11))), with: .color(.white.opacity(0.32)))
        ctx.fill(Path(CGRect(x: cx - coreW * 0.5, y: s1Start + s1H * 0.11, width: coreW, height: s1H * 0.89)), with: .color(.white.opacity(0.92)))
        if legs {
            let legH = max(14, s1H * 0.24)
            let legPath = Path { p in
                p.move(to: CGPoint(x: cx - coreW * 0.5, y: topY + totalH - 6 - legH))
                p.addLine(to: CGPoint(x: cx - coreW * 0.85, y: topY + totalH - 6))
                p.addLine(to: CGPoint(x: cx - coreW * 0.5, y: topY + totalH - 6))
                p.move(to: CGPoint(x: cx + coreW * 0.5, y: topY + totalH - 6 - legH))
                p.addLine(to: CGPoint(x: cx + coreW * 0.85, y: topY + totalH - 6))
                p.addLine(to: CGPoint(x: cx + coreW * 0.5, y: topY + totalH - 6))
            }
            ctx.fill(legPath, with: .color(.white.opacity(0.38)))
        }
        // Merlin nozzles
        ctx.fill(Path(CGRect(x: cx - coreW * 0.42, y: topY + totalH - 6, width: coreW * 0.84, height: 6)), with: .color(.white.opacity(0.55)))
    }

    private func monoStat(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.45))
            Text(value)
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
    }
}
