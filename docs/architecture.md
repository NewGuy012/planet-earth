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
| `Sources/AtlasCore/Models/` | Data models and catalogs (`Country`, `PlanetaryBody`, `Celestial`, `SpaceMissions`, `WonderAndFlight`, `AtlasState`). |
| `Sources/AtlasCore/Data/` | `AtlasRepository` loads bundled textures, JSON catalogs, vector borders/time zones, and zlib-compressed masks/DEM. `ProgressStore` persists progress locally (1 MB cap, `0700` dir). |
| `Sources/AtlasCore/Geometry/` | Spherical geodesics/area (`SphereMath`), 6 map projections (`MapProjections`), and raster/DEM hit-testing (`BodyHitTest`). |
| `Sources/AtlasCore/Game/` | `QuizEngine` state machine and answer validation (multiple choice, fuzzy typing, clue deduction). |
| `Sources/AtlasCore/Services/` | `SafeURLSession` (hardened HTTPS client) and `WeatherService` (precipitation PNG, weather grid, capital weather, elevation refinement with in-memory caching and offline fallback). |
| `Sources/AtlasCore/Resources/` | Textures, country/time-zone masks, elevation DEM, vector borders, celestial catalog, fallback weather PNG, and `manifest.sha256`. |
| `Sources/PlanetEarthApp/PlanetEarthApp.swift` | App entry point, macOS menu commands, and keyboard shortcuts. |
| `Sources/PlanetEarthApp/State/` | `AtlasViewModel` coordinates UI state, body/projection switching, overlays, routes, quizzes, and persistence. |
| `Sources/PlanetEarthApp/Rendering/` | `GlobeCanvasView` hosts the `MTKView`; `GlobeRenderer` and `GlobeShaders.metal` draw single bodies (with gentle axial auto-rotate), the 3D Solar System orrery overview, rings, atmosphere, borders, time zones, routes, stars, constellations, and projected pins. `SpaceXRocketSceneBuilder` builds procedural SceneKit 3D SpaceX vehicles and the scaled fleet lineup. |
| `Sources/PlanetEarthApp/Views/` | Draggable floating SwiftUI toolbars, inspector, search sheet, quiz overlay, measurement overlay, liquid-glass chrome, and SpaceX flight profile + interactive 3D SceneKit viewport (`SpaceXRocket3DView`). |
| `Tests/AtlasCoreTests/` | Swift Testing suites covering hit-testing, projections/math, quiz logic, repository/store, and network security validation. |
| `Packaging/` & `scripts/` | `Info.plist`, sandbox entitlements, icon, asset pipeline (`prepare-assets.swift`), and release bundler/signer (`package-app.sh`). |

## Key Flows

- **Startup:** `PlanetEarthApp` loads `AtlasRepository.loadBundled()`, constructs `GlobeRenderer`, and initializes `AtlasViewModel` with saved state from `ProgressStore` (always resetting `solarTimeOverride` to live solar time on launch).
- **Interaction & Rendering:** Pointer events from `GlobeCanvasView` map to geographic coordinates, Solar System orrery spheres, orbiting moons, and `BodyHitTest` lookups (4096×2048 country mask, 2048×1024 time-zone mask, 1024×512 DEM). `GlobeRenderer` renders each frame with Metal pipelines sharing the `GlobeUniforms` layout with `GlobeShaders.metal` (including single-body axial auto-rotate and full-system orrery mode), and diffs `ProjectedMarker` updates before pushing them to `AtlasViewModel` for clickable SwiftUI pins.
- **Live Data & Fallbacks:** `WeatherService` fetches optional weather/elevation over HTTPS only through `SafeURLSession` (ephemeral session, TLS 1.2+, 2-host allowlist, streaming byte caps, redirect validation, PNG magic/dimension checks). Any failure falls back cleanly to bundled offline assets.
- **Build & Packaging:** `scripts/package-app.sh` builds a release binary, copies SwiftPM resource bundles and `Info.plist`, signs embedded bundles and the outer `.app` with Hardened Runtime + App Sandbox entitlements (`com.apple.security.app-sandbox`, `com.apple.security.network.client`), and optionally wraps a `.dmg` or installs to `/Applications/PlanetEarth.app`.
