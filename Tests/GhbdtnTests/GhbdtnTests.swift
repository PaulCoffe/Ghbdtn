import XCTest
@testable import GhbdtnCore

final class GhbdtnTests: XCTestCase {
    func testLayoutMapperRoundTripAndCase() {
        let (ru, target1) = LayoutMapper.convert("Ghbdtn")
        XCTAssertEqual(ru, "Привет")
        XCTAssertEqual(target1, .russian)

        let (en, target2) = LayoutMapper.convert("Руддщ")
        XCTAssertEqual(en, "Hello")
        XCTAssertEqual(target2, .english)

        let (upperRu, _) = LayoutMapper.convert("GHBDTN")
        XCTAssertEqual(upperRu, "ПРИВЕТ")
    }

    func testRussianWinPunctuation() {
        let (ru, _) = LayoutMapper.convert("ghbdtn/ rfr ltkf&", from: .english, variant: .russianWin)
        XCTAssertEqual(ru, "привет. как дела?")

        let (en, _) = LayoutMapper.convert("руддщю", from: .russian, variant: .russianWin)
        XCTAssertEqual(en, "hello.")
    }

    func testDetectorCatchesTyposAndProtectsCode() {
        let detector = LanguageDetector()

        XCTAssertEqual(detector.evaluate(word: "ghbdtn", currentLayout: .english), .switchTo(target: .russian, converted: "привет"))
        XCTAssertEqual(detector.evaluate(word: "rfr", currentLayout: .english), .switchTo(target: .russian, converted: "как"))
        XCTAssertEqual(detector.evaluate(word: "vj;yj", currentLayout: .english), .switchTo(target: .russian, converted: "можно"))
        XCTAssertEqual(detector.evaluate(word: "руддщ", currentLayout: .russian), .switchTo(target: .english, converted: "hello"))
        XCTAssertEqual(detector.evaluate(word: "ыгвщ", currentLayout: .russian), .switchTo(target: .english, converted: "sudo"))
        XCTAssertEqual(detector.evaluate(word: "пше", currentLayout: .russian), .switchTo(target: .english, converted: "git"))

        // Valid words must not switch
        XCTAssertEqual(detector.evaluate(word: "hello", currentLayout: .english), .none)
        XCTAssertEqual(detector.evaluate(word: "привет", currentLayout: .russian), .none)

        // Protected tokens
        XCTAssertEqual(detector.evaluate(word: "https://example.com"), .none)
        XCTAssertEqual(detector.evaluate(word: "user@mail.ru"), .none)
        XCTAssertEqual(detector.evaluate(word: "snake_case"), .none)
        XCTAssertEqual(detector.evaluate(word: "camelCase"), .none)
        XCTAssertEqual(detector.evaluate(word: "m1"), .none)
        XCTAssertEqual(detector.evaluate(word: "API"), .none)
        XCTAssertEqual(detector.evaluate(word: "a"), .none)
        XCTAssertEqual(detector.evaluate(word: "я"), .none)

        // Exception list
        XCTAssertEqual(detector.evaluate(word: "ghbdtn", currentLayout: .english, exceptions: ["ghbdtn"]), .none)
    }

    func testHotkeyTapTracker1x2x3xAndComboFilter() {
        let tracker = HotkeyTapTracker()

        // 1x tap
        XCTAssertFalse(tracker.handleModifierChange(isTargetDown: true, hasOtherModifiers: false, tapCount: 1, tapWindowMs: 350, now: 1.0))
        XCTAssertTrue(tracker.handleModifierChange(isTargetDown: false, hasOtherModifiers: false, tapCount: 1, tapWindowMs: 350, now: 1.1))

        // Combo filter: Option + other key does NOT trigger
        XCTAssertFalse(tracker.handleModifierChange(isTargetDown: true, hasOtherModifiers: false, tapCount: 1, tapWindowMs: 350, now: 2.0))
        tracker.noteOtherKeyDown()
        XCTAssertFalse(tracker.handleModifierChange(isTargetDown: false, hasOtherModifiers: false, tapCount: 1, tapWindowMs: 350, now: 2.1))

        // 2x tap within 350ms
        XCTAssertFalse(tracker.handleModifierChange(isTargetDown: true, hasOtherModifiers: false, tapCount: 2, tapWindowMs: 350, now: 3.0))
        XCTAssertFalse(tracker.handleModifierChange(isTargetDown: false, hasOtherModifiers: false, tapCount: 2, tapWindowMs: 350, now: 3.05))
        XCTAssertFalse(tracker.handleModifierChange(isTargetDown: true, hasOtherModifiers: false, tapCount: 2, tapWindowMs: 350, now: 3.15))
        XCTAssertTrue(tracker.handleModifierChange(isTargetDown: false, hasOtherModifiers: false, tapCount: 2, tapWindowMs: 350, now: 3.20))

        // 3x tap: too slow between 1st and 3rd -> does not trigger on 3rd
        XCTAssertFalse(tracker.handleModifierChange(isTargetDown: true, hasOtherModifiers: false, tapCount: 3, tapWindowMs: 350, now: 10.0))
        XCTAssertFalse(tracker.handleModifierChange(isTargetDown: false, hasOtherModifiers: false, tapCount: 3, tapWindowMs: 350, now: 10.05))
        XCTAssertFalse(tracker.handleModifierChange(isTargetDown: true, hasOtherModifiers: false, tapCount: 3, tapWindowMs: 350, now: 10.20))
        XCTAssertFalse(tracker.handleModifierChange(isTargetDown: false, hasOtherModifiers: false, tapCount: 3, tapWindowMs: 350, now: 10.25))
        XCTAssertFalse(tracker.handleModifierChange(isTargetDown: true, hasOtherModifiers: false, tapCount: 3, tapWindowMs: 350, now: 10.60))
        XCTAssertFalse(tracker.handleModifierChange(isTargetDown: false, hasOtherModifiers: false, tapCount: 3, tapWindowMs: 350, now: 10.65))
    }

    func testRulesStoreAndPuntoPlistImport() throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let rulesURL = tmpDir.appendingPathComponent("rules.json")
        let plistURL = tmpDir.appendingPathComponent("ru.yandex.punto.plist")

        let mockPlist: [String: Any] = [
            "undoLearning": [
                "undoDictionary": [
                    "Job": 1,
                    "lood": 1
                ]
            ],
            "userRulesDictionary": [
                ["Идщп", 13, false, true, false],
                ["accio@", 13, false, true, false]
            ]
        ]
        let plistData = try PropertyListSerialization.data(fromPropertyList: mockPlist, format: .xml, options: 0)
        try plistData.write(to: plistURL)

        let store = RulesStore(fileURL: rulesURL)
        let result = try store.importFromPuntoPlist(at: plistURL)

        XCTAssertEqual(result.importedCount, 4)
        let set = store.allExceptionsSet()
        XCTAssertTrue(set.contains("job"))
        XCTAssertTrue(set.contains("lood"))
        XCTAssertTrue(set.contains("идщп"))
        XCTAssertTrue(set.contains("accio@"))
    }
}
