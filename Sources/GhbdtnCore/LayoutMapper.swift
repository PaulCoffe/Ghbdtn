import Foundation

public enum LayoutMapper {
    // Base QWERTY -> RussianWin (ЙЦУКЕН) character mapping
    private static let enToRuWin: [Character: Character] = [
        "q": "й", "w": "ц", "e": "у", "r": "к", "t": "е", "y": "н", "u": "г", "i": "ш", "o": "щ", "p": "з", "[": "х", "]": "ъ",
        "a": "ф", "s": "ы", "d": "в", "f": "а", "g": "п", "h": "р", "j": "о", "k": "л", "l": "д", ";": "ж", "'": "э",
        "z": "я", "x": "ч", "c": "с", "v": "м", "b": "и", "n": "т", "m": "ь", ",": "б", ".": "ю", "/": ".",
        "`": "ё",
        "Q": "Й", "W": "Ц", "E": "У", "R": "К", "T": "Е", "Y": "Н", "U": "Г", "I": "Ш", "O": "Щ", "P": "З", "{": "Х", "}": "Ъ",
        "A": "Ф", "S": "Ы", "D": "В", "F": "А", "G": "П", "H": "Р", "J": "О", "K": "Л", "L": "Д", ":": "Ж", "\"": "Э",
        "Z": "Я", "X": "Ч", "C": "С", "V": "М", "B": "И", "N": "Т", "M": "Ь", "<": "Б", ">": "Ю", "?": ",",
        "~": "Ё",
        "@": "\"", "#": "№", "$": ";", "^": ":", "&": "?"
    ]

    private static let ruWinToEn: [Character: Character] = {
        var map: [Character: Character] = [:]
        for (en, ru) in enToRuWin {
            map[ru] = en
        }
        // Explicitly preserve reverse punctuation for RussianWin
        map["."] = "/"
        map[","] = "?"
        map["\""] = "@"
        map["№"] = "#"
        map[";"] = "$"
        map[":"] = "^"
        map["?"] = "&"
        return map
    }()

    // Apple Russian layout differs mainly in punctuation & ё position
    private static let enToRuApple: [Character: Character] = {
        var map = enToRuWin
        map["/"] = "/"
        map["?"] = "?"
        map["@"] = "@"
        map["#"] = "#"
        map["$"] = "$"
        map["^"] = "^"
        map["&"] = "&"
        map["`"] = "]"
        map["~"] = "["
        return map
    }()

    private static let ruAppleToEn: [Character: Character] = {
        var map: [Character: Character] = [:]
        for (en, ru) in enToRuApple {
            map[ru] = en
        }
        return map
    }()

    public static func detectLikelySourceLayout(_ text: String) -> KeyboardLayoutType {
        var latinCount = 0
        var cyrillicCount = 0

        for scalar in text.unicodeScalars {
            let v = scalar.value
            if (v >= 0x41 && v <= 0x5A) || (v >= 0x61 && v <= 0x7A) {
                latinCount += 1
            } else if (v >= 0x0410 && v <= 0x044F) || v == 0x0401 || v == 0x0451 {
                cyrillicCount += 1
            }
        }

        if cyrillicCount > latinCount {
            return .russian
        }
        if latinCount > cyrillicCount {
            return .english
        }
        // Fallback: check Russian-only punctuation like №
        if text.contains("№") {
            return .russian
        }
        return .english
    }

    public static func convert(
        _ text: String,
        from sourceLayout: KeyboardLayoutType? = nil,
        variant: RussianLayoutVariant = .russianWin
    ) -> (converted: String, targetLayout: KeyboardLayoutType) {
        let source = sourceLayout ?? detectLikelySourceLayout(text)
        let target = source.toggled
        let map: [Character: Character]

        switch (source, variant) {
        case (.english, .russianWin):
            map = enToRuWin
        case (.russian, .russianWin):
            map = ruWinToEn
        case (.english, .russianApple):
            map = enToRuApple
        case (.russian, .russianApple):
            map = ruAppleToEn
        }

        var result = String()
        result.reserveCapacity(text.count)
        for ch in text {
            result.append(map[ch] ?? ch)
        }
        return (result, target)
    }
}
