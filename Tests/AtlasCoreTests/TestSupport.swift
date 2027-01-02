import Foundation
@testable import AtlasCore

enum TestFixtures {
    private static let cachedResult = Result { try AtlasRepository.loadBundled() }

    static func repository() throws -> AtlasRepository {
        try cachedResult.get()
    }
}
