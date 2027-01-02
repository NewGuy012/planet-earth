import Foundation
import Testing
@testable import AtlasCore

@Suite("AtlasRepository, Catalogs & ProgressStore")
struct RepositoryAndStoreTests {

    @Test("Bundled dataset contains 195 countries, 88 constellations, Wonders, Solar System, Missions & SpaceX fleet")
    func datasetIntegrity() throws {
        let (repo, gpuData) = try AtlasRepository.loadBundledWithGPUData()
        #expect(repo.countries.count == 195)
        #expect(repo.constellations.count == 88)
        let artworkXYZ = repo.buildConstellationArtworkXYZ()
        #expect(artworkXYZ.count == 30)
        for (_, pts) in artworkXYZ {
            #expect(!pts.isEmpty && pts.count.isMultiple(of: 2))
            #expect(pts.allSatisfy { $0.x.isFinite && $0.y.isFinite && $0.z.isFinite })
        }
        #expect(gpuData.stars.count >= 2_000)
        #expect(gpuData.borderSegments.count >= 40_000 * 4)
        #expect(gpuData.timezoneSegments.count >= 20_000 * 4)

        // All countries have unique IDs 1...195 and non-empty clues
        let ids = Set(repo.countries.map(\.id))
        #expect(ids.count == 195)
        #expect(repo.countries.allSatisfy { $0.id >= 1 && !$0.clues.isEmpty && $0.centroidLat.isFinite && $0.centroidLon.isFinite })

        // Wonders (7 Ancient + 7 Modern + 24 Natural + 18 Major Landmarks + 12 Iconic Buildings + 11 Planetary, unique IDs)
        let ancient = LandmarkCatalog.earthWonders.filter { $0.era == .ancient }
        let modern = LandmarkCatalog.earthWonders.filter { $0.era == .modern }
        let natural = LandmarkCatalog.earthWonders.filter { $0.era == .natural }
        let majorLandmarks = LandmarkCatalog.earthWonders.filter { $0.era == .landmark }
        let buildings = LandmarkCatalog.earthWonders.filter { $0.era == .building }
        #expect(ancient.count == 7)
        #expect(modern.count == 7)
        #expect(natural.count == 24)
        #expect(majorLandmarks.count == 18)
        #expect(buildings.count == 12)
        #expect(LandmarkCatalog.earthWonders.count == 68)
        #expect(LandmarkCatalog.allLandmarks.count == 79)
        #expect(Set(LandmarkCatalog.allLandmarks.map(\.id)).count == LandmarkCatalog.allLandmarks.count)
        for lm in LandmarkCatalog.allLandmarks {
            let imgURL = try #require(repo.landmarkImageURL(id: lm.id), "Missing photo for \(lm.id)")
            let size = try imgURL.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            #expect(size > 1_024, "Photo too small for \(lm.id)")
            let fh = try FileHandle(forReadingFrom: imgURL)
            defer { try? fh.close() }
            let header = try fh.read(upToCount: 3) ?? Data()
            #expect(header == Data([0xFF, 0xD8, 0xFF]), "Invalid JPEG header for \(lm.id)")
            #expect(!lm.imageCredit.isEmpty && !lm.imageLicense.isEmpty)
            let srcURL = try #require(URL(string: lm.imageSourceURL))
            #expect(srcURL.scheme == "https")
            #expect(!lm.signatureRecord.isEmpty, "Missing signatureRecord for \(lm.id)")
            #expect((3...4).contains(lm.funFacts.count), "Expected 3-4 funFacts for \(lm.id)")
            #expect(lm.funFacts.allSatisfy { !$0.isEmpty }, "Empty funFact for \(lm.id)")
            #expect(Set(lm.funFacts).count == lm.funFacts.count, "Duplicate funFacts for \(lm.id)")
        }

        // Solar System (Sun + 8 planets + Pluto dwarf planet + 15 moons incl. Charon)
        #expect(SolarSystemCatalog.primaryBodies.count == 9)
        #expect(SolarSystemCatalog.dwarfPlanets.map(\.id) == ["pluto"])
        #expect(SolarSystemCatalog.allBodies.filter { $0.kind == .moon }.count == 15)
        #expect(SolarSystemCatalog.moons(of: "pluto").map(\.id) == ["charon"])
        #expect(SolarSystemCatalog.pluto.reclassificationNote != nil)
        #expect(LandmarkCatalog.landmarks(for: "pluto").contains { $0.id == "tombaugh-regio" })
        #expect(SolarSystemCatalog.allBodies.allSatisfy {
            !$0.surfaceExperience.survivalTime.isEmpty &&
            !$0.surfaceExperience.feelTag.isEmpty &&
            !$0.surfaceExperience.summary.isEmpty &&
            !$0.signatureRecord.isEmpty &&
            (3...4).contains($0.funFacts.count) &&
            $0.funFacts.allSatisfy { !$0.isEmpty } &&
            Set($0.funFacts).count == $0.funFacts.count
        })

        // Every one of the 25 bodies must expose contiguous interior shells from 0.0 to 1.0
        #expect(SolarSystemCatalog.allBodies.count == 25)
        for body in SolarSystemCatalog.allBodies {
            let layers = body.interiorLayers
            #expect(layers.count >= 3, "\(body.id) must have >= 3 interior layers")
            #expect(abs(layers.first!.innerRadiusFraction - 0.0) < 1e-4, "\(body.id) inner layer must start at 0")
            #expect(abs(layers.last!.outerRadiusFraction - 1.0) < 1e-4, "\(body.id) outer layer must end at 1")
            for i in 1..<layers.count {
                #expect(abs(layers[i].innerRadiusFraction - layers[i - 1].outerRadiusFraction) < 1e-4, "\(body.id) layers must be contiguous")
            }
        }

        // Missions require instruments and gate unlock-only probes cleanly
        #expect(SpaceMissionCatalog.allMissions.allSatisfy {
            !$0.instruments.isEmpty && !$0.lightTimeLabel.isEmpty
        })
        let hiddenVisible = Set(SpaceMissionCatalog.visibleMissions(plutoUnlocked: false, halleyUnlocked: false).map(\.id))
        #expect(!hiddenVisible.contains("new-horizons") && !hiddenVisible.contains("giotto"))
        let fullVisible = Set(SpaceMissionCatalog.visibleMissions(plutoUnlocked: true, halleyUnlocked: true).map(\.id))
        #expect(fullVisible.contains("new-horizons") && fullVisible.contains("giotto"))

        // SpaceX rockets & collapsed flight profiles (Earth launch + Mars EDL)
        #expect(SpaceXCatalog.rockets.count == 6)
        #expect(SpaceXCatalog.missions.count == 2)
        #expect(SpaceXCatalog.missions.contains { !$0.isMarsEDL })
        #expect(SpaceXCatalog.missions.contains { $0.isMarsEDL })
        #expect(SpaceXCatalog.rocket(id: .starship).hotspots.count == 9)
        #expect(SpaceXCatalog.rockets.allSatisfy { r in
            let ids = Set(r.hotspots.map(\.id))
            return ids.count == r.hotspots.count && r.hotspots.allSatisfy { !$0.inFlight.isEmpty && !$0.metrics.isEmpty }
        })
        // Audited SpaceX rocket & engine structural invariants
        #expect(SpaceXEngineCatalog.engines.count == 8)
        #expect(SpaceXEngineCatalog.engines.allSatisfy { $0.hotspots.count >= 3 && $0.heightMeters > 0 })
        #expect(SpaceXEngineCatalog.engine(id: .raptor3).evolution.count == 3)

        // Bundled countries.json metadata: microstate TZs & real capital coordinates distinct from country centroids
        let byISO = Dictionary(uniqueKeysWithValues: repo.countries.map { ($0.isoA3, $0) })
        #expect(byISO["MCO"]?.timezoneIdentifier == "Europe/Monaco")
        #expect(byISO["AND"]?.timezoneIdentifier == "Europe/Andorra")
        for iso in ["USA", "AUS", "BRA", "CAN"] {
            let c = try #require(byISO[iso])
            let d = hypot(c.capitalLat - c.centroidLat, c.capitalLon - c.centroidLon)
            #expect(d > 5.0, "\(iso) capital (\(c.capital)) should not duplicate country centroid")
        }
    }

    @Test("ProgressStore performs atomic 0600 save/reload, rejects >1 MB/non-regular/symlinks, and replaces symlink safely")
    func progressStorePersistenceAndRecovery() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("pe-store-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let fileURL = dir.appendingPathComponent("progress.json")
        let store = ProgressStore(fileURL: fileURL)

        var progress = AtlasProgress()
        progress.discoveredCountryISOs = ["USA", "JPN", "FRA"]
        progress.plutoUnlocked = true
        progress.halleyUnlocked = true
        progress.overlays.autoRotate = true
        progress.overlays.solarZones = true
        progress.overlays.solarTimeOverride = Date(timeIntervalSince1970: 1_700_000_000)
        store.save(progress)

        let rawSaved = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: fileURL)) as? [String: Any])
        let savedOverlays = try #require(rawSaved["overlays"] as? [String: Any])
        #expect(savedOverlays["solarTimeOverride"] == nil)

        let reloaded = store.load()
        #expect(reloaded.discoveredCountryISOs == progress.discoveredCountryISOs)
        #expect(reloaded.plutoUnlocked && reloaded.halleyUnlocked)
        #expect(reloaded.overlays.autoRotate && reloaded.overlays.solarZones)
        #expect(reloaded.overlays.solarTimeOverride == nil)

        let dirAttrs = try FileManager.default.attributesOfItem(atPath: dir.path)
        let dirPerms = (dirAttrs[.posixPermissions] as? NSNumber)?.intValue
        #expect(dirPerms == 0o700)
        let attrs = try FileManager.default.attributesOfItem(atPath: fileURL.path)
        let perms = (attrs[.posixPermissions] as? NSNumber)?.intValue
        #expect(perms == 0o600)

        // Legacy progress.json without newer overlay/unlock keys must decode cleanly with safe defaults
        var legacy = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: fileURL)) as? [String: Any])
        legacy.removeValue(forKey: "plutoUnlocked")
        legacy.removeValue(forKey: "halleyUnlocked")
        var legacyOverlays = try #require(legacy["overlays"] as? [String: Any])
        legacyOverlays.removeValue(forKey: "autoRotate")
        legacyOverlays.removeValue(forKey: "missions")
        legacyOverlays.removeValue(forKey: "interiorCutaway")
        legacyOverlays.removeValue(forKey: "solarZones")
        legacyOverlays.removeValue(forKey: "marsLaunchWindow")
        legacy["overlays"] = legacyOverlays
        try JSONSerialization.data(withJSONObject: legacy).write(to: fileURL)
        let migrated = store.load()
        #expect(migrated.discoveredCountryISOs == progress.discoveredCountryISOs)
        #expect(!migrated.overlays.autoRotate && !migrated.overlays.missions)
        #expect(!migrated.overlays.interiorCutaway && !migrated.overlays.solarZones && !migrated.overlays.marsLaunchWindow)
        #expect(!migrated.plutoUnlocked && !migrated.halleyUnlocked)

        // Corrupt file must recover safely
        try Data("not valid json {{{".utf8).write(to: fileURL)
        let recovered = store.load()
        #expect(recovered.discoveredCountryISOs.isEmpty)
        #expect(!recovered.plutoUnlocked && !recovered.halleyUnlocked)

        // Oversized progress files (>1 MB) must be rejected without clobbering disk data
        let oversizedData = Data(repeating: 0x20, count: 1_100_000)
        try oversizedData.write(to: fileURL)
        let oversized = store.load()
        #expect(oversized.discoveredCountryISOs.isEmpty)
        #expect(try Data(contentsOf: fileURL).count == oversizedData.count)

        // Symlinked progress files must be rejected on load, and save() must atomically replace symlink without mutating target
        let targetURL = dir.appendingPathComponent("real.json")
        let sentinel = Data(#"{"sentinel":true}"#.utf8)
        try sentinel.write(to: targetURL)
        try FileManager.default.removeItem(at: fileURL)
        try FileManager.default.createSymbolicLink(at: fileURL, withDestinationURL: targetURL)
        #expect(store.load().discoveredCountryISOs.isEmpty)

        var fresh = AtlasProgress()
        fresh.discoveredCountryISOs = ["DEU"]
        store.save(fresh)
        #expect(try Data(contentsOf: targetURL) == sentinel)
        #expect(store.load().discoveredCountryISOs == ["DEU"])

        // Oversized save (>1 MB) must be rejected without clobbering existing valid progress
        var huge = AtlasProgress()
        huge.discoveredCountryISOs = Set((0..<90_000).map { "ISO-\($0)-PADDING" })
        store.save(huge)
        #expect(store.load().discoveredCountryISOs == ["DEU"])

        // Non-regular target (directory) must be rejected cleanly on load
        let dirStore = ProgressStore(fileURL: dir)
        #expect(dirStore.load().discoveredCountryISOs.isEmpty)
    }

    @Test("Rejects empty/oversized zlib, bad/oversized ZSEG, duplicate country IDs, and path traversal; roundtrips valid ZSEG")
    func repositoryInputValidation() throws {
        #expect(throws: (any Error).self) {
            _ = try AtlasRepository.zlibDecompress(Data(), expectedBytes: 16)
        }
        // Oversized compressed payload (32 zeros vs 16 expected bytes) must fail instead of truncating
        let bombSrc = Data(repeating: 0x00, count: 32)
        let compressed32 = try (bombSrc as NSData).compressed(using: .zlib) as Data
        #expect(throws: (any Error).self) {
            _ = try AtlasRepository.zlibDecompress(compressed32, expectedBytes: 16)
        }

        // Invalid ZSEG headers (misaligned & exceeding 500_000 segment cap), raw cap, and valid ZSEG roundtrip
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("pe-seg-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }
        let badZseg = tmpDir.appendingPathComponent("bad_zseg.bin")
        var zsegHeader = Data([0x5A, 0x53, 0x45, 0x47])
        var badLen = UInt32(10).littleEndian // (10 - 4) % 16 != 0
        zsegHeader.append(contentsOf: withUnsafeBytes(of: &badLen) { Array($0) })
        try zsegHeader.write(to: badZseg)
        #expect(throws: (any Error).self) { _ = try AtlasRepository.loadSegments(from: badZseg) }

        let oversizedZseg = tmpDir.appendingPathComponent("oversized_zseg.bin")
        var hugeZseg = Data([0x5A, 0x53, 0x45, 0x47])
        var hugeLen = UInt32(4 + 500_001 * 16).littleEndian
        hugeZseg.append(contentsOf: withUnsafeBytes(of: &hugeLen) { Array($0) })
        hugeZseg.append(compressed32)
        try hugeZseg.write(to: oversizedZseg)
        #expect(throws: (any Error).self) { _ = try AtlasRepository.loadSegments(from: oversizedZseg) }

        // Valid ZSEG roundtrip decodes exact Float segments
        let validZseg = tmpDir.appendingPathComponent("valid_zseg.bin")
        let segFloats: [Float] = [10.5, -20.25, 30.75, 40.0, -5.0, 12.5, 60.0, -179.5]
        var rawSegPayload = Data()
        var segCountLE = UInt32(2).littleEndian
        rawSegPayload.append(contentsOf: withUnsafeBytes(of: &segCountLE) { Array($0) })
        for f in segFloats {
            var bits = f.bitPattern.littleEndian
            rawSegPayload.append(contentsOf: withUnsafeBytes(of: &bits) { Array($0) })
        }
        let compressedSeg = try (rawSegPayload as NSData).compressed(using: .zlib) as Data
        var zsegFile = Data([0x5A, 0x53, 0x45, 0x47])
        var expectedLE = UInt32(rawSegPayload.count).littleEndian
        zsegFile.append(contentsOf: withUnsafeBytes(of: &expectedLE) { Array($0) })
        zsegFile.append(compressedSeg)
        try zsegFile.write(to: validZseg)
        #expect(try AtlasRepository.loadSegments(from: validZseg) == segFloats)

        let badCap = tmpDir.appendingPathComponent("bad_cap.bin")
        var capCount = UInt32(500_001).littleEndian
        try Data(bytes: &capCount, count: 4).write(to: badCap)
        #expect(throws: (any Error).self) { _ = try AtlasRepository.loadSegments(from: badCap) }

        // Duplicate country IDs in countries.json must throw cleanly instead of trapping
        let repo = try TestFixtures.repository()
        let dupDir = tmpDir.appendingPathComponent("dup-res")
        try FileManager.default.createDirectory(at: dupDir, withIntermediateDirectories: true)
        for name in ["celestial.json", "borders.bin", "timezones.bin", "country_mask.bin", "timezone_mask.bin", "elevation.bin"] {
            try FileManager.default.createSymbolicLink(
                at: dupDir.appendingPathComponent(name),
                withDestinationURL: repo.resourceURL.appendingPathComponent(name)
            )
        }
        let firstCountry = try #require(repo.countries.first)
        try JSONEncoder().encode([firstCountry, firstCountry]).write(to: dupDir.appendingPathComponent("countries.json"))
        #expect(throws: (any Error).self) { _ = try AtlasRepository.loadWithGPUData(from: dupDir) }

        #expect(repo.textureURL(named: "earth_day", ext: "../manifest") == nil)
        #expect(repo.textureURL(named: "../earth_day", ext: "jpg") == nil)
        #expect(repo.textureURL(named: "earth_day", ext: "") == nil)
        #expect(repo.textureURL(named: "earth_day", ext: "jpg") != nil)
        #expect(repo.landmarkImageURL(id: "../earth_day") == nil)
        #expect(repo.landmarkImageURL(id: "") == nil)
        #expect(repo.landmarkImageURL(id: "mount-everest") != nil)
        for vehicle in SpaceXFlightVehicle.allCases {
            #expect(repo.spaceXFlightImageURL(vehicle: vehicle) != nil)
        }
    }

    @Test("Formats Vatican area, nearestCountryByArea, HHMM/UTC edge cases, and open-stroke ConstellationArtwork tangents")
    func formattingAreaAndArtworkEdgeCases() throws {
        let repo = try TestFixtures.repository()
        let vat = try #require(repo.countries.first { $0.isoA3 == "VAT" })
        #expect(vat.formattedArea == "0.44 km²")

        // nearestCountryByArea accepts microstates down to 0.01 km² and rejects <= 0 / NaN
        let nearVat = try #require(repo.nearestCountryByArea(0.44))
        #expect(nearVat.country.isoA3 == "VAT" && abs(nearVat.ratio - 1.0) < 0.05)
        #expect(repo.nearestCountryByArea(.nan) == nil)
        #expect(repo.nearestCountryByArea(0) == nil)
        #expect(repo.nearestCountryByArea(-10) == nil)
        #expect(repo.nearestCountryByArea(0.001) == nil)

        let nanCountry = Country(
            id: 255, isoA3: "TST", name: "Test", officialName: "Test", acceptedAliases: [],
            capital: "X", capitalLat: 0, capitalLon: 0, centroidLat: 0, centroidLon: .nan,
            region: "X", subregion: "X", population: 0, areaKm2: .nan,
            languages: [], currency: "X", timezoneIdentifier: "Invalid/Zone", flagEmoji: "🏳️",
            summary: "", clues: [], isMicrostate: true, boundingSpanDeg: 0.1
        )
        #expect(nanCountry.formattedArea == "0 km²")
        #expect(nanCountry.currentLocalTimeString(referenceDate: Date(timeIntervalSince1970: 0)) == "00:00")
        #expect(AtlasRepository.formattedUTCOffset(hours: 5.995) == "UTC+6")
        #expect(AtlasRepository.formattedUTCOffset(hours: -0.001) == "UTC+0")
        #expect(AtlasRepository.formattedUTCOffset(hours: .nan) == "UTC+0")
        #expect(AtlasRepository.formatHHMM(referenceDate: Date(timeIntervalSince1970: 0), offsetSeconds: -3600) == "23:00")
        #expect(AtlasRepository.formatHHMM(referenceDate: Date(timeIntervalSince1970: 82_800), offsetSeconds: 7200) == "01:00")
        #expect(AtlasRepository.formatHHMM(referenceDate: Date(timeIntervalSince1970: .nan), offsetSeconds: 0) == "00:00")

        // Open-stroke centripetal tangent must use segCount (not n) and stay monotonic/bounded on asymmetric strokes
        let openStroke = ConstellationArtwork.Stroke([(0, 0), (0.02, 0.0), (1.0, 0.0), (1.0, 1.0)], closed: false, smooth: true)
        let sampled = ConstellationArtwork.sampledPoints(for: openStroke, subdivisions: 6)
        #expect(sampled.count == 19)
        #expect(sampled.first == ConstellationArtwork.Point2(0, 0))
        #expect(sampled.last == ConstellationArtwork.Point2(1, 1))
        #expect(sampled.allSatisfy { $0.x.isFinite && $0.y.isFinite && $0.x >= -0.05 && $0.x <= 1.2 && $0.y >= -0.25 && $0.y <= 1.05 })
        let gemStrokes = try #require(ConstellationArtwork.sampledStrokes(for: "Gem"))
        #expect(!gemStrokes.isEmpty && gemStrokes.allSatisfy { $0.points.allSatisfy { $0.x.isFinite && $0.y.isFinite } })
    }
}
