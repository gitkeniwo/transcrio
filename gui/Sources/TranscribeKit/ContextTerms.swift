import Foundation

/// The context terms typed into a token field.
public enum ContextTerms {
    /// `tokens` plus the comma-separated terms in `draft`: trimmed, without blanks or repeats.
    public static func adding(_ draft: String, to tokens: [String]) -> [String] {
        var out = tokens
        for part in draft.split(separator: ",") {
            let term = part.trimmingCharacters(in: .whitespaces)
            if !term.isEmpty, !out.contains(term) { out.append(term) }
        }
        return out
    }
}
