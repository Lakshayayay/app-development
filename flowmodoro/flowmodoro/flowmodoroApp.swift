import AppKit
import SwiftData
import SwiftUI

@main
struct FlowmodoraApp: App {
    private let modelContainer: ModelContainer
    @State private var store: AppStore
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    init() {
        #if DEBUG
        PreviewMode.startClean()
        #endif
        let container: ModelContainer
        do {
            container = try Self.makeContainer()
        } catch {
            fatalError("Flowmodora could not create its local database: \(error)")
        }
        let applicationStore = AppStore(modelContainer: container, defaults: Self.makeDefaults())
        modelContainer = container
        _store = State(wrappedValue: applicationStore)
        delegate.store = applicationStore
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
        Window("History", id: "history") {
            HistoryView().flowScene(store)
        }
        .defaultSize(width: 460, height: 520)
        .defaultLaunchBehavior(PreviewMode.launchBehavior)

        Window("Statistics", id: "statistics") {
            StatisticsView().flowScene(store)
        }
        .defaultSize(width: 720, height: 780)
        .defaultLaunchBehavior(PreviewMode.launchBehavior)

        Window("Settings", id: "settings") {
            SettingsView().flowScene(store)
        }
        .defaultSize(width: 540, height: 800)
        .defaultLaunchBehavior(PreviewMode.launchBehavior)

        #if DEBUG
        // The popover's content in a window, so preview mode can photograph it.
        Window("Popover", id: "popover-preview") {
            PopoverView().flowScene(store, isPopover: true)
                .containerBackground(.regularMaterial, for: .window)
        }
        .windowResizability(.contentSize)
        .defaultLaunchBehavior(PreviewMode.isActive ? .presented : .suppressed)
        #endif
    }
}

/// Owns the menu-bar item, which has to be created after launch.
final class AppDelegate: NSObject, NSApplicationDelegate {
    var store: AppStore?
    private var statusItem: StatusItemController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let store, !PreviewMode.isActive else { return }
        statusItem = StatusItemController(store: store)
    }

    /// The app lives in the menu bar: closing its last window must not quit it.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
