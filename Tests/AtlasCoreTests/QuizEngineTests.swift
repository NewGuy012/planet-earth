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

    @Test("Locate on Globe mode, Name Highlighted mode, and round completion summary")
    func locateNameHighlightedAndCompletion() throws {
        let repo = try TestFixtures.repository()
        // Locate on Globe with Wonders filter
        var wonderQuiz = QuizEngine(mode: .locateOnGlobe, region: .wonders, countries: repo.countries, roundLength: 4, shuffled: false)
        #expect(wonderQuiz.totalQuestions == 4)
        guard case .wonder(let w) = wonderQuiz.currentTarget else {
            Issue.record("Expected wonder target")
            return
        }
        let clues = try #require(wonderQuiz.currentTarget?.progressiveClues)
        #expect(clues.count == 5 && !clues[2].isEmpty)
        let wrong = wonderQuiz.submitGlobeClick(country: nil, wonder: nil)
        if case .retry = wrong {} else { Issue.record("Expected retry feedback") }
        let ok = wonderQuiz.submitGlobeClick(country: nil, wonder: w)
        #expect(ok == .correct(points: 60, note: w.name))

        // Locate on Globe with Countries: ocean retry -> wrong country reveal -> correct -> round complete
        var countryQuiz = QuizEngine(mode: .locateOnGlobe, region: .europe, countries: repo.countries, roundLength: 2, shuffled: false)
        guard case .country(let target1) = countryQuiz.currentTarget else {
            Issue.record("Expected country target")
            return
        }
        let wrongCountry = try #require(repo.countries.first { $0.id != target1.id })
        let oceanFB = countryQuiz.submitGlobeClick(country: nil, wonder: nil)
        #expect(oceanFB == .retry(message: "You picked Ocean. Try again!"))
        let revealFB = countryQuiz.submitGlobeClick(country: wrongCountry, wonder: nil)
        #expect(revealFB == .revealed(answer: target1.name))
        #expect(countryQuiz.missedTargets.count == 1)

        countryQuiz.advance()
        guard case .country(let target2) = countryQuiz.currentTarget else {
            Issue.record("Expected second country target")
            return
        }
        #expect(countryQuiz.submitGlobeClick(country: target2, wonder: nil) == .correct(points: 100, note: target2.name))
        countryQuiz.advance()
        #expect(countryQuiz.isComplete && countryQuiz.currentTarget == nil)
        #expect(countryQuiz.summary.score == 100 && countryQuiz.summary.correctCount == 1 && countryQuiz.summary.accuracyPercent == 50)
        #expect(countryQuiz.summary.bestStreak == 1 && countryQuiz.summary.missedTargets.count == 1)

        // Name Highlighted scoring: 1st try = 100, 2nd try = 50
        var nameQuiz = QuizEngine(mode: .nameHighlighted, region: .europe, countries: repo.countries, roundLength: 2, shuffled: false)
        let first = try #require(nameQuiz.currentTarget)
        #expect(nameQuiz.submitAnswerText(first.displayName) == .correct(points: 100, note: first.displayName))
        nameQuiz.advance()
        let second = try #require(nameQuiz.currentTarget)
        if case .retry = nameQuiz.submitAnswerText("WrongGuessXYZ") {} else { Issue.record("Expected retry") }
        #expect(nameQuiz.submitAnswerText(second.displayName) == .correct(points: 50, note: second.displayName))
        #expect(nameQuiz.score == 150 && nameQuiz.bestStreak == 2)
    }

    @Test("Answer matcher accepts aliases, diacritics, and 1-edit insertion/deletion/substitution above length cutoff")
    func fuzzyAliasMatching() {
        #expect(QuizEngine.matchesAnswer("usa", candidates: ["United States", "USA"]))
        #expect(QuizEngine.matchesAnswer("cote d ivoire", candidates: ["Côte d'Ivoire"]))
        #expect(QuizEngine.matchesAnswer("Argentna", candidates: ["Argentina"]))    // 1-edit deletion
        #expect(QuizEngine.matchesAnswer("Argentinax", candidates: ["Argentina"]))  // 1-edit insertion
        #expect(QuizEngine.matchesAnswer("Argentima", candidates: ["Argentina"]))   // 1-edit substitution
        #expect(QuizEngine.matchesAnswer("Franxe", candidates: ["France"]))         // length == 6 cutoff allowed
        #expect(!QuizEngine.matchesAnswer("Argentxxa", candidates: ["Argentina"]))  // 2 edits rejected
        #expect(!QuizEngine.matchesAnswer("Japam", candidates: ["Japan"]))          // length < 6 cutoff rejected
        #expect(!QuizEngine.matchesAnswer("Brazil", candidates: ["Argentina"]))
        #expect(!QuizEngine.matchesAnswer("Iraq", candidates: ["Iran"]))
        #expect(!QuizEngine.matchesAnswer("Mali", candidates: ["Malawi"]))
    }
}
