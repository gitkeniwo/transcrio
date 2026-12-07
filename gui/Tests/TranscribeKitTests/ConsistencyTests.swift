import Foundation
import Testing
@testable import TranscribeKit

struct ContextTermsTests {
    @Test func addsTrimmedNewTerms() {
        #expect(ContextTerms.adding("  Qwen ", to: []) == ["Qwen"])
        #expect(ContextTerms.adding("MLX, Qwen,, ", to: ["Qwen"]) == ["Qwen", "MLX"])
        #expect(ContextTerms.adding("   ", to: ["Qwen"]) == ["Qwen"])
    }
}

struct AgainOptionsTests {
    private let english = EntryOptions(model: "1.7b", language: "en", context: ["Qwen"])
    private let german = EntryOptions(model: "1.7b", language: "de", context: [])

    @Test func mixedFieldsKeepEachFilesOwn() {
        let again = AgainOptions(shared: [english, german])
        #expect(again.model == .accurate)
        #expect(again.language == nil)
        #expect(again.context == nil)
        for entry in [english, german] {
            let o = again.apply(to: TranscribeOptions(), entry: entry)
            #expect(o.language == entry.language)
            #expect(o.contextTerms == entry.context)
        }
    }

    @Test func aChoiceOverridesEveryFile() {
        var again = AgainOptions(shared: [english, german])
        again.model = .fast
        again.language = .init(nil)
        again.context = ["MLX"]
        let o = again.apply(to: TranscribeOptions(), entry: english)
        #expect(o.model == .fast)
        #expect(o.language == nil)
        #expect(o.contextTerms == ["MLX"])
    }

    @Test func aSharedAutoDetectIsAChoiceNotMixed() {
        let auto = EntryOptions(model: "0.6b")
        #expect(AgainOptions(shared: [auto, auto]).language == AgainOptions.Language(nil))
        #expect(AgainOptions(shared: []) == AgainOptions())
    }
}

struct BatchCountTests {
    @Test func archivedFilesCountUntilANewBatch() {
        var q = QueueModel()
        let ids = q.add([URL(fileURLWithPath: "/tmp/a.m4a"), URL(fileURLWithPath: "/tmp/b.m4a")])
        q.archive(ids[0])
        #expect(q.archivedCount == 1)
        // The list isn't empty: the same batch.
        q.add([URL(fileURLWithPath: "/tmp/c.m4a")])
        #expect(q.archivedCount == 1)
        for item in q.items { q.archive(item.id) }
        #expect(q.archivedCount == 3)
        q.add([URL(fileURLWithPath: "/tmp/d.m4a")])
        #expect(q.archivedCount == 0)
    }
}

struct ExportReportTests {
    @Test func reportsSavedAndFailed() {
        let full = ExportReport.Failure(name: "a.srt", reason: "No space left on device")
        #expect(ExportReport.downloads(saved: ["a.md"], renamed: nil, failures: []) == "Saved **a.md** to Downloads")
        #expect(ExportReport.downloads(saved: [], renamed: nil, failures: [full])
                == "Couldn’t save **a.srt** · No space left on device")
        #expect(ExportReport.downloads(saved: ["a.md", "a.txt"], renamed: nil, failures: [full])
                == "Saved 2 files to Downloads. Couldn’t save **a.srt** · No space left on device")
    }

    @Test func keepsTheRealErrorForAWritableFolder() {
        let error = CocoaError(.fileWriteOutOfSpace)
        let dir = FileManager.default.temporaryDirectory
        #expect(ExportReport.reason(error, writingInto: dir, called: "tmp") == error.localizedDescription)
    }
}

struct ModelFiguresTests {
    /// The app's fallback sizes and memory figures are the ones in the CLI's catalog.
    @Test func matchTheCLICatalog() throws {
        let source = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().appendingPathComponent("../../../src/transcribe/backends/qwen3_mlx.py")
            .standardizedFileURL
        let text = try String(contentsOf: source, encoding: .utf8).replacingOccurrences(of: "_", with: "")
        for model in CachedModel.allCases {
            #expect(text.contains("sizebytes=\(model.downloadBytes),"), "\(model)")
        }
        let ram = [CachedModel.asr1_7b, .asr0_6b, .aligner].map { "\($0.ramGB)" }.joined(separator: ", ")
        #expect(text.contains("RAM17B, RAM06B, RAMALIGNER = \(ram)"))
    }
}
