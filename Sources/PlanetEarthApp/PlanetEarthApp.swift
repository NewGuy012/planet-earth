import SwiftUI
import AppKit
import AtlasCore

@main
struct PlanetEarthApp: App {
    @State private var viewModel: AtlasViewModel?
    @State private var startupError: String?

    init() {
        NSApplication.shared.setActivationPolicy(.regular)
    }

    var body: some Scene {
        WindowGroup("Planet Earth") {
            Group {
                if let vm = viewModel {
                    ContentView(vm: vm)
                } else if let err = startupError {
                    VStack(spacing: 12) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 36))
                            .foregroundStyle(.orange)
                        Text("Unable to initialize Planet Earth")
                            .font(.headline)
                        Text(err)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(width: 480, height: 320)
                } else {
                    ZStack {
                        Color(red: 0.014, green: 0.019, blue: 0.038).ignoresSafeArea()
                        ProgressView("Loading Solar System…")
                            .foregroundStyle(.white)
                    }
                    .frame(minWidth: 1024, minHeight: 680)
                    .task {
                        do {
                            let repo = try await Task.detached(priority: .userInitiated) {
                                try AtlasRepository.loadBundled()
                            }.value
                            let renderer = try GlobeRenderer(repository: repo)
                            viewModel = AtlasViewModel(repository: repo, renderer: renderer)
                        } catch {
                            startupError = error.localizedDescription
                        }
                    }
                }
            }
            .preferredColorScheme(.dark)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1320, height: 840)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("Atlas") {
                Button("Quick Search…") { viewModel?.showSearch = true }
                    .keyboardShortcut("k", modifiers: .command)
                Button("Find…") { viewModel?.showSearch = true }
                    .keyboardShortcut("f", modifiers: .command)
                Button("Solar System Overview") { viewModel?.enterSolarSystemView() }
                    .keyboardShortcut("0", modifiers: .command)
                Divider()
                Button("Toggle Borders") { viewModel?.toggleBorders() }
                    .keyboardShortcut("1", modifiers: .command)
                Button("Toggle Terrain") { viewModel?.toggleTerrain() }
                    .keyboardShortcut("2", modifiers: .command)
                Button("Toggle Weather") { viewModel?.toggleWeather() }
                    .keyboardShortcut("3", modifiers: .command)
                Button("Toggle Time Zones") { viewModel?.toggleTimeZones() }
                    .keyboardShortcut("4", modifiers: .command)
                Button("Toggle Wonders & Sites") { viewModel?.toggleWonders() }
                    .keyboardShortcut("5", modifiers: .command)
                Button("Toggle Constellations") { viewModel?.toggleConstellations() }
                    .keyboardShortcut("6", modifiers: .command)
                Button("Toggle Day / Night") { viewModel?.toggleDayNight() }
                    .keyboardShortcut("7", modifiers: .command)
                Button("Toggle Satellites & Missions") { viewModel?.toggleMissions() }
                    .keyboardShortcut("8", modifiers: .command)
                Button("Toggle Planetary Interior") { viewModel?.toggleInteriorCutaway() }
                    .keyboardShortcut("9", modifiers: .command)
                Divider()
                Button("Reset Orbit View") { viewModel?.resetView() }
                    .keyboardShortcut("r", modifiers: .command)
                Button(viewModel?.progress.plutoUnlocked == true ? "Pluto & Charon" : "Deep Space Signal…") {
                    viewModel?.unlockAndVisitPluto(visitBody: false)
                }
                .keyboardShortcut("p", modifiers: [.option, .shift])
                Button(viewModel?.progress.halleyUnlocked == true ? "Halley's Comet (1P/Halley)" : "Periodic Visitor…") {
                    viewModel?.unlockAndInspectHalley(jumpToPerihelion: true)
                }
                .keyboardShortcut("h", modifiers: [.option, .shift])
                Button("Flight Architecture (Easter Egg)") { viewModel?.openSpaceX() }
                    .keyboardShortcut("x", modifiers: [.option, .shift])
            }
        }
    }
}
