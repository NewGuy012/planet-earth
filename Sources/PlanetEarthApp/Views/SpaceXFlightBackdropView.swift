import SwiftUI
import AtlasCore

/// Layers 1 & 2 behind the live 3D PBR flight stage:
/// - Layer 1: Altitude-reactive sky gradient, twinkling starfield, and planetary horizon glow
/// - Layer 2: Subtle monochrome technical Flight Profile blueprint with center radial softening
///            and live glowing progress curve + milestone pulse synced to the 3D rocket.
struct SpaceXFlightBackdropView: View {
    let vehicle: SpaceXFlightVehicle
    let state: SpaceXFlightState

    private let accentBlue = Color(red: 0.34, green: 0.62, blue: 1.0)
    private let marsAccent = Color(red: 0.96, green: 0.56, blue: 0.30)

    var body: some View {
        ZStack {
            // Layer 1: Dynamic Altitude-Reactive Atmosphere & Starfield
            atmosphereLayer

            // Layer 2: Subtle Technical Flight Profile Schematic (attenuated behind hero 3D rocket)
            Canvas { ctx, size in
                if vehicle.isMarsEDL {
                    drawMarsProfile(ctx: &ctx, size: size, t: state.progress)
                } else {
                    drawEarthProfile(ctx: &ctx, size: size, t: state.progress)
                }
            }
            .mask(
                RadialGradient(
                    stops: [
                        .init(color: .white.opacity(0.32), location: 0.0),
                        .init(color: .white.opacity(0.58), location: 0.34),
                        .init(color: .white.opacity(0.95), location: 0.72),
                        .init(color: .white.opacity(1.0), location: 1.0)
                    ],
                    center: .center,
                    startRadius: 30,
                    endRadius: 560
                )
            )
            .opacity(0.76)
        }
        .allowsHitTesting(false)
    }

    // MARK: - Layer 1: Altitude-Reactive Sky & Stars

