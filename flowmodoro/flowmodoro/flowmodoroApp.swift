import SwiftData
import SwiftUI

@main
struct FlowmodoraApp: App {
    private let modelContainer: ModelContainer
    @State private var store: AppStore

    init() {
        let container: ModelContainer
        do {
            container = try Self.makeContainer()
        } catch {
            fatalError("Flowmodora could not create its local database: \(error)")
        }
        let applicationStore = AppStore(modelContainer: container, defaults: Self.makeDefaults())
        modelContainer = container
        _store = State(wrappedValue: applicationStore)
    }

    /// Demo data gets its own defaults, so a `-demoData` run never touches
    /// the real timer snapshot or writes into the real backup folder.
    private static func makeDefaults() -> UserDefaults {
        #if DEBUG
        if DemoData.isActive { return UserDefaults(suiteName: "flowmodo.demo")! }
        #endif
        return .standard
    }

    private static func makeContainer() throws -> ModelContainer {
        #if DEBUG
        if DemoData.isActive { return try DemoData.container() }
        #endif
        return try ModelContainer(for: FocusTask.self, FocusSessionRecord.self, AppSettingsRecord.self)
    }

    var body: some Scene {
        // MenuBarExtra must be the first scene: with LSUIElement = true, SwiftUI
        // materializes whichever scene is declared first at launch. A WindowGroup
        // declared first opens an uninvited window on an app that must stay
        // menu-bar-only.
        MenuBarExtra {
            PopoverView().environment(store)
                .modifier(FlowThemeStyle(theme: store.theme, isPopover: true))
                .preferredColorScheme(preferredColorScheme)
        } label: {
            MenuBarLabel().environment(store)
        }
        .menuBarExtraStyle(.window)

        Window("History", id: "history") {
            HistoryView().environment(store)
                .modifier(FlowThemeStyle(theme: store.theme))
                .preferredColorScheme(preferredColorScheme)
        }
        .defaultSize(width: 460, height: 520)

        Window("Statistics", id: "statistics") {
            StatisticsView().environment(store)
                .modifier(FlowThemeStyle(theme: store.theme))
                .preferredColorScheme(preferredColorScheme)
        }
        .defaultSize(width: 720, height: 780)

        Window("Settings", id: "settings") {
            SettingsView().environment(store)
                .modifier(FlowThemeStyle(theme: store.theme))
                .preferredColorScheme(preferredColorScheme)
        }
        .defaultSize(width: 540, height: 800)
    }

    private var preferredColorScheme: ColorScheme? {
        switch store.settings.appearance {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}
