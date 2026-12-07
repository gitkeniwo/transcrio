import Foundation

/// What Transcribe Again… applies. For each field, nil means every file keeps the value its
/// current transcript was made with.
public struct AgainOptions: Equatable, Sendable {
    /// A language choice; `code` nil is Auto-detect.
    public struct Language: Equatable, Sendable {
        public var code: String?
        public init(_ code: String?) { self.code = code }
    }

    public var model: ModelChoice?
    public var language: Language?
    public var context: [String]?

    public init(model: ModelChoice? = nil, language: Language? = nil, context: [String]? = nil) {
        self.model = model
        self.language = language
        self.context = context
    }

    /// The sheet's starting point: a value all entries share is filled in, a mixed one is nil.
    public init(shared entries: [EntryOptions]) {
        func shared<T: Equatable>(_ value: (EntryOptions) -> T) -> T? {
            guard let first = entries.first.map(value), entries.allSatisfy({ value($0) == first }) else { return nil }
            return first
        }
        model = shared(\.model).flatMap(ModelChoice.init(rawValue:))
        language = shared(\.language).map(Language.init)
        context = shared(\.context)
    }

    /// `base` with the choices applied to the file last transcribed with `entry`.
    public func apply(to base: TranscribeOptions, entry: EntryOptions) -> TranscribeOptions {
        var o = base
        o.model = model ?? ModelChoice(rawValue: entry.model) ?? base.model
        o.language = language.map(\.code) ?? entry.language
        o.contextTerms = context ?? entry.context
        return o
    }
}
