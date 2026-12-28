import Carbon
import Foundation
import GhbdtnCore

final class InputSourceManager {
    static let shared = InputSourceManager()

    private init() {}

    func currentLayoutType() -> KeyboardLayoutType {
        guard let source = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue(),
              let idPtr = TISGetInputSourceProperty(source, kTISPropertyInputSourceID) else {
            return .english
        }
        let sourceID = Unmanaged<CFString>.fromOpaque(idPtr).takeUnretainedValue() as String
        if sourceID.lowercased().contains("russian") {
            return .russian
        }
        return .english
    }

    func selectLayout(_ target: KeyboardLayoutType, preferredRussian: RussianLayoutVariant) {
        let filter = [kTISPropertyInputSourceCategory: kTISCategoryKeyboardInputSource] as CFDictionary
        guard let listRef = TISCreateInputSourceList(filter, false)?.takeRetainedValue() as? [TISInputSource] else {
            return
        }

        var fallbackMatch: TISInputSource?

        for source in listRef {
            guard let idPtr = TISGetInputSourceProperty(source, kTISPropertyInputSourceID),
                  let selectablePtr = TISGetInputSourceProperty(source, kTISPropertyInputSourceIsSelectCapable) else {
                continue
            }
            let isSelectable = CFBooleanGetValue(Unmanaged<CFBoolean>.fromOpaque(selectablePtr).takeUnretainedValue())
            guard isSelectable else { continue }

            let sourceID = (Unmanaged<CFString>.fromOpaque(idPtr).takeUnretainedValue() as String).lowercased()

            switch target {
            case .english:
                if sourceID == "com.apple.keylayout.abc" || sourceID == "com.apple.keylayout.us" {
                    TISSelectInputSource(source)
                    return
                }
                if sourceID.contains("english") || sourceID.contains(".us") || sourceID.contains(".abc") {
                    fallbackMatch = fallbackMatch ?? source
                }
            case .russian:
                let preferredID = preferredRussian == .russianWin
                    ? "com.apple.keylayout.russianwin"
                    : "com.apple.keylayout.russian"
                if sourceID == preferredID {
                    TISSelectInputSource(source)
                    return
                }
                if sourceID.contains("russian") {
                    fallbackMatch = fallbackMatch ?? source
                }
            }
        }

        if let fallback = fallbackMatch {
            TISSelectInputSource(fallback)
        }
    }
}
