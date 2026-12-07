import SwiftUI

/// Quit confirmation while something would be cut short: a file, a model download, Align
/// Subtitles or a library move. Stopping a single file needs none: the next one starts and the
/// stopped file can be retried.
struct StopConfirmation: ViewModifier {
    @Environment(AppModel.self) private var model

    func body(content: Content) -> some View {
        @Bindable var model = model
        let q = model.quitInterrupts
        content
            .alert(Self.title(q), isPresented: $model.showQuitConfirmation) {
                Button(q.movingLibrary ? "Keep Moving" : "Keep Going", role: .cancel) { model.confirmQuit(false) }
                Button(q.movingLibrary ? "Cancel Move and Quit" : "Stop and Quit", role: .destructive) { model.confirmQuit(true) }
            } message: {
                Text(Self.message(q))
            }
    }

    static func title(_ q: QuitInterrupts) -> String {
        if q.movingLibrary { return "Quit while moving the library?" }
        if q.transcribing { return "Quit while transcribing?" }
        if q.downloads > 0 { return "Quit while downloading?" }
        return "Quit while aligning subtitles?"
    }

    static func message(_ q: QuitInterrupts) -> String {
        var parts: [String] = []
        if q.movingLibrary {
            parts.append("The move is cancelled and the library stays where it is; the partial copy is removed before Transcrio quits.")
        }
        if q.transcribing { parts.append("The current file will stop.") }
        if q.waiting == 1 { parts.append("1 file in Up next goes back to Ready.") }
        if q.waiting > 1 { parts.append("\(q.waiting) files in Up next go back to Ready.") }
        if q.downloads > 0 {
            parts.append(q.downloads == 1 ? "The model download stops; Resume in Models continues it."
                                          : "\(q.downloads) model downloads stop; Resume in Models continues them.")
        }
        if q.aligning > 0 {
            parts.append(q.aligning == 1 ? "Align Subtitles stops; the transcript keeps its current timing."
                                         : "\(q.aligning) Align Subtitles runs stop; their transcripts keep their current timing.")
        }
        parts.append("Finished files are kept.")
        return parts.joined(separator: " ")
    }
}

/// What quitting now would cut short.
struct QuitInterrupts: Equatable {
    var transcribing = false
    var waiting = 0
    var downloads = 0
    var aligning = 0
    var movingLibrary = false

    /// Nothing to confirm (files waiting in Up next alone don't ask: nothing is lost).
    var isEmpty: Bool { !transcribing && downloads == 0 && aligning == 0 && !movingLibrary }
}

extension View {
    func stopConfirmation() -> some View { modifier(StopConfirmation()) }
}
