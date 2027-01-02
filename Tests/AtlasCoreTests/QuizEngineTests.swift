import Foundation
import Testing
@testable import AtlasCore

@Suite("QuizEngine")
struct QuizEngineTests {

    @Test("Clue deduction decays score as clues are revealed and tracks streaks")
    func clueDeductionScoring() throws {
        let repo = try TestFixtures.repository()
        var quiz = QuizEngine(mode: .clueDeduction, region: .europe, countries: repo.countries, roundLength: 3, shuffled: false)
        let first = try #require(quiz.currentTarget)
        #expect(quiz.potentialPoints == 100)
        quiz.revealNextClue()
        #expect(quiz.revealedClueCount == 2)
        #expect(quiz.potentialPoints == 80)

        let emptyFB = quiz.submitAnswerText("   ")
        if case .retry = emptyFB {} else { Issue.record("Expected retry on empty submission") }
        #expect(quiz.streak == 0 && quiz.score == 0)

        let fb = quiz.submitAnswerText(first.displayName)
        #expect(fb == .correct(points: 80, note: first.displayName))
        #expect(quiz.streak == 1)
        #expect(quiz.score == 80)

        // Double-submit after already correct must not double-count score or streak
        _ = quiz.submitAnswerText(first.displayName)
        #expect(quiz.score == 80 && quiz.streak == 1)

        quiz.advance()
        let second = try #require(quiz.currentTarget)
        // Determinism: shuffled=false must yield identical choices across runs after advance()
        var quizRepeat = QuizEngine(mode: .clueDeduction, region: .europe, countries: repo.countries, roundLength: 3, shuffled: false)
        quizRepeat.advance()
        #expect(quizRepeat.currentTarget == second)
        #expect(quizRepeat.choices == quiz.choices)

        // Wrong twice reveals answer and resets streak
        _ = quiz.submitAnswerText("NotARealCountryXYZ")
        #expect(quiz.streak == 1)
        let rev = quiz.submitAnswerText("StillWrongXYZ")
        #expect(rev == .revealed(answer: second.displayName))
        #expect(quiz.streak == 0)
        #expect(quiz.missedTargets.count == 1)
    }

    @Test("Locate on Globe mode & Wonders filter isolate targets accurately")
    func locateAndWondersFilter() throws {
        let repo = try TestFixtures.repository()
        var quiz = QuizEngine(mode: .locateOnGlobe, region: .wonders, countries: repo.countries, roundLength: 4, shuffled: false)
        #expect(quiz.totalQuestions == 4)
        guard case .wonder(let w) = quiz.currentTarget else {
            Issue.record("Expected wonder target")
            return
        }
        let clues = try #require(quiz.currentTarget?.progressiveClues)
        #expect(clues.count == 5 && clues[2] == w.highlightFact && !clues[2].isEmpty)
        let wrong = quiz.submitGlobeClick(country: nil, wonder: nil)
        if case .retry = wrong {} else { Issue.record("Expected retry feedback") }
        let ok = quiz.submitGlobeClick(country: nil, wonder: w)
        #expect(ok == .correct(points: 60, note: w.name))
    }

    @Test("Answer matcher accepts aliases, diacritics, and 1-edit typos for longer names")
    func fuzzyAliasMatching() {
        #expect(QuizEngine.matchesAnswer("usa", candidates: ["United States", "USA"]))
        #expect(QuizEngine.matchesAnswer("cote d ivoire", candidates: ["Côte d'Ivoire"]))
        #expect(QuizEngine.matchesAnswer("Argentna", candidates: ["Argentina"]))
        #expect(!QuizEngine.matchesAnswer("Brazil", candidates: ["Argentina"]))
        #expect(!QuizEngine.matchesAnswer("Iraq", candidates: ["Iran"]))
        #expect(!QuizEngine.matchesAnswer("Mali", candidates: ["Malawi"]))
    }
}
