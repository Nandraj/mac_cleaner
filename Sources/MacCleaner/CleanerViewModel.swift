import Foundation
import SwiftUI

@MainActor
final class CleanerViewModel: ObservableObject {
    enum Phase { case idle, scanning, trashing }

    let categories = CleanCategory.all()
    private lazy var categoryByID = Dictionary(uniqueKeysWithValues: categories.map { ($0.id, $0) })

    @Published var enabledIDs: Set<String>
    @Published var candidates: [Candidate] = []
    @Published var selected: Set<String> = []
    @Published var phase: Phase = .idle
    @Published var scanStatus = ""
    @Published var hasScanned = false
    @Published var dryRun = false
    @Published var showConfirm = false
    @Published var reportText: String?

    init() {
        enabledIDs = Set(CleanCategory.all().filter(\.defaultEnabled).map(\.id))
    }

    var selectedCandidates: [Candidate] { candidates.filter { selected.contains($0.id) } }
    var selectedBytes: Int64 { selectedCandidates.reduce(0) { $0 + $1.size } }
    var totalBytes: Int64 { candidates.reduce(0) { $0 + $1.size } }

    var groups: [(category: CleanCategory, items: [Candidate])] {
        categories.compactMap { cat in
            let items = candidates.filter { $0.categoryID == cat.id }
            return items.isEmpty ? nil : (cat, items)
        }
    }

    func enabledBinding(_ id: String) -> Binding<Bool> {
        Binding(get: { self.enabledIDs.contains(id) },
                set: { if $0 { self.enabledIDs.insert(id) } else { self.enabledIDs.remove(id) } })
    }

    func selectedBinding(_ id: String) -> Binding<Bool> {
        Binding(get: { self.selected.contains(id) },
                set: { if $0 { self.selected.insert(id) } else { self.selected.remove(id) } })
    }

    func setAll(_ on: Bool, in category: CleanCategory) {
        for c in candidates where c.categoryID == category.id {
            if on { selected.insert(c.id) } else { selected.remove(c.id) }
        }
    }

    /// Read-only. Builds the candidate list; deletes nothing.
    func scan() {
        guard phase == .idle else { return }
        let cats = categories.filter { enabledIDs.contains($0.id) }
        phase = .scanning
        candidates = []; selected = []
        Task {
            for cat in cats {
                scanStatus = "Scanning \(cat.title)…"
                let found = await Task.detached(priority: .userInitiated) { CandidateScanner.scan(cat) }.value
                candidates += found
                // Items that may be in use right now start unselected.
                selected.formUnion(found.filter { !$0.isRecent }.map(\.id))
            }
            hasScanned = true
            phase = .idle
        }
    }

    /// Only called after the user confirms the dialog.
    func trashSelected() {
        guard phase == .idle else { return }
        let items = selectedCandidates
        guard !items.isEmpty else { return }
        let lookup = categoryByID
        let dry = dryRun
        phase = .trashing
        scanStatus = dry ? "Simulating…" : "Moving to Trash…"
        Task {
            let report = await Task.detached(priority: .userInitiated) {
                Trasher.trash(items, categories: lookup, dryRun: dry)
            }.value
            if !dry {
                let done = Set(report.trashed.map(\.id))
                candidates.removeAll { done.contains($0.id) }
                selected.subtract(done)
            }
            reportText = Self.describe(report)
            phase = .idle
        }
    }

    private static func describe(_ r: TrashReport) -> String {
        var text = r.dryRun
            ? "Dry run: \(r.trashed.count) items (\(Fmt.bytes(r.bytesTrashed))) would be moved to the Trash. Nothing was changed."
            : "Moved \(r.trashed.count) items (\(Fmt.bytes(r.bytesTrashed))) to the Trash. Open the Trash to restore anything."
        if !r.failed.isEmpty {
            text += "\n\n\(r.failed.count) could not be moved:\n"
            text += r.failed.prefix(5).map { "• \($0.0.name): \($0.1)" }.joined(separator: "\n")
            if r.failed.count > 5 { text += "\n…and \(r.failed.count - 5) more (see the log)." }
        }
        return text
    }
}

enum Fmt {
    static func bytes(_ n: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: n, countStyle: .file)
    }
    static func shortPath(_ url: URL) -> String {
        (url.path as NSString).abbreviatingWithTildeInPath
    }
}
