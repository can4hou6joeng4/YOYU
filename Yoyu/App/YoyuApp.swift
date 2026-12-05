import SwiftData
import SwiftUI
import YoyuCore

@main
struct YoyuApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var model: AppModel
    @State private var showsWelcome = WelcomeController.shouldShow

    init() {
        let container = try! YoyuSchema.makeContainer()
        let repository = SwiftDataYoyuRepository(container: container)
        _model = State(initialValue: AppModel(repository: repository))
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                YoyuColor.canvas.ignoresSafeArea()

                if !model.isLoaded {
                    ProgressView()
                        .tint(YoyuColor.coral)
                } else if !model.state.isConfigured {
                    YoyuSetupView()
                        .environment(model)
                } else {
                    TodayHomeView()
                        .environment(model)
                }

                if showsWelcome {
                    YoyuWelcomeView(onComplete: finishWelcome)
                        .transition(.opacity)
                        .zIndex(10)
                }
            }
            .task {
                await model.bootstrap()
            }
            .onOpenURL { url in
                finishWelcome()
                model.handleDeepLink(url)
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active {
                    Task { await model.refresh() }
                }
            }
        }
    }

    private func finishWelcome() {
        guard showsWelcome else { return }
        WelcomeController.markSeen()
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
            showsWelcome = false
        }
    }
}
