import Foundation

/// Models the CLI may download into the Hugging Face cache on first use.
public enum CachedModel: String, Sendable, CaseIterable, Hashable {
    case asr1_7b = "Qwen/Qwen3-ASR-1.7B"
    case asr0_6b = "Qwen/Qwen3-ASR-0.6B"
    /// Downloaded lazily inside `stage=align` the first time SRT/VTT is requested.
    case aligner = "Qwen/Qwen3-ForcedAligner-0.6B"

    /// `models--Qwen--Qwen3-ASR-1.7B`
    public var cacheDirectoryName: String { "models--" + rawValue.replacingOccurrences(of: "/", with: "--") }

    public var shortName: String {
        switch self {
        case .asr1_7b: "Qwen3-ASR 1.7B"
        case .asr0_6b: "Qwen3-ASR 0.6B"
        case .aligner: "Qwen3-ForcedAligner 0.6B"
        }
    }

    /// Full download size and peak memory (GB) while running: the CLI catalog's figures, for
    /// when the worker hasn't sent its catalog yet.
    public var downloadBytes: Int64 {
        switch self {
        case .asr1_7b: 4_703_055_333
        case .asr0_6b: 1_880_560_703
        case .aligner: 1_840_013_484
        }
    }

    public var ramGB: Double {
        switch self {
        case .asr1_7b: 8.2
        case .asr0_6b: 3.2
        case .aligner: 3.7
        }
    }

    /// For "first run ≈4.7 GB" style hints.
    public var approximateDownload: String { "≈" + Formatting.size(downloadBytes) }
}

/// Probes the Hugging Face cache. A model counts as cached when
/// `<root>/hub/<models--…>/snapshots/*/` contains a `.safetensors` file.
public struct ModelCache: Sendable {
    public var root: URL
    /// The hub cache holding the `models--…` folders: `<root>/hub` unless `HF_HUB_CACHE` moves it.
    public var hub: URL

    public init(root: URL, hub: URL? = nil) {
        self.root = root
        self.hub = hub ?? root.appendingPathComponent("hub", isDirectory: true)
    }

    /// Cache root: `hf_cache` from `doctor --json`, else `$HF_HOME`, else `~/.cache/huggingface`.
    /// Hub: `hf_hub_cache` from `doctor --json`, else `$HF_HUB_CACHE`, else `<root>/hub`.
    public init(doctorHFCache: String?, doctorHubCache: String? = nil,
                environment: [String: String] = ProcessInfo.processInfo.environment,
                homeDirectory: String = NSHomeDirectory()) {
        let path = doctorHFCache?.nilIfEmpty ?? environment["HF_HOME"]?.nilIfEmpty ?? "\(homeDirectory)/.cache/huggingface"
        let hub = doctorHubCache?.nilIfEmpty ?? environment["HF_HUB_CACHE"]?.nilIfEmpty
            ?? environment["HUGGINGFACE_HUB_CACHE"]?.nilIfEmpty
        self.init(root: URL(fileURLWithPath: path, isDirectory: true),
                  hub: hub.map { URL(fileURLWithPath: ($0 as NSString).expandingTildeInPath, isDirectory: true) })
    }

    public func directory(for model: CachedModel) -> URL {
        hub.appendingPathComponent(model.cacheDirectoryName, isDirectory: true)
    }

    public func isCached(_ model: CachedModel) -> Bool {
        let fm = FileManager.default
        let snapshots = directory(for: model).appendingPathComponent("snapshots", isDirectory: true)
        guard let revisions = try? fm.contentsOfDirectory(atPath: snapshots.path) else { return false }
        for rev in revisions {
            let files = (try? fm.contentsOfDirectory(atPath: snapshots.appendingPathComponent(rev).path)) ?? []
            if files.contains(where: { $0.hasSuffix(".safetensors") }) { return true }
        }
        return false
    }

    public func status() -> [CachedModel: Bool] {
        Dictionary(uniqueKeysWithValues: CachedModel.allCases.map { ($0, isCached($0)) })
    }
}
