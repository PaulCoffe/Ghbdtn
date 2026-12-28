import AppKit
import ApplicationServices
import Carbon
import Foundation
import GhbdtnCore

final class TextReplacer {
    /// Magic userData tag to prevent EventTap from re-processing our own synthetic keystrokes.
    static let syntheticEventMarker: Int64 = 0x47484244544E // "GHBDTN"

    /// Replaces `deleteCount` characters before the cursor with `replacement`, optionally appending a trailing character (e.g. space).
    func replaceWord(
        deleteCount: Int,
        with replacement: String,
        trailingUnicode: String? = nil,
        trailingKeyFlags: CGEventFlags = [],
        targetLayout: KeyboardLayoutType,
        russianVariant: RussianLayoutVariant,
        useClipboardFallback: Bool
    ) {
        guard let source = CGEventSource(stateID: .hidSystemState) else { return }

        // 0. Switch system input source immediately so user's next keystrokes arrive in target layout
        if Thread.isMainThread {
            InputSourceManager.shared.selectLayout(targetLayout, preferredRussian: russianVariant)
        } else {
            DispatchQueue.main.async {
                InputSourceManager.shared.selectLayout(targetLayout, preferredRussian: russianVariant)
            }
        }

        // 1. Delete original characters (tiny delay prevents Electron/Chromium from dropping backspaces)
        for _ in 0..<deleteCount {
            postKey(keyCode: CGKeyCode(kVK_Delete), flags: [], source: source)
            usleep(400)
        }
        if deleteCount > 0 {
            usleep(1000)
        }

        // 2. Insert replacement text (direct CGEvent Unicode by default, clipboard only if explicitly enabled)
        if useClipboardFallback {
            pasteViaClipboardWithRestore(replacement + (trailingUnicode ?? ""), source: source)
        } else {
            postUnicodeString(replacement, source: source)
            if let trailing = trailingUnicode {
                if trailing == "\n" {
                    postKey(keyCode: CGKeyCode(kVK_Return), flags: trailingKeyFlags, source: source)
                } else if trailing == "\t" {
                    postKey(keyCode: CGKeyCode(kVK_Tab), flags: trailingKeyFlags, source: source)
                } else {
                    postUnicodeString(trailing, source: source)
                }
            }
        }
    }

    /// Reads selected text via Accessibility API (returns nil if unavailable or empty).
    func selectedTextViaAccessibility() -> String? {
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
        let appElement = AXUIElementCreateApplication(app.processIdentifier)

        var focusedRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appElement, kAXFocusedUIElementAttribute as CFString, &focusedRef) == .success,
              let focusedElement = focusedRef else {
            return nil
        }

        var selectedRef: CFTypeRef?
        let axElement = focusedElement as! AXUIElement
        guard AXUIElementCopyAttributeValue(axElement, kAXSelectedTextAttribute as CFString, &selectedRef) == .success,
              let selected = selectedRef as? String,
              !selected.isEmpty else {
            return nil
        }
        return selected
    }

    func replaceSelection(
        convertedText: String,
        targetLayout: KeyboardLayoutType,
        russianVariant: RussianLayoutVariant,
        useClipboardFallback: Bool
    ) {
        guard let source = CGEventSource(stateID: .hidSystemState) else { return }
        if useClipboardFallback {
            pasteViaClipboardWithRestore(convertedText, source: source)
        } else {
            postUnicodeString(convertedText, source: source)
        }
        DispatchQueue.main.async {
            InputSourceManager.shared.selectLayout(targetLayout, preferredRussian: russianVariant)
        }
    }

    /// Fallback for apps that don't expose AXSelectedText: Cmd+C -> convert -> Cmd+V -> restore clipboard.
    func copyConvertPasteSelection(
        variant: RussianLayoutVariant,
        converter: @escaping (String) -> (converted: String, targetLayout: KeyboardLayoutType),
        completion: @escaping (KeyboardLayoutType?) -> Void
    ) {
        guard let source = CGEventSource(stateID: .hidSystemState) else {
            completion(nil)
            return
        }

        let pb = NSPasteboard.general
        let savedItems = snapshotPasteboard(pb)
        let prevChangeCount = pb.changeCount

        // Cmd+C
        postKey(keyCode: CGKeyCode(kVK_ANSI_C), flags: .maskCommand, source: source)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
            guard let self = self else { return }
            guard pb.changeCount != prevChangeCount,
                  let copied = pb.string(forType: .string),
                  !copied.isEmpty else {
                self.restorePasteboard(pb, items: savedItems)
                completion(nil)
                return
            }

            let (converted, targetLayout) = converter(copied)
            pb.clearContents()
            pb.setString(converted, forType: .string)

            // Cmd+V
            self.postKey(keyCode: CGKeyCode(kVK_ANSI_V), flags: .maskCommand, source: source)
            InputSourceManager.shared.selectLayout(targetLayout, preferredRussian: variant)

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                self.restorePasteboard(pb, items: savedItems)
                completion(targetLayout)
            }
        }
    }

    func isElectronFrontmostApp() -> Bool {
        guard let bid = NSWorkspace.shared.frontmostApplication?.bundleIdentifier else { return false }
        let electronIDs: Set<String> = [
            "com.google.antigravity",
            "com.microsoft.VSCode",
            "com.todesktop.230313mzl4w4u92",
            "md.obsidian",
            "com.tinyspeck.slackmacgap",
            "com.hnc.Discord"
        ]
        return electronIDs.contains(bid)
    }

    private func postKey(keyCode: CGKeyCode, flags: CGEventFlags, source: CGEventSource) {
        guard let down = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false) else {
            return
        }
        down.flags = flags
        up.flags = flags
        down.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventMarker)
        up.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventMarker)
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
    }

    private func postUnicodeString(_ text: String, source: CGEventSource) {
        // Send in small chunks (up to 16 UTF-16 code units) for maximum app compatibility
        let utf16 = Array(text.utf16)
        let chunkSize = 16
        var offset = 0

        while offset < utf16.count {
            let end = min(offset + chunkSize, utf16.count)
            var chunk = Array(utf16[offset..<end])
            if let down = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: true),
               let up = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: false) {
                down.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: &chunk)
                up.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: &chunk)
                down.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventMarker)
                up.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventMarker)
                down.post(tap: .cghidEventTap)
                up.post(tap: .cghidEventTap)
            }
            offset = end
        }
    }

    private func pasteViaClipboardWithRestore(_ text: String, source: CGEventSource) {
        let pb = NSPasteboard.general
        let savedItems = snapshotPasteboard(pb)
        pb.clearContents()
        pb.setString(text, forType: .string)

        postKey(keyCode: CGKeyCode(kVK_ANSI_V), flags: .maskCommand, source: source)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
            self?.restorePasteboard(pb, items: savedItems)
        }
    }

    private func snapshotPasteboard(_ pb: NSPasteboard) -> [[NSPasteboard.PasteboardType: Data]] {
        guard let items = pb.pasteboardItems else { return [] }
        return items.map { item in
            var dict: [NSPasteboard.PasteboardType: Data] = [:]
            for type in item.types {
                if let data = item.data(forType: type) {
                    dict[type] = data
                }
            }
            return dict
        }
    }

    private func restorePasteboard(_ pb: NSPasteboard, items: [[NSPasteboard.PasteboardType: Data]]) {
        pb.clearContents()
        guard !items.isEmpty else { return }
        let restored: [NSPasteboardItem] = items.map { dict in
            let item = NSPasteboardItem()
            for (type, data) in dict {
                item.setData(data, forType: type)
            }
            return item
        }
        pb.writeObjects(restored)
    }
}
