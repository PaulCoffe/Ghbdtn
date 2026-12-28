import Foundation

public enum SwitchDecision: Equatable, Sendable {
    case none
    case switchTo(target: KeyboardLayoutType, converted: String)
}

public final class LanguageDetector: Sendable {
    private static let englishVowels: Set<Character> = ["a", "e", "i", "o", "u", "y"]
    private static let russianVowels: Set<Character> = ["а", "е", "ё", "и", "о", "у", "ы", "э", "ю", "я"]

    // Common short & high-frequency English words (never switch away from EN, strong signal when typed in RU)
    private static let commonEnglishWords: Set<String> = [
        "the", "and", "for", "are", "but", "not", "you", "all", "can", "had", "her", "was", "one", "our",
        "out", "day", "get", "has", "him", "his", "how", "its", "may", "new", "now", "old", "see", "two",
        "way", "who", "boy", "did", "let", "put", "say", "she", "too", "use", "that", "with", "have", "this",
        "will", "your", "from", "they", "know", "want", "been", "good", "much", "some", "time", "very",
        "when", "come", "here", "just", "like", "long", "make", "many", "more", "only", "over", "such",
        "take", "than", "them", "well", "were", "what", "hello", "world", "test", "code", "work", "file",
        "open", "save", "edit", "view", "help", "home", "page", "link", "name", "user", "pass", "mail",
        "send", "read", "list", "show", "hide", "stop", "play", "done", "next", "back", "exit", "quit",
        "sudo", "grep", "curl", "brew", "bash", "zsh", "ssh", "git", "push", "pull", "diff", "init",
        "main", "true", "false", "null", "none", "void", "func", "let", "var", "if", "else", "for", "while",
        "return", "import", "struct", "class", "enum", "public", "private", "swift", "python", "node", "npm",
        "docker", "linux", "macos", "apple", "google", "yandex", "github", "json", "yaml", "html", "http",
        "https", "localhost", "admin", "root", "off", "on", "ok", "yes", "no", "hi", "hey", "bye", "thanks",
        "please", "sorry", "maybe", "never", "always", "about", "after", "again", "before", "between",
        "could", "should", "would", "there", "their", "these", "those", "where", "which", "while", "write",
        "build", "start", "check", "clean", "clear", "close", "copy", "paste", "delete", "print", "reset"
    ]

    // Common Russian words (never switch away from RU, strong signal when typed in EN)
    private static let commonRussianWords: Set<String> = [
        "привет", "пока", "как", "дела", "что", "это", "так", "вот", "тут", "там", "где", "кто", "мой",
        "твой", "наш", "ваш", "его", "она", "оно", "они", "мы", "вы", "ты", "да", "нет", "или", "но",
        "если", "чтобы", "когда", "почему", "потому", "зачем", "куда", "откуда", "можно", "нужно", "надо",
        "хорошо", "плохо", "отлично", "супер", "круто", "спасибо", "пожалуйста", "извини", "прости",
        "давай", "пошли", "будет", "было", "есть", "нету", "быть", "может", "хочу", "могу", "знаю",
        "думаю", "скажи", "помоги", "сделай", "проверь", "посмотри", "напиши", "отправь", "удали", "сохрани",
        "открой", "закрой", "найди", "покажи", "просто", "очень", "много", "мало", "больше", "меньше",
        "всегда", "никогда", "сейчас", "потом", "завтра", "вчера", "сегодня", "утром", "вечером", "ночью",
        "время", "место", "слово", "текст", "файл", "папка", "сайт", "код", "программа", "работа", "проект",
        "задача", "список", "номер", "деньги", "рублей", "цена", "вопрос", "ответ", "письмо", "чат", "бот",
        "все", "всё", "еще", "ещё", "уже", "тоже", "даже", "только", "лишь", "один", "два", "три", "раз",
        "тест", "пример", "кнопка", "окно", "экран", "клавиша", "раскладка", "язык", "буфер", "обмена",
        "точно", "конечно", "наверное", "кажется", "понятно", "ясно", "ладно", "договорились", "удачи",
        "добрый", "день", "утро", "вечер", "ночь", "друг", "коллега", "человек", "люди", "дом", "город"
    ]

