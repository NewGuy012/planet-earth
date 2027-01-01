# Architecture

Planet Earth is a native macOS app (Swift 6, SwiftUI, Metal) with zero third-party Swift dependencies, split into two SwiftPM targets: a platform-light core library (`AtlasCore`) and the macOS app shell (`PlanetEarthApp`).

## Overview

```mermaid
flowchart LR
    subgraph App["PlanetEarthApp (macOS UI & Metal)"]
        Views["SwiftUI Views\nContentView · FloatingHUD\nInspector · Quiz · Measure · SpaceX"]
        VM["AtlasViewModel\n(@MainActor @Observable)"]
        Renderer["GlobeRenderer\n(MTKViewDelegate + GlobeShaders.metal)"]
    end

    subgraph Core["AtlasCore (Library)"]
        Repo["AtlasRepository\n(JSON · Borders · Masks · DEM)"]
        Geo["Geometry & Game\nSphereMath · MapProjections\nBodyHitTest · QuizEngine"]
        Net["WeatherService\nvia SafeURLSession"]
        Store["ProgressStore\n(progress.json)"]
    end

    Res[("Bundled Resources\nTextures · Masks · SHA-256")]
    Ext(("gibs.earthdata.nasa.gov\napi.open-meteo.com"))
    Disk[("App Sandbox\nApplication Support")]

    Views <--> VM
    VM --> Renderer
    VM --> Repo
    VM --> Geo
    VM --> Net
    VM --> Store
    Renderer --> Repo
    Repo --> Res
    Net -. "HTTPS only (fallback offline)" .-> Ext
    Store --> Disk
```

## Module Layout

| Path | Responsibility |
| --- | --- |
| `Sources/AtlasCore/Models/` | Data models and catalogs (`Country`, `PlanetaryBody`, `Celestial`, `SpaceMissions`, `SolarSystemPhenomena`, `WonderAndFlight`, `SpaceXFlightProfile`, `AtlasState`). |
| `Sources/AtlasCore/Data/` | `AtlasRepository` loads bundled textures, JSON catalogs, vector borders/time zones, precomputed microstate/constellation vectors, and zlib-compressed masks/DEM. `ProgressStore` persists progress locally (1 MB cap, `0700` dir, `0600` file). |
| `Sources/AtlasCore/Geometry/` | Spherical geodesics/area, Keplerian/Hohmann orbits (`SphereMath`), 6 map projections (`MapProjections`), and raster/DEM/ray hit-testing (`BodyHitTest`). |
| `Sources/AtlasCore/Game/` | `QuizEngine` state machine and answer validation (multiple choice, fuzzy typing, clue deduction). |
| `Sources/AtlasCore/Services/` | `SafeURLSession` (hardened HTTPS client) and `WeatherService` (precipitation PNG, weather grid, capital weather, elevation refinement with in-memory caching and offline fallback). |
| `Sources/AtlasCore/Resources/` | Textures, country/time-zone masks, elevation DEM, vector borders, celestial catalog, fallback weather PNG, and `manifest.sha256`. |
| `Sources/PlanetEarthApp/PlanetEarthApp.swift` | App entry point, async startup loading, macOS menu commands, and keyboard shortcuts. |
| `Sources/PlanetEarthApp/State/` | `AtlasViewModel` coordinates UI state, body/projection switching, overlays, routes, quizzes, Mars transfer HUD, SpaceX panel state, and background persistence. |
| `Sources/PlanetEarthApp/Rendering/` | `GlobeCanvasView` hosts the `MTKView`; `GlobeRenderer` and `GlobeShaders.metal` draw single bodies (with axial auto-rotate and planetary interior cutaways), the 3D Solar System orrery (with zones/belts, Pluto, Halley's Comet, 3D space missions, and Mars Hohmann transfers), rings, atmosphere, borders, time zones, routes, stars, constellations, and projected pins. `SpaceXFlightSceneBuilder`, `SpaceXFlightFX`, and `SpaceXRocketSceneBuilder` build procedural SceneKit 3D flight animations and the interactive SpaceX fleet. |
| `Sources/PlanetEarthApp/Views/` | Draggable floating SwiftUI toolbars, inspector, search sheet, quiz overlay, measurement overlay, Mars launch-window HUD, liquid-glass chrome, and SpaceX 3D flight profile + rocket studio views (`SpaceXProfileView`, `SpaceXFlight3DView`, `SpaceXFlightBackdropView`, `SpaceXRocket3DView`). |
| `Tests/AtlasCoreTests/` | 6 Swift Testing suites covering hit-testing, projections/orbital math, quiz logic, repository/store, SpaceX flight profiles, and network security validation. |
| `Packaging/` & `scripts/` | `Info.plist`, sandbox entitlements, icon, asset pipeline (`prepare-assets.swift`), and release bundler/signer (`package-app.sh`). |

## Key Flows

- **Startup:** `PlanetEarthApp` loads `AtlasRepository.loadBundled()` off the main thread (`Task.detached`), constructs `GlobeRenderer`, and initializes `AtlasViewModel` with saved state from `ProgressStore` (always resetting `solarTimeOverride` to live solar time on launch and persisting progress updates on a background serial queue).
- **Interaction & Rendering:** Pointer events from `GlobeCanvasView` map to geographic coordinates, Solar System orrery spheres, orbiting moons, planetary interior cutaways, and `BodyHitTest` lookups (4096×2048 country mask, 2048×1024 time-zone mask, 1024×512 DEM, plus precomputed unit vectors for microstates and constellations). `GlobeRenderer` renders each frame with Metal pipelines sharing `GlobeUniforms` / `InteriorUniforms` with `GlobeShaders.metal` and diffs `ProjectedMarker` updates before pushing them to `AtlasViewModel` for clickable SwiftUI pins.
- **Live Data & Fallbacks:** `WeatherService` fetches optional weather/elevation over HTTPS only through `SafeURLSession` (ephemeral session, TLS 1.2+, 2-host allowlist, streaming byte caps, redirect validation, PNG magic/dimension checks). Any failure falls back cleanly to bundled offline assets.
- **Build & Packaging:** `scripts/package-app.sh` builds a release binary, copies SwiftPM resource bundles and `Info.plist`, signs embedded bundles and the outer `.app` with Hardened Runtime + App Sandbox entitlements (`com.apple.security.app-sandbox`, `com.apple.security.network.client`), and optionally wraps a `.dmg` or installs to `/Applications/PlanetEarth.app`.
