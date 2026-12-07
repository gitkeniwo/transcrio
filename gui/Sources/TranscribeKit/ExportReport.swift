import Foundation

/// The toast texts for saving files outside the library. `**…**` spans are file names.
public enum ExportReport {
    public struct Failure: Equatable, Sendable {
        public var name: String
        public var reason: String
        public init(name: String, reason: String) {
            self.name = name
            self.reason = reason
        }
    }

    /// Why writing into `directory` failed: "isn’t writable" only when the folder is there and
    /// not writable, otherwise the system's message (disk full, volume gone, …).
    public static func reason(_ error: Error, writingInto directory: URL, called folder: String) -> String {
        let fm = FileManager.default
        if fm.fileExists(atPath: directory.path), !fm.isWritableFile(atPath: directory.path) {
            return "\(folder) isn’t writable"
        }
        return error.localizedDescription
    }

    /// "Couldn’t save **a.srt**, **a.vtt** · No space left on device"
    public static func failed(_ failures: [Failure]) -> String {
        guard let first = failures.first else { return "" }
        let names = failures.count > 3
            ? "**\(first.name)** and \(failures.count - 1) more files"
            : failures.map { "**\($0.name)**" }.joined(separator: ", ")
        return "Couldn’t save \(names) · \(first.reason)"
    }

    /// What Save to Downloads did: the saved files, the failed ones, or both.
    /// `renamed` is the new name of a single file whose name was in use.
    public static func downloads(saved: [String], renamed: String?, failures: [Failure]) -> String {
        if !failures.isEmpty {
            if saved.isEmpty { return failed(failures) }
            let done = saved.count == 1 ? "**\(saved[0])**" : "\(saved.count) files"
            return "Saved \(done) to Downloads. \(failed(failures))"
        }
        if saved.count > 1 { return "Saved \(saved.count) files to Downloads" }
        if let renamed { return "Saved as **\(renamed)** · a file with that name was there" }
        return "Saved **\(saved.first ?? "")** to Downloads"
    }
}
