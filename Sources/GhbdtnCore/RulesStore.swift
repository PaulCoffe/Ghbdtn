import Foundation

public final class RulesStore {
    public let fileURL: URL
    public private(set) var data: RulesData

    private let encoder: JSONEncoder = {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        return enc
    }()

    private let decoder = JSONDecoder()

    public static var defaultDirectoryURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("Ghbdtn", isDirectory: true)
    }

    public static var defaultFileURL: URL {
        defaultDirectoryURL.appendingPathComponent("rules.json")
    }

    public init(fileURL: URL = RulesStore.defaultFileURL) {
        self.fileURL = fileURL
        self.data = RulesData()
        load()
    }

    public func load() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            save()
            return
        }
        do {
            let raw = try Data(contentsOf: fileURL)
            self.data = try decoder.decode(RulesData.self, from: raw)
        } catch {
            self.data = RulesData()
        }
    }

    public func save() {
        do {
            let dir = fileURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let raw = try encoder.encode(data)
            try raw.write(to: fileURL, options: .atomic)
        } catch {
            // Silently ignore disk write errors in background service
        }
    }

    public func allExceptionsSet() -> Set<String> {
        var set = Set(data.exceptions.map { $0.lowercased() })
        for item in data.autoLearnedExceptions {
            set.insert(item.lowercased())
        }
        return set
    }

    public func addException(_ word: String, autoLearned: Bool) {
        let normalized = word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalized.isEmpty else { return }

        if autoLearned {
            if !data.autoLearnedExceptions.contains(normalized) {
                data.autoLearnedExceptions.append(normalized)
                data.autoLearnedExceptions.sort()
            }
        } else {
            if !data.exceptions.contains(normalized) {
                data.exceptions.append(normalized)
                data.exceptions.sort()
            }
        }
        save()
    }

    public func removeException(_ word: String) {
        let normalized = word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        data.exceptions.removeAll { $0.lowercased() == normalized }
        data.autoLearnedExceptions.removeAll { $0.lowercased() == normalized }
        save()
    }

    public func updateSettings(_ mutate: (inout GhbdtnSettings) -> Void) {
        mutate(&data.settings)
        save()
    }

    @discardableResult
    public func importFromPuntoPlist(at plistURL: URL) throws -> ImportResult {
        let raw = try Data(contentsOf: plistURL)
        let plistObj = try PropertyListSerialization.propertyList(from: raw, options: [], format: nil)
        guard let root = plistObj as? [String: Any] else {
            return ImportResult(importedCount: 0, totalCount: allExceptionsSet().count)
        }

        var existing = Set(data.exceptions.map { $0.lowercased() })
        var imported = 0

        func insertWord(_ word: String) {
            let trimmed = word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !trimmed.isEmpty, trimmed.count <= 64 else { return }
            if !existing.contains(trimmed) {
                existing.insert(trimmed)
                imported += 1
            }
        }

        // 1. undoLearning.undoDictionary (Punto macOS format)
        if let undoLearning = root["undoLearning"] as? [String: Any],
           let undoDict = undoLearning["undoDictionary"] as? [String: Any] {
            for key in undoDict.keys {
                insertWord(key)
            }
        }

        // 2. Top-level undoDictionary fallback
        if let undoDict = root["undoDictionary"] as? [String: Any] {
            for key in undoDict.keys {
                insertWord(key)
            }
        }

        // 3. userRulesDictionary: array of arrays where [0] is the trigger word
        if let userRules = root["userRulesDictionary"] as? [[Any]] {
            for entry in userRules {
                if let word = entry.first as? String {
                    insertWord(word)
                }
            }
        }

        data.exceptions = Array(existing).sorted()
        save()
        return ImportResult(importedCount: imported, totalCount: allExceptionsSet().count)
    }
}
