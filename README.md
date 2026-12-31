# Planet Earth

A sleek, Apple-native macOS interactive global atlas, quiz game, and solar-system explorer built with **Swift 6**, **SwiftUI (Liquid Glass)**, and **Metal** — zero third-party Swift dependencies.

## Features

- **Flagship 4K Earth Atlas:** Orbit, pan, and zoom a photorealistic 4K NASA Blue Marble globe with real-time solar terminator, twilight scattering, Black Marble city lights, atmospheric Fresnel halo, and **195 UN sovereign countries** (with crisp Natural Earth 1:50m borders and microstate assist pins).
- **Sun, 8 Planets & 14 Major Moons:** Built on a generic, data-driven `PlanetaryBody` engine. Zoom and rotate the **Sun** (animated plasma & corona), **Mercury**, **Venus**, **Earth**, **Mars**, **Jupiter**, **Saturn** (3D translucent rings with Cassini Division & planet shadow), **Uranus**, **Neptune**, and orbiting moons (**Moon, Phobos, Deimos, Io, Europa, Ganymede, Callisto, Titan, Enceladus, Mimas, Rhea, Titania, Miranda, Triton**).
- **Adaptive Overlays:**
  - **Borders**, **Terrain** (Earth relief + bathymetry & Mars MOLA), **Weather** (live HTTPS NASA IMERG precipitation + Open-Meteo cloud/temp field with offline fallback), **Time Zones** (Natural Earth 1:10m political UTC bands + live clocks), **Wonders & Planetary Sites** (7 Ancient + New 7 Modern Wonders, Mars rovers, Apollo/Artemis sites), **Moons**, **NASA Missions** (**JWST** at Sun-Earth L2, **ISS**, **Hubble**, **Chandra**, **Voyager 1 & 2**, **Parker Solar Probe**, **Juno**, **Europa Clipper**, **Cassini**, **MESSENGER**, **LRO**), **Stars & 88 IAU Constellations**, and **Day/Night** (+ 24-hour solar time scrubber).
- **6 Morphable Map Projections:** Smoothly morph between **3D Globe**, **Mercator**, **Robinson**, **Mollweide (Equal-Area)**, **Equirectangular**, and **Azimuthal Equidistant** across every planetary body.
- **Distance, Flight Compare, Area & Elevation:** Plot any two points (or presets like `NYC → Tokyo`) to compare **Great-Circle Geodesic** vs. **Rhumb Line** distance, east/west jet-stream commercial vs. supersonic vs. suborbital flight times, UTC delta, and elevation profile sparkline (offline DEM refined to 90m Copernicus DEM online). Measure spherical polygon area scaled to the active planet's radius.
- **Interactive Quizzes:** **Locate on Globe**, **Name Highlighted Country** (Multiple Choice or fuzzy/alias typing), and **Progressive Clue Deduction** across World, continental, and Wonders filters with local persisted progress.
- **Easter Egg — SpaceX Flight Architecture (`⌥⇧X`):** Trigger via `⌘K` (`"SpaceX"`, `"Starship"`, `"Falcon"`, `"Mars Landing"`), hidden launchpad beacons (`Starbase TX`, `KSC LC-39A`, `Vandenberg`, `Arcadia Planitia Mars`), or `⌥⇧X`. Features animated monochrome white-on-black **Earth Launch & Landing** and **Starship Mars EDL** diagrams plus an interactive **Rocket Fleet** blueprint explorer (`Falcon 1` → `Falcon 9` → `Falcon Heavy` → `Dragon 2` → `Starship` → `Starship Mars`) with exploded stage view, clickable hotspots, and true-to-scale height lineup.

## Security Posture

- **Zero third-party Swift packages**; native Apple frameworks only.
- **macOS App Sandbox** (`com.apple.security.app-sandbox`) + **Hardened Runtime** with outbound HTTPS client only (`com.apple.security.network.client`).
- **Strict App Transport Security** (`NSAllowsArbitraryLoads = false`).
- **Hardened 2-host allowlist** (`gibs.earthdata.nasa.gov`, `api.open-meteo.com`), ephemeral URLSession (no cookies/credentials), TLS 1.2+, off-host redirect blocking, streaming byte-cap enforcement, PNG magic/dimension validation, and strict JSON bounds checking.
- **Local-only atomic `0600` progress storage** inside the app sandbox container; zero telemetry.

## Shortcuts

| Shortcut | Action |
|---|---|
| `⌘K` / `⌘F` | Universal quick search (countries, planets, moons, wonders, NASA missions, constellations) |
| `⌘1`–`⌘7` | Toggle Borders, Terrain, Weather, Time Zones, Wonders/Sites, Constellations, Day/Night |
| `⌘R` | Reset orbit camera |
| `⌥⇧X` | Open SpaceX Flight Architecture & Rocket Fleet |
| `Esc` | Dismiss active overlay or selection |

## Build & Install

```bash
make test      # Run Swift Testing suite (20 tests across 5 suites)
make install   # Build release, sign sandboxed .app + .dmg, install to /Applications/PlanetEarth.app
make verify    # Verify SHA-256 asset manifest, unit tests, signature & entitlements
```

## Credits & Data Sources

- **Earth Imagery & Weather:** NASA GIBS (`BlueMarble_NextGeneration`, `VIIRS_Black_Marble`, `ASTER_GDEM_Color_Shaded_Relief`, `BlueMarble_ShadedRelief_Bathymetry`, `IMERG_Precipitation_Rate`) — Public Domain; [Open-Meteo](https://open-meteo.com) live weather & Copernicus DEM elevation.
- **Mars, Moon & Mercury Imagery:** NASA Solar System Treks WMTS — Public Domain.
- **Sun, Venus & Outer Planet Textures:** [Solar System Scope](https://www.solarsystemscope.com/textures/) — CC BY 4.0.
- **Elevation DEM:** AWS Terrain Tiles (Mapzen Terrarium) — Public Domain.
- **Borders & Time Zones:** Natural Earth 1:50m countries & 1:10m time zones — Public Domain.
- **Country Metadata:** `mledoze/countries` — ODbL / MIT.
- **Stars & Constellations:** `d3-celestial` — BSD 3-Clause.
