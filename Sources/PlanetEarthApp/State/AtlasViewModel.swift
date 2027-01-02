import Foundation
import SwiftUI
import Observation
import AtlasCore

@MainActor
@Observable
public final class AtlasViewModel {
    public let repository: AtlasRepository
    public let renderer: GlobeRenderer
    let weatherService: WeatherService
    let progressStore: ProgressStore

    // Core UI State
    public var progress: AtlasProgress
    public var activeBody: PlanetaryBody = SolarSystemCatalog.earth
    public var isSolarSystemView: Bool = false
    public var isSolarSystemPaused: Bool = false
    public var isSolarEventActive: Bool = false
    public var solarEventState: SolarEventState = SolarEventState()
    /// Isolated phase property so 12.5 Hz eclipse sweeps only invalidate the phase readout/slider.
    public var solarEventPhase: Double = 0.0
    /// Isolated solar timestamp so 20 Hz playback only invalidates the scrubber popover.
    public var solarTimeOverride: Date? = nil
    public var isSizeLineupActive: Bool = false
    public var sizeLineupFocus: SizeLineupFocus = .allWithSun
    public var hoveredSolarBodyID: String?
    public var overlays: MapOverlays
    public var projection: MapProjection = .globe3D
    public var mode: AppMode = .explore { didSet { syncAutoRotate(); syncPinState() } }
    public var selection: SelectionTarget? { didSet { syncAutoRotate(); syncPinState() } }

    // Hover readout
    public var hoverLabel: String?
    public var hoverSublabel: String?
    public var canvasToolTip: String?

    // Live Weather & Elevation
    public var weatherStatus: WeatherDataSourceStatus = .idle
    public var selectedCapitalWeather: CapitalWeather?
    public var elevationSamples: [Double] = []
    public var lastClickedElevation: (point: GeoPoint, meters: Double)?

    // Measure State
    static let maxAreaWaypoints = 64
    public var measureWaypoints: [GeoPoint] = []
    public var activeRoute: RouteComparison?
    public var areaKm2: Double = 0
    public var areaPerimeterKm: Double = 0
    public var areaComparison: (country: Country, ratio: Double)?

    // Quiz State
    public var quizMode: QuizMode = .locateOnGlobe
    public var quizRegion: QuizRegion = .world { didSet { syncPinState() } }
    public var quizAnswerStyle: QuizAnswerStyle = .multipleChoice
    public var quizEngine: QuizEngine? { didSet { syncPinState() } }
    public var quizTypedAnswer: String = ""

    // Sheets / Easter Eggs / Time Scrubber
    public struct UnlockToast: Equatable, Sendable {
        public let title: String
        public let subtitle: String
        public let icon: String
    }

    public var showSearch: Bool = false
    public var lightboxLandmark: PlanetaryLandmark? = nil
    public var showSolarScrubber: Bool = false
    public var showSpaceX: Bool = false
    public var spaceXTab: SpaceXPanelTab = .flight2D
    public var activeSpaceXRocket: SpaceXRocket = SpaceXCatalog.rocket(id: .starship)
    public var activeSpaceXEngine: SpaceXEngine = SpaceXEngineCatalog.engine(id: .raptor3)
    public var activeSpaceXFlightVehicle: SpaceXFlightVehicle = .starship
    public var highlightedInteriorLayerIndex: Int? {
        didSet { renderer.highlightedInteriorLayerIndex = Int32(highlightedInteriorLayerIndex ?? -1); renderer.requestRender() }
    }
    public var selectedInstrumentID: String?
    public var marsTransferState: MarsTransferState = MarsTransferState()
    public var unlockToast: UnlockToast?
    public var isSolarPlaying: Bool = false
    private var solarPlayTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?
    private var weatherTask: Task<Void, Never>?
    private var capitalWeatherTask: Task<Void, Never>?
    private var elevationTask: Task<Void, Never>?
    private var routeElevationTask: Task<Void, Never>?
    private static let saveQueue = DispatchQueue(label: "com.planetearth.progress-save", qos: .utility)
    private static let allCycleableBodies: [PlanetaryBody] = SolarSystemCatalog.primaryBodies + SolarSystemCatalog.dwarfPlanets

    isolated deinit {
        solarPlayTask?.cancel()
        toastTask?.cancel()
        weatherTask?.cancel()
        capitalWeatherTask?.cancel()
        elevationTask?.cancel()
        routeElevationTask?.cancel()
    }

    var shouldHideWonderLabels: Bool {
        guard case .quiz(let qm) = mode, qm != .locateOnGlobe, quizRegion == .wonders else { return false }
        return quizEngine?.isQuestionResolved != true
    }

    public enum SpaceXPanelTab: String, CaseIterable, Identifiable {
        case flight2D = "Flight 2D"
        case flight3D = "Flight 3D"
        case rocketFleet = "Rocket Fleet"
        case engines = "Engine"
        public var id: String { rawValue }
    }

    public init(repository: AtlasRepository, renderer: GlobeRenderer) {
        self.repository = repository
        self.renderer = renderer
        self.weatherService = WeatherService()
        self.progressStore = ProgressStore()
        let loaded = progressStore.load()
        self.progress = loaded
        self.overlays = loaded.overlays
        self.renderer.overlays = loaded.overlays
        self.renderer.plutoUnlocked = loaded.plutoUnlocked
        self.renderer.halleyUnlocked = loaded.halleyUnlocked
        self.renderer.activeBody = SolarSystemCatalog.earth
        self.renderer.onMarsTransferUpdated = { [weak self] state in
            guard let self, self.marsTransferState != state else { return }
            self.marsTransferState = state
        }
        self.renderer.onSolarEventUpdated = { [weak self] state in
            guard let self else { return }
            if self.solarEventState.preset != state.preset || self.solarEventState.isSweeping != state.isSweeping {
                self.solarEventState = state
            }
            if abs(self.solarEventPhase - state.phase) > 0.0005 {
                self.solarEventPhase = state.phase
            }
        }
        syncAutoRotate()
        syncPinState()
        if overlays.weather {
            refreshGlobalWeather()
        }
    }

    // MARK: - Body & Projection Switching

    public func enterSolarSystemView() {
        stopSolarPlayback()
        showSolarScrubber = false
        capitalWeatherTask?.cancel()
        capitalWeatherTask = nil
        isSolarSystemView = true
        isSolarEventActive = false
        isSizeLineupActive = false
        solarEventState.isSweeping = false
        renderer.isSolarEventActive = false
        renderer.isSizeLineupActive = false
        renderer.solarEventState = solarEventState
        mode = .explore
        quizEngine = nil
        clearQuizHighlights()
        clearMeasurements()
        selection = nil
        selectedCapitalWeather = nil
        hoveredSolarBodyID = nil
        setHover(label: nil, sublabel: nil)
        projection = .globe3D
        renderer.selectedCountryID = 0
        clearHoverState()
        renderer.selectedConstellationID = nil
        renderer.selectedMissionID = nil
        highlightedInteriorLayerIndex = nil
        renderer.enterSolarSystemView()
    }

    public func toggleSolarSystemPlayback() {
        if isSolarEventActive {
            toggleSolarEventSweep()
            return
        }
        if isSizeLineupActive {
            toggleSizeLineup()
            isSolarSystemPaused = false
            renderer.isSolarSystemPaused = false
            return
        }
        isSolarSystemPaused.toggle()
        renderer.isSolarSystemPaused = isSolarSystemPaused
    }

    public var isEarthEclipseActive: Bool {
        !isSolarSystemView && activeBody.isEarth && isSolarEventActive
            && (solarEventState.preset == .solarEclipse || solarEventState.preset == .lunarEclipse)
    }

    public func toggleEarthEclipse(_ preset: SolarSystemEventPreset) {
        guard preset == .solarEclipse || preset == .lunarEclipse else { return }
        if isEarthEclipseActive && solarEventState.preset == preset {
            exitEarthEclipse()
        } else {
            activateEarthEclipse(preset)
        }
    }

