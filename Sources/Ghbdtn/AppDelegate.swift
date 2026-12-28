import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private let state = AppState()
    private var settingsWindow: NSWindow?

    private var statusMenuItem: NSMenuItem!
    private var autoSwitchMenuItem: NSMenuItem!

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        setupMenuBar()
        state.startMonitoring()

        // Open guide/settings on first launch if Accessibility is not yet granted
        if !state.isAccessibilityTrusted {
            openSettingsWindow()
        }
    }

    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = StatusIcon.makeMenuBarIcon(isActive: false)
            button.imagePosition = .imageOnly
            button.toolTip = "Ghbdtn: переключатель раскладки"
        }

        let menu = NSMenu()
        statusMenuItem = NSMenuItem(title: "Статус: запуск...", action: nil, keyEquivalent: "")
        statusMenuItem.isEnabled = false
        menu.addItem(statusMenuItem)

        menu.addItem(.separator())

        autoSwitchMenuItem = NSMenuItem(
            title: "Автопереключение",
            action: #selector(toggleAutoSwitch),
            keyEquivalent: ""
        )
        autoSwitchMenuItem.target = self
        menu.addItem(autoSwitchMenuItem)

        let settingsItem = NSMenuItem(
            title: "Настройки и Инструкция...",
            action: #selector(openSettingsWindow),
            keyEquivalent: ","
        )
        settingsItem.target = self
        menu.addItem(settingsItem)

        let checkPermsItem = NSMenuItem(
            title: "Проверить права доступа",
            action: #selector(checkPermissions),
            keyEquivalent: ""
        )
        checkPermsItem.target = self
        menu.addItem(checkPermsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "Выход",
            action: #selector(quitApp),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        menu.delegate = self
        updateMenuItems()
    }

    private func updateMenuItems() {
        let activeText = state.isTapActive ? "Активен" : "Требуются права доступа"
        statusMenuItem.title = "Статус: \(activeText)"
        autoSwitchMenuItem.state = state.settings.autoSwitchEnabled ? .on : .off
        if let button = statusItem.button {
            button.image = StatusIcon.makeMenuBarIcon(isActive: state.isTapActive)
            button.title = ""
        }
    }

    @objc private func toggleAutoSwitch() {
        state.settings.autoSwitchEnabled.toggle()
        state.saveSettings()
        updateMenuItems()
    }

    @objc private func checkPermissions() {
        state.startMonitoring()
        if !state.isAccessibilityTrusted {
            state.requestAccessibilityPermission()
        }
        updateMenuItems()
    }

    @objc func openSettingsWindow() {
        if settingsWindow == nil {
            let hosting = NSHostingController(rootView: SettingsAndGuideView(state: state))
            let window = NSWindow(contentViewController: hosting)
            window.title = "Ghbdtn: настройки и инструкция"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.center()
            window.isReleasedWhenClosed = false
            self.settingsWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}

extension AppDelegate: NSMenuDelegate {
    func menuWillOpen(_ menu: NSMenu) {
        updateMenuItems()
    }
}
