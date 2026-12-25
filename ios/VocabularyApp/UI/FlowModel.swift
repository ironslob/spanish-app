import Foundation
import LearningCore
import Observation

/// Screen-level state. Holds view state only; every decision comes from `LearningService`.
@MainActor
@Observable
final class FlowModel {
    enum Screen {
        case home
        case session(CardViewModel)
        case summary(SessionSummary)
    }

    private(set) var screen: Screen = .home
    private(set) var home: HomeState?
    private(set) var message: String?
    private(set) var isBusy = false
    let excludedEntryCount: Int

    private let service: LearningService

    init(environment: AppEnvironment) {
        service = environment.service
        excludedEntryCount = environment.excludedEntryCount
    }

    func loadHome() async {
        do {
            home = try await service.home()
            message = nil
        } catch {
            message = "Couldn't read your progress. Try again."
        }
    }

    func practise() async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            switch try await service.startPractice() {
            case .started, .resumed:
                await enterSession()
            case .noEligibleWork:
                await loadHome()
            }
        } catch {
            message = "Couldn't start a session. Try again."
        }
    }

    func resume() async {
        guard !isBusy else { return }
        await enterSession()
    }

    func chooseBeginner() async {
        await perform { try await self.service.chooseBeginner() }
        await loadHome()
    }

    func chooseKnowSome() async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            try await service.startCalibration()
            await enterSession()
        } catch {
            message = "Couldn't start the quick check. Try again."
        }
    }

    /// End session from Home (an unfinished session found at launch).
    func endSessionFromHome() async {
        await perform { _ = try await self.service.endActiveSession() }
        await loadHome()
    }

    /// Deletes saved progress after the learner has confirmed. Home then asks the starting questions again.
    func startOver() async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            try await service.startOver()
            await loadHome()
        } catch {
            message = "Couldn't clear your progress. Try again."
        }
    }

    func done() async {
        screen = .home
        await loadHome()
    }

    private func enterSession() async {
        let model = CardViewModel(service: service) { [weak self] summary in
            self?.screen = .summary(summary)
        }
        screen = .session(model)
        await model.load()
    }

    private func perform(_ work: @escaping () async throws -> Void) async {
        do {
            try await work()
            message = nil
        } catch {
            message = "Something went wrong. Try again."
        }
    }
}

/// State for one card screen: reveal, rating, save-in-flight and save-failure with Retry save.
@MainActor
@Observable
final class CardViewModel {
    private(set) var card: CardContent?
    private(set) var isSaving = false
    private(set) var saveFailed = false
    private(set) var errorMessage: String?

    private var pending: (presentationID: UUID, rating: Rating)?
    private let service: LearningService
    private let onFinished: (SessionSummary) -> Void

    init(service: LearningService, onFinished: @escaping (SessionSummary) -> Void) {
        self.service = service
        self.onFinished = onFinished
    }

    func load() async {
        do {
            apply(try await service.currentStep())
            errorMessage = nil
        } catch {
            errorMessage = "Couldn't load the next card."
        }
    }

    func reveal() async {
        guard let card, !card.isRevealed, !isSaving else { return }
        do {
            self.card = try await service.reveal(presentationID: card.presentationID)
        } catch {
            errorMessage = "Couldn't show the answer."
        }
    }

    func rate(_ rating: Rating) async {
        guard let card, !isSaving, !saveFailed else { return }
        // Ratings after reveal need the answer. Already know (calibration only) is chosen before reveal.
        guard card.isRevealed || rating == .alreadyKnow else { return }
        pending = (card.presentationID, rating)
        await submitPending()
    }

    func retrySave() async {
        guard !isSaving, pending != nil else { return }
        await submitPending()
    }

    func endSession() async {
        guard !isSaving else { return }
        do {
            if let summary = try await service.endActiveSession() { onFinished(summary) }
        } catch {
            errorMessage = "Couldn't end the session."
        }
    }

    private func submitPending() async {
        guard let pending else { return }
        isSaving = true
        saveFailed = false
        do {
            _ = try await service.submitRating(presentationID: pending.presentationID, rating: pending.rating)
            self.pending = nil
            apply(try await service.currentStep())
            errorMessage = nil
        } catch {
            if self.pending == nil {
                errorMessage = "Couldn't load the next card."
            } else {
                saveFailed = true
            }
        }
        isSaving = false
    }

    private func apply(_ step: CardStep) {
        switch step {
        case .card(let content): card = content
        case .finished(let summary): onFinished(summary)
        }
    }
}
