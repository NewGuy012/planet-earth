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

    Res[("Bundled Resources\nTextures · Masks · DEM")]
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
| `Sources/AtlasCore/Models/` | Domain models and catalogs: countries, planets, stars/constellations, space missions, landmarks, and SpaceX rockets, engines, and flight profiles. |
| `Sources/AtlasCore/Data/` | `AtlasRepository` loads bundled datasets, compressed masks, DEM, and vector borders/time zones in parallel. `ProgressStore` saves user progress atomically inside the sandbox. |
| `Sources/AtlasCore/Geometry/` | Spherical area, geodesics, Keplerian/Hohmann orbits (`SphereMath`), 6 map projections (`MapProjections`), and mask/DEM/ray hit-testing (`BodyHitTest`). |
| `Sources/AtlasCore/Game/` | `QuizEngine` state machine and answer matching (multiple choice, fuzzy typing, clue deduction). |
| `Sources/AtlasCore/Services/` | `SafeURLSession` (hardened HTTPS client) and `WeatherService` (coalesced weather/elevation fetches with offline fallback). |
| `Sources/AtlasCore/Resources/` | Planetary textures, `countries.json`, masks, elevation DEM, vector borders/time zones, celestial catalog, `landmarks/` photos, and fallback weather PNG. |
| `Sources/PlanetEarthApp/` | Entry point (`PlanetEarthApp.swift`), `@Observable` state (`AtlasViewModel`), Metal globe renderer (`GlobeCanvasView`, `GlobeRenderer`, `GlobeShaders.metal`), SceneKit SpaceX studios/flights (`SpaceX*SceneBuilder`, `SpaceXFlightFX`), and SwiftUI views. |
| `Tests/AtlasCoreTests/` | 6 Swift Testing suites covering hit-testing, projections/orbits, quizzes, repository/store security, SpaceX flights & catalogs, and networking guards. |
| `Packaging/` & `scripts/` | App metadata, entitlements, `resources.sha256` checksum manifest, asset/photo pipelines, and release bundler/signer (`package-app.sh`). |

## Key Flows

- **Startup:** `PlanetEarthApp` loads bundled data off the main thread, uploads one-shot GPU buffers in `GlobeRenderer` (then releases transient CPU copies), and restores sandboxed progress in `AtlasViewModel` (always starting on live solar time and flushing pending saves on quit).
- **Rendering & Input:** `GlobeCanvasView` hosts the adaptive-FPS Metal view (`.memoryless` MSAA depth, idle/occlusion pause). `GlobeRenderer` renders globes, cutaways, eclipses, moon sky views, the 3D orrery, and instanced 2×-supersampled billboard labels; pointer events hit-test billboards, masks, DEM, and 3D bodies directly.
- **SpaceX Theater:** `SpaceXProfileView` runs three tabs — **Fleet**, **Engine**, and **Flight** — backed by flattened, display-linked SceneKit viewports (`SpaceXRocket3DView`, `SpaceXFlight3DView`) with axis-anchored callouts, engineering notes, and continuous dual-catch / Mars EDL choreography.
- **Live Data:** `WeatherService` makes HTTPS-only requests through `SafeURLSession` (ephemeral session, TLS 1.2+, 2-host allowlist, no redirects, strict byte/MIME/PNG checks) and falls back cleanly to offline assets on any failure.
- **Packaging:** `scripts/package-app.sh` builds the release binary, strips local symbols, scrubs extended attributes, signs with Hardened Runtime + App Sandbox, and packages a `.dmg` or installs to `/Applications`. `make verify` checks `Packaging/resources.sha256` (no missing or unlisted files), tests, code signature, entitlements, and zero leaked `/Users/` paths.