    private var atmosphereLayer: some View {
        let atmo = Double(state.atmosphereFraction) // 0 = ground, 1 = space
        let skyMix = 1.0 - atmo // 1 = rich atmosphere, 0 = deep space
        let plasmaHeat = Double(state.reentryPlasma)

        return ZStack {
            // Deep space base
            Color(red: 0.015, green: 0.020, blue: 0.036)

            // Altitude-reactive gradient (Earth cerulean dawn/twilight OR Mars dusty amber-butterscotch)
            if vehicle.isMarsEDL {
                LinearGradient(
                    stops: [
                        .init(color: Color(red: 0.03, green: 0.02, blue: 0.04).opacity(0.95), location: 0.0),
                        .init(color: Color(red: 0.24, green: 0.11, blue: 0.08).opacity(0.45 * skyMix + plasmaHeat * 0.26), location: 0.62),
                        .init(color: Color(red: 0.56, green: 0.24, blue: 0.13).opacity(0.58 * skyMix + plasmaHeat * 0.18), location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            } else {
                LinearGradient(
                    stops: [
                        .init(color: Color(red: 0.015, green: 0.028, blue: 0.068).opacity(0.95), location: 0.0),
                        .init(color: Color(red: 0.055, green: 0.125, blue: 0.255).opacity(0.55 * skyMix), location: 0.58),
                        .init(color: Color(red: 0.125, green: 0.255, blue: 0.440).opacity(0.50 * skyMix), location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }

            // Reentry warm atmospheric flash glow during peak entry heating
            if plasmaHeat > 0.04 {
                RadialGradient(
                    colors: [
                        Color(red: 1.0, green: 0.36, blue: 0.10).opacity(plasmaHeat * 0.24),
                        Color(red: 0.85, green: 0.18, blue: 0.36).opacity(plasmaHeat * 0.08),
                        Color.clear
                    ],
                    center: .center,
                    startRadius: 30,
                    endRadius: 520
                )
            }

            // Static procedural starfield faded by GPU opacity as rocket climbs out of atmosphere
            FlightStarfieldView()
                .opacity(max(0.08, min(1.0, atmo * 1.15)))
        }
    }

    // MARK: - Layer 2: Subtle Earth Trajectory Blueprint

    private func drawEarthProfile(ctx: inout GraphicsContext, size: CGSize, t rawT: Double) {
        let t = max(0, min(1, rawT))
        let w = size.width
        let h = size.height
        func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * w, y: y * h) }

        // Minimal blueprint altitude reference lines
        for (frac, lbl) in vehicle.altitudeTickLabels {
            let y = frac * h
            let rule = Path { p in
                p.move(to: CGPoint(x: 20, y: y))
                p.addLine(to: CGPoint(x: w - 20, y: y))
            }
            ctx.stroke(rule, with: .color(.white.opacity(0.045)), style: StrokeStyle(lineWidth: 0.7, dash: [3, 9]))
            ctx.draw(
                Text(lbl).font(.system(size: 7.5, weight: .medium, design: .monospaced)).foregroundStyle(.white.opacity(0.28)),
                at: CGPoint(x: 26, y: y - 7), anchor: .leading
            )
        }

        // Launch & Landing / Catch zone dotted ellipses
        drawDottedEllipse(ctx: &ctx, center: pt(0.14, 0.90), rx: w * 0.08, ry: h * 0.020)
        drawDottedEllipse(ctx: &ctx, center: pt(0.47, 0.90), rx: w * 0.10, ry: h * 0.024)

        // Ascent curve
        let ascentCurve = Path { p in
            p.move(to: pt(0.14, 0.88))
            p.addQuadCurve(to: pt(0.45, 0.39), control: pt(0.16, 0.48))
        }
        ctx.stroke(ascentCurve, with: .color(.white.opacity(0.18)), lineWidth: 1.0)
        ctx.stroke(ascentCurve.trimmedPath(from: 0, to: min(1, t / 0.30)), with: .color(.white.opacity(0.88)), lineWidth: 1.8)

        // Upper stage orbital insertion curve
        let upperCurve = Path { p in
            p.move(to: pt(0.45, 0.39))
            p.addQuadCurve(to: pt(0.86, 0.20), control: pt(0.65, 0.29))
        }
        ctx.stroke(upperCurve, with: .color(.white.opacity(0.16)), style: StrokeStyle(lineWidth: 1.0, dash: [4, 4]))
        if t > 0.30 {
            let ut = min(1, (t - 0.30) / 0.56)
            ctx.stroke(upperCurve.trimmedPath(from: 0, to: ut), with: .color(accentBlue.opacity(0.75)), lineWidth: 1.4)
        }

        // Booster flip / boostback / entry / vertical landing curve
        let boosterCurve = Path { p in
            p.move(to: pt(0.45, 0.39))
            p.addCurve(to: pt(0.64, 0.11), control1: pt(0.55, 0.34), control2: pt(0.69, 0.22))
            p.addCurve(to: pt(0.45, 0.53), control1: pt(0.55, 0.03), control2: pt(0.46, 0.29))
            p.addLine(to: pt(0.47, 0.88))
        }
        ctx.stroke(boosterCurve, with: .color(.white.opacity(0.18)), lineWidth: 1.0)
        if t > 0.30 {
            let bt = min(1, (t - 0.30) / 0.68)
            ctx.stroke(boosterCurve.trimmedPath(from: 0, to: bt), with: .color(.white.opacity(0.90)), lineWidth: 1.7)
        }

        // Twin ghost return trace specifically for Falcon Heavy
        if vehicle == .falconHeavy {
            let twinCurve = Path { p in
                p.move(to: pt(0.45, 0.39))
                p.addCurve(to: pt(0.66, 0.13), control1: pt(0.56, 0.35), control2: pt(0.71, 0.24))
                p.addCurve(to: pt(0.485, 0.53), control1: pt(0.58, 0.05), control2: pt(0.495, 0.29))
                p.addLine(to: pt(0.505, 0.88))
            }
            ctx.stroke(twinCurve, with: .color(.white.opacity(0.12)), style: StrokeStyle(lineWidth: 0.9, dash: [3, 4]))
            if t > 0.28 {
                let bt = min(1, (t - 0.28) / 0.70)
                ctx.stroke(twinCurve.trimmedPath(from: 0, to: bt), with: .color(accentBlue.opacity(0.55)), lineWidth: 1.2)
            }
        }

        // Milestone callouts highlighting the live active phase
        for m in vehicle.milestones {
            let isCurrent = (m.id == state.activeMilestoneID)
            drawCallout(
                ctx: &ctx,
                text: m.calloutLabel,
                anchor: pt(m.anchor.x, m.anchor.y),
                elbow: pt(m.elbow.x, m.elbow.y),
                alignRight: m.alignRight,
                reached: t >= m.t,
                isCurrent: isCurrent,
                accent: accentBlue
            )
        }

        // Active glowing progress pulse tracking live 3D mission progress
        let activePath: Path = t <= 0.30
            ? ascentCurve.trimmedPath(from: 0, to: min(1, t / 0.30))
            : boosterCurve.trimmedPath(from: 0, to: min(1, (t - 0.30) / 0.68))
        if let tip = activePath.currentPoint {
            drawPulse(ctx: &ctx, at: tip, color: accentBlue)
        }
        if t > 0.30 && t < 0.86, let shipTip = upperCurve.trimmedPath(from: 0, to: min(1, (t - 0.30) / 0.56)).currentPoint {
            drawPulse(ctx: &ctx, at: shipTip, color: .white.opacity(0.75), radius: 3.5)
        }
    }

    // MARK: - Layer 2: Subtle Mars EDL Trajectory Blueprint

    private func drawMarsProfile(ctx: inout GraphicsContext, size: CGSize, t rawT: Double) {
        let t = max(0, min(1, rawT))
        let w = size.width
        let h = size.height
        func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * w, y: y * h) }

        for (frac, lbl) in vehicle.altitudeTickLabels {
            let y = frac * h
            let rule = Path { p in
                p.move(to: CGPoint(x: 20, y: y))
                p.addLine(to: CGPoint(x: w - 20, y: y))
            }
            ctx.stroke(rule, with: .color(.white.opacity(0.04)), style: StrokeStyle(lineWidth: 0.7, dash: [3, 9]))
            ctx.draw(
                Text(lbl).font(.system(size: 7.5, weight: .medium, design: .monospaced)).foregroundStyle(.white.opacity(0.28)),
                at: CGPoint(x: 26, y: y - 7), anchor: .leading
            )
        }

        // Mars horizon arc & Arcadia Planitia target ellipse
        let marsHorizon = Path { p in
            p.addArc(center: pt(0.55, 2.38), radius: h * 1.50, startAngle: .degrees(-116), endAngle: .degrees(-64), clockwise: false)
        }
        ctx.stroke(marsHorizon, with: .color(marsAccent.opacity(0.24)), lineWidth: 1.2)
        drawDottedEllipse(ctx: &ctx, center: pt(0.76, 0.87), rx: w * 0.095, ry: h * 0.024, color: marsAccent.opacity(0.45))

        // Earth reference ring
        let ec = pt(0.11, 0.20)
        ctx.stroke(Path(ellipseIn: CGRect(x: ec.x - 13, y: ec.y - 13, width: 26, height: 26)), with: .color(accentBlue.opacity(0.45)), lineWidth: 1.1)
        ctx.draw(Text("EARTH LEO").font(.system(size: 7.5, weight: .bold, design: .monospaced)).foregroundStyle(.white.opacity(0.40)), at: CGPoint(x: ec.x, y: ec.y + 22))

        // Hyperbolic Mars entry curve
        let curve = Path { p in
            p.move(to: pt(0.13, 0.20))
            p.addCurve(to: pt(0.52, 0.44), control1: pt(0.28, 0.13), control2: pt(0.43, 0.25))
            p.addCurve(to: pt(0.73, 0.64), control1: pt(0.58, 0.56), control2: pt(0.66, 0.60))
            p.addQuadCurve(to: pt(0.76, 0.855), control: pt(0.75, 0.72))
        }
        ctx.stroke(curve, with: .color(.white.opacity(0.16)), lineWidth: 1.0)
        let activeCurve = curve.trimmedPath(from: 0, to: t)
        ctx.stroke(activeCurve, with: .color(marsAccent.opacity(0.90)), lineWidth: 1.8)

        for m in vehicle.milestones {
            drawCallout(
                ctx: &ctx,
                text: m.calloutLabel,
                anchor: pt(m.anchor.x, m.anchor.y),
                elbow: pt(m.elbow.x, m.elbow.y),
                alignRight: m.alignRight,
                reached: t >= m.t,
                isCurrent: m.id == state.activeMilestoneID,
                accent: marsAccent
            )
        }

        if let tip = activeCurve.currentPoint {
            drawPulse(ctx: &ctx, at: tip, color: marsAccent)
        }
    }

    private func drawDottedEllipse(ctx: inout GraphicsContext, center: CGPoint, rx: CGFloat, ry: CGFloat, color: Color = .white.opacity(0.40)) {
        let path = Path(ellipseIn: CGRect(x: center.x - rx, y: center.y - ry, width: rx * 2, height: ry * 2))
        ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 1.0, dash: [2, 3.5]))
    }

