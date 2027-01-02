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
| `Sources/AtlasCore/Models/` | Data models and catalogs (`Country`, `PlanetaryBody`, `Celestial`, `ConstellationArtwork`, `SpaceMissions`, `SolarSystemPhenomena`, `WonderAndFlight`, `SpaceXFlightProfile`, `SpaceXEngines`, `AtlasState`). |
| `Sources/AtlasCore/Data/` | `AtlasRepository` loads bundled textures, `countries.json`, celestial/landmark catalogs, `"ZSEG"` zlib-compressed vector borders/time zones, precomputed microstate/constellation vectors, and zlib-compressed masks/DEM in parallel (`loadBundledWithGPUData()` returns one-shot GPU upload arrays that are released after `GlobeRenderer.init`). `ProgressStore` persists progress locally (1 MB cap, `O_NOFOLLOW`, `0700` dir, `0600` `fsync` + atomic rename). |
| `Sources/AtlasCore/Geometry/` | Exact Girard spherical area, geodesics, Keplerian/Hohmann orbits (`SphereMath`), 6 map projections (`MapProjections`), and raster/DEM/ray hit-testing (`BodyHitTest`). |
| `Sources/AtlasCore/Game/` | `QuizEngine` state machine and answer validation (multiple choice, zero-alloc 1-edit fuzzy typing, clue deduction). |
| `Sources/AtlasCore/Services/` | `SafeURLSession` (hardened HTTPS client with exact MIME check and cancelled redirects) and `WeatherService` (in-flight coalesced precipitation PNG, weather grid, capital weather, and elevation refinement with offline fallback). |
| `Sources/AtlasCore/Resources/` | Textures, `countries.json`, country/time-zone masks, elevation DEM, `"ZSEG"` vector borders/time zones, celestial catalog, `landmarks/` photography, `spacex/` 2D schematics, and fallback weather PNG. |
| `Sources/PlanetEarthApp/PlanetEarthApp.swift` | App entry point, async startup loading, macOS menu commands, text scaling, and keyboard shortcuts. |
| `Sources/PlanetEarthApp/State/` | `AtlasViewModel` coordinates UI state (with isolated `solarTimeOverride` and `solarEventPhase`), body/projection switching, overlays, routes, quizzes, Mars transfer HUD, SpaceX panel state, and background persistence (drained on app termination). |
| `Sources/PlanetEarthApp/Rendering/` | `GlobeCanvasView` hosts the `MTKView` (idle/occlusion pausing, adaptive FPS, Apple Silicon `.memoryless` MSAA depth); `GlobeRenderer` and `GlobeShaders.metal` draw single bodies (with axial auto-rotate, Country Map, parent-planet sky views across all 15 moons, distant 3D Sun, Earth eclipses, and interior cutaways), the 3D Solar System orrery (with zones/belts, Pluto, Halley's Comet, 3D missions, and Mars Hohmann transfers), rings, atmosphere, borders, time zones, routes, stars, constellations, and projected pins. `SpaceXFlightSceneBuilder`, `SpaceXFlightFX`, `SpaceXRocketSceneBuilder`, and `SpaceXEngineSceneBuilder` build lazy-textured, flattened procedural SceneKit 3D flight, fleet, and engine scenes. |
| `Sources/PlanetEarthApp/Views/` | Floating SwiftUI chrome (`GlassChrome`), toolbars, inspector, search sheet, async landmark photography (`LandmarkPhotoView`), quiz overlay, measurement overlay, Mars launch-window HUD, and SpaceX Theater views (`SpaceXProfileView`, `SpaceXFlight3DView` display-linked, `SpaceXFlightBackdropView`, `SpaceXRocket3DView`). |
| `Tests/AtlasCoreTests/` | 6 Swift Testing suites (sharing one cached `AtlasRepository` fixture) covering hit-testing, projections/orbital math, quiz logic, repository/store security, SpaceX flight profiles, and network security validation. |
| `Packaging/` & `scripts/` | `Info.plist`, sandbox entitlements, `resources.sha256` asset checksum manifest, icon, asset pipeline (`prepare-assets.swift`), landmark photo fetcher (`fetch-landmark-photos.swift`), and release bundler/signer (`package-app.sh`). |

## Key Flows

- **Startup:** `PlanetEarthApp` loads `AtlasRepository.loadBundledWithGPUData()` off the main thread (`Task.detached`), constructs `GlobeRenderer` (uploading and then releasing the transient star/border/timezone arrays), and initializes `AtlasViewModel` with saved state from `ProgressStore` (always resetting `solarTimeOverride` to live solar time on launch, persisting updates on a background serial queue, and draining pending saves on quit).
- **Interaction & Rendering:** Pointer events from `GlobeCanvasView` map to GPU billboard hit boxes, geographic coordinates, Solar System orrery spheres, orbiting moons, planetary interior cutaways, and `BodyHitTest` lookups (4096×2048 country mask, 2048×1024 time-zone mask, 1024×512 DEM, plus precomputed unit vectors for microstates and constellations). `GlobeRenderer` renders each frame with Metal pipelines sharing `GlobeUniforms` / `InteriorUniforms` / `SurfacePinInstance` with `GlobeShaders.metal`, drawing all surface pins and 3D labels via an instanced GPU billboard pass with a 2×-supersampled sprite atlas.
- **Live Data & Fallbacks:** `WeatherService` fetches optional weather/elevation over HTTPS only through `SafeURLSession` (ephemeral session, TLS 1.2+, 2-host allowlist, streaming byte caps, redirect validation, PNG magic/dimension checks). Any failure falls back cleanly to bundled offline assets.
- **Build & Packaging:** `scripts/package-app.sh` builds the `PlanetEarth` release target, strips local symbols (`strip -x`), copies SwiftPM resource bundles and `Info.plist`, scrubs `.DS_Store` and extended attributes, signs embedded bundles and the outer `.app` with Hardened Runtime + App Sandbox entitlements (`com.apple.security.app-sandbox`, `com.apple.security.network.client`), and optionally wraps a `.dmg` or installs to `/Applications/PlanetEarth.app`. `make verify` validates `Packaging/resources.sha256` (including zero unlisted resource files), tests, code signature, entitlements, and zero leaked local paths in the release binary.
