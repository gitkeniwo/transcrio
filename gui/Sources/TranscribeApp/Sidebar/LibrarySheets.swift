import SwiftUI
import TranscribeKit

/// Transcribe Again…. The sheet is the replace confirmation: nothing is
/// replaced until the new run ends with file_done.
struct TranscribeAgainSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var request: AgainRequest
    /// nil fields keep each file's own value.
    @State private var again = AgainOptions()
    @State private var loaded = false

    private var entries: [LibraryEntry] { request.entries.compactMap { model.library[$0] } }

    var body: some View {
        let entries = entries
        let missing = entries.filter(model.sourceMissing)
        let ready = entries.count - missing.count
        VStack(alignment: .leading, spacing: 14) {
            Text(entries.count == 1 ? "Transcribe “\(entries[0].title)” again?" : "Transcribe \(entries.count) files again?")
                .font(.system(size: 15, weight: .bold))
                .fixedSize(horizontal: false, vertical: true)
            Text(intro(entries))
                .font(.system(size: 12.5)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if !missing.isEmpty {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "questionmark.folder").foregroundStyle(Palette.gray)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entries.count == 1 ? "Can’t transcribe again — source not found"
                                                : "\(missing.count) of \(entries.count) can’t be transcribed again — source not found")
                            .font(.system(size: 12.5, weight: .semibold))
                        Text("Last seen at \(HistoryRow.abbreviate(missing[0].sourcePath))")
                            .font(.system(size: 11.5)).foregroundStyle(.secondary).lineLimit(2).truncationMode(.middle)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Palette.grayT, in: RoundedRectangle(cornerRadius: 9))
            }

            if ready > 0 {
                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                    let used = entries.filter { !model.sourceMissing($0) }.map(\.options)
                    let shared = AgainOptions(shared: used)
                    GridRow {
                        label("Model", changed: again.model.map { m in used.contains { $0.model != m.rawValue } } ?? false)
                        HStack(spacing: 8) {
                            Picker("Model", selection: $again.model) {
                                Text("1.7B Accurate").tag(ModelChoice?.some(.accurate))
                                Text("0.6B Fast").tag(ModelChoice?.some(.fast))
                            }
                            .pickerStyle(.segmented).labelsHidden().fixedSize()
                            if shared.model == nil {
                                if again.model == nil {
                                    Text(Self.keepOwn).font(.system(size: 11.5)).foregroundStyle(.secondary)
                                } else {
                                    ResetButton(title: Self.keepOwn) { again.model = nil }
                                }
                            }
                        }
                    }
                    GridRow {
                        label("Language", changed: again.language.map { l in used.contains { $0.language != l.code } } ?? false)
                        Menu(again.language.map { Languages.name(for: $0.code) } ?? Self.keepOwn) {
                            if shared.language == nil {
                                Button(Self.keepOwn) { again.language = nil }
                                Divider()
                            }
                            Button("Auto-detect") { again.language = .init(nil) }
                            Divider()
                            ForEach(Languages.all) { l in Button(l.name) { again.language = .init(l.code) } }
                        }
                        .fixedSize()
                        .accessibilityLabel("Language")
                    }
                    GridRow(alignment: .top) {
                        label("Context", changed: again.context.map { c in used.contains { $0.context != c } } ?? false)
                            .padding(.top, 4)
                        VStack(alignment: .leading, spacing: 4) {
                            TokenField(tokens: Binding(get: { again.context ?? [] }, set: { again.context = $0 }))
                            if shared.context == nil {
                                HStack(spacing: 6) {
                                    Text(again.context == nil ? "Each file keeps its own terms until you add some."
                                                              : "These terms replace each file’s own.")
                                        .font(.system(size: 11.5)).foregroundStyle(.secondary)
                                    if again.context != nil {
                                        ResetButton(title: Self.keepOwn) { again.context = nil }
                                    }
                                }
                            }
                        }
                    }
                }
                Text("Formats in the library are made again from the new transcript. Copies you saved outside the library aren’t changed.")
                    .font(.system(size: 11.5)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                Spacer()
                Button("Cancel") { close() }.keyboardShortcut(.cancelAction)
                Button(ready > 1 ? "Add \(ready) to Queue" : "Add to Queue") {
                    model.transcribeAgain(request.entries, with: again)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(ready == 0)
            }
        }
        .padding(20)
        .frame(width: 440)
        .onAppear {
            let all = self.entries
            guard !loaded, !all.isEmpty else { return }
            loaded = true
            let ready = all.filter { !model.sourceMissing($0) }
            again = AgainOptions(shared: (ready.isEmpty ? all : ready).map(\.options))
        }
    }

    private static let keepOwn = "Keep each file’s own"

    private func close() {
        model.againRequest = nil
        dismiss()
    }

    private func intro(_ entries: [LibraryEntry]) -> String {
        guard let e = entries.first else { return "" }
        let when = entries.count == 1
            ? "the one from \(HistoryDate.short(e.updated)) (\(e.modelLabel)\(e.language.map { " · \($0)" } ?? ""))"
            : "the current ones"
        return "Choose new options. When the new run finishes, its transcript replaces \(when). If the run fails or you stop it, the current transcript stays."
    }

    private func label(_ text: String, changed: Bool) -> some View {
        HStack(spacing: 5) {
            Circle().fill(Palette.blue).frame(width: 6, height: 6).opacity(changed ? 1 : 0)
            Text(text).font(.system(size: 13, weight: changed ? .semibold : .regular))
                .foregroundStyle(changed ? Palette.blue : Color.primary)
        }
        .gridColumnAlignment(.leading)
    }
}

