import SwiftUI
import AtlasCore

struct QuizOverlayView: View {
    @Environment(\.uiUpScale) private var upScale
    @Bindable var vm: AtlasViewModel
    @FocusState private var answerFieldFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Mode & Region header
            HStack(spacing: 6) {
                ForEach(QuizMode.allCases) { qm in
                    let label = (qm == .nameHighlighted && vm.quizRegion == .wonders) ? "Name Wonder" : qm.title
                    AtlasChipButton(
                        title: label,
                        icon: qm.systemImage,
                        isActive: vm.quizMode == qm,
                        fontSize: 10,
                        horizontalPadding: 8,
                        verticalPadding: 4.5
                    ) {
                        vm.startQuiz(mode: qm)
                    }
                }
                Spacer(minLength: 4)
                Menu(vm.quizRegion.rawValue) {
                    ForEach(QuizRegion.allCases) { reg in
                        Button(reg.rawValue) { vm.startQuiz(region: reg) }
                    }
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(.white.opacity(0.09), in: Capsule())
            }

            if let eng = vm.quizEngine {
                if eng.isComplete {
                    summaryContent(eng.summary)
                } else {
                    activeQuestionContent(eng)
                }
            }
        }
        .padding(16)
        .frame(width: min(580, 460 * upScale))
        .atlasGlassCard(cornerRadius: 22)
        .foregroundStyle(.white)
    }

    @ViewBuilder
    private func activeQuestionContent(_ eng: QuizEngine) -> some View {
        HStack {
            Text("QUESTION \(eng.currentIndex + 1) / \(eng.totalQuestions)")
                .scaledFont(size: 9.5, weight: .bold, design: .monospaced)
                .foregroundStyle(.cyan)
            Spacer()
            Text("SCORE \(eng.score)  ·  STREAK \(eng.streak)")
                .scaledFont(size: 10, weight: .semibold, design: .monospaced)
                .foregroundStyle(.white.opacity(0.85))
        }

        if let target = eng.currentTarget {
            switch eng.mode {
            case .locateOnGlobe:
                VStack(alignment: .leading, spacing: 4) {
                    Text("Find & click on the globe:")
                        .scaledFont(size: 11)
                        .foregroundStyle(.secondary)
                    Text(target.displayName)
                        .scaledFont(size: 22, weight: .semibold, design: .rounded)
                }

            case .nameHighlighted:
                HStack {
                    Text("Name the highlighted \(eng.region == .wonders ? "wonder" : "country"):")
                        .scaledFont(size: 12, weight: .medium)
                    Spacer()
                    Picker("", selection: $vm.quizAnswerStyle) {
                        ForEach(QuizAnswerStyle.allCases) { s in Text(s.rawValue).tag(s) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .accessibilityLabel("Answer style")
                    .frame(width: 130 * upScale)
                }
                answerControls(eng)

            case .clueDeduction:
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(Array(eng.currentClues.enumerated()), id: \.offset) { idx, clue in
                        HStack(alignment: .top, spacing: 6) {
                            Text("\(idx + 1)")
                                .scaledFont(size: 9, weight: .bold, design: .monospaced)
                                .foregroundStyle(.black)
                                .frame(width: 15 * upScale, height: 15 * upScale)
                                .background(.cyan, in: Circle())
                            Text(clue)
                                .scaledFont(size: 11.5)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    if !eng.isQuestionResolved && eng.revealedClueCount < target.progressiveClues.count {
                        Button("Reveal Next Clue (Next worth \(max(20, eng.potentialPoints - 20)) pts)") {
                            vm.revealNextQuizClue()
                        }
                        .scaledFont(size: 11)
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .tint(.yellow)
                    }
                }
                answerControls(eng)
            }
        }

        if let fb = eng.lastFeedback {
            HStack {
                switch fb {
                case .correct(let pts, let note):
                    Label("Correct! \(note) (+\(pts))", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                case .retry(let msg):
                    Label(msg, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                case .revealed(let ans):
                    Label("Answer: \(ans)", systemImage: "info.circle.fill")
                        .foregroundStyle(.cyan)
                }
                Spacer()
                if eng.isQuestionResolved {
                    Button("Next") { vm.advanceQuiz() }
                        .scaledFont(size: 11)
                        .buttonStyle(.borderedProminent)
                        .tint(.cyan)
                        .controlSize(.small)
                        .keyboardShortcut(.defaultAction)
                }
            }
            .scaledFont(size: 12, weight: .semibold)
        }
    }

    @ViewBuilder
    private func answerControls(_ eng: QuizEngine) -> some View {
        if !eng.isQuestionResolved {
            if vm.quizAnswerStyle == .multipleChoice && eng.mode == .nameHighlighted {
                LazyVGrid(columns: AtlasLayout.twoColumns, spacing: 8) {
                    ForEach(eng.choices, id: \.self) { choice in
                        Button {
                            vm.submitQuizChoice(choice)
                        } label: {
                            Text(choice)
                                .scaledFont(size: 12, weight: .medium)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                    }
                }
            } else {
                HStack(spacing: 8) {
                    TextField("Type \(eng.region == .wonders ? "wonder" : "country") name…", text: $vm.quizTypedAnswer)
                        .textFieldStyle(.roundedBorder)
                        .focused($answerFieldFocused)
                        .onSubmit { vm.submitQuizTyped() }
                        .onAppear { answerFieldFocused = true }
                    Button("Submit") { vm.submitQuizTyped() }
                        .buttonStyle(.borderedProminent)
                        .tint(.cyan)
                }
            }
        }
    }

    @ViewBuilder
    private func summaryContent(_ s: QuizRoundSummary) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Round Complete")
                .scaledFont(size: 20, weight: .semibold, design: .rounded)
            HStack(spacing: 10) {
                StatTile(label: "Score", value: "\(s.score)")
                StatTile(label: "Accuracy", value: "\(s.accuracyPercent)%")
                StatTile(label: "Best Streak", value: "\(s.bestStreak)")
            }
            if !s.missedTargets.isEmpty {
                Text("Review missed (click to fly):")
                    .scaledFont(size: 10.5)
                    .foregroundStyle(.secondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(s.missedTargets, id: \.id) { t in
                            Button(t.displayName) {
                                switch t {
                                case .country(let c): vm.selectCountry(c, zoomIn: true)
                                case .wonder(let w): vm.selectLandmark(w)
                                }
                            }
                            .scaledFont(size: 11)
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }
                }
            }
            Button("Play Again") { vm.startQuiz() }
                .buttonStyle(.borderedProminent)
                .tint(.cyan)
        }
    }
}
