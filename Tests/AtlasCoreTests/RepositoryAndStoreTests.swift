import Foundation
import Testing
@testable import AtlasCore

@Suite("AtlasRepository, Catalogs & ProgressStore")
struct RepositoryAndStoreTests {

    @Test("Bundled dataset contains 195 countries, 88 constellations, Wonders, Solar System, Missions & SpaceX fleet")
    func datasetIntegrity() throws {
        let repo = try AtlasRepository.loadBundled()
        #expect(repo.countries.count == 195)
        #expect(repo.constellations.count == 88)
        #expect(repo.stars.count >= 2_000)
        #expect(repo.borderSegments.count >= 40_000 * 4)
        #expect(repo.timezoneSegments.count >= 20_000 * 4)

        // All countries have unique IDs 1...195 and non-empty clues
        let ids = Set(repo.countries.map(\.id))
        #expect(ids.count == 195)
        #expect(repo.countries.allSatisfy { $0.id >= 1 && !$0.clues.isEmpty && $0.centroidLat.isFinite && $0.centroidLon.isFinite })

        // Wonders (7 Ancient + 7 Modern + Natural Wonders + Major Landmarks, unique IDs)
        let ancient = LandmarkCatalog.earthWonders.filter { $0.era == .ancient }
        let modern = LandmarkCatalog.earthWonders.filter { $0.era == .modern }
        let natural = LandmarkCatalog.earthWonders.filter { $0.era == .natural }
        let majorLandmarks = LandmarkCatalog.earthWonders.filter { $0.era == .landmark }
        #expect(ancient.count == 7)
        #expect(modern.count == 7)
        #expect(natural.count == 15)
        #expect(majorLandmarks.count == 11)
        #expect(Set(LandmarkCatalog.allLandmarks.map(\.id)).count == LandmarkCatalog.allLandmarks.count)

        // Solar System (Sun + 8 planets + 14 moons)
        #expect(SolarSystemCatalog.primaryBodies.count == 9)
        #expect(SolarSystemCatalog.allBodies.filter { $0.kind == .moon }.count == 14)
        #expect(SolarSystemCatalog.allBodies.allSatisfy {
            !$0.surfaceExperience.survivalTime.isEmpty &&
            !$0.surfaceExperience.feelTag.isEmpty &&
            !$0.surfaceExperience.summary.isEmpty
        })

        // NASA Missions include JWST, ISS, Hubble, Voyager, Parker Solar Probe
        let missionIDs = Set(SpaceMissionCatalog.allMissions.map(\.id))
        #expect(missionIDs.contains("jwst"))
        #expect(missionIDs.contains("iss"))
        #expect(missionIDs.contains("hubble"))
        #expect(missionIDs.contains("voyager1"))
        #expect(missionIDs.contains("parker"))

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
        // Audited SpaceX spec invariants
        #expect(SpaceXCatalog.rocket(id: .falconHeavy).widthLabel == "WIDTH")
        #expect(SpaceXCatalog.rocket(id: .falcon9).widthLabel == "DIAMETER")
        #expect(SpaceXCatalog.rocket(id: .dragon2).thrustKN.contains("568"))
        #expect(SpaceXCatalog.rocket(id: .dragon2).hotspots.first { $0.id == "d2-nose" }?.specs.contains("IDSS") == true)
        #expect(SpaceXCatalog.rocket(id: .dragon2).hotspots.first { $0.id == "d2-nose" }?.specs.contains("IDSA") == false)
        #expect(SpaceXCatalog.rocket(id: .falcon1).thrustKN == "349 kN")
        #expect(SpaceXCatalog.rocket(id: .starshipMars).hotspots.first { $0.id == "sm-isru" }?.inFlight.contains("2H₂O") == true)
    }

    @Test("ProgressStore performs atomic 0600 save/reload and recovers from corrupt JSON")
    func progressStorePersistenceAndRecovery() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("pe-store-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let fileURL = dir.appendingPathComponent("progress.json")
        let store = ProgressStore(fileURL: fileURL)

        var progress = AtlasProgress()
        #expect(!progress.overlays.autoRotate)
        progress.discoveredCountryISOs = ["USA", "JPN", "FRA"]
        progress.visitedLandmarkIDs = ["giza"]
        progress.spaceXUnlocked = true
        progress.bestScoreByMode["locate"] = 900
        progress.overlays.autoRotate = true
        store.save(progress)

        let reloaded = store.load()
        #expect(reloaded.discoveredCountryISOs == progress.discoveredCountryISOs)
        #expect(reloaded.spaceXUnlocked)
        #expect(reloaded.bestScoreByMode["locate"] == 900)
        #expect(reloaded.overlays.autoRotate)

        let attrs = try FileManager.default.attributesOfItem(atPath: fileURL.path)
        let perms = (attrs[.posixPermissions] as? NSNumber)?.intValue
        #expect(perms == 0o600)

        // Legacy progress.json without autoRotate must decode cleanly and default autoRotate to false
        var legacy = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: fileURL)) as? [String: Any])
        var legacyOverlays = try #require(legacy["overlays"] as? [String: Any])
        legacyOverlays.removeValue(forKey: "autoRotate")
        legacy["overlays"] = legacyOverlays
        try JSONSerialization.data(withJSONObject: legacy).write(to: fileURL)
        let migrated = store.load()
        #expect(migrated.discoveredCountryISOs == progress.discoveredCountryISOs)
        #expect(!migrated.overlays.autoRotate)

        // Corrupt file must recover safely
        try Data("not valid json {{{".utf8).write(to: fileURL)
        let recovered = store.load()
        #expect(recovered.discoveredCountryISOs.isEmpty)
        #expect(recovered.visitedBodyIDs == ["earth"])

        // Oversized progress files (>1 MB) must be rejected cleanly
        try Data(repeating: 0x20, count: 1_100_000).write(to: fileURL)
        let oversized = store.load()
        #expect(oversized.discoveredCountryISOs.isEmpty)
    }

    @Test("Rejects empty zlib payloads and path-traversal texture extensions")
    func repositoryInputValidation() throws {
        #expect(throws: (any Error).self) {
            _ = try AtlasRepository.zlibDecompress(Data(), expectedBytes: 16)
        }
        let repo = try AtlasRepository.loadBundled()
        #expect(repo.textureURL(named: "earth_day", ext: "../manifest") == nil)
        #expect(repo.textureURL(named: "earth_day", ext: "") == nil)
        #expect(repo.textureURL(named: "earth_day", ext: "jpg") != nil)
    }
}
