import Foundation
import GhbdtnCore

var failures = 0

func check(_ condition: Bool, _ message: String, line: Int = #line) {
    if !condition {
        print("FAIL [line \(line)]: \(message)")
        failures += 1
    }
}

// 1. LayoutMapper round-trip & case
do {
    let (ru, t1) = LayoutMapper.convert("Ghbdtn")
    check(ru == "Привет", "Ghbdtn -> Привет (got \(ru))")
    check(t1 == .russian, "target1 == .russian")

    let (en, t2) = LayoutMapper.convert("Руддщ")
    check(en == "Hello", "Руддщ -> Hello (got \(en))")
    check(t2 == .english, "target2 == .english")

    let (upperRu, _) = LayoutMapper.convert("GHBDTN")
    check(upperRu == "ПРИВЕТ", "GHBDTN -> ПРИВЕТ (got \(upperRu))")
}

// 2. RussianWin punctuation
do {
    let (ru, _) = LayoutMapper.convert("ghbdtn/ rfr ltkf&", from: .english, variant: .russianWin)
    check(ru == "привет. как дела?", "RussianWin punctuation (got \(ru))")

    let (en, _) = LayoutMapper.convert("руддщю", from: .russian, variant: .russianWin)
    check(en == "hello.", "RussianWin reverse punctuation (got \(en))")
}

// 3. LanguageDetector
do {
    let d = LanguageDetector()
    check(d.evaluate(word: "ghbdtn", currentLayout: .english) == .switchTo(target: .russian, converted: "привет"), "ghbdtn")
    check(d.evaluate(word: "rfr", currentLayout: .english) == .switchTo(target: .russian, converted: "как"), "rfr")
    check(d.evaluate(word: "vj;yj", currentLayout: .english) == .switchTo(target: .russian, converted: "можно"), "vj;yj")
    check(d.evaluate(word: "руддщ", currentLayout: .russian) == .switchTo(target: .english, converted: "hello"), "руддщ")
    check(d.evaluate(word: "ыгвщ", currentLayout: .russian) == .switchTo(target: .english, converted: "sudo"), "ыгвщ")
    check(d.evaluate(word: "пше", currentLayout: .russian) == .switchTo(target: .english, converted: "git"), "пше")

    check(d.evaluate(word: "hello", currentLayout: .english) == .none, "hello must not switch")
    check(d.evaluate(word: "привет", currentLayout: .russian) == .none, "привет must not switch")

    // Protected tokens
    check(d.evaluate(word: "https://example.com") == .none, "URL protected")
    check(d.evaluate(word: "user@mail.ru") == .none, "email protected")
    check(d.evaluate(word: "snake_case") == .none, "snake_case protected")
    check(d.evaluate(word: "camelCase") == .none, "camelCase protected")
    check(d.evaluate(word: "m1") == .none, "digits protected")
    check(d.evaluate(word: "API") == .none, "CAPS protected")
    check(d.evaluate(word: "a") == .none, "single char protected")
    check(d.evaluate(word: "я") == .none, "single cyrillic char protected")
    check(d.evaluate(word: "ghbdtn", currentLayout: .english, exceptions: ["ghbdtn"]) == .none, "exception protected")

    // Smart mixed-language sentence conversion (user's exact test case)
    let mixedInput = "В тексте hello j,jpyfxftn ghbdtn? b 'nj ljk;yj hf,jnfnm yfnbdyj"
    let (mixedOut, mixedTarget) = d.smartConvertPhrase(mixedInput)
    check(
        mixedOut == "В тексте hello обозначает привет, и это должно работать нативно",
        "Mixed sentence smart conversion (got: \(mixedOut))"
    )
    check(mixedTarget == .russian, "Mixed sentence target == .russian")

    // Regression tests from live user session
    check(d.evaluate(word: "yt", currentLayout: .english) == .switchTo(target: .russian, converted: "не"), "yt -> не")
    check(d.evaluate(word: "dsit", currentLayout: .english) == .switchTo(target: .russian, converted: "выше"), "dsit -> выше")
    check(d.evaluate(word: "cgtwbfkmyj", currentLayout: .english) == .switchTo(target: .russian, converted: "специально"), "cgtwbfkmyj -> специально")
    check(d.evaluate(word: ",el-nj", currentLayout: .english) == .switchTo(target: .russian, converted: "буд-то"), ",el-nj -> буд-то")
    check(d.evaluate(word: "dsltktyyjuj", currentLayout: .english) == .switchTo(target: .russian, converted: "выделенного"), "dsltktyyjuj -> выделенного")
    check(d.evaluate(word: "jgiy", currentLayout: .english) == .switchTo(target: .russian, converted: "опшн"), "jgiy -> опшн")
    check(d.evaluate(word: "yfv", currentLayout: .english) == .switchTo(target: .russian, converted: "нам"), "yfv -> нам")
    check(d.evaluate(word: "kjrfkmyfz", currentLayout: .english) == .switchTo(target: .russian, converted: "локальная"), "kjrfkmyfz -> локальная")

    // Log regressions: missed EN->RU words must switch, valid RU words must NEVER switch!
    check(d.evaluate(word: "bpexb", currentLayout: .english) == .switchTo(target: .russian, converted: "изучи"), "bpexb -> изучи")
    check(d.evaluate(word: "ajhvs", currentLayout: .english) == .switchTo(target: .russian, converted: "формы"), "ajhvs -> формы")
    check(d.evaluate(word: "afqkjv", currentLayout: .english) == .switchTo(target: .russian, converted: "файлом"), "afqkjv -> файлом")
    check(d.evaluate(word: "eukfvb", currentLayout: .english) == .switchTo(target: .russian, converted: "углами"), "eukfvb -> углами")
    check(d.evaluate(word: "jy", currentLayout: .english) == .switchTo(target: .russian, converted: "он"), "jy -> он")

    for validRu in ["связано", "данные", "внимательно", "кнопки", "форм", "отдельным", "потаенными", "побудь", "тестировщиком", "общался", "нормально", "корректных", "тарифы,", "впн", "гпх", "млн", "ывожу"] {
        check(d.evaluate(word: validRu, currentLayout: .russian) == .none, "Valid Russian '\(validRu)' must NOT switch")
    }
    check(d.evaluate(word: "...") == .none, "Pure punctuation '...' must NOT switch")
    check(d.evaluate(word: "vtyz", currentLayout: .english) == .switchTo(target: .russian, converted: "меня"), "vtyz -> меня")
    check(d.evaluate(word: "вкшму", currentLayout: .russian) == .switchTo(target: .english, converted: "drive"), "вкшму -> drive")
    check(d.evaluate(word: "зфпу", currentLayout: .russian) == .switchTo(target: .english, converted: "page"), "зфпу -> page")

    // Valid mixed sentence must NOT flip back to gibberish when Option is pressed
    let validMixed = "проверка работы hello как дела вроде работает perfect"
    let (unchanged, _) = d.smartConvertPhrase(validMixed)
    check(unchanged == validMixed, "Valid mixed sentence must not be inverted (got: \(unchanged))")
}

