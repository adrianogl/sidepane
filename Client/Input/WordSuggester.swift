import UIKit

final class WordSuggester {
    private let checker = UITextChecker()

    func completions(for word: String, languageCode: String?, limit: Int) -> [String] {
        guard !word.isEmpty, let language = language(for: languageCode) else { return [] }
        let range = NSRange(word.startIndex..<word.endIndex, in: word)
        let found = checker.completions(forPartialWordRange: range, in: word, language: language) ?? []
        let capitalized = word.first?.isUppercase == true
        var seen = Set<String>()
        return found
            .map { capitalized ? $0.prefix(1).uppercased() + $0.dropFirst() : $0 }
            .filter { $0.lowercased() != word.lowercased() && seen.insert($0.lowercased()).inserted }
            .prefix(limit)
            .map { $0 }
    }

    private func language(for code: String?) -> String? {
        let available = UITextChecker.availableLanguages
        let candidates = [code].compactMap { $0 } + Locale.preferredLanguages
        for candidate in candidates {
            let normalized = candidate.replacingOccurrences(of: "-", with: "_")
            if available.contains(normalized) {
                return normalized
            }
            let base = normalized.split(separator: "_").first.map(String.init) ?? normalized
            if let match = available.first(where: { $0 == base || $0.hasPrefix(base + "_") }) {
                return match
            }
        }
        return available.first
    }
}
