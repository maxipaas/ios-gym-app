import SwiftUI
import SwiftData
import UserNotifications

@main
struct IronmileApp: App {
    let container: ModelContainer
    @AppStorage(Prefs.appearance) private var appearance = Appearance.dark
    @State private var showsSplash = true
    @State private var launchHandoff = LaunchHandoff()

    init() {
        do {
            let schema = Schema(AppSchema.models)
            let configuration = ModelConfiguration(schema: schema, cloudKitDatabase: .none)
            container = try ModelContainer(for: schema, configurations: configuration)
        } catch {
            fatalError("Datenbank konnte nicht geöffnet werden: \(error)")
        }
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
        ExerciseSeeder.seedIfNeeded(context: container.mainContext)
        #if DEBUG
        SampleData.insertIfRequested(context: container.mainContext)
        #endif
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                RootTabView()
                if showsSplash {
                    SplashView { showsSplash = false }
                        .transition(.identity)
                }
            }
            .environment(launchHandoff)
            .preferredColorScheme(appearance.colorScheme)
        }
        .modelContainer(container)
    }
}
