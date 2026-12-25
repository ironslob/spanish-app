import LearningCore
import SwiftUI

struct RootView: View {
    var launch: LaunchModel

    var body: some View {
        switch launch.state {
        case .loading:
            ProgressView("Loading").accessibilityIdentifier("launch.loading")
        case .idleForTests:
            Color.clear
        case .failed(let problem):
            ProblemView(problem: problem)
        case .ready(let environment):
            FlowRootView(environment: environment)
        }
    }
}

struct ProblemView: View {
    let problem: LaunchProblem

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(problem.title).font(.title2.bold()).accessibilityAddTraits(.isHeader)
                Text(problem.message)
            }
            .padding()
        }
        .accessibilityIdentifier("launch.problem")
    }
}

struct FlowRootView: View {
    @State private var flow: FlowModel

    init(environment: AppEnvironment) {
        _flow = State(initialValue: FlowModel(environment: environment))
    }

    var body: some View {
        NavigationStack {
            switch flow.screen {
            case .home:
                HomeView(flow: flow)
            case .session(let model):
                CardScreen(model: model, flow: flow)
            case .summary(let summary):
                SummaryView(summary: summary, flow: flow)
            }
        }
        .task { await flow.loadHome() }
    }
}

// MARK: - Home

struct HomeView: View {
    var flow: FlowModel
    @State private var confirmStartOver = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if let home = flow.home {
                    switch home.phase {
                    case .needsOnboarding:
                        OnboardingView(flow: flow)
                    case .activeSession(let kind):
                        activeSession(kind)
                    case .ready(let eligibility):
                        stats(home)
                        practice(home: home, eligibility: eligibility)
                    }
                    startOverButton
                } else {
                    ProgressView().accessibilityIdentifier("home.loading")
                }
                if let message = flow.message {
                    Label(message, systemImage: "exclamationmark.triangle").accessibilityIdentifier(
                        "home.message")
                }
                if flow.excludedEntryCount > 0 {
                    Text(
                        "\(flow.excludedEntryCount) vocabulary entries were skipped because they are invalid."
                    )
                    .font(.footnote)
                    .accessibilityIdentifier("home.excluded")
                }
            }
            .padding()
        }
        .navigationTitle("Today")
        .alert("Start over?", isPresented: $confirmStartOver) {
            Button("Delete progress", role: .destructive) {
                Task { await flow.startOver() }
            }
            .accessibilityIdentifier("home.startOver.confirm")
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(
                "This deletes all saved progress, including any session in progress, and returns you to the starting questions. This can't be undone."
            )
        }
    }

    private var startOverButton: some View {
        Button {
            confirmStartOver = true
        } label: {
            Text("Start over").frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(SecondaryButtonStyle())
        .disabled(flow.isBusy)
        .accessibilityIdentifier("home.startOver")
    }

    private func stats(_ home: HomeState) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            statRow("Due now", home.due, id: "home.due")
            statRow("Introduced", home.introduced, id: "home.introduced")
            statRow("Established", home.established, id: "home.established")
        }
        .accessibilityElement(children: .contain)
    }

    private func statRow(_ title: String, _ value: Int, id: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text("\(value)").monospacedDigit().accessibilityIdentifier(id)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func practice(home: HomeState, eligibility: SessionEligibility) -> some View {
        switch eligibility {
        case .eligible:
            if home.due == 0 {
                Text("Nothing due. Come back later or learn a few new words.")
                    .accessibilityIdentifier("home.emptyState")
            }
            practiseButton(enabled: true)
        case .none(.allowanceUsedToday):
            Text("Today's practice is complete. Reviews will appear here when they are due.")
                .accessibilityIdentifier("home.practiceComplete")
            practiseButton(enabled: false)
        case .none(.allAvailableIntroduced(let moreLocked)):
            Text(
                moreLocked
                    ? "You have met all the items available at this level. Harder items unlock as your reviews go well, and reviews appear when they are due."
                    : "You have met all the items that are available. Reviews will keep appearing when they are due."
            )
            .accessibilityIdentifier("home.allIntroduced")
            practiseButton(enabled: false)
        }
    }

    private func practiseButton(enabled: Bool) -> some View {
        Button {
            Task { await flow.practise() }
        } label: {
            Text("Practise").frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(PrimaryButtonStyle())
        .disabled(!enabled || flow.isBusy)
        .accessibilityIdentifier("home.practise")
    }

    private func activeSession(_ kind: SessionKind) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(
                kind == .calibration ? "Your quick check is in progress." : "You have a session in progress."
            )
            .accessibilityIdentifier("home.activeSession")
            Button {
                Task { await flow.resume() }
            } label: {
                Text("Resume session").frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(PrimaryButtonStyle())
            .accessibilityIdentifier("home.resume")
            Button {
                Task { await flow.endSessionFromHome() }
            } label: {
                Text("End session").frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(SecondaryButtonStyle())
            .accessibilityIdentifier("home.endSession")
        }
    }
}

// MARK: - Onboarding

struct OnboardingView: View {
    var flow: FlowModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("How much Spanish do you know?")
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("onboarding.question")
            Button {
                Task { await flow.chooseBeginner() }
            } label: {
                Text("Beginner").frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(PrimaryButtonStyle())
            .accessibilityIdentifier("onboarding.beginner")
            Button {
                Task { await flow.chooseKnowSome() }
            } label: {
                Text("Know some Spanish").frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(SecondaryButtonStyle())
            .accessibilityIdentifier("onboarding.knowSome")
            Text(
                "Know some Spanish gives you 12 quick cards so that you start at a sensible level. It isn't a language test."
            )
            .font(.footnote)
        }
    }
}

// MARK: - Card

struct CardScreen: View {
    var model: CardViewModel
    var flow: FlowModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: 0) {
            if let card = model.card {
                ScrollView {
                    VStack(spacing: 24) {
                        Text(card.counterText)
                            .font(.subheadline)
                            .accessibilityIdentifier("card.counter")
                        face(card)
                    }
                    .padding()
                }
                controls(card)
                    .padding()
            } else if let error = model.errorMessage {
                VStack(spacing: 16) {
                    Text(error)
                    Button("Try again") { Task { await model.load() } }
                        .frame(minHeight: 44)
                }
                .padding()
            } else {
                ProgressView().accessibilityIdentifier("card.loading")
            }
        }
        .navigationTitle(model.card?.kind == .calibration ? "Quick check" : "Practise")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func face(_ card: CardContent) -> some View {
        VStack(spacing: 16) {
            VStack(spacing: 8) {
                Text(card.entry.displaySpanish)
                    .font(.largeTitle.bold())
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("card.front")
                if let context = card.entry.frontContext {
                    Text(context)
                        .font(.callout)
                        .accessibilityIdentifier("card.frontContext")
                }
            }
            .frame(maxWidth: .infinity)
            .padding(24)
            .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
            .overlay(
                RoundedRectangle(cornerRadius: 16).strokeBorder(Color.primary.opacity(0.3), lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 16))
            // The explicit Show answer button is the accessible path; the tap is a convenience.
            .onTapGesture {
                guard !card.isRevealed else { return }
                Task { await model.reveal() }
            }

            // The back is rendered only after reveal, so the English never exists in the hierarchy before.
            if card.isRevealed {
                back(card.entry)
                    .transition(reduceMotion ? .identity : .opacity)
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: card.isRevealed)
    }

    private func back(_ entry: VocabularyEntry) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(entry.englishPrimary)
                .font(.title2.bold())
                .accessibilityIdentifier("card.answer")
            if !entry.englishAlternatives.isEmpty {
                Text("Also: " + entry.englishAlternatives.joined(separator: ", "))
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.exampleSpanish).italic()
                Text(entry.exampleEnglish)
            }
            if let note = entry.regionalNote {
                Text(note).font(.footnote)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("card.back")
    }

    @ViewBuilder
    private func controls(_ card: CardContent) -> some View {
        VStack(spacing: 12) {
            if model.saveFailed {
                Text("Your answer couldn't be saved.")
                    .accessibilityIdentifier("card.saveFailed")
                Button {
                    Task { await model.retrySave() }
                } label: {
                    Text("Retry save").frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("card.retrySave")
            }
            if card.isRevealed {
                // Side by side only at default text sizes; stacked once text is enlarged so nothing truncates.
                if dynamicTypeSize <= .large {
                    HStack(spacing: 8) { ratingButtons }
                } else {
                    VStack(spacing: 8) { ratingButtons }
                }
            } else {
                Button {
                    Task { await model.reveal() }
                } label: {
                    Text("Show answer").frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(model.isSaving)
                .accessibilityIdentifier("card.showAnswer")
                if card.kind == .calibration {
                    Button {
                        Task { await model.rate(.alreadyKnow) }
                    } label: {
                        Text("Already know").frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(model.isSaving || model.saveFailed)
                    .accessibilityIdentifier("rating.alreadyKnow")
                }
            }
            if card.kind == .calibration {
                Button {
                    Task { await model.endSession() }
                } label: {
                    Text("Skip and start simple").frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(model.isSaving)
                .accessibilityIdentifier("card.skipCalibration")
            }
            Button {
                Task { await model.endSession() }
            } label: {
                Text("End session").frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(model.isSaving)
            .accessibilityIdentifier("card.endSession")
        }
    }

    @ViewBuilder
    private var ratingButtons: some View {
        // A quick-check miss may be a word the learner never knew, so the label is Don't know.
        rateButton(
            model.card?.kind == .calibration ? "Don't know" : "Forgot", .forgot, id: "rating.forgot")
        rateButton("Struggled", .struggled, id: "rating.struggled")
        rateButton("Knew it", .knewIt, id: "rating.knewIt")
    }

    private func rateButton(_ title: String, _ rating: Rating, id: String) -> some View {
        Button {
            Task { await model.rate(rating) }
        } label: {
            Text(title).frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(SecondaryButtonStyle())
        .disabled(model.isSaving || model.saveFailed)
        .accessibilityIdentifier(id)
    }
}

// MARK: - Summary

struct SummaryView: View {
    let summary: SessionSummary
    var flow: FlowModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(headline)
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("summary.headline")
                VStack(alignment: .leading, spacing: 8) {
                    row("Items practised", summary.uniqueItems, id: "summary.unique")
                    row("New items", summary.newlyIntroduced, id: "summary.new")
                    ForEach(Rating.allCases, id: \.self) { rating in
                        if let count = summary.ratingCounts[rating], count > 0 {
                            row(label(rating), count, id: "summary.rating.\(rating.rawValue)")
                        }
                    }
                }
                Button {
                    Task { await flow.done() }
                } label: {
                    Text("Done").frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("summary.done")
                if summary.canPractiseMore {
                    Button {
                        Task {
                            await flow.done()
                            await flow.practise()
                        }
                    } label: {
                        Text("Practise more").frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    .accessibilityIdentifier("summary.practiseMore")
                }
            }
            .padding()
        }
        .navigationTitle("Summary")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var headline: String {
        if summary.kind == .calibration { return "Quick check finished. Your answers are saved." }
        return summary.endedEarly ? "Session ended. Your answers are saved." : "Session complete."
    }

    private func label(_ rating: Rating) -> String {
        switch rating {
        case .forgot: return summary.kind == .calibration ? "Don't know" : "Forgot"
        case .struggled: return "Struggled"
        case .knewIt: return "Knew it"
        case .alreadyKnow: return "Already know"
        }
    }

    private func row(_ title: String, _ value: Int, id: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text("\(value)").monospacedDigit().accessibilityIdentifier(id)
        }
        .accessibilityElement(children: .combine)
    }
}
