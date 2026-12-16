import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        Form {
            Section {
                ThemePicker()
                Picker("Transparency", selection: Binding(get: { store.glass }, set: store.setGlass)) {
                    ForEach(GlassLevel.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .disabled(reduceTransparency)
                Picker("Appearance", selection: Binding(get: { store.settings.appearance }, set: { store.settings.appearance = $0; store.updateSettings() })) {
                    ForEach(AppearancePreference.allCases) { Text($0.rawValue.capitalized).tag($0) }
                }
                .pickerStyle(.segmented)
            } header: {
                Text("Look")
            } footer: {
                if reduceTransparency { Text("Reduce Transparency is on in System Settings, so windows stay solid.") }
            }
            Section("General") {
                Toggle("Launch at Login", isOn: Binding(get: { store.loginItemService.isEnabled }, set: store.setLaunchAtLogin))
                Toggle("Notifications", isOn: Binding(get: { store.settings.notificationsEnabled }, set: { store.settings.notificationsEnabled = $0; store.updateSettings() }))
                Toggle("Sounds", isOn: Binding(get: { store.settings.soundEnabled }, set: {
                    store.settings.soundEnabled = $0
                    if !$0 { SoundService.stopAlarm() }
                    store.updateSettings()
                }))
            }
            Section("Focus") {
                Picker("Default mode", selection: Binding(get: { store.settings.selectedMode }, set: store.setMode)) {
                    ForEach(FocusMode.allCases) { Text($0.title).tag($0) }
                }
                LabeledContent("Flowmodoro break ratio") {
                    Stepper(value: Binding(get: { store.settings.flowBreakRatio }, set: { store.settings.flowBreakRatio = max(1, $0); store.updateSettings() }), in: 1...20, step: 1) {
                        Text("1:\(Int(store.settings.flowBreakRatio))").monospacedDigit()
                    }
                }
                Toggle("Auto-start Flowmodoro break", isOn: Binding(get: { store.settings.flowAutoStartBreak }, set: { store.settings.flowAutoStartBreak = $0; store.updateSettings() }))
                PomodoroConfigFields()
                Toggle("Show Pause button", isOn: Binding(get: { store.settings.showPauseButton }, set: { store.settings.showPauseButton = $0; store.updateSettings() }))
                LabeledContent("Daily goal") {
                    DurationStepper(
                        value: Binding(get: { store.settings.dailyFocusGoal }, set: { store.settings.dailyFocusGoal = $0; store.updateSettings() }),
                        range: 5 * 60...8 * 60 * 60, step: 5 * 60
                    )
                }
            }
            Section {
                LabeledContent("Folder") {
                    HStack(spacing: 8) {
                        Text(store.backupFolderName ?? "Not chosen").foregroundStyle(.secondary)
                        Button("Choose…", action: chooseBackupFolder)
                    }
                }
                // A plain string, not Text(date, style: .relative): that one
                // re-renders every second while Settings is open.
                LabeledContent("Last backup", value: store.lastBackupAt?.formatted(.relative(presentation: .named)) ?? "Never")
                if let error = store.backupError {
                    Text(error).font(.caption).foregroundStyle(.red)
                }
                HStack {
                    Button("Back Up Now") { store.backUpNow() }
                        .disabled(store.backupFolderName == nil)
                    Spacer()
                    Button("Restore from Backup…", action: restoreFromBackup)
                        .disabled(store.timer.isActive)
                        .help(store.timer.isActive ? "Stop the timer before restoring." : "")
                }
            } header: {
                Text("Backup")
            } footer: {
                Text("Saved after every change. A folder in iCloud Drive keeps your history if this Mac is reset.")
            }
        }
        .formStyle(.grouped).scrollContentBackground(.hidden).padding().navigationTitle("Settings").frame(width: 520, height: 760)
    }

    private func chooseBackupFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = "Use This Folder"
        panel.message = "Choose where Flowmodora keeps its backups. A folder in iCloud Drive survives a reset of this Mac."
        panel.directoryURL = store.backupFolderURL ?? Backups.iCloudDriveURL
        guard panel.runModal() == .OK, let url = panel.url else { return }
        store.chooseBackupFolder(url)
    }

    private func restoreFromBackup() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.prompt = "Restore"
        panel.directoryURL = store.backupFolderURL
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let file = try Backups.read(from: url)
            let alert = NSAlert()
            alert.messageText = "Restore this backup?"
            alert.informativeText = "This replaces all tasks, sessions and settings with the backup from \(file.exportedAt.formatted(date: .abbreviated, time: .shortened)): \(file.tasks.count) tasks and \(file.sessions.count) sessions."
            alert.addButton(withTitle: "Restore")
            alert.addButton(withTitle: "Cancel")
            alert.buttons.first?.hasDestructiveAction = true
            guard alert.runModal() == .alertFirstButtonReturn else { return }
            try store.restore(file)
        } catch {
            NSAlert(error: error).runModal()
        }
    }
}

struct DurationStepper: View {
    @Binding var value: TimeInterval
    var range: ClosedRange<TimeInterval> = 60...7200
    var step: TimeInterval = 60
    var body: some View { Stepper(value: $value, in: range, step: step) { Text(formatDuration(value)) } }
}
