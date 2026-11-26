import Foundation

/// Last line of defence. Every path is re-validated immediately before it is trashed.
struct SafetyGuard {
    let home: URL

    init(home: URL = FileManager.default.homeDirectoryForCurrentUser) { self.home = home }

    private static let protectedTopLevel: Set<String> = [
        "Documents", "Desktop", "Downloads", "Pictures", "Movies", "Music", "Public", "Applications",
    ]
    private static let protectedLibrary: Set<String> = [
        "Keychains", "Preferences", "Application Support", "Mail", "Messages", "Mobile Documents",
        "Containers", "Group Containers", "Accounts", "Cookies", "Photos", "Calendars", "Contacts",
    ]

    /// Returns nil when the path may be trashed, otherwise the reason it must not be.
    func rejectionReason(for url: URL, category: CleanCategory) -> String? {
        guard let values = try? url.resourceValues(forKeys: [.isSymbolicLinkKey]) else {
            return "no longer exists"
        }
        if values.isSymbolicLink == true { return "is a symbolic link" }

        let resolved = url.resolvingSymlinksInPath().standardizedFileURL
        let homePath = home.resolvingSymlinksInPath().standardizedFileURL.path
        guard resolved.path.hasPrefix(homePath + "/") else { return "is outside your home folder" }

        let relative = resolved.path.dropFirst(homePath.count + 1).split(separator: "/").map(String.init)
        if let first = relative.first {
            if Self.protectedTopLevel.contains(first) { return "is in a protected folder" }
            if first == "Library", relative.count > 1, Self.protectedLibrary.contains(relative[1]) {
                return "is in a protected folder"
            }
        }

        for root in category.roots {
            let rootPath = root.url.resolvingSymlinksInPath().standardizedFileURL.path
            switch root.mode {
            case .wholeFolder:
                if resolved.path == rootPath { return nil }
            case .eachChild:
                if resolved.deletingLastPathComponent().path == rootPath,
                   !root.excludedNames.contains(resolved.lastPathComponent) { return nil }
            }
        }
        return "is not in an approved cleanup location"
    }
}
