import Foundation

public enum QuizTarget: Hashable, Sendable {
    case country(Country)
    case wonder(PlanetaryLandmark)

    public var id: String {
        switch self {
        case .country(let c): "c-\(c.isoA3)"
        case .wonder(let w): "w-\(w.id)"
        }
    }

    public var displayName: String {
        switch self {
        case .country(let c): c.name
        case .wonder(let w): w.name
        }
    }

    public var coordinate: GeoPoint {
        switch self {
        case .country(let c): GeoPoint(lat: c.centroidLat, lon: c.centroidLon)
        case .wonder(let w): GeoPoint(lat: w.lat, lon: w.lon)
        }
    }

    public var acceptedAnswers: [String] {
        switch self {
        case .country(let c): [c.name, c.officialName] + c.acceptedAliases
        case .wonder(let w): [w.name]
        }
    }

    public var progressiveClues: [String] {
        switch self {
        case .country(let c):
            c.clues + ["Highlighted on the globe now — inspect its shape & neighbors!"]
        case .wonder(let w):
            [
                "\(w.era.rawValue) · Status: \(w.status.rawValue)",
                "Built: \(w.yearBuilt). Scale: \(w.dimensions).",
                w.highlightFact,
                "Location: \(w.locationName).",
                "Pinpoint location illuminated on the globe."
            ]
        }
    }
}

public enum QuizFeedback: Equatable, Sendable {
    case correct(points: Int, note: String)
    case retry(message: String)
    case revealed(answer: String)
}

public struct QuizRoundSummary: Sendable, Equatable {
    public let score: Int
    public let correctCount: Int
    public let totalQuestions: Int
    public let bestStreak: Int
    public let missedTargets: [QuizTarget]

    public var accuracyPercent: Int {
        guard totalQuestions > 0 else { return 0 }
        return Int((Double(correctCount) / Double(totalQuestions) * 100.0).rounded())
    }
}

public struct QuizEngine: Sendable {
    public let mode: QuizMode
    public let region: QuizRegion
    public let totalQuestions: Int
    public private(set) var queue: [QuizTarget]
    public private(set) var currentIndex: Int = 0
    public private(set) var score: Int = 0
    public private(set) var streak: Int = 0
    public private(set) var bestStreak: Int = 0
    public private(set) var correctCount: Int = 0
    public private(set) var attemptsOnCurrent: Int = 0
    public private(set) var revealedClueCount: Int = 1
    public private(set) var choices: [String] = []
    public private(set) var lastFeedback: QuizFeedback?
    public private(set) var missedTargets: [QuizTarget] = []
    public private(set) var isQuestionResolved: Bool = false

    private let pool: [QuizTarget]
    private let shuffled: Bool
    private static let posixLocale = Locale(identifier: "en_US_POSIX")

    public init(
        mode: QuizMode,
        region: QuizRegion,
        countries: [Country],
        wonders: [PlanetaryLandmark] = LandmarkCatalog.earthWonders,
        roundLength: Int = 10,
        shuffled: Bool = true
    ) {
        self.mode = mode
        self.region = region
        self.shuffled = shuffled
        let filteredPool: [QuizTarget]
        if region == .wonders {
            filteredPool = wonders.map { .wonder($0) }
        } else {
            let matching = countries.filter { region == .world || $0.region.caseInsensitiveCompare(region.rawValue) == .orderedSame }
            filteredPool = matching.map { .country($0) }
        }
        self.pool = filteredPool
        let ordered = shuffled ? filteredPool.shuffled() : filteredPool
        let count = min(max(1, roundLength), ordered.count)
        self.totalQuestions = count
        self.queue = Array(ordered.prefix(count))
        self.buildChoices(shuffled: shuffled)
    }

    public var currentTarget: QuizTarget? {
        guard currentIndex < queue.count else { return nil }
        return queue[currentIndex]
    }

    public var isComplete: Bool {
        currentIndex >= queue.count
    }

    public var currentClues: [String] {
        guard let target = currentTarget else { return [] }
        return Array(target.progressiveClues.prefix(revealedClueCount))
    }

    public var potentialPoints: Int {
        switch mode {
        case .clueDeduction: max(20, 120 - revealedClueCount * 20)
        case .locateOnGlobe: attemptsOnCurrent == 0 ? 100 : 60
        case .nameHighlighted: attemptsOnCurrent == 0 ? 100 : 50
        }
    }

    public mutating func revealNextClue() {
        guard let target = currentTarget, !isQuestionResolved else { return }
        if revealedClueCount < target.progressiveClues.count {
            revealedClueCount += 1
        }
    }

