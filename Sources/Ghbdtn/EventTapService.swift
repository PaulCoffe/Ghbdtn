import AppKit
import ApplicationServices
import Carbon
import Foundation
import GhbdtnCore

final class EventTapService {
    struct LastAutoSwitch {
        let originalWord: String
        let convertedWord: String
        let trailingChar: String
        let originalLayout: KeyboardLayoutType
        let timestamp: Date
    }

    private let rulesStore: RulesStore
    private let detector = LanguageDetector()
    private let replacer = TextReplacer()
    private let tapTracker = HotkeyTapTracker()

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    private var currentWordBuffer = ""
    private var recentLineBuffer = ""
    private var lastCommittedWord = ""
    private var lastCommittedTrailing = ""
    private var lastAutoSwitch: LastAutoSwitch?

    private let boundaryKeyCodes: Set<CGKeyCode> = [
        CGKeyCode(kVK_Space),
        CGKeyCode(kVK_Return),
        CGKeyCode(kVK_ANSI_KeypadEnter),
        CGKeyCode(kVK_Tab)
    ]

    var onStatusChanged: ((Bool) -> Void)?
    var onWordAutoSwitched: ((String, String) -> Void)?

    private(set) var isRunning = false

    init(rulesStore: RulesStore) {
        self.rulesStore = rulesStore
        observeWorkspaceEvents()
    }

    deinit {
        stop()
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }

    @discardableResult
    func start() -> Bool {
        if eventTap != nil {
            enableTap()
            return true
        }

        let mask = (1 << CGEventType.keyDown.rawValue)
            | (1 << CGEventType.flagsChanged.rawValue)
            | (1 << CGEventType.leftMouseDown.rawValue)
            | (1 << CGEventType.rightMouseDown.rawValue)

        let refcon = Unmanaged.passUnretained(self).toOpaque()
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(mask),
            callback: { _, type, event, refcon -> Unmanaged<CGEvent>? in
                guard let refcon = refcon else {
                    return Unmanaged.passUnretained(event)
                }
                let service = Unmanaged<EventTapService>.fromOpaque(refcon).takeUnretainedValue()
                return service.handleCGEvent(type: type, event: event)
            },
            userInfo: refcon
        ) else {
            isRunning = false
            diagLog("CGEvent.tapCreate returned nil! AXIsProcessTrusted=\(AXIsProcessTrusted())")
            onStatusChanged?(false)
            return false
        }

        self.eventTap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        self.runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        isRunning = true
        diagLog("EventTap started. AXIsProcessTrusted=\(AXIsProcessTrusted())")
        onStatusChanged?(true)
        return true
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

