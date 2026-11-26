import SwiftUI

struct RootTabView: View {
    @State private var appState = AppState()
    @State private var restTimer = RestTimer()
    @State private var runTracker = RunTracker()

    var body: some View {
        @Bindable var appState = appState
        @Bindable var runTracker = runTracker

        TabView {
            Tab("Training", systemImage: "dumbbell") {
                WorkoutHomeView()
            }
            Tab("Pläne", systemImage: "list.bullet.rectangle") {
                PlansView()
            }
            Tab("Analyse", systemImage: "chart.line.uptrend.xyaxis") {
                AnalyticsView()
            }
            Tab("Laufen", systemImage: "figure.run") {
                RunHomeView()
            }
            Tab("Profil", systemImage: "person.crop.circle") {
                ProfileView()
            }
        }
        .fullScreenCover(item: $appState.presentedWorkout) { session in
            ActiveWorkoutView(session: session)
        }
        .fullScreenCover(isPresented: $runTracker.isPresented) {
            ActiveRunView()
        }
        .environment(appState)
        .environment(restTimer)
        .environment(runTracker)
    }
}