    private func drawCallout(
        ctx: inout GraphicsContext,
        text: String,
        anchor: CGPoint,
        elbow: CGPoint,
        alignRight: Bool,
        reached: Bool,
        isCurrent: Bool,
        accent: Color
    ) {
        let opacity = isCurrent ? 1.0 : (reached ? 0.62 : 0.24)
        let dotR: CGFloat = isCurrent ? 3.2 : 2.0
        ctx.fill(Path(ellipseIn: CGRect(x: anchor.x - dotR, y: anchor.y - dotR, width: dotR * 2, height: dotR * 2)),
                 with: .color(isCurrent ? accent : .white.opacity(opacity)))
        if isCurrent {
            ctx.fill(Path(ellipseIn: CGRect(x: anchor.x - 8, y: anchor.y - 8, width: 16, height: 16)),
                     with: .color(accent.opacity(0.24)))
        }
        let line = Path { p in p.move(to: anchor); p.addLine(to: elbow) }
        ctx.stroke(line, with: .color(isCurrent ? accent.opacity(0.8) : .white.opacity(opacity * 0.55)),
                   style: StrokeStyle(lineWidth: isCurrent ? 1.0 : 0.75, dash: [2.5, 2.5]))

        let textPt = CGPoint(x: elbow.x + (alignRight ? -6 : 6), y: elbow.y)
        ctx.draw(
            Text(text)
                .font(.system(size: isCurrent ? 8.8 : 8.0, weight: isCurrent ? .bold : .semibold, design: .monospaced))
                .foregroundStyle(isCurrent ? .white : .white.opacity(opacity)),
            at: textPt,
            anchor: alignRight ? .trailing : .leading
        )
    }