    public func activateEarthEclipse(_ preset: SolarSystemEventPreset) {
        guard preset == .solarEclipse || preset == .lunarEclipse else { return }
        if isSolarSystemView || !activeBody.isEarth {
            switchBody(SolarSystemCatalog.earth)
        }
        if case .explore = mode {
        } else {
            mode = .explore
            quizEngine = nil
            clearQuizHighlights()
            clearMeasurements()
        }
        if projection != .globe3D {
            setProjection(.globe3D)
        }
        if overlays.interiorCutaway {
            overlays.interiorCutaway = false
            highlightedInteriorLayerIndex = nil
            syncOverlays()
        }
        isSolarEventActive = true
        solarEventState = SolarEventState(preset: preset, phase: 0.0, isSweeping: false)
        solarEventPhase = 0.0
        renderer.isSolarEventActive = true
        renderer.solarEventState = solarEventState
        syncAutoRotate()
        renderer.frameEarthEclipse(preset)
    }

    private func exitEarthEclipse() {
        guard isEarthEclipseActive else { return }
        isSolarEventActive = false
        solarEventState.isSweeping = false
        renderer.isSolarEventActive = false
        renderer.solarEventState = solarEventState
        syncAutoRotate()
    }

    public func toggleSolarEvent() {
        if isEarthEclipseActive {
            exitEarthEclipse()
            return
        }
        if !isSolarSystemView {
            enterSolarSystemView()
            activateSolarEvent(preset: solarEventState.preset)
            return
        }
        if isSolarEventActive {
            renderer.beginSolarModeTransition()
            isSolarEventActive = false
            solarEventState.isSweeping = false
            renderer.isSolarEventActive = false
            renderer.solarEventState = solarEventState
            renderer.returnToOrreryCamera()
        } else {
            activateSolarEvent(preset: solarEventState.preset)
        }
    }

    public func activateSolarEvent(preset: SolarSystemEventPreset) {
        if !isSolarSystemView { enterSolarSystemView() }
        if isSizeLineupActive {
            isSizeLineupActive = false
            renderer.isSizeLineupActive = false
        }
        if overlays.marsLaunchWindow {
            overlays.marsLaunchWindow = false
            renderer.resetMarsTransferProbe()
            syncOverlays()
        }
        renderer.beginSolarModeTransition()
        isSolarEventActive = true
        solarEventState = SolarEventState(preset: preset, phase: 0.0, isSweeping: false)
        solarEventPhase = 0.0
        renderer.isSolarEventActive = true
        renderer.solarEventState = solarEventState
        renderer.frameSolarEvent(preset)
    }

    public func setSolarEventPreset(_ preset: SolarSystemEventPreset) {
        if !isSolarSystemView && activeBody.isEarth && (preset == .solarEclipse || preset == .lunarEclipse) {
            activateEarthEclipse(preset)
            return
        }
        guard isSolarEventActive else {
            activateSolarEvent(preset: preset)
            return
        }
        if solarEventState.preset != preset {
            renderer.beginSolarModeTransition()
        }
        solarEventState = SolarEventState(preset: preset, phase: 0.0, isSweeping: false)
        solarEventPhase = 0.0
        renderer.solarEventState = solarEventState
        renderer.frameSolarEvent(preset)
        renderer.requestRender()
    }

    public func setSolarEventPhase(_ phase: Double) {
        let clamped = phase.isFinite ? max(-1.0, min(1.0, phase)) : 0.0
        solarEventPhase = clamped
        renderer.solarEventState.phase = clamped
        renderer.requestRender()
    }

    public func toggleSolarEventSweep() {
        guard isSolarEventActive else { return }
        solarEventState.isSweeping.toggle()
        if solarEventState.isSweeping && abs(solarEventPhase) < 0.06 {
            // Start slightly ahead of peak so the user immediately sees the shadow/alignment sweep through totality
            solarEventPhase = -0.82
        }
        var next = solarEventState
        next.phase = solarEventPhase
        renderer.solarEventState = next
        renderer.requestRender()
    }

    public func toggleSizeLineup() {
        if !isSolarSystemView {
            enterSolarSystemView()
            activateSizeLineup(focus: sizeLineupFocus)
            return
        }
        if isSizeLineupActive {
            renderer.beginSolarModeTransition()
            isSizeLineupActive = false
            renderer.isSizeLineupActive = false
            renderer.returnToOrreryCamera()
        } else {
            activateSizeLineup(focus: sizeLineupFocus)
        }
    }

    public func activateSizeLineup(focus: SizeLineupFocus = .allWithSun) {
        if !isSolarSystemView { enterSolarSystemView() }
        if isSolarEventActive {
            isSolarEventActive = false
            solarEventState.isSweeping = false
            renderer.isSolarEventActive = false
            renderer.solarEventState = solarEventState
        }
        if overlays.marsLaunchWindow {
            overlays.marsLaunchWindow = false
            renderer.resetMarsTransferProbe()
            syncOverlays()
        }
        if !isSizeLineupActive {
            renderer.beginSolarModeTransition()
        }
        isSizeLineupActive = true
        sizeLineupFocus = focus
        renderer.isSizeLineupActive = true
        renderer.sizeLineupFocus = focus
        renderer.frameSizeLineup(focus)
    }

    public func setSizeLineupFocus(_ focus: SizeLineupFocus) {
        guard isSizeLineupActive else {
            activateSizeLineup(focus: focus)
            return
        }
        sizeLineupFocus = focus
        renderer.sizeLineupFocus = focus
        renderer.frameSizeLineup(focus)
    }

    public func inspectSolarSystemBody(_ body: PlanetaryBody) {
        selection = .body(body)
        renderer.selectedSolarBodyID = body.id
        renderer.selectedConstellationID = nil
        renderer.requestRender()
    }

    public func setHoveredSolarBody(_ body: PlanetaryBody?) {
        let nextID = body?.id
        if hoveredSolarBodyID != nextID {
            hoveredSolarBodyID = nextID
        }
        renderer.hoveredSolarBodyID = nextID
        if let body {
            let sub: String
            if isSizeLineupActive {
                sub = "\(SizeLineupEntry.comparisonSubtitle(for: body)) · Double-click to visit"
            } else {
                sub = body.isStar ? "Double-click to visit" : "\(body.distanceFromParentLabel) · Double-click to visit"
            }
            setHover(label: body.name, sublabel: sub)
        } else if isSolarSystemView {
            setHover(label: nil, sublabel: nil)
        }
        renderer.requestRender()
    }

    private func setHover(label: String?, sublabel: String?, toolTip: String? = nil) {
        if hoverLabel != label { hoverLabel = label }
        if hoverSublabel != sublabel { hoverSublabel = sublabel }
        if canvasToolTip != toolTip { canvasToolTip = toolTip }
    }

    var cycleableBodies: [PlanetaryBody] {
        progress.plutoUnlocked ? Self.allCycleableBodies : SolarSystemCatalog.primaryBodies
    }

    public func adjacentBody(delta: Int) -> PlanetaryBody {
        let list = cycleableBodies
        let anchorID = activeBody.kind == .moon ? (activeBody.parentID ?? activeBody.id) : activeBody.id
        guard let idx = list.firstIndex(where: { $0.id == anchorID }) else { return SolarSystemCatalog.earth }
        return list[(idx + delta + list.count) % list.count]
    }

    public func stepBody(delta: Int) {
        switchBody(adjacentBody(delta: delta))
    }

