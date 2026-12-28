# Ghbdtn

Нативный сверхлёгкий open-source (MIT) переключатель раскладки клавиатуры RU/EN для macOS на Apple Silicon (`arm64`), написанный с нуля на Swift.

> Native, ultra-lightweight open-source (MIT) RU/EN keyboard layout switcher for macOS on Apple Silicon (`arm64`), written from scratch in Swift.

---

## 🔒 Безопасность и приватность / Security & Privacy

- **Строго локально (100% Offline):** программа не совершает **ни одного сетевого запроса вовне** (в коде нет `URLSession`, сетевых сокетов, аналитики, телеметрии и автоапдейтеров). Всё работает исключительно локально на вашем Mac.
- **Защита паролей:** при активном защищённом вводе (`IsSecureEventInputEnabled()` или `AXSecureTextField`) перехватчик немедленно сбрасывает буфер и полностью игнорирует ввод. Пароли никогда не попадают в память, правила или логи.
- **Открытый исходный код (MIT):** весь код написан с нуля без использования ресурсов сторонних проприетарных продуктов.

> - **100% Offline & Zero Network Requests:** Ghbdtn makes **zero outbound network requests** (no `URLSession`, no sockets, no telemetry, no analytics, no auto-updaters). Everything runs strictly locally on your Mac.
> - **Password Field Protection:** Whenever macOS secure input (`IsSecureEventInputEnabled()` or `AXSecureTextField`) is active, Ghbdtn immediately clears its word buffer and skips all processing and logging. Passwords never touch memory, rules, or logs.
> - **Clean MIT Open Source:** Built from scratch without any third-party proprietary binaries or assets.

---

## ✨ Возможности / Features (Beta 1)

- **Нативный `arm64` бинарник (`macOS 14+`):** без Rosetta 2, без Electron, без ИИ-комбайнов.
- **Устойчивый `CGEventTap`:** авто-восстановление после таймаута (`tapDisabledByTimeout`) и выхода Mac из сна (`NSWorkspace.didWakeNotification`).
- **Умная конвертация целых предложений:** при нажатии хоткея (`⌥ Option` по умолчанию) анализирует каждое слово отдельно, сохраняя валидные английские/русские слова и исправляя только ошибочные.
- **Настраиваемый хоткей (`1x / 2x / 3x`):** выбор клавиши-модификатора (`Option`, `Shift`, `Control`, `Command`, `Fn`) и количества нажатий (`1x`, `2x`, `3x`) в окне ожидания (`~350 мс`).
- **3-секундный откат с обучением:** нажатие хоткея в течение `3` сек после автозамены возвращает исходное слово и добавляет его в словарь исключений.
- **Миграция из Punto Switcher:** импорт личных правил из `~/Library/Preferences/ru.yandex.punto.plist` в `~/Library/Application Support/Ghbdtn/rules.json`.

> - **Native `arm64` binary (`macOS 14+`):** no Rosetta 2, no Electron, no bloated AI bundles.
> - **Resilient `CGEventTap`:** automatic recovery from `tapDisabledByTimeout` and macOS sleep/wake (`NSWorkspace.didWakeNotification`).
> - **Smart mixed-language sentence conversion:** pressing the hotkey (`⌥ Option` by default) evaluates each word individually, preserving valid EN/RU words and converting only mistyped ones.
> - **Configurable hotkey (`1x / 2x / 3x`):** choose modifier (`Option`, `Shift`, `Control`, `Command`, `Fn`) and tap count (`1x`, `2x`, `3x`).
> - **3-second undo & auto-learn:** pressing the hotkey within `3` seconds of an auto-switch reverts the word and adds it to your local exceptions dictionary.
> - **Punto Switcher migration:** imports personal rules from `~/Library/Preferences/ru.yandex.punto.plist` into `~/Library/Application Support/Ghbdtn/rules.json`.

---

## 📦 Установка / Installation

### Вариант 1: Homebrew (рекомендуется / recommended)

```bash
brew install --cask PaulCoffe/tap/ghbdtn
```

Homebrew автоматически снимет карантин Gatekeeper. После установки запустите `Ghbdtn` и выдайте права **Универсальный доступ** (*Системные настройки -> Конфиденциальность и безопасность -> Универсальный доступ*).

### Вариант 2: Установочный образ `.dmg` / Manual `.dmg`

1. Скачайте `Ghbdtn-v0.1.0-beta.1-arm64.dmg` со страницы [Releases](../../releases) и перетащите `Ghbdtn.app` в **Программы (Applications)**.
2. Поскольку бета-версия подписана локальной ad-hoc подписью (без платного сертификата Apple Developer), при предупреждении Gatekeeper выполните в Терминале одну команду:
   ```bash
   xattr -cr /Applications/Ghbdtn.app
   ```
3. Запустите `Ghbdtn` и выдайте права **Универсальный доступ**.

### Сборка из исходников / Build from source

```bash
swift run --arch arm64 GhbdtnSelfTest
./scripts/build_app.sh
./scripts/build_dmg.sh
```

## Лицензия / License

MIT License.
