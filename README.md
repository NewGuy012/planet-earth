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
  <img src="https://img.shields.io/badge/Version-1.0.1-007AFF?style=flat-square" alt="Version 1.0.1" />
</p>

<p align="center">
  <img src="docs/screenshot.png" width="100%" alt="Planet Earth app screenshot" />
</p>

## Features

- 🌍 **4K Interactive Earth** — Orbit, pan, and zoom a NASA Blue Marble globe with real-time day/night lighting, city lights, atmosphere, and 195 UN countries.
- 🪐 **Solar System Explorer** — View the interactive 3D Solar System orrery (`⌘0`) with Habitable Zone, Frost Line, Asteroid & Kuiper Belts, interactive Cosmic Alignments & Eclipses (Planet Parade, Total Solar Eclipse, and Blood-Moon Lunar Eclipse on Earth or in the orrery), a True 1:1 Size Comparison Lineup, parent-planet sky views across all 15 moons (including Earth from the Moon and Saturn's rings from Titan/Enceladus), a distant 3D Sun in single-body Day/Night view, and a live Mars Hohmann launch window simulator, or explore 25 worlds: the Sun, 8 planets (including Saturn's and Uranus's rings), 14 planetary moons, unlockable Pluto & Charon, plus Halley's Comet — each with signature records and fun facts.
- 🌋 **Planetary Interiors & 3D Missions** — Slice open any planet, moon, or the Sun with interactive 3D cutaway shells (`⌘9`) and inspect orbiting/interstellar spacecraft (`⌘8`) with scientific instrument breakdowns.
- 🌦️ **Live & Scientific Overlays** — Toggle borders, terrain, live weather, time zones, Country Map shading, 68 Earth wonders, landmarks & buildings + 11 planetary sites (each with offline photography, signature records, and fun facts), orbiting moons, constellations with illustrated outlines, and a 24-hour sun scrubber.
- 🗺️ **6 Map Projections** — Smoothly morph between 3D Globe, Mercator, Robinson, Mollweide, Equirectangular, and Azimuthal Equidistant.
- 📏 **Distance & Measurement** — Compare geodesic vs. rhumb-line routes, flight times, and spherical area on any planet, plus Earth elevation profiles.
- 🧠 **Geography Quizzes** — Practice finding countries, naming highlighted regions, or solving progressive clues across world, continent, and wonder filters.
- 🚀 **Hidden Easter Eggs** — Discover Pluto & Charon (`⌥⇧P`), Halley's Comet (`⌥⇧H`), and the SpaceX Theater (`⌥⇧X` or search `"SpaceX"`): 2D mission schematics, live 3D flight profiles, interactive exploded rocket fleet & scale lineup, and 3D Engine Studio with an All-Engines scale lineup and Raptor 1–3 evolution comparison.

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