    // Sequences that strongly indicate Russian typed on QWERTY
    private static let enImpossibleForEnglishBigrams: Set<String> = [
        "gh", "bd", "dt", "tn", "lj", "kj", "nj", "rj", "tj", "yj", "uj", "xj", "zj", "qj", "wj", "fj",
        "dj", "sj", "hj", "gj", "bj", "mj", "cj", "vj", "zx", "xq", "qz", "jq", "qj", "vx", "bx", "dx",
        "fx", "gx", "hx", "jx", "kx", "lx", "mx", "nx", "px", "rx", "sx", "tx", "wx", "vf", "vb", "zf",
        "zb", "qf", "qb", "wf", "wb", "pf", "pb", "kf", "kb", "jf", "jb", "hf", "hb", "gf", "gb", "df",
        "sf", "cf", "tf", "yf", "uf", "rf", "nf", "mf"
    ]

    // Sequences that strongly indicate English typed on ЙЦУКЕН
    private static let ruImpossibleBigrams: Set<String> = [
        "йц", "йф", "йы", "йч", "йж", "йя", "йю", "цй", "цщ", "кй", "гй", "шй", "щк", "щт", "щз", "щп",
        "щм", "щс", "ща", "щн", "щд", "фь", "фы", "ьь", "ъъ", "ьъ", "ъь", "ыь", "ьы", "яь", "юь", "эь",
        "еь", "иь", "оь", "уь", "аь", "ьу", "ьф", "ьн", "ьш", "ьщ", "ьз", "ыу", "ые", "ыг", "ык", "ып",
        "ыш", "ыщ", "ыз", "ых", "ыф", "ыв", "ыа", "ыр", "ыо", "ыл", "ыд", "ыж", "ыэ", "ыя", "ыч", "ыс",
        "ым", "ыи", "ыт", "ыб", "ыю", "чй", "жй", "эь", "эъ", "эы", "эя", "эю", "эё", "ъа", "ъо", "ъу",
        "ъы", "ъэ", "ъи", "гф", "пш", "св", "тз", "ьк", "уд", "вщ", "лд", "пк", "рм", "тс"
    ]

    public init() {}

    public func evaluate(
        word: String,
        currentLayout: KeyboardLayoutType? = nil,
        variant: RussianLayoutVariant = .russianWin,
        exceptions: Set<String> = []
    ) -> SwitchDecision {
        let trimmed = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return .none }

        let lower = trimmed.lowercased()
        if exceptions.contains(lower) {
            return .none
        }

        if isProtectedToken(trimmed) {
            return .none
        }

        let sourceLayout = currentLayout ?? LayoutMapper.detectLikelySourceLayout(trimmed)
        let (converted, targetLayout) = LayoutMapper.convert(trimmed, from: sourceLayout, variant: variant)
        if converted == trimmed {
            return .none
        }

        let convertedLower = converted.lowercased()
        if exceptions.contains(convertedLower) {
            return .none
        }

        // 1. Dictionary fast-path
        switch sourceLayout {
        case .english:
            if Self.commonEnglishWords.contains(lower) {
                return .none
            }
            if Self.commonRussianWords.contains(convertedLower) {
                return .switchTo(target: targetLayout, converted: converted)
            }
        case .russian:
            if Self.commonRussianWords.contains(lower) {
                return .none
            }
            if Self.commonEnglishWords.contains(convertedLower) {
                return .switchTo(target: targetLayout, converted: converted)
            }
        }

        // 2. Structural & bigram heuristics
        let shouldSwitch = scoreShouldSwitch(
            original: trimmed,
            converted: converted,
            sourceLayout: sourceLayout
        )

