# Ghbdtn

Нативный сверхлёгкий open-source (MIT) переключатель раскладки клавиатуры RU/EN для macOS на Apple Silicon (`arm64`), написанный с нуля на Swift.

> Native lightweight open-source (MIT) RU/EN keyboard layout switcher for macOS on Apple Silicon (`arm64`), written from scratch in Swift.

## Возможности (MVP)

- **Нативный бинарник `arm64` (`macOS 14+`)**: без Rosetta 2, без Electron, без ИИ-комбайнов и без порчи буфера обмена.
- **Устойчивый `CGEventTap`**: авто-восстановление при `tapDisabledByTimeout` и после выхода Mac из сна (`NSWorkspace.didWakeNotification`).
- **Умный настраиваемый хоткей (`1x / 2x / 3x`)**:
  - Из коробки: одиночное нажатие `⌥ Option` (без других клавиш).
  - В настройках: выбор модификатора (`Option`, `Shift`, `Control`, `Command`, `Fn`) и количества нажатий (`1x`, `2x`, `3x`) с настраиваемым окном (`~350 мс`).
  - Нажатие в течение `3` сек после автопереключения откатывает слово и добавляет его в словарь исключений; в обычном тексте или при выделении переводит раскладку.
- **Защита паролей и приложений**: пауза в полях паролей (`AXSecureTextField` / `IsSecureEventInputEnabled`), исключения для терминалов и IDE (`Terminal`, `iTerm2`, `Ghostty`, `VS Code`, `Cursor`, `Antigravity`, `Xcode`).
- **Миграция из Punto Switcher**: импорт личных правил из `~/Library/Preferences/ru.yandex.punto.plist` в `~/Library/Application Support/Ghbdtn/rules.json`.
- **Встроенная инструкция** прямо в окне настроек.

## Сборка и запуск

```bash
swift test
./scripts/build_app.sh
open Ghbdtn.app
```

При первом запуске выдайте приложению права **Универсальный доступ** (*Системные настройки -> Конфиденциальность и безопасность -> Универсальный доступ*).

## Лицензия

MIT License. Весь код написан с нуля без использования ресурсов сторонних проприетарных продуктов.
