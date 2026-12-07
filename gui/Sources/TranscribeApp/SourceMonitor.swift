import AppKit
import Observation

/// Whether History entries' source files exist. Asking the file system can stall for seconds on
/// network and removable volumes, so views read a cache that is refreshed off the main thread:
/// when the library changes, when the app becomes active and when a volume comes or goes.
@MainActor
@Observable
final class SourceMonitor {
    /// Source paths that weren't there at the last check. Unchecked paths count as there.
    private var missing: Set<String> = []
    /// Set by the owner: something outside the app may have moved files.
    @ObservationIgnored var onSystemChange: () -> Void = {}
    @ObservationIgnored private var checking = false
    /// The paths asked for while a check was running.
    @ObservationIgnored private var next: [String]?

    init() {
        let workspace = NSWorkspace.shared.notificationCenter
        observe(NotificationCenter.default, NSApplication.didBecomeActiveNotification)
        for name in [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification, NSWorkspace.didRenameVolumeNotification] {
            observe(workspace, name)
        }
    }

    private func observe(_ center: NotificationCenter, _ name: Notification.Name) {
        // The observers last as long as the app does.
        _ = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.onSystemChange() }
        }
    }

    func isMissing(_ path: String) -> Bool { path.isEmpty || missing.contains(path) }

    func check(_ paths: [String]) {
        guard !checking else { next = paths; return }
        checking = true
        Task {
            let gone = await withCheckedContinuation { done in
                // Not the cooperative pool: a dead network mount can hold the thread for a long time.
                DispatchQueue.global(qos: .userInitiated).async {
                    done.resume(returning: Set(paths.filter { !$0.isEmpty && !FileManager.default.fileExists(atPath: $0) }))
                }
            }
            if gone != missing { missing = gone }
            checking = false
            if let paths = next {
                next = nil
                check(paths)
            }
        }
    }
}