    public func switchBody(_ body: PlanetaryBody) {
        isSolarSystemView = false
        isSolarEventActive = false
        isSizeLineupActive = false
        solarEventState.isSweeping = false
        renderer.isSolarEventActive = false
        renderer.solarEventState = solarEventState
        hoveredSolarBodyID = nil
        activeBody = body
        renderer.setActiveBody(body)
        if progress.visitedBodyIDs.insert(body.id).inserted {
            saveProgress()
        }

        // If switching to the Sun, ensure 3D globe projection & stop solar playback
        if !body.capabilities.contains(.dayNight) {
            stopSolarPlayback()
        }
        if !body.supportsFlatProjections && projection != .globe3D {
            setProjection(.globe3D)
        }
        // Clear Earth-only measure/quiz state when leaving Earth
        if !body.isEarth {
            if case .quiz = mode { mode = .explore; quizEngine = nil }
            clearQuizHighlights()
            if case .measure(.elevation) = mode { mode = .measure(.distanceFlight) }
            clearMeasurements()
            cancelCapitalWeather()
            renderer.selectedCountryID = 0
            renderer.hoveredCountryID = 0
            renderer.hoveredTZByte = -1
        }
        selection = .body(body)
        highlightedInteriorLayerIndex = nil
        selectedInstrumentID = nil
        renderer.selectedMissionID = nil
        renderer.hoveredMoonID = nil
        renderer.resetView()
        if overlays.interiorCutaway && projection == .globe3D {
            renderer.frameInteriorCutaway()
        }
    }

    public func setProjection(_ newProjection: MapProjection) {
        guard activeBody.supportsFlatProjections || newProjection == .globe3D else { return }
        projection = newProjection
        if newProjection != .globe3D {
            if isEarthEclipseActive { exitEarthEclipse() }
            if overlays.interiorCutaway {
                overlays.interiorCutaway = false
                highlightedInteriorLayerIndex = nil
                syncOverlays()
            }
        }
        if newProjection == .azimuthalEquidistant, let origin = measureWaypoints.first {
            renderer.azimuthalOrigin = origin
        }
        renderer.projection = newProjection
    }

    public func setMode(_ newMode: AppMode) {
        mode = newMode
        selection = nil
        cancelCapitalWeather()
        renderer.selectedCountryID = 0
        clearQuizHighlights()
        switch newMode {
        case .explore:
            quizEngine = nil
        case .measure:
            if isEarthEclipseActive { exitEarthEclipse() }
            quizEngine = nil
        case .quiz(let qm):
            if isEarthEclipseActive { exitEarthEclipse() }
            clearMeasurements()
            if isSolarSystemView || !activeBody.isEarth { switchBody(SolarSystemCatalog.earth) }
            quizMode = qm
            startQuiz()
        }
        renderer.requestRender()
    }

    public func resetView() {
        renderer.resetView()
    }

    public func zoomIn() {
        renderer.stepZoom(factor: 0.82)
    }

    public func zoomOut() {
        renderer.stepZoom(factor: 1.22)
    }

    public func clearSelection() {
        lightboxLandmark = nil
        cancelCapitalWeather()
        selection = nil
        renderer.selectedCountryID = 0
        renderer.selectedConstellationID = nil
        renderer.selectedSolarBodyID = nil
        renderer.selectedMissionID = nil
        highlightedInteriorLayerIndex = nil
        renderer.requestRender()
    }

    public func dismissOverlays() {
        if showSpaceX { showSpaceX = false; return }
        if lightboxLandmark != nil { lightboxLandmark = nil; return }
        if showSearch { showSearch = false; return }
        if showSolarScrubber { showSolarScrubber = false; return }
        clearSelection()
    }

    private func clearQuizHighlights() {
        renderer.quizCorrectCountryID = 0
        renderer.quizWrongCountryID = 0
    }

    private func cancelCapitalWeather() {
        capitalWeatherTask?.cancel()
        capitalWeatherTask = nil
        selectedCapitalWeather = nil
    }

    private func clearHoverState() {
        renderer.hoveredCountryID = 0
        renderer.hoveredTZByte = -1
        renderer.hoveredConstellationID = nil
        renderer.hoveredMoonID = nil
        renderer.hoveredLandmarkID = nil
        renderer.hoveredMicrostateID = nil
        renderer.hoveredSolarBodyID = nil
        renderer.hoveredMissionID = nil
        renderer.hoveredSpaceXPadKey = nil
        renderer.hoveredSolarZoneID = nil
        renderer.hoveredHalley = false
        renderer.hoveredHiddenSignalID = nil
        renderer.requestRender()
    }

    // MARK: - Layer Toggles

    public func toggleBorders() { overlays.borders.toggle(); syncOverlays() }
    public func toggleCountryMap() { overlays.countryMap.toggle(); syncOverlays() }
    public func toggleTerrain() { overlays.terrain.toggle(); syncOverlays() }
    public func toggleTimeZones() { overlays.timeZones.toggle(); syncOverlays() }
    public func toggleWonders() { overlays.wonders.toggle(); syncOverlays() }
    public func toggleMoons() {
        overlays.moons.toggle()
        if !overlays.moons { renderer.hoveredMoonID = nil }
        syncOverlays()
    }
    public func toggleParentBody() {
        overlays.parentBody.toggle()
        if !overlays.parentBody { renderer.hoveredMoonID = nil }
        syncOverlays()
    }
    public func frameParentBody() {
        guard !isSolarSystemView, activeBody.kind == .moon else { return }
        if !overlays.parentBody {
            overlays.parentBody = true
            syncOverlays()
        }
        if projection != .globe3D {
            setProjection(.globe3D)
        }
        renderer.frameParentBody()
    }
    public func toggleMoonLabels() { overlays.moonLabels.toggle(); syncOverlays() }
    public func toggleMissions() {
        overlays.missions.toggle()
        if !overlays.missions {
            renderer.selectedMissionID = nil
        }
        syncOverlays()
    }
    public func toggleInteriorCutaway() {
        if isSolarSystemView {
            switchBody(activeBody)
        }
        if !overlays.interiorCutaway && projection != .globe3D {
            setProjection(.globe3D)
        }
        if !overlays.interiorCutaway && isEarthEclipseActive {
            exitEarthEclipse()
        }
        overlays.interiorCutaway.toggle()
        highlightedInteriorLayerIndex = nil
        if overlays.interiorCutaway {
            selection = .body(activeBody)
            renderer.selectedCountryID = 0
            renderer.frameInteriorCutaway()
        }
        syncOverlays()
    }
    public func toggleSolarZones() {
        if !isSolarSystemView { enterSolarSystemView() }
        overlays.solarZones.toggle()
        syncOverlays()
    }
    public func toggleMarsLaunchWindow() {
        if !isSolarSystemView { enterSolarSystemView() }
        let enabling = !overlays.marsLaunchWindow
        if enabling {
            clearTransientSolarSimulations(restoreCamera: true)
        }
        overlays.marsLaunchWindow.toggle()
        if !overlays.marsLaunchWindow {
            renderer.resetMarsTransferProbe()
        }
        syncOverlays()
    }
    public func alignMarsLaunchWindow() {
        if !isSolarSystemView { enterSolarSystemView() }
        clearTransientSolarSimulations(restoreCamera: true)
        if !overlays.marsLaunchWindow {
            overlays.marsLaunchWindow = true
            syncOverlays()
        }
        renderer.snapToMarsOptimalWindow()
    }
    private func clearTransientSolarSimulations(restoreCamera: Bool) {
        let wasActive = isSolarEventActive || isSizeLineupActive
        guard wasActive else { return }
        renderer.beginSolarModeTransition()
        isSolarEventActive = false
        isSizeLineupActive = false
        solarEventState.isSweeping = false
        renderer.isSolarEventActive = false
        renderer.isSizeLineupActive = false
        renderer.solarEventState = solarEventState
        if restoreCamera {
            renderer.returnToOrreryCamera()
        }
    }
    public func launchMarsTransfer() {
        isSolarSystemPaused = false
        renderer.isSolarSystemPaused = false
        renderer.launchMarsTransferProbe()
    }
    public func resetMarsTransfer() {
        renderer.resetMarsTransferProbe()
    }
    public func toggleConstellations() { overlays.constellations.toggle(); syncOverlays() }
    public func toggleDayNight() {
        overlays.dayNight.toggle()
        if !overlays.dayNight {
            stopSolarPlayback()
            if renderer.hoveredMoonID == SolarSystemCatalog.sun.id {
                renderer.hoveredMoonID = nil
            }
        }
        syncOverlays()
    }
    public func toggleAutoRotate() {
        overlays.autoRotate.toggle()
        syncOverlays()
        syncAutoRotate()
    }

