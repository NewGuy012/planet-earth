import Foundation
import Testing
@testable import AtlasCore

@Suite("AtlasRepository, Catalogs & ProgressStore")
struct RepositoryAndStoreTests {

    @Test("Bundled dataset contains 195 countries, 88 constellations, Wonders, Solar System, Missions & SpaceX fleet")
    func datasetIntegrity() throws {
        let repo = try TestFixtures.repository()
        #expect(repo.countries.count == 195)
        #expect(repo.constellations.count == 88)
        #expect(repo.constellationArtworkXYZ.count == 30)
        for (_, pts) in repo.constellationArtworkXYZ {
            #expect(!pts.isEmpty && pts.count.isMultiple(of: 2))
            #expect(pts.allSatisfy { $0.x.isFinite && $0.y.isFinite && $0.z.isFinite })
        }
        #expect(repo.stars.count >= 2_000)
        #expect(repo.borderSegments.count >= 40_000 * 4)
        #expect(repo.timezoneSegments.count >= 20_000 * 4)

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
            let data = try Data(contentsOf: imgURL)
            #expect(data.count > 1_024, "Photo too small for \(lm.id)")
            #expect(data.starts(with: [0xFF, 0xD8, 0xFF]), "Invalid JPEG header for \(lm.id)")
            #expect(!lm.imageCredit.isEmpty && !lm.imageLicense.isEmpty)
            let srcURL = try #require(URL(string: lm.imageSourceURL))
            #expect(srcURL.scheme == "https")
            #expect(!lm.signatureRecord.isEmpty, "Missing signatureRecord for \(lm.id)")
            #expect((3...4).contains(lm.funFacts.count), "Expected 3-4 funFacts for \(lm.id)")
            #expect(lm.funFacts.allSatisfy { !$0.isEmpty }, "Empty funFact for \(lm.id)")
            #expect(Set(lm.funFacts).count == lm.funFacts.count, "Duplicate funFacts for \(lm.id)")
            #expect(lm.highlightFact == lm.funFacts.first, "highlightFact mismatch for \(lm.id)")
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
        #expect(SpaceXCatalog.rocket(id: .falconHeavy).widthLabel == "WIDTH")
        #expect(SpaceXCatalog.rocket(id: .falcon9).widthLabel == "DIAMETER")
        #expect(SpaceXEngineCatalog.engines.count == 8)
        #expect(SpaceXEngineCatalog.engines.allSatisfy { $0.hotspots.count >= 3 && $0.heightMeters > 0 && $0.nozzleDiameterMeters > 0 })
        #expect(SpaceXEngineCatalog.engine(id: .raptor3).evolution.count == 3)
    }

    @Test("ProgressStore performs atomic 0600 save/reload and recovers from corrupt JSON")
    func progressStorePersistenceAndRecovery() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("pe-store-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let fileURL = dir.appendingPathComponent("progress.json")
        let store = ProgressStore(fileURL: fileURL)

        var progress = AtlasProgress()
        #expect(!progress.overlays.autoRotate)
        #expect(!progress.overlays.missions)
        #expect(!progress.overlays.interiorCutaway)
        #expect(!progress.plutoUnlocked && !progress.halleyUnlocked)
        progress.discoveredCountryISOs = ["USA", "JPN", "FRA"]
        progress.visitedLandmarkIDs = ["giza"]
        progress.spaceXUnlocked = true
        progress.plutoUnlocked = true
        progress.halleyUnlocked = true
        progress.bestScoreByMode["locate"] = 900
        progress.overlays.autoRotate = true
        progress.overlays.solarZones = true
        progress.overlays.solarTimeOverride = Date(timeIntervalSince1970: 1_700_000_000)
        store.save(progress)

        let rawSaved = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: fileURL)) as? [String: Any])
        let savedOverlays = try #require(rawSaved["overlays"] as? [String: Any])
        #expect(savedOverlays["solarTimeOverride"] == nil)

        let reloaded = store.load()
        #expect(reloaded.discoveredCountryISOs == progress.discoveredCountryISOs)
        #expect(reloaded.spaceXUnlocked && reloaded.plutoUnlocked && reloaded.halleyUnlocked)
        #expect(reloaded.bestScoreByMode["locate"] == 900)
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
        #expect(recovered.visitedBodyIDs == ["earth"])

        // Oversized progress files (>1 MB) must be rejected without clobbering disk data
        let oversizedData = Data(repeating: 0x20, count: 1_100_000)
        try oversizedData.write(to: fileURL)
        let oversized = store.load()
        #expect(oversized.discoveredCountryISOs.isEmpty)
        #expect(try Data(contentsOf: fileURL).count == oversizedData.count)

        // Symlinked progress files must be rejected cleanly
        let targetURL = dir.appendingPathComponent("real.json")
        try JSONEncoder().encode(progress).write(to: targetURL)
        try FileManager.default.removeItem(at: fileURL)
        try FileManager.default.createSymbolicLink(at: fileURL, withDestinationURL: targetURL)
        #expect(store.load().discoveredCountryISOs.isEmpty)
    }

    @Test("Rejects empty/oversized zlib payloads, bad segment headers, and path-traversal names")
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

        // Invalid ZSEG header & raw count exceeding 500_000 cap
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("pe-seg-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }
        let badZseg = tmpDir.appendingPathComponent("bad_zseg.bin")
        var zsegHeader = Data([0x5A, 0x53, 0x45, 0x47])
        var badLen = UInt32(10).littleEndian // (10 - 4) % 16 != 0
        zsegHeader.append(contentsOf: withUnsafeBytes(of: &badLen) { Array($0) })
        try zsegHeader.write(to: badZseg)
        #expect(throws: (any Error).self) { _ = try AtlasRepository.loadSegments(from: badZseg) }

        let badCap = tmpDir.appendingPathComponent("bad_cap.bin")
        var capCount = UInt32(500_001).littleEndian
        try Data(bytes: &capCount, count: 4).write(to: badCap)
        #expect(throws: (any Error).self) { _ = try AtlasRepository.loadSegments(from: badCap) }

        let repo = try TestFixtures.repository()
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

    @Test("Formats Vatican City decimal area, non-finite area, and UTC rounding edge cases")
    func formattingEdgeCases() throws {
        let repo = try TestFixtures.repository()
        let vat = try #require(repo.countries.first { $0.isoA3 == "VAT" })
        #expect(vat.formattedArea == "0.44 km²")

        let nanCountry = Country(
            id: 255, isoA3: "TST", name: "Test", officialName: "Test", acceptedAliases: [],
            capital: "X", capitalLat: 0, capitalLon: 0, centroidLat: 0, centroidLon: 0,
            region: "X", subregion: "X", population: 0, areaKm2: .nan,
            languages: [], currency: "X", timezoneIdentifier: "UTC", flagEmoji: "🏳️",
            summary: "", clues: [], isMicrostate: true, boundingSpanDeg: 0.1
        )
        #expect(nanCountry.formattedArea == "0 km²")
        #expect(AtlasRepository.formattedUTCOffset(hours: 5.995) == "UTC+6")
        #expect(AtlasRepository.formattedUTCOffset(hours: -0.001) == "UTC+0")
        #expect(AtlasRepository.formattedUTCOffset(hours: .nan) == "UTC+0")
    }
}
