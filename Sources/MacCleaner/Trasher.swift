import Foundation

struct TrashReport {
    var trashed: [Candidate] = []
    var failed: [(Candidate, String)] = []
    var dryRun = false
    var bytesTrashed: Int64 { trashed.reduce(0) { $0 + $1.size } }
}

/// Moves items to the Trash only (never permanent deletion, never elevated privileges).
enum Trasher {
    static func trash(_ items: [Candidate], categories: [String: CleanCategory],
                      guard safety: SafetyGuard = SafetyGuard(), dryRun: Bool,
                      logURL: URL? = defaultLogURL) -> TrashReport {
        var report = TrashReport(dryRun: dryRun)
        for item in items {
            guard let category = categories[item.categoryID] else {
                report.failed.append((item, "unknown category")); continue
            }
            if let reason = safety.rejectionReason(for: item.url, category: category) {
                report.failed.append((item, "skipped: \(reason)"))
                log("SKIP  \(item.url.path) (\(reason))", to: logURL); continue
            }
            if dryRun {
                report.trashed.append(item)
                log("DRY   \(item.url.path) \(item.size)", to: logURL); continue
            }
            do {
                try FileManager.default.trashItem(at: item.url, resultingItemURL: nil)
                report.trashed.append(item)
                log("TRASH \(item.url.path) \(item.size)", to: logURL)
            } catch {
                report.failed.append((item, error.localizedDescription))
                log("FAIL  \(item.url.path) (\(error.localizedDescription))", to: logURL)
            }
        }
        return report
    }

    static var defaultLogURL: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("MacCleaner/cleanup.log")
    }

    private static func log(_ line: String, to url: URL?) {
        guard let url else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let text = "\(ISO8601DateFormatter().string(from: Date())) \(line)\n"
        if let handle = try? FileHandle(forWritingTo: url) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: Data(text.utf8))
        } else {
            try? text.write(to: url, atomically: true, encoding: .utf8)
        }
    }
}
