<p align="center">
  <img src="docs/logo.png" width="128" height="128" alt="Planet Earth logo" />
</p>

<h1 align="center">Planet Earth</h1>

<p align="center">
  An interactive macOS globe, solar-system explorer, and geography quiz built natively with <strong>Swift 6</strong>, <strong>SwiftUI</strong>, and <strong>Metal</strong>.
</p>

<p align="center">
  <a href="https://github.com/NewGuy012/planet-earth/releases/latest">
    <img src="https://img.shields.io/badge/Download_for_macOS-Latest_DMG-0A84FF?style=for-the-badge&logo=apple&logoColor=white" alt="Download for macOS" />
  </a>
</p>

<p align="center">
  <sub>Apple Silicon (<code>arm64</code>) · macOS 15+ · No Xcode required</sub>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-15%2B-000000?style=flat-square&logo=apple&logoColor=white" alt="macOS 15+" />
  <img src="https://img.shields.io/badge/Swift-6-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 6" />
  <img src="https://img.shields.io/badge/UI-SwiftUI-0A84FF?style=flat-square&logo=swift&logoColor=white" alt="SwiftUI" />
  <img src="https://img.shields.io/badge/Graphics-Metal-555555?style=flat-square&logo=apple&logoColor=white" alt="Metal" />
  <img src="https://img.shields.io/badge/Dependencies-0-34C759?style=flat-square" alt="Zero Dependencies" />
  <img src="https://img.shields.io/badge/Security-App_Sandbox-5856D6?style=flat-square" alt="App Sandbox" />
  <img src="https://img.shields.io/badge/Version-1.0.2-007AFF?style=flat-square" alt="Version 1.0.2" />
</p>

<p align="center">
  <img src="docs/screenshot.png" width="100%" alt="Planet Earth app screenshot" />
</p>

## Features

- 🌍 **Interactive Earth & Maps** — Explore a 4K NASA globe with 195 countries, live day/night lighting, and 6 morphing projections (3D Globe, Mercator, Robinson, Mollweide, Equirectangular, Azimuthal).
- 🪐 **Solar System & Eclipses** — Browse 25 worlds in a 3D orrery (`⌘0`) with belts, Mars transfer windows, a 1:1 size lineup, moon sky views, and interactive Solar/Lunar eclipses.
- 🌋 **Interiors & Missions** — Slice open planets and moons with 3D cutaways (`⌘9`) and inspect orbiting spacecraft (`⌘8`) with instrument breakdowns.
- 🌦️ **Overlays & Landmarks** — Toggle borders, terrain, live weather, time zones, Country Map shading, constellations, and 79 offline-photo landmarks with records and fun facts.
- 📏 **Measure & Quiz** — Compare geodesic vs. rhumb-line routes, areas, and elevation profiles, or play locate, highlight, and clue-based geography quizzes.
- 🚀 **Hidden Easter Eggs** — Unlock Pluto (`⌥⇧P`), Halley's Comet (`⌥⇧H`), and the **SpaceX Theater** (`⌥⇧X` or search `"SpaceX"`): exploded 3D **Fleet** and **Engine** studios with scale lineups, Raptor 1–3 comparison, and first-principles engineering notes, plus live 3D **Flight** profiles.

## Quick Start

### Download (Recommended)

Grab `PlanetEarth.dmg` from the [latest GitHub Release](https://github.com/NewGuy012/planet-earth/releases/latest) (**Apple Silicon `arm64`**, macOS 15+) and drag **Planet Earth** into `/Applications`.

> Release builds are currently ad-hoc signed (not notarized). If macOS warns on first launch, run `xattr -dr com.apple.quarantine /Applications/PlanetEarth.app` or approve it in **System Settings → Privacy & Security → Open Anyway**.

### Build from Source

Requires macOS 15+ and Swift 6 (Xcode).

```bash
make install   # Build, sign, and atomically install /Applications/PlanetEarth.app
make dmg       # Build, sign, and package build/PlanetEarth.dmg
make test      # Run the unit test suite
make verify    # Verify asset checksums, tests, signature, and entitlements
```

## Shortcuts

| Shortcut | Action |
| --- | --- |
| `⌘K` / `⌘F` | Quick search (countries, planets, moons, wonders, missions, constellations; navigate with `↑` `↓` + `Return`) |
| `⌘0` | Solar System Overview |
| `⌘1`–`⌘9` | Toggle Borders, Terrain, Weather, Time Zones, Wonders/Sites, Constellations, Day/Night, Space Missions, Planetary Interior |
| `⌘R` | Reset camera |
| `⌘+` / `⌘=` / `⌘-` / `⌥⌘0` | Larger text, smaller text, actual text size (80%–140%) |
| `⌥⇧P` | Deep Space Signal · Pluto & Charon |
| `⌥⇧H` | Periodic Visitor · Halley's Comet (`1P/Halley`) |
| `⌥⇧X` | Open SpaceX Flight Architecture, Rocket Fleet & Engine Studio |
| `Space` / `←` `→` | Play/pause 3D flight or step parts, rockets, engines, or compare tabs (SpaceX) and photos (Lightbox) |
| `Esc` | Dismiss active overlay, isolation, focus, or selection |

## Privacy & Security

- **Apple-native only** — Zero third-party Swift packages.
- **Sandboxed & hardened** — macOS App Sandbox, Hardened Runtime, and strict HTTPS (`NSAllowsArbitraryLoads = false`).
- **Minimal network access** — Outbound requests limited to `gibs.earthdata.nasa.gov` and `api.open-meteo.com`, with strict size and format validation and no cookies or credentials.
- **Local-only data** — Progress stays inside the app sandbox; zero telemetry.

## Credits

- **Earth Imagery & Weather:** NASA GIBS (Public Domain), [Open-Meteo](https://open-meteo.com)
- **Moon, Mars & Mercury:** NASA Solar System Treks (Public Domain)
- **Sun, Venus & Outer Planets:** [Solar System Scope](https://www.solarsystemscope.com/textures/) (CC BY 4.0)
- **Elevation Data:** AWS Terrain Tiles / Mapzen Terrarium (Public Domain)
- **Borders & Time Zones:** Natural Earth (Public Domain)
- **Country Metadata:** `mledoze/countries` (ODbL / MIT)
- **Landmark & Planetary Photography:** [Wikimedia Commons](https://commons.wikimedia.org/) (Public Domain / CC0 / CC BY / CC BY-SA / FAL; individual credits shown on each card) & NASA Planetary Imagery (Public Domain)
- **Stars & Constellations:** `d3-celestial` (BSD 3-Clause)