    public func toggleWeather() {
        overlays.weather.toggle()
        syncOverlays()
        if overlays.weather {
            refreshGlobalWeather()
        } else {
            weatherTask?.cancel()
            weatherTask = nil
            weatherStatus = .idle
        }
    }

    public func setSolarOffsetHours(_ hoursFromNow: Double?) {
        if let h = hoursFromNow {
            let overrideDate = Date().addingTimeInterval(h * 3600.0)
            solarTimeOverride = overrideDate
            renderer.overlays.solarTimeOverride = overrideDate
            if !overlays.dayNight {
                overlays.dayNight = true
                syncOverlays()
            }
        } else {
            solarTimeOverride = nil
            renderer.overlays.solarTimeOverride = nil
            stopSolarPlayback()
        }
        renderer.requestRender()
    }

    public func toggleSolarPlayback() {
        if isSolarPlaying {
            stopSolarPlayback()
            return
        }
        isSolarPlaying = true
        if !overlays.dayNight {
            overlays.dayNight = true
            syncOverlays()
        }
        if solarTimeOverride == nil {
            let now = Date()
            solarTimeOverride = now
            renderer.overlays.solarTimeOverride = now
        }
        solarPlayTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(50))
                guard let self, self.isSolarPlaying else { break }
                let base = self.solarTimeOverride ?? .now
                let next = base.addingTimeInterval(600) // ~10 min per tick
                self.solarTimeOverride = next
                self.renderer.overlays.solarTimeOverride = next
                self.renderer.requestRender()
            }
        }
    }

    func stopSolarPlayback() {
        isSolarPlaying = false
        solarPlayTask?.cancel()
        solarPlayTask = nil
    }

    private func syncAutoRotate() {
        let isExplore: Bool = { if case .explore = mode { true } else { false } }()
        let hasPinnedSurfaceTarget: Bool = {
            switch selection {
            case .country, .landmark, .mission: true
            case .body, .constellation, .solarZone, .halleyComet, nil: false
            }
        }()
        renderer.isAutoRotatePaused = !overlays.autoRotate || !isExplore || hasPinnedSurfaceTarget || isEarthEclipseActive
    }

    private func syncPinState() {
        let isWondersQuiz: Bool = {
            if case .quiz = mode, quizRegion == .wonders { return true }
            return false
        }()
        renderer.showWondersForQuiz = isWondersQuiz
        renderer.hideWonderLabels = shouldHideWonderLabels
        if case .landmark(let lm) = selection {
            renderer.selectedLandmarkID = lm.id
        } else {
            renderer.selectedLandmarkID = nil
        }
        if case .solarZone(let zone) = selection {
            renderer.selectedSolarZoneID = zone.id
        } else {
            renderer.selectedSolarZoneID = nil
        }
        if case .halleyComet = selection {
            renderer.isHalleySelected = true
        } else {
            renderer.isHalleySelected = false
        }
        renderer.requestRender()
    }

    private func syncOverlays() {
        var rOverlays = overlays
        rOverlays.solarTimeOverride = solarTimeOverride
        renderer.overlays = rOverlays
        progress.overlays = overlays
        saveProgress()
        renderer.requestRender()
    }

    // MARK: - Pointer Hover & Click

    public func handleHover(at viewPoint: CGPoint?, viewSize: CGSize) {
        if showSpaceX || showSearch || lightboxLandmark != nil { return }
        guard let viewPoint else {
            setHover(label: nil, sublabel: nil)
            if hoveredSolarBodyID != nil { hoveredSolarBodyID = nil }
            clearHoverState()
            return
        }
        defer { renderer.requestRender() }

        func resetTransientHoverIDs() {
            renderer.hoveredCountryID = 0
            renderer.hoveredTZByte = -1
            renderer.hoveredConstellationID = nil
            renderer.hoveredMoonID = nil
            renderer.hoveredLandmarkID = nil
            renderer.hoveredMicrostateID = nil
            renderer.hoveredMissionID = nil
            renderer.hoveredSpaceXPadKey = nil
            renderer.hoveredSolarZoneID = nil
            renderer.hoveredHalley = false
            renderer.hoveredHiddenSignalID = nil
        }

        if isSolarSystemView {
            resetTransientHoverIDs()
            if let hit = renderer.billboardAtViewPoint(viewPoint, viewSize: viewSize, includeSky: false) {
                switch hit {
                case .solarBody(let body):
                    setHoveredSolarBody(body)
                    return
                case .solarZone(let zone):
                    if hoveredSolarBodyID != nil { hoveredSolarBodyID = nil }
                    renderer.hoveredSolarBodyID = nil
                    renderer.hoveredSolarZoneID = zone.id
                    setHover(label: zone.name, sublabel: zone.distanceLabel)
                    return
                case .halleyComet:
                    if hoveredSolarBodyID != nil { hoveredSolarBodyID = nil }
                    renderer.hoveredSolarBodyID = nil
                    renderer.hoveredHalley = true
                    setHover(label: HalleyCometInfo.designation, sublabel: HalleyCometInfo.name)
                    return
                case .hiddenSignal(let id):
                    if hoveredSolarBodyID != nil { hoveredSolarBodyID = nil }
                    renderer.hoveredSolarBodyID = nil
                    renderer.hoveredHiddenSignalID = id
                    setHover(label: "???", sublabel: "Faint deep-space signal · Click to investigate", toolTip: "Faint deep-space signal — click to investigate")
                    return
                case .mission(let mission):
                    if hoveredSolarBodyID != nil { hoveredSolarBodyID = nil }
                    renderer.hoveredSolarBodyID = nil
                    renderer.hoveredMissionID = mission.id
                    setHover(label: mission.name, sublabel: "\(mission.agency) · \(mission.status)", toolTip: mission.name)
                    return
                case .spaceXPad, .constellation:
                    break
                }
            }
            if let body = renderer.solarSystemBodyAtViewPoint(viewPoint, viewSize: viewSize) {
                setHoveredSolarBody(body)
                return
            }
            if hoveredSolarBodyID != nil { hoveredSolarBodyID = nil }
            renderer.hoveredSolarBodyID = nil
            if renderer.isHalleyCometAtViewPoint(viewPoint, viewSize: viewSize) {
                renderer.hoveredHalley = true
                setHover(label: HalleyCometInfo.designation, sublabel: HalleyCometInfo.name)
                return
            }
            if overlays.constellations {
                if case .constellation(let c) = renderer.billboardAtViewPoint(viewPoint, viewSize: viewSize, includeSky: true) {
                    renderer.hoveredConstellationID = c.id
                    setHover(label: "✦ \(c.name)", sublabel: c.englishName)
                    return
                }
                let ray = renderer.rayFromViewPoint(viewPoint, viewSize: viewSize)
                if let c = BodyHitTest.hitConstellation(rayDir: ray.dir, precomputed: repository.precomputedConstellations) {
                    renderer.hoveredConstellationID = c.id
                    setHover(label: "✦ \(c.name)", sublabel: c.englishName)
                    return
                }
            }
            setHover(label: nil, sublabel: nil)
            return
        }

        renderer.hoveredSolarBodyID = nil
        renderer.hoveredSolarZoneID = nil
        renderer.hoveredHalley = false
        renderer.hoveredHiddenSignalID = nil

        // Interactive GPU labels drawn above the globe (NASA missions & SpaceX launch pads)
        if case .measure = mode {
            renderer.hoveredMissionID = nil
            renderer.hoveredSpaceXPadKey = nil
        } else if let hit = renderer.billboardAtViewPoint(viewPoint, viewSize: viewSize, includeSky: false) {
            switch hit {
            case .mission(let mission):
                resetTransientHoverIDs()
                renderer.hoveredMissionID = mission.id
                setHover(label: mission.name, sublabel: "\(mission.agency) · \(mission.status)", toolTip: mission.name)
                return
            case .spaceXPad(let name, let missionID):
                if case .explore = mode {
                    resetTransientHoverIDs()
                    renderer.hoveredSpaceXPadKey = "\(missionID)-\(name)"
                    setHover(label: name, sublabel: "SpaceX Launch Site · Click to explore", toolTip: name)
                    return
                }
            default:
                break
            }
        }
        renderer.hoveredMissionID = nil
        renderer.hoveredSpaceXPadKey = nil

        if case .explore = mode,
           let moon = renderer.orbitingMoonAtViewPoint(viewPoint, viewSize: viewSize) {
            resetTransientHoverIDs()
            renderer.hoveredMoonID = moon.id
            setHover(label: moon.name, sublabel: moon.subtitle)
            return
        }
        if case .explore = mode,
           let parent = renderer.parentBodyAtViewPoint(viewPoint, viewSize: viewSize) {
            resetTransientHoverIDs()
            renderer.hoveredMoonID = parent.id
            setHover(label: parent.name, sublabel: "\(parent.subtitle) · Click to visit")
            return
        }
        renderer.hoveredMoonID = nil

        // Screen-space hover hit test against GPU-rendered landmark pins & microstate dots
        if case .measure = mode {
            renderer.hoveredLandmarkID = nil
            renderer.hoveredMicrostateID = nil
        } else {
            if let lm = renderer.landmarkAtViewPoint(viewPoint, viewSize: viewSize) {
                resetTransientHoverIDs()
                renderer.hoveredLandmarkID = lm.id
                if shouldHideWonderLabels {
                    setHover(label: "Mystery Wonder", sublabel: nil, toolTip: "Mystery Wonder")
                } else {
                    setHover(label: lm.name, sublabel: "\(lm.era.rawValue) · \(lm.locationName)", toolTip: lm.name)
                }
                return
            }
            renderer.hoveredLandmarkID = nil

            if let ms = renderer.microstateAtViewPoint(viewPoint, viewSize: viewSize) {
                resetTransientHoverIDs()
                renderer.hoveredMicrostateID = ms.id
                renderer.hoveredCountryID = ms.id
                if case .quiz(let qm) = mode, qm != .locateOnGlobe {
                    setHover(label: "Highlighted Region", sublabel: nil, toolTip: nil)
                } else {
                    setHover(label: "\(ms.flagEmoji) \(ms.name)", sublabel: ms.region, toolTip: ms.name)
                }
                return
            }
            renderer.hoveredMicrostateID = nil
        }
        if let gp = renderer.geoPointAtViewPoint(viewPoint, viewSize: viewSize) {
            renderer.hoveredConstellationID = nil
            if activeBody.isEarth {
                let cid = repository.hitTest.countryIDWithMicrostateAssist(at: gp, microstateVectors: repository.microstateVectors) ?? 0
                renderer.hoveredCountryID = cid
                let tzOffset = repository.hitTest.utcOffsetHours(at: gp)
                renderer.hoveredTZByte = Int32(max(-48, min(56, Int((tzOffset * 4.0).rounded()))) + 128)

                var parts: [String] = []
                if overlays.timeZones {
                    parts.append("\(AtlasRepository.formattedUTCOffset(hours: tzOffset)) · \(AtlasRepository.localTimeString(offsetHours: tzOffset))")
                }
                if case .measure(.elevation) = mode {
                    let m = repository.hitTest.elevationMeters(at: gp)
                    parts.append("\(Int(m.rounded())) m")
                }
                if cid > 0, let country = repository.countryByID[cid] {
                    // Hide country names during Name/Clue quizzes so we don't spoil answers
                    if case .quiz(let qm) = mode, qm != .locateOnGlobe {
                        setHover(label: "Highlighted Region", sublabel: nil)
                    } else {
                        setHover(label: "\(country.flagEmoji) \(country.name)", sublabel: parts.isEmpty ? nil : parts.joined(separator: "  ·  "))
                    }
                } else {
                    setHover(
                        label: parts.isEmpty ? nil : String(format: "%.1f°, %.1f°", gp.lat, gp.lon),
                        sublabel: parts.isEmpty ? nil : parts.joined(separator: "  ·  ")
                    )
                }
            } else {
                renderer.hoveredCountryID = 0
                renderer.hoveredTZByte = -1
                setHover(label: activeBody.name, sublabel: String(format: "%.1f°, %.1f°", gp.lat, gp.lon))
            }
        } else {
            renderer.hoveredCountryID = 0
            renderer.hoveredTZByte = -1
            if case .explore = mode,
               let sun = renderer.backgroundSunAtViewPoint(viewPoint, viewSize: viewSize) {
                renderer.hoveredConstellationID = nil
                renderer.hoveredMoonID = sun.id
                setHover(label: sun.name, sublabel: "\(sun.subtitle) · Click to visit")
                return
            }
            if overlays.constellations && projection == .globe3D {
                if case .constellation(let c) = renderer.billboardAtViewPoint(viewPoint, viewSize: viewSize, includeSky: true) {
                    renderer.hoveredConstellationID = c.id
                    setHover(label: "✦ \(c.name)", sublabel: c.englishName)
                    return
                }
                let ray = renderer.rayFromViewPoint(viewPoint, viewSize: viewSize)
                if let c = BodyHitTest.hitConstellation(rayDir: ray.dir, precomputed: repository.precomputedConstellations) {
                    renderer.hoveredConstellationID = c.id
                    setHover(label: "✦ \(c.name)", sublabel: c.englishName)
                    return
                }
            }
            renderer.hoveredConstellationID = nil
            setHover(label: nil, sublabel: nil)
        }
    }

    public func handleClick(at viewPoint: CGPoint, viewSize: CGSize, clickCount: Int) {
        if isSolarSystemView {
            if let hit = renderer.billboardAtViewPoint(viewPoint, viewSize: viewSize, includeSky: false) {
                switch hit {
                case .solarBody(let body):
                    if clickCount >= 2 { switchBody(body) } else { inspectSolarSystemBody(body) }
                    return
                case .solarZone(let zone):
                    selectSolarZone(zone)
                    return
                case .halleyComet:
                    selectHalleyComet()
                    return
                case .hiddenSignal(let id):
                    if id == "pluto" { unlockAndVisitPluto(visitBody: false) }
                    else if id == "halley" { unlockAndInspectHalley(jumpToPerihelion: true) }
                    return
                case .mission(let mission):
                    selectMission(mission)
                    return
                case .spaceXPad, .constellation:
                    break
                }
            }
            if let body = renderer.solarSystemBodyAtViewPoint(viewPoint, viewSize: viewSize) {
                if clickCount >= 2 {
                    switchBody(body)
                } else {
                    inspectSolarSystemBody(body)
                }
                return
            }
            if renderer.isHalleyCometAtViewPoint(viewPoint, viewSize: viewSize) {
                selectHalleyComet()
                return
            }
            if overlays.constellations {
                if case .constellation(let c) = renderer.billboardAtViewPoint(viewPoint, viewSize: viewSize, includeSky: true) {
                    renderer.selectedSolarBodyID = nil
                    selectConstellation(c)
                    return
                }
                let ray = renderer.rayFromViewPoint(viewPoint, viewSize: viewSize)
                if let c = BodyHitTest.hitConstellation(rayDir: ray.dir, precomputed: repository.precomputedConstellations) {
                    renderer.selectedSolarBodyID = nil
                    selectConstellation(c)
                    return
                }
            }
            selection = nil
            renderer.selectedSolarBodyID = nil
            renderer.selectedConstellationID = nil
            renderer.requestRender()
            return
        }
        if case .measure = mode {
            // Let measure clicks pass through cleanly to the surface coordinate below
        } else if let hit = renderer.billboardAtViewPoint(viewPoint, viewSize: viewSize, includeSky: false) {
            switch hit {
            case .mission(let mission):
                selectMission(mission)
                return
            case .spaceXPad(_, let missionID):
                if case .explore = mode {
                    openSpaceX(missionID: missionID)
                    return
                }
            default:
                break
            }
        }
        if case .explore = mode,
           let moon = renderer.orbitingMoonAtViewPoint(viewPoint, viewSize: viewSize) {
            switchBody(moon)
            return
        }
        if case .explore = mode,
           let parent = renderer.parentBodyAtViewPoint(viewPoint, viewSize: viewSize) {
            switchBody(parent)
            return
        }
        // Exact screen-space click hit test for GPU-rendered landmarks & microstate dots (skipped in Measure mode)
        if case .measure = mode {
            // Let measure clicks pass through cleanly to the surface coordinate below
        } else {
            if let lm = renderer.landmarkAtViewPoint(viewPoint, viewSize: viewSize) {
                if case .quiz = mode { handleQuizGlobeClick(country: nil, wonder: lm) }
                else { selectLandmark(lm) }
                return
            }
            if let ms = renderer.microstateAtViewPoint(viewPoint, viewSize: viewSize) {
                if case .quiz = mode { handleQuizGlobeClick(country: ms, wonder: nil) }
                else { selectCountry(ms, zoomIn: true) }
                return
            }
        }
        if let gp = renderer.geoPointAtViewPoint(viewPoint, viewSize: viewSize) {
            if case .measure(let tool) = mode {
                handleMeasureClick(at: gp, tool: tool)
                return
            }

            // Hidden SpaceX launchpad easter egg trigger when clicking near a pad in Explore mode
            if case .explore = mode,
               let missionID = BodyHitTest.hitHiddenSpaceXPad(at: gp, bodyID: activeBody.id, thresholdDeg: overlays.spaceXEasterEgg ? 2.5 : 1.4) {
                openSpaceX(missionID: missionID)
                return
            }

            // Wonders / Planetary Landmarks
            let isWondersQuiz: Bool = {
                if case .quiz = mode, quizRegion == .wonders { return true }
                return false
            }()
            let landmark = (overlays.wonders || isWondersQuiz)
                ? BodyHitTest.hitLandmark(at: gp, landmarks: LandmarkCatalog.landmarks(for: activeBody.id), thresholdDeg: 2.8)
                : nil

            // Earth Country resolution
            let country: Country? = activeBody.isEarth
                ? repository.hitTest.countryIDWithMicrostateAssist(at: gp, microstateVectors: repository.microstateVectors).flatMap { repository.countryByID[$0] }
                : nil

            if case .quiz = mode {
                handleQuizGlobeClick(country: country, wonder: landmark)
                return
            }

            if let lm = landmark, clickCount == 1 {
                selectLandmark(lm)
                return
            }
            if let country {
                selectCountry(country, zoomIn: clickCount >= 2)
                return
            }
            if !activeBody.isEarth {
                selection = .body(activeBody)
                return
            }
        } else {
            if case .explore = mode,
               let sun = renderer.backgroundSunAtViewPoint(viewPoint, viewSize: viewSize) {
                switchBody(sun)
                return
            }
            if overlays.constellations && projection == .globe3D {
                if case .constellation(let c) = renderer.billboardAtViewPoint(viewPoint, viewSize: viewSize, includeSky: true) {
                    selectConstellation(c)
                    return
                }
                let ray = renderer.rayFromViewPoint(viewPoint, viewSize: viewSize)
                if let c = BodyHitTest.hitConstellation(rayDir: ray.dir, precomputed: repository.precomputedConstellations) {
                    selectConstellation(c)
                }
            }
        }
    }

    // MARK: - Selection Helpers

    public func selectCountry(_ country: Country, zoomIn: Bool = false) {
        if isSolarSystemView || !activeBody.isEarth { switchBody(SolarSystemCatalog.earth) }
        selection = .country(country)
        renderer.selectedCountryID = country.id
        renderer.selectedConstellationID = nil
        if progress.discoveredCountryISOs.insert(country.isoA3).inserted {
            saveProgress()
        }
        let dist: Float? = zoomIn ? max(1.38, min(2.05, 1.35 + Float(country.boundingSpanDeg) * 0.02)) : nil
        renderer.flyTo(point: GeoPoint(lat: country.centroidLat, lon: country.centroidLon), distance: dist)
        fetchCapitalWeather(for: country)
    }

    public func selectLandmark(_ lm: PlanetaryLandmark) {
        if isSolarSystemView || activeBody.id != lm.bodyID {
            switchBody(SolarSystemCatalog.body(id: lm.bodyID))
        }
        cancelCapitalWeather()
        selection = .landmark(lm)
        renderer.selectedCountryID = 0
        if progress.visitedLandmarkIDs.insert(lm.id).inserted {
            saveProgress()
        }
        renderer.flyTo(point: GeoPoint(lat: lm.lat, lon: lm.lon), distance: 1.95)
    }

    public func stepLandmark(delta: Int) {
        guard case .landmark(let current) = selection else { return }
        let list = LandmarkCatalog.landmarks(for: current.bodyID)
        guard let idx = list.firstIndex(of: current) else { return }
        let next = list[(idx + delta + list.count) % list.count]
        selectLandmark(next)
    }

    public func selectMission(_ mission: SpaceMission) {
        if mission.bodyID == "pluto" && !progress.plutoUnlocked {
            unlockAndVisitPluto(visitBody: false)
        } else if mission.bodyID == "halley" && !progress.halleyUnlocked {
            unlockAndInspectHalley(jumpToPerihelion: false)
        }

        let isEscaping: Bool = { if case .escaping = mission.orbitSpec { return true } else { return false } }()
        if mission.bodyID == "halley" {
            if !isSolarSystemView { enterSolarSystemView() }
        } else if isEscaping && isSolarSystemView {
            // Keep escaping Voyager probes framed in the orrery
        } else if isSolarSystemView || activeBody.id != mission.bodyID {
            switchBody(SolarSystemCatalog.body(id: mission.bodyID))
        }
        cancelCapitalWeather()
        selection = .mission(mission)
        selectedInstrumentID = mission.instruments.first?.id
        renderer.selectedMissionID = mission.id
        renderer.selectedCountryID = 0
        if progress.visitedMissionIDs.insert(mission.id).inserted {
            saveProgress()
        }
        if let coord = mission.surfaceCoord, !isSolarSystemView {
            renderer.flyTo(point: coord, distance: 1.95)
        }
    }

    public func stepMission(delta: Int) {
        guard case .mission(let current) = selection else { return }
        let list = SpaceMissionCatalog.visibleMissions(plutoUnlocked: progress.plutoUnlocked, halleyUnlocked: progress.halleyUnlocked)
        guard let idx = list.firstIndex(of: current) else { return }
        let next = list[(idx + delta + list.count) % list.count]
        selectMission(next)
    }

    public func selectSolarZone(_ zone: SolarSystemZone) {
        if !isSolarSystemView { enterSolarSystemView() }
        if !overlays.solarZones {
            overlays.solarZones = true
            syncOverlays()
        }
        selection = .solarZone(zone)
        renderer.selectedSolarBodyID = nil
        renderer.selectedMissionID = nil
    }

    public func selectHalleyComet() {
        if !progress.halleyUnlocked {
            unlockAndInspectHalley(jumpToPerihelion: false)
            return
        }
        if !isSolarSystemView { enterSolarSystemView() }
        selection = .halleyComet
        renderer.selectedSolarBodyID = nil
        renderer.selectedMissionID = nil
    }

    public func jumpHalleyToPerihelion() {
        if !progress.halleyUnlocked { unlockAndInspectHalley(jumpToPerihelion: true); return }
        if !isSolarSystemView { enterSolarSystemView() }
        selection = .halleyComet
        renderer.jumpHalleyToPerihelion()
    }

    // MARK: - Hidden Easter Eggs: Pluto & Halley's Comet

    public func unlockAndVisitPluto(visitBody: Bool = false) {
        let isFirstDiscovery = !progress.plutoUnlocked
        if isFirstDiscovery {
            progress.plutoUnlocked = true
            renderer.plutoUnlocked = true
            saveProgress()
            showUnlockToast(
                title: "Pluto & Charon Unlocked",
                subtitle: "9th in our hearts · Added to Solar System picker & orrery",
                icon: "sparkles"
            )
        }
        if visitBody {
            switchBody(SolarSystemCatalog.pluto)
        } else {
            enterSolarSystemView()
            inspectSolarSystemBody(SolarSystemCatalog.pluto)
            renderer.focusPlutoInOrrery()
        }
    }

    public func unlockAndInspectHalley(jumpToPerihelion: Bool = false) {
        let isFirstDiscovery = !progress.halleyUnlocked
        if isFirstDiscovery {
            progress.halleyUnlocked = true
            renderer.halleyUnlocked = true
            saveProgress()
            showUnlockToast(
                title: "1P/Halley Unlocked",
                subtitle: "Next perihelion: Jul 28, 2061 · Retrograde dual-tail orbit added",
                icon: "sparkle"
            )
        }
        enterSolarSystemView()
        selection = .halleyComet
        if jumpToPerihelion {
            renderer.jumpHalleyToPerihelion()
        }
    }

    private func showUnlockToast(title: String, subtitle: String, icon: String) {
        toastTask?.cancel()
        unlockToast = UnlockToast(title: title, subtitle: subtitle, icon: icon)
        toastTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(4.2))
            guard !Task.isCancelled else { return }
            self?.unlockToast = nil
        }
    }

    public func selectConstellation(_ c: Constellation) {
        cancelCapitalWeather()
        selection = .constellation(c)
        renderer.selectedConstellationID = c.id
        renderer.selectedCountryID = 0
        renderer.requestRender()
    }

    // MARK: - Measurement Tools

    public func startMeasureFrom(point: GeoPoint) {
        if !activeBody.isEarth { return }
        clearMeasurements()
        mode = .measure(.distanceFlight)
        selection = nil
        measureWaypoints = [point]
        renderer.measureWaypoints = measureWaypoints
        renderer.azimuthalOrigin = point
        renderer.requestRender()
    }

    public func selectFlightPreset(_ preset: FlightPreset) {
        if isSolarSystemView || !activeBody.isEarth { switchBody(SolarSystemCatalog.earth) }
        clearMeasurements()
        mode = .measure(.distanceFlight)
        measureWaypoints = [preset.start, preset.end]
        renderer.azimuthalOrigin = preset.start
        recomputeRoute()
        renderer.flyTo(point: GeoPoint(lat: (preset.start.lat + preset.end.lat) * 0.5, lon: preset.start.lon), distance: 3.15)
    }

    public func clearMeasurements() {
        elevationTask?.cancel()
        elevationTask = nil
        routeElevationTask?.cancel()
        routeElevationTask = nil
        measureWaypoints = []
        activeRoute = nil
        elevationSamples = []
        areaKm2 = 0
        areaPerimeterKm = 0
        areaComparison = nil
        lastClickedElevation = nil
        renderer.measureWaypoints = []
        renderer.activeRoute = nil
        renderer.areaPoints = []
        renderer.requestRender()
    }

    private func handleMeasureClick(at point: GeoPoint, tool: MeasurementTool) {
        switch tool {
        case .distanceFlight:
            if measureWaypoints.count >= 2 {
                routeElevationTask?.cancel()
                routeElevationTask = nil
                measureWaypoints = [point]
                activeRoute = nil
                elevationSamples = []
                renderer.activeRoute = nil
            } else {
                measureWaypoints.append(point)
            }
            renderer.measureWaypoints = measureWaypoints
            renderer.azimuthalOrigin = measureWaypoints[0]
            if measureWaypoints.count == 2 {
                recomputeRoute()
            }
        case .area:
            guard measureWaypoints.count < Self.maxAreaWaypoints else { return }
            measureWaypoints.append(point)
            renderer.measureWaypoints = measureWaypoints
            renderer.areaPoints = measureWaypoints
            if measureWaypoints.count >= 3 {
                areaKm2 = SphereMath.sphericalPolygonAreaKm2(measureWaypoints, radiusKm: activeBody.meanRadiusKm)
                var perim = 0.0
                for i in 0..<measureWaypoints.count {
                    perim += SphereMath.greatCircleDistanceKm(
                        from: measureWaypoints[i],
                        to: measureWaypoints[(i + 1) % measureWaypoints.count],
                        radiusKm: activeBody.meanRadiusKm
                    )
                }
                areaPerimeterKm = perim
                areaComparison = repository.nearestCountryByArea(areaKm2)
            }
        case .elevation:
            elevationTask?.cancel()
            elevationTask = nil
            measureWaypoints = [point]
            renderer.measureWaypoints = measureWaypoints
            let offline = activeBody.isEarth ? repository.hitTest.elevationMeters(at: point) : 0
            lastClickedElevation = (point, offline)
            if activeBody.isEarth {
                elevationTask = Task { [weak self] in
                    guard let self else { return }
                    if let precise = await self.weatherService.fetchPreciseElevations(points: [point])?.first,
                       !Task.isCancelled {
                        self.lastClickedElevation = (point, precise)
                    }
                }
            }
        }
    }

    private func recomputeRoute() {
        guard measureWaypoints.count == 2 else { return }
        let start = measureWaypoints[0], end = measureWaypoints[1]
        let depUTC = activeBody.isEarth ? repository.hitTest.utcOffsetHours(at: start) : 0
        let arrUTC = activeBody.isEarth ? repository.hitTest.utcOffsetHours(at: end) : 0
        let route = SphereMath.compareRoute(from: start, to: end, radiusKm: activeBody.meanRadiusKm, departureUTC: depUTC, arrivalUTC: arrUTC)
        activeRoute = route
        renderer.activeRoute = route
        renderer.measureWaypoints = measureWaypoints

        routeElevationTask?.cancel()
        routeElevationTask = nil
        if activeBody.isEarth {
            // Sample 24 elevation points immediately from offline DEM, then refine via Open-Meteo 90m DEM when online
            let pts = (0..<24).map { idx -> GeoPoint in
                let rIdx = Int(Double(idx) / 23.0 * Double(route.geodesicPoints.count - 1))
                return route.geodesicPoints[rIdx]
            }
            elevationSamples = pts.map { repository.hitTest.elevationMeters(at: $0) }
            routeElevationTask = Task { [weak self] in
                guard let self else { return }
                if let precise = await self.weatherService.fetchPreciseElevations(points: pts),
                   !Task.isCancelled, precise.count == pts.count {
                    self.elevationSamples = precise
                }
            }
        } else {
            elevationSamples = []
        }
    }

    // MARK: - Quiz Flow

    public func startQuiz(region: QuizRegion? = nil, mode: QuizMode? = nil) {
        if let r = region { quizRegion = r }
        if let m = mode { quizMode = m }
        if isSolarSystemView || !activeBody.isEarth { switchBody(SolarSystemCatalog.earth) }
        quizEngine = QuizEngine(mode: quizMode, region: quizRegion, countries: repository.countries)
        quizTypedAnswer = ""
        renderer.quizCorrectCountryID = 0
        renderer.quizWrongCountryID = 0
        renderer.selectedCountryID = 0
        self.mode = .quiz(quizMode)
        syncQuizHighlight()
    }

    public func submitQuizChoice(_ choice: String) {
        guard var eng = quizEngine else { return }
        let fb = eng.submitAnswerText(choice)
        quizEngine = eng
        applyQuizFeedbackVisual(fb, target: eng.currentTarget)
    }

    public func submitQuizTyped() {
        let trimmed = quizTypedAnswer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, var eng = quizEngine else { return }
        let fb = eng.submitAnswerText(trimmed)
        quizEngine = eng
        quizTypedAnswer = ""
        applyQuizFeedbackVisual(fb, target: eng.currentTarget)
    }

    public func revealNextQuizClue() {
        guard var eng = quizEngine else { return }
        eng.revealNextClue()
        quizEngine = eng
        syncQuizHighlight()
    }

    public func advanceQuiz() {
        guard var eng = quizEngine else { return }
        eng.advance()
        quizEngine = eng
        quizTypedAnswer = ""
        renderer.quizCorrectCountryID = 0
        renderer.quizWrongCountryID = 0
        if eng.isComplete {
            let modeKey = eng.mode.rawValue
            progress.bestScoreByMode[modeKey] = max(progress.bestScoreByMode[modeKey] ?? 0, eng.score)
            progress.bestStreakByMode[modeKey] = max(progress.bestStreakByMode[modeKey] ?? 0, eng.bestStreak)
            saveProgress()
            renderer.selectedCountryID = 0
        } else {
            syncQuizHighlight()
        }
    }

    private func handleQuizGlobeClick(country: Country?, wonder: PlanetaryLandmark?) {
        guard var eng = quizEngine, quizMode == .locateOnGlobe else { return }
        let fb = eng.submitGlobeClick(country: country, wonder: wonder)
        quizEngine = eng
        if case .retry = fb, let c = country {
            renderer.quizWrongCountryID = c.id
        }
        applyQuizFeedbackVisual(fb, target: eng.currentTarget)
    }

    private func applyQuizFeedbackVisual(_ fb: QuizFeedback, target: QuizTarget?) {
        guard let target else { return }
        switch fb {
        case .correct:
            switch target {
            case .country(let c):
                renderer.quizCorrectCountryID = c.id
                renderer.quizWrongCountryID = 0
                if progress.discoveredCountryISOs.insert(c.isoA3).inserted {
                    saveProgress()
                }
                renderer.flyTo(point: target.coordinate)
            case .wonder(let w):
                if progress.visitedLandmarkIDs.insert(w.id).inserted {
                    saveProgress()
                }
                renderer.flyTo(point: target.coordinate, distance: 1.95)
            }
        case .revealed:
            switch target {
            case .country(let c):
                renderer.quizCorrectCountryID = c.id
                renderer.flyTo(point: target.coordinate)
            case .wonder:
                renderer.flyTo(point: target.coordinate, distance: 1.95)
            }
        case .retry:
            break
        }
    }

    private func syncQuizHighlight() {
        guard let eng = quizEngine, let target = eng.currentTarget else { return }
        let shouldRevealOnGlobe: Bool = {
            if eng.mode == .nameHighlighted { return true }
            if eng.mode == .clueDeduction && eng.revealedClueCount >= 5 { return true }
            return false
        }()
        if shouldRevealOnGlobe, case .country(let c) = target {
            renderer.selectedCountryID = c.id
            let dist = max(1.42, min(2.35, 1.38 + Float(c.boundingSpanDeg) * 0.025))
            renderer.flyTo(point: GeoPoint(lat: c.centroidLat, lon: c.centroidLon), distance: dist)
        } else if shouldRevealOnGlobe, case .wonder(let w) = target {
            renderer.flyTo(point: GeoPoint(lat: w.lat, lon: w.lon), distance: 1.95)
        } else {
            renderer.selectedCountryID = 0
        }
    }

    // MARK: - SpaceX Easter Egg

    public func openSpaceX(missionID: String? = nil, rocketID: SpaceXRocketID? = nil, engineID: SpaceXEngineID? = nil, tab: SpaceXPanelTab = .flight2D) {
        stopSolarPlayback()
        lightboxLandmark = nil
        showSearch = false
        if !progress.spaceXUnlocked {
            progress.spaceXUnlocked = true
        }
        overlays.spaceXEasterEgg = true
        spaceXTab = tab
        if let mid = missionID {
            selectSpaceXMission(SpaceXCatalog.mission(id: mid), updateRocket: rocketID == nil)
        }
        if let eid = engineID {
            let eng = SpaceXEngineCatalog.engine(id: eid)
            activeSpaceXEngine = eng
            activeSpaceXRocket = SpaceXCatalog.rocket(id: eng.linkedRocketID)
            activeSpaceXFlightVehicle = SpaceXFlightVehicle.from(rocketID: eng.linkedRocketID)
        }
        if let rid = rocketID {
            let r = SpaceXCatalog.rocket(id: rid)
            activeSpaceXRocket = r
            activeSpaceXFlightVehicle = SpaceXFlightVehicle.from(rocketID: rid)
            if missionID == nil {
                selectSpaceXMission(SpaceXCatalog.mission(id: r.linkedMissionID), updateRocket: false)
            }
        }
        showSpaceX = true
        syncOverlays()
    }

    public func selectSpaceXFlightVehicle(_ vehicle: SpaceXFlightVehicle) {
        activeSpaceXFlightVehicle = vehicle
        activeSpaceXRocket = SpaceXCatalog.rocket(id: vehicle.linkedRocketID)
        selectSpaceXMission(SpaceXCatalog.mission(id: vehicle.linkedMissionID), updateRocket: false)
    }

    func selectSpaceXMission(_ mission: SpaceXMission, updateRocket: Bool = false) {
        if updateRocket {
            activeSpaceXRocket = SpaceXCatalog.rocket(id: mission.linkedRocketID)
            activeSpaceXFlightVehicle = SpaceXFlightVehicle.from(rocketID: mission.linkedRocketID)
        } else if mission.isMarsEDL {
            activeSpaceXFlightVehicle = .starshipMars
        } else if activeSpaceXFlightVehicle == .starshipMars {
            activeSpaceXFlightVehicle = .starship
        }
        renderer.activeSpaceXMission = mission
        overlays.spaceXEasterEgg = true
        renderer.overlays = overlays
        if isSolarSystemView || activeBody.id != mission.bodyID {
            switchBody(SolarSystemCatalog.body(id: mission.bodyID))
        }
        renderer.flyTo(point: mission.isMarsEDL ? mission.boosterLandCoord : mission.launchCoord, distance: mission.isMarsEDL ? 2.8 : 2.35)
    }

    public func cycleSpaceXRocket(delta: Int) {
        let all = SpaceXCatalog.rockets
        guard let idx = all.firstIndex(of: activeSpaceXRocket) else { return }
        let next = all[(idx + delta + all.count) % all.count]
        activeSpaceXRocket = next
        if next.id == .starship || next.id == .falcon9 || next.id == .falconHeavy || next.id == .starshipMars {
            activeSpaceXFlightVehicle = SpaceXFlightVehicle.from(rocketID: next.id)
        }
    }

    public func cycleSpaceXEngine(delta: Int) {
        let all = SpaceXEngineCatalog.engines
        guard let idx = all.firstIndex(of: activeSpaceXEngine) else { return }
        activeSpaceXEngine = all[(idx + delta + all.count) % all.count]
    }

    // MARK: - Live Weather Sync

    func refreshGlobalWeather() {
        weatherTask?.cancel()
        weatherStatus = .loading
        weatherTask = Task { [weak self] in
            guard let self else { return }
            async let precip = self.weatherService.fetchGlobalPrecipitationPNG()
            async let grid = self.weatherService.fetchGlobalWeatherGrid()
            let (precipRes, gridRes) = await (precip, grid)
            guard !Task.isCancelled else { return }
            self.renderer.updateWeatherGrid(gridRes)
            if let precipData = precipRes {
                self.renderer.updateWeatherPrecip(pngData: precipData)
            }
            if precipRes != nil || gridRes.isLive {
                self.weatherStatus = .live(.now)
            } else {
                self.weatherStatus = .offlineFallback
            }
        }
    }

    private func fetchCapitalWeather(for country: Country) {
        capitalWeatherTask?.cancel()
        selectedCapitalWeather = nil
        capitalWeatherTask = Task { [weak self] in
            guard let self else { return }
            let cw = await self.weatherService.fetchCapitalWeather(countryISO: country.isoA3, lat: country.capitalLat, lon: country.capitalLon)
            guard !Task.isCancelled else { return }
            if case .country(let current) = self.selection, current.isoA3 == country.isoA3 {
                self.selectedCapitalWeather = cw
            }
        }
    }

    private func saveProgress() {
        let snapshot = progress
        let store = progressStore
        Self.saveQueue.async {
            store.save(snapshot)
        }
    }
}