/// The library sheets and confirmations, attached to the main window.
struct LibraryPresentations: ViewModifier {
    @Environment(AppModel.self) private var model

    func body(content: Content) -> some View {
        @Bindable var model = model
        let removing = (model.removeRequest ?? []).compactMap { model.library[$0] }
        content
            .sheet(item: $model.againRequest) { TranscribeAgainSheet(request: $0) }
            .alert(removing.count == 1 ? "Remove “\(removing[0].title)” from History?" : "Remove \(removing.count) transcripts from History?",
                   isPresented: Binding(get: { model.removeRequest != nil }, set: { if !$0 { model.removeRequest = nil } })) {
                Button("Cancel", role: .cancel) { model.removeRequest = nil }
                Button("Remove", role: .destructive) { model.confirmRemoveEntries() }
            } message: {
                Text((removing.count == 1 ? "It won’t appear in Transcrio any more, and its library folder moves to the Trash."
                                          : "They won’t appear in Transcrio any more, and their library folders move to the Trash.")
                     + " Copies you saved elsewhere aren’t touched.")
            }
            // Locate… picked a different recording.
            .alert("This isn’t the same recording",
                   isPresented: Binding(get: { model.locateMismatch != nil }, set: { if !$0 { model.locateMismatch = nil } }),
                   presenting: model.locateMismatch) { m in
                Button("Choose Another…") {
                    model.locateMismatch = nil
                    DispatchQueue.main.async { model.locateSource(m.entry) }
                }
                Button("Use Anyway") {
                    model.locateMismatch = nil
                    model.relocate(m.entry, to: m.url, fingerprint: m.fingerprint)
                }
                .keyboardShortcut(.defaultAction)
                Button("Cancel", role: .cancel) { model.locateMismatch = nil }
            } message: { m in
                Text("“\(m.url.lastPathComponent)” has different audio than “\(model.library[m.entry]?.sourceName ?? "the original")”. Use it anyway? Transcribe Again would then transcribe this file.")
            }
            // Settings → Library → Change… → Move: on the main window, so the app shows why
            // the queue waits.
            .sheet(isPresented: Binding(get: { model.libraryMove != nil }, set: { _ in })) {
                LibraryMoveProgressSheet()
            }
    }
}

extension View {
    func libraryPresentations() -> some View { modifier(LibraryPresentations()) }
}
