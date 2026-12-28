import Carbon
import GhbdtnCore
import SwiftUI

struct SettingsAndGuideView: View {
    @ObservedObject var state: AppState
    @State private var newException = ""
    @State private var newBundleID = ""
    @State private var searchException = ""

    var body: some View {
        TabView {
            generalTab
                .tabItem { Label("Основные", systemImage: "gearshape") }

            hotkeyTab
                .tabItem { Label("Хоткей и нажатия", systemImage: "keyboard") }

            exceptionsTab
                .tabItem { Label("Исключения и импорт", systemImage: "list.bullet.rectangle") }

            guideTab
                .tabItem { Label("Инструкция", systemImage: "book") }
        }
        .padding(16)
        .frame(width: 640, height: 480)
    }

    private var generalTab: some View {
        Form {
            Section("Состояние перехватчика") {
                HStack {
                    Circle()
                        .fill(state.isTapActive ? Color.green : Color.orange)
                        .frame(width: 10, height: 10)
                    Text(state.isTapActive ? "Перехватчик клавиш активен" : "Ожидает прав Универсального доступа")
                    Spacer()
                    Button("Проверить / Запустить") {
                        state.startMonitoring()
                    }
                    if !state.isAccessibilityTrusted {
                        Button("Выдать права...") {
                            state.requestAccessibilityPermission()
                        }
                    }
                }
                if let preview = state.lastSwitchPreview {
                    Text("Последняя автозамена: \(preview)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Автопереключение") {
                Toggle("Включить автоматическое переключение раскладки", isOn: $state.settings.autoSwitchEnabled)
                    .onChange(of: state.settings.autoSwitchEnabled) { state.saveSettings() }

                Picker("Русская раскладка", selection: $state.settings.russianVariant) {
                    ForEach(RussianLayoutVariant.allCases, id: \.self) { variant in
                        Text(variant.displayName).tag(variant)
                    }
                }
                .onChange(of: state.settings.russianVariant) { state.saveSettings() }

                Toggle("Безопасный режим через буфер обмена (для Electron)", isOn: $state.settings.safeClipboardFallback)
                    .onChange(of: state.settings.safeClipboardFallback) { state.saveSettings() }

                Toggle("Бета-лог слов (~/Library/Logs/Ghbdtn.log, без паролей)", isOn: $state.settings.debugWordLogging)
                    .onChange(of: state.settings.debugWordLogging) { state.saveSettings() }

                HStack {
                    Text("Окно отмены после автозамены: \(String(format: "%.1f", state.settings.undoWindowSeconds)) сек")
                    Slider(value: $state.settings.undoWindowSeconds, in: 1.0...6.0, step: 0.5)
                        .onChange(of: state.settings.undoWindowSeconds) { state.saveSettings() }
                }
            }
        }
        .formStyle(.grouped)
    }

    private var hotkeyTab: some View {
        Form {
            Section("Клавиша ручной замены и отмены") {
                Toggle("Использовать комбинацию клавиш вместо одиночного модификатора", isOn: $state.settings.hotkey.useCombo)
                    .onChange(of: state.settings.hotkey.useCombo) { state.saveSettings() }

                if !state.settings.hotkey.useCombo {
                    Picker("Клавиша-модификатор", selection: $state.settings.hotkey.modifier) {
                        ForEach(ModifierHotkey.allCases, id: \.self) { mod in
                            Text(mod.displayName).tag(mod)
                        }
                    }
                    .onChange(of: state.settings.hotkey.modifier) { state.saveSettings() }

                    Picker("Количество нажатий", selection: $state.settings.hotkey.tapCount) {
                        Text("1x (одиночное нажатие)").tag(1)
                        Text("2x (двойное нажатие)").tag(2)
                        Text("3x (тройное нажатие)").tag(3)
                    }
                    .onChange(of: state.settings.hotkey.tapCount) { state.saveSettings() }

                    if state.settings.hotkey.tapCount > 1 {
                        Stepper(
                            "Окно ожидания мультиклика: \(state.settings.hotkey.tapWindowMs) мс",
                            value: $state.settings.hotkey.tapWindowMs,
                            in: 150...800,
                            step: 50
                        )
                        .onChange(of: state.settings.hotkey.tapWindowMs) { state.saveSettings() }
                    }
                } else {
                    Text("Комбинация по умолчанию: ⌥ Option + Space (можно расширить в конфиге rules.json)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Button("Установить ⌥ Option + Space") {
                        state.settings.hotkey.comboKeyCode = UInt16(kVK_Space)
                        state.settings.hotkey.comboModifierMask = CGEventFlags.maskAlternate.rawValue
                        state.saveSettings()
                    }
                }
            }

            Section("Как работает умный хоткей") {
                Text("1. В течение \(String(format: "%.1f", state.settings.undoWindowSeconds)) сек после автозамены: откатывает слово назад и запоминает его в исключения.")
                Text("2. В обычном тексте или при выделении фрагмента: переводит последнее слово или выделение в другую раскладку.")
                Text("3. При использовании модификатора в сочетании (например, ⌥ + Backspace) хоткей не срабатывает.")
            }
            .font(.callout)
            .foregroundStyle(.secondary)
        }
        .formStyle(.grouped)
    }

    private var exceptionsTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Button("Импортировать правила из Punto Switcher") {
                    state.importFromPunto()
                }
                if let msg = state.lastImportMessage {
                    Text(msg)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

            HStack(spacing: 16) {
                VStack(alignment: .leading) {
                    Text("Слова-исключения (\(state.exceptions.count + state.autoLearnedExceptions.count))")
                        .font(.headline)
                    HStack {
                        TextField("Добавить слово...", text: $newException)
                            .textFieldStyle(.roundedBorder)
                        Button("Добавить") {
                            state.addException(newException)
                            newException = ""
                        }
                        .disabled(newException.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    TextField("Поиск...", text: $searchException)
                        .textFieldStyle(.roundedBorder)

                    List {
                        ForEach(filteredExceptions, id: \.self) { word in
                            HStack {
                                Text(word)
                                Spacer()
                                Button(role: .destructive) {
                                    state.removeException(word)
                                } label: {
                                    Image(systemName: "trash")
                                }
                                .buttonStyle(.borderless)
                            }
                        }
                    }
                }

                VStack(alignment: .leading) {
                    Text("Исключенные приложения (Bundle ID)")
                        .font(.headline)
                    HStack {
                        TextField("com.example.app", text: $newBundleID)
                            .textFieldStyle(.roundedBorder)
                        Button("Добавить") {
                            let trimmed = newBundleID.trimmingCharacters(in: .whitespacesAndNewlines)
                            if !trimmed.isEmpty && !state.settings.excludedBundleIDs.contains(trimmed) {
                                state.settings.excludedBundleIDs.append(trimmed)
                                state.saveSettings()
                                newBundleID = ""
                            }
                        }
                    }
                    List {
                        ForEach(state.settings.excludedBundleIDs, id: \.self) { bid in
                            HStack {
                                Text(bid)
                                    .font(.caption.monospaced())
                                Spacer()
                                Button(role: .destructive) {
                                    state.settings.excludedBundleIDs.removeAll { $0 == bid }
                                    state.saveSettings()
                                } label: {
                                    Image(systemName: "trash")
                                }
                                .buttonStyle(.borderless)
                            }
                        }
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }

    private var filteredExceptions: [String] {
        let all = Array(Set(state.exceptions + state.autoLearnedExceptions)).sorted()
        let q = searchException.trimmingCharacters(in: .whitespaces).lowercased()
        if q.isEmpty { return all }
        return all.filter { $0.contains(q) }
    }

    private var guideTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Инструкция по Ghbdtn")
                    .font(.title2.bold())

                GroupBox("1. Выдача прав macOS") {
                    Text("Для перехвата и замены символов откройте Системные настройки -> Конфиденциальность и безопасность -> Универсальный доступ (и Мониторинг ввода при запросе) и включите Ghbdtn. Без этих прав macOS блокирует CGEventTap.")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                GroupBox("2. Хоткей и мультиклик (1x / 2x / 3x)") {
                    Text("По умолчанию работает одиночное нажатие ⌥ Option без других клавиш. Во вкладке «Хоткей и нажатия» можно выбрать Shift, Control, Command, Fn или 2x/3x нажатия (окно ожидания по умолчанию 350 мс). Если зажать модификатор вместе с обычной клавишей (например ⌥ + Backspace), замена не сработает.")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                GroupBox("3. Умная отмена и словарь исключений") {
                    Text("Если Ghbdtn автоматически переключил слово, а вы этого не хотели: нажмите хоткей в течение 3 секунд. Программа вернет исходное слово, переключит раскладку обратно и навсегда добавит слово в исключения.")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                GroupBox("4. Импорт из Punto Switcher") {
                    Text("Во вкладке «Исключения и импорт» кнопка импорта читает ваш старый ~/Library/Preferences/ru.yandex.punto.plist (userRulesDictionary и undoDictionary) и переносит слова в локальный файл ~/Library/Application Support/Ghbdtn/rules.json.")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(4)
        }
    }
}