        return shouldSwitch ? .switchTo(target: targetLayout, converted: converted) : .none
    }

    private func isProtectedToken(_ token: String) -> Bool {
        let lower = token.lowercased()

        // URLs, emails, paths, snake_case
        if lower.contains("://") || lower.hasPrefix("www.") || lower.contains("@") ||
            token.contains("_") || token.contains("/") || token.contains("\\") {
            return true
        }

        // Contains digits (e.g. m1, v2, 123, 100px)
        if token.unicodeScalars.contains(where: { CharacterSet.decimalDigits.contains($0) }) {
            return true
        }

        // Mixed Cyrillic + Latin inside one token
        var hasLatin = false
        var hasCyrillic = false
        for s in token.unicodeScalars {
            let v = s.value
            if (v >= 0x41 && v <= 0x5A) || (v >= 0x61 && v <= 0x7A) {
                hasLatin = true
            } else if (v >= 0x0410 && v <= 0x044F) || v == 0x0401 || v == 0x0451 {
                hasCyrillic = true
            }
        }
        if hasLatin && hasCyrillic {
            return true
        }

        // camelCase or PascalCase inside code (lowercase followed by uppercase)
        let chars = Array(token)
        for i in 1..<chars.count {
            if chars[i - 1].isLowercase && chars[i].isUppercase {
                return true
            }
        }

        // Short ALL-CAPS abbreviations (API, URL, SQL, РФ, ООО)
        let letters = chars.filter { $0.isLetter }
        if letters.count >= 2 && letters.count <= 5 && letters.allSatisfy({ $0.isUppercase }) {
            return true
        }

        return false
    }

    private func scoreShouldSwitch(
        original: String,
        converted: String,
        sourceLayout: KeyboardLayoutType
    ) -> Bool {
        let origLower = original.lowercased()
        let convLower = converted.lowercased()

        if sourceLayout == .english {
            // Russian typed on QWERTY often contains ; ' [ ] , . glued to letters
            let qwertyPunctLetters: Set<Character> = [";", "'", "[", "]", ",", "."]
            let hasGluedPunct = origLower.contains(where: { qwertyPunctLetters.contains($0) }) &&
                origLower.contains(where: { $0.isLetter })
            if hasGluedPunct && hasVowel(convLower, vowels: Self.russianVowels) {
                return true
            }

            let origHasEnVowel = hasVowel(origLower, vowels: Self.englishVowels)
            let convHasRuVowel = hasVowel(convLower, vowels: Self.russianVowels)

            // No English vowels in 3+ letter word, while converted Russian has vowels (e.g. "ghbdtn", "rfr", "xnj")
            if origLower.count >= 3 && !origHasEnVowel && convHasRuVowel {
                return true
            }

            // Specific strong Russian-on-QWERTY patterns
            let badBigrams = countBigrams(in: origLower, from: Self.enImpossibleForEnglishBigrams)
            if badBigrams >= 2 && convHasRuVowel {
                return true
            }
            if origLower.count >= 4 && badBigrams >= 1 && !origHasEnVowel && convHasRuVowel {
                return true
            }

            return false
        } else {
            // English typed on ЙЦУКЕН
            guard let first = origLower.first else { return false }

            // Impossible Russian starting characters
            if first == "ь" || first == "ъ" || first == "ы" {
                if hasVowel(convLower, vowels: Self.englishVowels) || origLower.count >= 2 {
                    return true
                }
            }

            // Word starts with й followed by consonant (e.g. "йгшсл" -> "quick")
            if first == "й" && origLower.count >= 2 {
                let second = origLower[origLower.index(after: origLower.startIndex)]
                if !Self.russianVowels.contains(second) {
                    return true
                }
            }

            let origHasRuVowel = hasVowel(origLower, vowels: Self.russianVowels)
            let convHasEnVowel = hasVowel(convLower, vowels: Self.englishVowels)

            if origLower.count >= 3 && !origHasRuVowel && convHasEnVowel {
                return true
            }

            let badRuBigrams = countBigrams(in: origLower, from: Self.ruImpossibleBigrams)
            if badRuBigrams >= 1 && convHasEnVowel && origLower.count >= 3 {
                return true
            }

            return false
        }
    }

    private func hasVowel(_ text: String, vowels: Set<Character>) -> Bool {
        text.contains(where: { vowels.contains($0) })
    }

    private func countBigrams(in text: String, from set: Set<String>) -> Int {
        let chars = Array(text)
        guard chars.count >= 2 else { return 0 }
        var count = 0
        for i in 0..<(chars.count - 1) {
            let bigram = String([chars[i], chars[i + 1]])
            if set.contains(bigram) {
                count += 1
            }
        }
        return count
    }
}
