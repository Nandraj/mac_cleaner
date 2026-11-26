import Foundation

/// Read-only. Scanning never modifies the file system.
enum CandidateScanner {
    static func scan(_ category: CleanCategory, now: Date = Date()) -> [Candidate] {
        var found: [Candidate] = []
        let fm = FileManager.default
        let keys: [URLResourceKey] = [.isSymbolicLinkKey, .contentModificationDateKey]

        for root in category.roots {
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: root.url.path, isDirectory: &isDir), isDir.boolValue else { continue }

            let urls: [URL]
            switch root.mode {
            case .wholeFolder:
                urls = [root.url]
            case .eachChild:
                urls = (try? fm.contentsOfDirectory(at: root.url, includingPropertiesForKeys: keys, options: [])) ?? []
            }

            for url in urls {
                let name = url.lastPathComponent
                if root.mode == .eachChild,
                   root.excludedNames.contains(name) || name == ".DS_Store" || name == ".localized" { continue }
                let values = try? url.resourceValues(forKeys: Set(keys))
                if values?.isSymbolicLink == true { continue }
                let size = allocatedSize(of: url)
                if size == 0 { continue }
                let modified = values?.contentModificationDate
                found.append(Candidate(
                    url: url, categoryID: category.id, size: size, modified: modified,
                    isRecent: modified.map { now.timeIntervalSince($0) < 3600 } ?? false))
            }
        }
        return found.sorted { $0.size > $1.size }
    }

    static func allocatedSize(of url: URL) -> Int64 {
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .totalFileAllocatedSizeKey, .fileAllocatedSizeKey]
        func size(_ u: URL) -> Int64 {
            guard let v = try? u.resourceValues(forKeys: keys), v.isRegularFile == true else { return 0 }
            return Int64(v.totalFileAllocatedSize ?? v.fileAllocatedSize ?? 0)
        }
        var total = size(url)
        // The enumerator does not follow symlinks.
        if let e = FileManager.default.enumerator(
            at: url, includingPropertiesForKeys: Array(keys), options: [], errorHandler: { _, _ in true }) {
            for case let f as URL in e { total += size(f) }
        }
        return total
    }
}
