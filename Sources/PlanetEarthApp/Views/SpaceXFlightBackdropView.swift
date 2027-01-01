import SwiftUI
import AtlasCore

/// Pure altitude-reactive sky backdrop for the live 3D SpaceX launch webcast feed:
/// Earth cerulean twilight or Mars dusty amber fading smoothly into deep orbital space with starfield & entry glow.
struct SpaceXFlightBackdropView: View {
    let vehicle: SpaceXFlightVehicle
    let state: SpaceXFlightState

    var body: some View {
        let atmo = Double(state.atmosphereFraction) // 0 = ground, 1 = vacuum
        let skyMix = 1.0 - atmo
        let plasmaHeat = Double(max(state.reentryPlasma, state.upperReentryPlasma))

        ZStack {
            // Deep space base
            Color(red: 0.012, green: 0.015, blue: 0.024)

            if vehicle.isMarsEDL {
                LinearGradient(
                    stops: [
                        .init(color: Color(red: 0.025, green: 0.015, blue: 0.028).opacity(0.96), location: 0.0),
                        .init(color: Color(red: 0.24, green: 0.10, blue: 0.06).opacity(0.52 * skyMix + plasmaHeat * 0.24), location: 0.60),
                        .init(color: Color(red: 0.54, green: 0.23, blue: 0.12).opacity(0.68 * skyMix + plasmaHeat * 0.16), location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            } else {
                LinearGradient(
                    stops: [
                        .init(color: Color(red: 0.012, green: 0.022, blue: 0.056).opacity(0.96), location: 0.0),
                        .init(color: Color(red: 0.048, green: 0.115, blue: 0.245).opacity(0.62 * skyMix), location: 0.56),
                        .init(color: Color(red: 0.135, green: 0.275, blue: 0.470).opacity(0.56 * skyMix), location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }

            // Atmospheric plasma bloom during peak reentry heating
            if plasmaHeat > 0.04 {
                RadialGradient(
                    colors: [
                        Color(red: 1.0, green: 0.36, blue: 0.10).opacity(plasmaHeat * 0.22),
                        Color(red: 0.85, green: 0.18, blue: 0.34).opacity(plasmaHeat * 0.07),
                        Color.clear
                    ],
                    center: .center,
                    startRadius: 30,
                    endRadius: 560
                )
            }

            FlightStarfieldView()
                .opacity(max(0.06, min(1.0, atmo * 1.18)))
        }
        .allowsHitTesting(false)
    }
}

/// Stateless procedural starfield so SwiftUI skips redrawing stars every 60 Hz frame.
private struct FlightStarfieldView: View {
    var body: some View {
        Canvas { ctx, size in
            for i in 0..<140 {
                let fx = Double((i * 197 + 43) % 997) / 997.0
                let fy = Double((i * 353 + 91) % 887) / 887.0
                let radius = (i % 9 == 0) ? 1.5 : ((i % 4 == 0) ? 1.0 : 0.72)
                let alpha = 0.24 + Double((i * 41) % 10) * 0.068
                ctx.fill(
                    Path(ellipseIn: CGRect(x: fx * size.width, y: fy * size.height, width: radius, height: radius)),
                    with: .color(.white.opacity(alpha))
                )
            }
        }
    }
}