    func stop() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        runLoopSource = nil
        eventTap = nil
        isRunning = false
        onStatusChanged?(false)
    }

    func ensureAlive() {
        guard AXIsProcessTrusted() else {
            isRunning = false
            onStatusChanged?(false)
            return
        }
        if eventTap == nil {
            _ = start()
        } else {
            enableTap()
        }
    }

    private func enableTap() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: true)
            isRunning = CGEvent.tapIsEnabled(tap: tap)
            onStatusChanged?(isRunning)
        }
    }

    private func observeWorkspaceEvents() {
        let nc = NSWorkspace.shared.notificationCenter
        nc.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                self?.clearBuffers()
                self?.ensureAlive()
            }
        }
        nc.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] _ in
            self?.clearBuffers()
            self?.tapTracker.reset()
            self?.ensureAlive()
        }
    }

    private func clearBuffers() {
        currentWordBuffer = ""
        recentLineBuffer = ""
        lastCommittedWord = ""
        lastCommittedTrailing = ""
    }

    private func isFrontmostAppExcluded() -> Bool {
        guard let bundleID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier else {
            return false
        }
        return rulesStore.data.settings.excludedBundleIDs.contains(bundleID)
    }

    private func isPasswordFieldActive() -> Bool {
        if IsSecureEventInputEnabled() {
            return true
        }
        guard let app = NSWorkspace.shared.frontmostApplication else { return false }
        let appEl = AXUIElementCreateApplication(app.processIdentifier)
        var focusedRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appEl, kAXFocusedUIElementAttribute as CFString, &focusedRef) == .success,
              let focused = focusedRef else {
            return false
        }
        var subroleRef: CFTypeRef?
        let axEl = focused as! AXUIElement
        if AXUIElementCopyAttributeValue(axEl, kAXSubroleAttribute as CFString, &subroleRef) == .success,
           let subrole = subroleRef as? String,
           subrole == (kAXSecureTextFieldSubrole as String) {
            return true
        }
        return false
    }

    private func handleCGEvent(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            enableTap()
            return Unmanaged.passUnretained(event)
        }

        // Ignore our own synthetic events
        if event.getIntegerValueField(.eventSourceUserData) == TextReplacer.syntheticEventMarker {
            return Unmanaged.passUnretained(event)
        }

        if type == .leftMouseDown || type == .rightMouseDown {
            clearBuffers()
            tapTracker.reset()
            return Unmanaged.passUnretained(event)
        }

        if isPasswordFieldActive() {
            clearBuffers()
            return Unmanaged.passUnretained(event)
        }

        let settings = rulesStore.data.settings

        if type == .flagsChanged {
            if !settings.hotkey.useCombo {
                handleModifierEvent(event: event, config: settings.hotkey)
            }
            return Unmanaged.passUnretained(event)
        }

        guard type == .keyDown else {
            return Unmanaged.passUnretained(event)
        }

        // Any normal keyDown cancels single-modifier tap sequence
        tapTracker.noteOtherKeyDown()

        let keyCode = CGKeyCode(event.getIntegerValueField(.keyboardEventKeycode))
        let flags = event.flags

        // Combo hotkey check (if enabled)
        if settings.hotkey.useCombo,
           let targetCode = settings.hotkey.comboKeyCode,
           keyCode == targetCode {
            let relevantMask: CGEventFlags = [.maskCommand, .maskAlternate, .maskControl, .maskShift]
            let activeMods = flags.intersection(relevantMask).rawValue
            if activeMods == settings.hotkey.comboModifierMask {
                triggerManualHotkey()
                return nil
            }
        }

        // Command/Control/Option shortcuts reset word buffer
        if flags.contains(.maskCommand) || flags.contains(.maskControl) {
            clearBuffers()
            return Unmanaged.passUnretained(event)
        }

        // Backspace updates buffers
        if keyCode == CGKeyCode(kVK_Delete) {
            if !currentWordBuffer.isEmpty {
                currentWordBuffer.removeLast()
            }
            if !recentLineBuffer.isEmpty {
                recentLineBuffer.removeLast()
            }
            return Unmanaged.passUnretained(event)
        }

        // Escape or arrows clear buffer
        if keyCode == CGKeyCode(kVK_Escape) ||
            keyCode == CGKeyCode(kVK_LeftArrow) ||
            keyCode == CGKeyCode(kVK_RightArrow) ||
            keyCode == CGKeyCode(kVK_UpArrow) ||
            keyCode == CGKeyCode(kVK_DownArrow) {
            clearBuffers()
            return Unmanaged.passUnretained(event)
        }

        let typedString = extractUnicodeString(from: event)

        // Word boundary: Space, Enter, Tab
        if boundaryKeyCodes.contains(keyCode) {
            let isReturn = keyCode == CGKeyCode(kVK_Return) || keyCode == CGKeyCode(kVK_ANSI_KeypadEnter)
            let trailing = keyCode == CGKeyCode(kVK_Space) ? " " : (keyCode == CGKeyCode(kVK_Tab) ? "\t" : "\n")
            if !currentWordBuffer.isEmpty {
                let word = currentWordBuffer
                currentWordBuffer = ""
                lastCommittedWord = word
                lastCommittedTrailing = trailing

                if !isReturn {
                    recentLineBuffer.append(trailing)
                    if recentLineBuffer.count > 250 {
                        recentLineBuffer.removeFirst(recentLineBuffer.count - 250)
                    }
                }

                if settings.autoSwitchEnabled && !isFrontmostAppExcluded() {
                    let preservedFlags = flags.intersection([.maskShift])
                    if let decision = evaluateAndApplyAutoSwitch(word: word, trailing: trailing, trailingFlags: preservedFlags), decision {
                        if isReturn {
                            recentLineBuffer = ""
                        }
                        return nil // Swallow original space/enter since replacer re-posts it
                    }
                }
            } else {
                lastCommittedWord = ""
                lastCommittedTrailing = ""
                if !isReturn {
                    recentLineBuffer.append(trailing)
                }
            }
            if isReturn {
                recentLineBuffer = ""
            }
            return Unmanaged.passUnretained(event)
        }

        if !typedString.isEmpty {
            currentWordBuffer.append(typedString)
            if currentWordBuffer.count > 64 {
                currentWordBuffer.removeFirst(currentWordBuffer.count - 64)
            }
            recentLineBuffer.append(typedString)
            if recentLineBuffer.count > 250 {
                recentLineBuffer.removeFirst(recentLineBuffer.count - 250)
            }
        }

        return Unmanaged.passUnretained(event)
    }

    private func handleModifierEvent(event: CGEvent, config: HotkeyConfig) {
        let flags = event.flags
        let targetFlag: CGEventFlags
        switch config.modifier {
        case .option: targetFlag = .maskAlternate
        case .shift: targetFlag = .maskShift
        case .control: targetFlag = .maskControl
        case .command: targetFlag = .maskCommand
        case .fn: targetFlag = .maskSecondaryFn
        }

        let allRelevant: CGEventFlags = [.maskAlternate, .maskShift, .maskControl, .maskCommand, .maskSecondaryFn]
        let isTargetDown = flags.contains(targetFlag)
        let others = flags.intersection(allRelevant).subtracting(targetFlag)
        let hasOtherModifiers = !others.isEmpty

        let triggered = tapTracker.handleModifierChange(
            isTargetDown: isTargetDown,
            hasOtherModifiers: hasOtherModifiers,
            tapCount: config.tapCount,
            tapWindowMs: config.tapWindowMs
        )

        if triggered {
            diagLog("Manual hotkey triggered (frontmost=\(NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "unknown"), lineLen=\(recentLineBuffer.count))")
            DispatchQueue.main.async { [weak self] in
                self?.triggerManualHotkey()
            }
        }
    }

    private func evaluateAndApplyAutoSwitch(word: String, trailing: String, trailingFlags: CGEventFlags = []) -> Bool? {
        let settings = rulesStore.data.settings
        let bid = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "unknown"
        let detectedSource = LayoutMapper.detectLikelySourceLayout(word)
        let decision = detector.evaluate(
            word: word,
            currentLayout: detectedSource,
            variant: settings.russianVariant,
            exceptions: rulesStore.allExceptionsSet()
        )

        guard case let .switchTo(target, converted) = decision else {
            if settings.debugWordLogging && word.count >= 2 {
                diagLog("AUTO_KEEP [\(bid)] \"\(word)\"")
            }
            return false
        }

        if settings.debugWordLogging {
            diagLog("AUTO_SWITCH [\(bid)] \"\(word)\" -> \"\(converted)\"")
        }

        lastAutoSwitch = LastAutoSwitch(
            originalWord: word,
            convertedWord: converted,
            trailingChar: trailing,
            originalLayout: detectedSource,
            timestamp: Date()
        )
        lastCommittedWord = converted
        lastCommittedTrailing = trailing

        let oldTail = word + trailing
        if recentLineBuffer.hasSuffix(oldTail) {
            recentLineBuffer.removeLast(oldTail.count)
            recentLineBuffer.append(converted + trailing)
        }

        replacer.replaceWord(
            deleteCount: word.count,
            with: converted,
            trailingUnicode: trailing,
            trailingKeyFlags: trailingFlags,
            targetLayout: target,
            russianVariant: settings.russianVariant,
            useClipboardFallback: settings.safeClipboardFallback
        )
        onWordAutoSwitched?(word, converted)
        return true
    }

    func triggerManualHotkey() {
        let settings = rulesStore.data.settings
        let exceptions = rulesStore.allExceptionsSet()
        let bid = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "unknown"

        // 1. Check 3-second undo window after auto-switch
        if let last = lastAutoSwitch,
           Date().timeIntervalSince(last.timestamp) <= settings.undoWindowSeconds {
            lastAutoSwitch = nil
            rulesStore.addException(last.originalWord, autoLearned: true)
            if settings.debugWordLogging {
                diagLog("AUTO_UNDO [\(bid)] \"\(last.convertedWord)\" -> \"\(last.originalWord)\" (learned)")
            }

            let deleteLen = last.convertedWord.count + last.trailingChar.count
            replacer.replaceWord(
                deleteCount: deleteLen,
                with: last.originalWord,
                trailingUnicode: last.trailingChar,
                targetLayout: last.originalLayout,
                russianVariant: settings.russianVariant,
                useClipboardFallback: settings.safeClipboardFallback
            )
            currentWordBuffer = ""
            lastCommittedWord = last.originalWord
            return
        }

        // 2. Check if text is selected via Accessibility -> smart phrase conversion
        if let selected = replacer.selectedTextViaAccessibility() {
            let (converted, target) = detector.smartConvertPhrase(
                selected,
                variant: settings.russianVariant,
                exceptions: exceptions
            )
            if settings.debugWordLogging {
                diagLog("MANUAL_SELECTION [\(bid)] \"\(selected)\" -> \"\(converted)\"")
            }
            replacer.replaceSelection(
                convertedText: converted,
                targetLayout: target,
                russianVariant: settings.russianVariant,
                useClipboardFallback: settings.safeClipboardFallback
            )
            clearBuffers()
            return
        }

        // 3. Smart-convert entire recentLineBuffer if it has multiple words (e.g. mixed RU/EN sentence)
        if !recentLineBuffer.isEmpty {
            let line = recentLineBuffer
            let (converted, target) = detector.smartConvertPhrase(
                line,
                variant: settings.russianVariant,
                exceptions: exceptions
            )
            if converted != line {
                if settings.debugWordLogging {
                    diagLog("MANUAL_LINE [\(bid)] \"\(line)\" -> \"\(converted)\"")
                }
                recentLineBuffer = converted
                currentWordBuffer = ""
                lastCommittedWord = ""
                replacer.replaceWord(
                    deleteCount: line.count,
                    with: converted,
                    trailingUnicode: nil,
                    targetLayout: target,
                    russianVariant: settings.russianVariant,
                    useClipboardFallback: settings.safeClipboardFallback
                )
                return
            }
        }

        // 4. Fallback: convert currently typed word in buffer
        if !currentWordBuffer.isEmpty {
            let word = currentWordBuffer
            let (converted, target) = LayoutMapper.convert(word, variant: settings.russianVariant)
            currentWordBuffer = converted
            replacer.replaceWord(
                deleteCount: word.count,
                with: converted,
                trailingUnicode: nil,
                targetLayout: target,
                russianVariant: settings.russianVariant,
                useClipboardFallback: settings.safeClipboardFallback
            )
            return
        }

        // 5. Fallback: convert last committed word (after space/enter)
        if !lastCommittedWord.isEmpty {
            let word = lastCommittedWord
            let trailing = lastCommittedTrailing
            let (converted, target) = LayoutMapper.convert(word, variant: settings.russianVariant)
            lastCommittedWord = converted
            replacer.replaceWord(
                deleteCount: word.count + trailing.count,
                with: converted,
                trailingUnicode: trailing,
                targetLayout: target,
                russianVariant: settings.russianVariant,
                useClipboardFallback: settings.safeClipboardFallback
            )
            return
        }

        // 6. Fallback for Electron/non-AX apps where selection isn't exposed via Accessibility
        if settings.safeClipboardFallback || replacer.isElectronFrontmostApp() {
            replacer.copyConvertPasteSelection(variant: settings.russianVariant) { [self] text in
                self.detector.smartConvertPhrase(text, variant: settings.russianVariant, exceptions: exceptions)
            } completion: { _ in }
        }
    }

    private func extractUnicodeString(from event: CGEvent) -> String {
        var length = 0
        event.keyboardGetUnicodeString(maxStringLength: 0, actualStringLength: &length, unicodeString: nil)
        guard length > 0 else { return "" }
        var chars = [UniChar](repeating: 0, count: length)
        event.keyboardGetUnicodeString(maxStringLength: length, actualStringLength: &length, unicodeString: &chars)
        return String(utf16CodeUnits: chars, count: length)
    }
}