    private func drawPulse(ctx: inout GraphicsContext, at pt: CGPoint, color: Color, radius: CGFloat = 6.5) {
        ctx.fill(Path(ellipseIn: CGRect(x: pt.x - radius * 2.0, y: pt.y - radius * 2.0, width: radius * 4.0, height: radius * 4.0)),
                 with: .color(color.opacity(0.28)))
        ctx.fill(Path(ellipseIn: CGRect(x: pt.x - radius * 0.52, y: pt.y - radius * 0.52, width: radius * 1.04, height: radius * 1.04)),
                 with: .color(.white))
    }
}

/// Stateless procedural starfield so SwiftUI skips redrawing 110 stars every 60 Hz frame.
private struct FlightStarfieldView: View {
    var body: some View {
        Canvas { ctx, size in
            for i in 0..<110 {
                let fx = Double((i * 197 + 43) % 997) / 997.0
                let fy = Double((i * 353 + 91) % 887) / 887.0
                let radius = (i % 7 == 0) ? 1.35 : 0.78
                let alpha = 0.28 + Double((i * 41) % 10) * 0.065
                ctx.fill(
                    Path(ellipseIn: CGRect(x: fx * size.width, y: fy * size.height, width: radius, height: radius)),
                    with: .color(.white.opacity(alpha))
                )
            }
        }
    }
}
