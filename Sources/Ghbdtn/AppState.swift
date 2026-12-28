import AppKit
import ApplicationServices
import Combine
import Foundation
import GhbdtnCore

@MainActor
final class AppState: ObservableObject {
    let rulesStore: RulesStore
    let eventTapService: EventTapService

    @Published var isTapActive = false
    @Published var isAccessibilityTrusted = AXIsProcessTrusted()
    @Published var settings: GhbdtnSettings
    @Published var exceptions: [String]
    @Published var autoLearnedExceptions: [String]
    @Published var lastImportMessage: String?
    @Published var lastSwitchPreview: String?

    init(rulesStore: RulesStore = RulesStore()) {
        self.rulesStore = rulesStore
        self.eventTapService = EventTapService(rulesStore: rulesStore)
        self.settings = rulesStore.data.settings
        self.exceptions = rulesStore.data.exceptions
        self.autoLearnedExceptions = rulesStore.data.autoLearnedExceptions

        self.eventTapService.onStatusChanged = { [weak self] active in
            Task { @MainActor in
                self?.isTapActive = active
                self?.isAccessibilityTrusted = AXIsProcessTrusted()
            }
        }
        self.eventTapService.onWordAutoSwitched = { [weak self] from, to in
            Task { @MainActor in
                self?.lastSwitchPreview = "\(from) -> \(to)"
                self?.refreshExceptions()
            }
        }
    }

    func startMonitoring() {
        isAccessibilityTrusted = AXIsProcessTrusted()
        let listenTrusted = CGPreflightListenEventAccess()
        diagLog("startMonitoring: AXIsProcessTrusted=\(isAccessibilityTrusted), CGPreflightListenEventAccess=\(listenTrusted)")
        if isAccessibilityTrusted {
            isTapActive = eventTapService.start()
        } else {
            isTapActive = false
        }
    }

    private func diagLog(_ msg: String) {
        let logURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/Ghbdtn.log")
        let line = "[\(ISO8601DateFormatter().string(from: Date()))] \(msg)\n"
        if let data = line.data(using: .utf8) {
            if FileManager.default.fileExists(atPath: logURL.path),
               let fh = try? FileHandle(forWritingTo: logURL) {
                fh.seekToEndOfFile()
                fh.write(data)
                try? fh.close()
            } else {
                try? data.write(to: logURL)
            }
        }
    }

    func requestAccessibilityPermission() {
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(opts)
        _ = CGRequestListenEventAccess()
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    func saveSettings() {
        rulesStore.updateSettings { $0 = settings }
    }

    func refreshExceptions() {
        exceptions = rulesStore.data.exceptions
        autoLearnedExceptions = rulesStore.data.autoLearnedExceptions
    }

    func addException(_ word: String) {
        rulesStore.addException(word, autoLearned: false)
        refreshExceptions()
    }

    func removeException(_ word: String) {
        rulesStore.removeException(word)
        refreshExceptions()
    }

    func importFromPunto() {
        let plistURL = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Preferences/ru.yandex.punto.plist")
        guard FileManager.default.fileExists(atPath: plistURL.path) else {
            lastImportMessage = "Файл ru.yandex.punto.plist не найден."
            return
        }
        do {
            let result = try rulesStore.importFromPuntoPlist(at: plistURL)
            refreshExceptions()
            lastImportMessage = "Импортировано новых: \(result.importedCount) (всего исключений: \(result.totalCount))."
        } catch {
            lastImportMessage = "Ошибка импорта: \(error.localizedDescription)"
        }
    }
}
