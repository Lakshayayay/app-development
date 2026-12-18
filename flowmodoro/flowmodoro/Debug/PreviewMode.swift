import AppKit
import SwiftUI

/// `-demoData -preview -shots "theme/glass/appearance/phase;…"` (Debug only):
/// opens the popover content and the three windows as ordinary windows, saves a
/// PNG of each for every shot, then quits. A process may photograph its own
/// windows without Screen Recording permission. (`-perf open` opens the real
/// popover instead: see StatusItemController.) The blur behind a window is only
/// in the picture with `-backdrop YES`, which puts a colorful test "wallpaper"
/// behind each window and photographs the two together.
///
/// Every argument needs a value: macOS reads them in pairs, and a leftover word
/// counts as a file to open, which stops the windows from opening.
///
/// `-only popover,statistics` limits which windows are photographed.
///
/// Only runs in a build whose bundle ID ends in ".preview", so it gets its own
/// sandbox and can't touch the installed app's preferences or window state.
enum PreviewMode {
    #if DEBUG
    static let isActive = CommandLine.arguments.contains("-preview")
        && Bundle.main.bundleIdentifier?.hasSuffix(".preview") == true
    #else
    static let isActive = false
    #endif
    static var launchBehavior: SceneLaunchBehavior { isActive ? .presented : .suppressed }

    #if DEBUG
    /// Every run starts from empty preferences (its own ".preview" ones).
    /// Leftovers from an earlier run can stop macOS from opening the windows.
    static func startClean() {
        guard isActive, let domain = Bundle.main.bundleIdentifier else { return }
        UserDefaults.standard.removePersistentDomain(forName: domain)
    }

    /// Phases: idle, pomodoro, focus, suggested, break, and empty (deletes the
    /// demo tasks, so put it last).
    @MainActor static func run(store: AppStore) async {
        let args = CommandLine.arguments
        let spec = args.firstIndex(of: "-shots").map { args[$0 + 1] } ?? "purple/frosted/light/idle"
        let only = args.firstIndex(of: "-only").map { args[$0 + 1].split(separator: ",").map(String.init) }
        let folder = FileManager.default.temporaryDirectory.appending(path: "preview", directoryHint: .isDirectory)
        try? FileManager.default.removeItem(at: folder)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        try? await Task.sleep(for: .seconds(1.5))
        // A menu-bar app is often refused focus, and inactive windows draw
        // their buttons grey.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        for (index, shot) in spec.split(separator: ";").enumerated() {
            let parts = shot.split(separator: "/").map(String.init)
            guard parts.count == 4 else { continue }
            store.setTheme(ThemeOption(storedValue: parts[0]))
            store.setGlass(GlassLevel(storedValue: parts[1]))
            store.settings.appearance = AppearancePreference(rawValue: parts[2]) ?? .system
            store.updateSettings()
            apply(phase: parts[3], to: store)
            try? await Task.sleep(for: .seconds(1.2))
            for window in NSApp.windows where window.isVisible && window.level != .statusBar {
                guard only?.contains(window.title.lowercased()) ?? true else { continue }
                // Floating, stationary windows are left alone by Stage Manager,
                // which would otherwise shrink them to thumbnails.
                window.level = .floating
                window.collectionBehavior = [.stationary, .canJoinAllSpaces]
                // Sharp (2x) pictures: move to a Retina screen if one is attached.
                if let retina = NSScreen.screens.first(where: { $0.backingScaleFactor == 2 }) {
                    window.setFrameTopLeftPoint(NSPoint(x: retina.visibleFrame.minX + 40, y: retina.visibleFrame.maxY))
                }
                NSApp.activate(ignoringOtherApps: true)
                window.makeKeyAndOrderFront(nil)
                let backdrop = args.contains("-backdrop") ? Self.backdrop(behind: window) : nil
                try? await Task.sleep(for: .seconds(1))
                defer { backdrop?.close() }
                let name = "\(index)-\(parts.joined(separator: "-"))-\(window.title.lowercased()).png"
                try? capture([window, backdrop].compactMap { $0 })?.write(to: folder.appending(path: name))
            }
        }
        print("preview written to \(folder.path())")
        NSApp.terminate(nil)
    }

    @MainActor private static func apply(phase: String, to store: AppStore) {
        let timer = store.timer
        timer.reset()
        store.setMode(phase == "pomodoro" ? .pomodoro : .flowmodoro)
        let task = store.settings.selectedTaskID
        let earlier = Date.now.addingTimeInterval(-(24 * 60 + 18))
        switch phase {
        case "focus":
            timer.startFocus(taskID: task, mode: .flowmodoro, now: earlier)
        case "suggested", "break":
            timer.startFocus(taskID: task, mode: .flowmodoro, now: earlier)
            timer.stop()
            if phase == "break" { timer.startSuggestedBreak(now: .now.addingTimeInterval(-60)) }
        case "empty":
            store.tasks.forEach(store.deleteTask)
        default:
            break
        }
    }

    @MainActor private static func backdrop(behind window: NSWindow) -> NSWindow {
        let wallpaper = ZStack {
            LinearGradient(colors: [.pink, .orange, .yellow, .green, .cyan, .blue, .purple], startPoint: .topLeading, endPoint: .bottomTrailing)
            VStack(spacing: 30) {
                ForEach(0..<12, id: \.self) { _ in
                    Text("WALLPAPER ● WALLPAPER ● WALLPAPER").font(.system(size: 30, weight: .black)).fixedSize()
                }
            }
            .foregroundStyle(.black)
            .rotationEffect(.degrees(-18))
        }
        let backdrop = NSWindow(contentRect: window.frame.insetBy(dx: -30, dy: -30), styleMask: .borderless, backing: .buffered, defer: false)
        backdrop.isReleasedWhenClosed = false
        backdrop.contentView = NSHostingView(rootView: wallpaper)
        backdrop.level = window.level
        backdrop.collectionBehavior = window.collectionBehavior
        backdrop.order(.below, relativeTo: window.windowNumber)
        return backdrop
    }

    /// The CGWindowList capture calls are gone from the SDK but still answer
    /// for a process's own windows; ScreenCaptureKit would need permission.
    /// Windows are listed front to back.
    @MainActor private static func capture(_ windows: [NSWindow]) -> Data? {
        typealias Capture = @convention(c) (CGRect, CFArray, UInt32) -> Unmanaged<CGImage>?
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImageFromArray") else { return nil }
        var ids = windows.map { UnsafeRawPointer(bitPattern: $0.windowNumber) }
        guard let array = CFArrayCreate(nil, &ids, ids.count, nil) else { return nil }
        // 9 = ignore the shadow, full resolution.
        let image = unsafeBitCast(symbol, to: Capture.self)(.null, array, 9)?.takeRetainedValue()
        return image.flatMap { NSBitmapImageRep(cgImage: $0).representation(using: .png, properties: [:]) }
    }
    #endif
}