    @discardableResult
    public mutating func submitGlobeClick(country: Country?, wonder: PlanetaryLandmark?) -> QuizFeedback {
        guard let target = currentTarget, !isQuestionResolved else {
            return lastFeedback ?? .revealed(answer: "")
        }
        let matched: Bool
        let pickedName: String
        switch target {
        case .country(let expected):
            matched = (country?.id == expected.id)
            pickedName = country?.name ?? "Ocean"
        case .wonder(let expected):
            matched = (wonder?.id == expected.id)
            pickedName = wonder?.name ?? (country?.name ?? "Another location")
        }
        return applyOutcome(matched: matched, wrongHint: "You picked \(pickedName). Try again!")
    }

    @discardableResult
    public mutating func submitAnswerText(_ rawInput: String) -> QuizFeedback {
        guard let target = currentTarget, !isQuestionResolved else {
            return lastFeedback ?? .revealed(answer: "")
        }
        let matched = Self.matchesAnswer(rawInput, candidates: target.acceptedAnswers)
        return applyOutcome(matched: matched, wrongHint: "Not quite — try again.")
    }

    public mutating func advance() {
        guard !isComplete else { return }
        currentIndex += 1
        attemptsOnCurrent = 0
        revealedClueCount = 1
        lastFeedback = nil
        isQuestionResolved = false
        buildChoices(shuffled: shuffled)
    }

    public var summary: QuizRoundSummary {
        QuizRoundSummary(
            score: score,
            correctCount: correctCount,
            totalQuestions: totalQuestions,
            bestStreak: bestStreak,
            missedTargets: missedTargets
        )
    }

    private mutating func applyOutcome(matched: Bool, wrongHint: String) -> QuizFeedback {
        guard let target = currentTarget else { return .revealed(answer: "") }
        if matched {
            let pts = potentialPoints
            score += pts
            streak += 1
            bestStreak = max(bestStreak, streak)
            correctCount += 1
            isQuestionResolved = true
            let fb = QuizFeedback.correct(points: pts, note: target.displayName)
            lastFeedback = fb
            return fb
        } else {
            attemptsOnCurrent += 1
            if attemptsOnCurrent >= 2 {
                streak = 0
                isQuestionResolved = true
                missedTargets.append(target)
                let fb = QuizFeedback.revealed(answer: target.displayName)
                lastFeedback = fb
                return fb
            } else {
                let fb = QuizFeedback.retry(message: wrongHint)
                lastFeedback = fb
                return fb
            }
        }
    }

    private mutating func buildChoices(shuffled: Bool) {
        guard let target = currentTarget else {
            choices = []
            return
        }
        let distractors = pool.filter { $0.id != target.id }
        let orderedDist = shuffled ? distractors.shuffled() : distractors
        var options = [target.displayName] + orderedDist.prefix(3).map(\.displayName)
        if shuffled { options.shuffle() }
        choices = options
    }

    // MARK: - Normalized Fuzzy / Alias Answer Matching

    public static func normalize(_ s: String) -> String {
        let folded = s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: posixLocale)
        let alnum = CharacterSet.alphanumerics
        let cleaned = folded.unicodeScalars.map { alnum.contains($0) ? Character($0) : " " }
        return String(cleaned).split(separator: " ").joined(separator: " ")
    }

    public static func matchesAnswer(_ input: String, candidates: [String]) -> Bool {
        let normInput = normalize(input)
        guard !normInput.isEmpty else { return false }
        for cand in candidates {
            let normCand = normalize(cand)
            if normInput == normCand { return true }
            // Allow 1-character typo tolerance for names >= 6 characters
            if normCand.count >= 6 && isWithinOneEdit(normInput, normCand) {
                return true
            }
        }
        return false
    }

    private static func isWithinOneEdit(_ a: String, _ b: String) -> Bool {
        let diff = a.count - b.count
        guard abs(diff) <= 1 else { return false }
        var i = a.startIndex, j = b.startIndex
        var edits = 0
        while i < a.endIndex && j < b.endIndex {
            if a[i] == b[j] {
                a.formIndex(after: &i)
                b.formIndex(after: &j)
            } else {
                edits += 1
                if edits > 1 { return false }
                if diff > 0 {
                    a.formIndex(after: &i)
                } else if diff < 0 {
                    b.formIndex(after: &j)
                } else {
                    a.formIndex(after: &i)
                    b.formIndex(after: &j)
                }
            }
        }
        if i < a.endIndex || j < b.endIndex { edits += 1 }
        return edits <= 1
    }
}