// 4. HotkeyTapTracker 1x / 2x / 3x + combo filter
do {
    let tracker = HotkeyTapTracker()
    check(!tracker.handleModifierChange(isTargetDown: true, hasOtherModifiers: false, tapCount: 1, tapWindowMs: 350, now: 1.0), "1x down")
    check(tracker.handleModifierChange(isTargetDown: false, hasOtherModifiers: false, tapCount: 1, tapWindowMs: 350, now: 1.1), "1x up")

    check(!tracker.handleModifierChange(isTargetDown: true, hasOtherModifiers: false, tapCount: 1, tapWindowMs: 350, now: 2.0), "combo down")
    tracker.noteOtherKeyDown()
    check(!tracker.handleModifierChange(isTargetDown: false, hasOtherModifiers: false, tapCount: 1, tapWindowMs: 350, now: 2.1), "combo up must not trigger")

    check(!tracker.handleModifierChange(isTargetDown: true, hasOtherModifiers: false, tapCount: 2, tapWindowMs: 350, now: 3.0), "2x 1 down")
    check(!tracker.handleModifierChange(isTargetDown: false, hasOtherModifiers: false, tapCount: 2, tapWindowMs: 350, now: 3.05), "2x 1 up")
    check(!tracker.handleModifierChange(isTargetDown: true, hasOtherModifiers: false, tapCount: 2, tapWindowMs: 350, now: 3.15), "2x 2 down")
    check(tracker.handleModifierChange(isTargetDown: false, hasOtherModifiers: false, tapCount: 2, tapWindowMs: 350, now: 3.20), "2x 2 up")

    check(!tracker.handleModifierChange(isTargetDown: true, hasOtherModifiers: false, tapCount: 3, tapWindowMs: 350, now: 10.0), "3x slow 1d")
    check(!tracker.handleModifierChange(isTargetDown: false, hasOtherModifiers: false, tapCount: 3, tapWindowMs: 350, now: 10.05), "3x slow 1u")
    check(!tracker.handleModifierChange(isTargetDown: true, hasOtherModifiers: false, tapCount: 3, tapWindowMs: 350, now: 10.20), "3x slow 2d")
    check(!tracker.handleModifierChange(isTargetDown: false, hasOtherModifiers: false, tapCount: 3, tapWindowMs: 350, now: 10.25), "3x slow 2u")
    check(!tracker.handleModifierChange(isTargetDown: true, hasOtherModifiers: false, tapCount: 3, tapWindowMs: 350, now: 10.60), "3x slow 3d")
    check(!tracker.handleModifierChange(isTargetDown: false, hasOtherModifiers: false, tapCount: 3, tapWindowMs: 350, now: 10.65), "3x slow 3u must not trigger")
}

// 5. RulesStore + Punto plist import
do {
    let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tmpDir) }

    let rulesURL = tmpDir.appendingPathComponent("rules.json")
    let plistURL = tmpDir.appendingPathComponent("ru.yandex.punto.plist")
    let mockPlist: [String: Any] = [
        "undoLearning": ["undoDictionary": ["Job": 1, "lood": 1]],
        "userRulesDictionary": [["Идщп", 13, false, true, false], ["accio@", 13, false, true, false]]
    ]
    let plistData = try PropertyListSerialization.data(fromPropertyList: mockPlist, format: .xml, options: 0)
    try plistData.write(to: plistURL)

    let store = RulesStore(fileURL: rulesURL)
    let result = try store.importFromPuntoPlist(at: plistURL)
    check(result.importedCount == 4, "importedCount == 4 (got \(result.importedCount))")
    let set = store.allExceptionsSet()
    check(set.contains("job") && set.contains("lood") && set.contains("идщп") && set.contains("accio@"), "all imported rules present")
}

if failures > 0 {
    print("FAILED: \(failures) checks failed")
    exit(1)
} else {
    print("ALL SELF-TESTS PASSED")
}
