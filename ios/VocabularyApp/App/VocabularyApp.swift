import SwiftUI

@main
struct VocabularyApp: App {
    @State private var launch = LaunchModel()

    var body: some Scene {
        WindowGroup {
            RootView(launch: launch)
                .task { await launch.start() }
        }
    }
}

/// Resolves the environment once at launch.
@MainActor
@Observable
final class LaunchModel {
    enum State {
        case loading
        case failed(LaunchProblem)
        case ready(AppEnvironment)
        /// Hosted unit tests start the app process too; keep it inert so no real store is opened.
        case idleForTests
    }

    private(set) var state: State = .loading
    private var started = false

    func start() async {
        guard !started else { return }
        started = true
        #if DEBUG
            if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
                state = .idleForTests
                return
            }
        #endif
        switch await AppComposition.make() {
        case .success(let environment): state = .ready(environment)
        case .failure(let problem): state = .failed(problem)
        }
    }
}
