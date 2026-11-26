import Foundation

enum RootMode {
    /// Every direct child of the folder is its own candidate. The folder itself is never a candidate.
    case eachChild
    /// The folder itself is the single candidate.
    case wholeFolder
}

struct ScanRoot {
    let url: URL
    let mode: RootMode
    /// Direct-child names that are never offered (they belong to another category).
    var excludedNames: Set<String> = []
}

enum CategoryGroup: String, CaseIterable {
    case system = "System & Apps"
    case browsers = "Browsers"
    case developer = "Developer"
}

struct CleanCategory: Identifiable {
    let id: String
    let title: String
    let detail: String
    let group: CategoryGroup
    let defaultEnabled: Bool
    let caution: String?
    let roots: [ScanRoot]

    /// The fixed allowlist. Nothing outside these roots can ever become a candidate.
    static func all(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> [CleanCategory] {
        func h(_ path: String) -> URL { home.appendingPathComponent(path, isDirectory: true) }
        let caches = h("Library/Caches")

        // Folders in ~/Library/Caches that are handled by a dedicated category below.
        let handledElsewhere: Set<String> = [
            "Homebrew", "Yarn", "pip", "Google", "Firefox",
            "Microsoft Edge", "BraveSoftware", "com.apple.Safari",
        ]

        return [
            CleanCategory(
                id: "app-caches", title: "App caches",
                detail: "Per-app cache folders in ~/Library/Caches. Apps rebuild them as needed.",
                group: .system, defaultEnabled: true, caution: nil,
                roots: [ScanRoot(url: caches, mode: .eachChild, excludedNames: handledElsewhere)]),
            CleanCategory(
                id: "user-logs", title: "App logs & crash reports",
                detail: "Log files in ~/Library/Logs.",
                group: .system, defaultEnabled: true, caution: nil,
                roots: [ScanRoot(url: h("Library/Logs"), mode: .eachChild)]),

            CleanCategory(
                id: "browser-caches", title: "Browser caches",
                detail: "Safari, Chrome, Firefox, Edge and Brave cache folders (not history, passwords or bookmarks).",
                group: .browsers, defaultEnabled: false,
                caution: "Pages load slower the first time afterwards.",
                roots: [
                    ScanRoot(url: caches.appendingPathComponent("com.apple.Safari"), mode: .wholeFolder),
                    ScanRoot(url: caches.appendingPathComponent("Google/Chrome"), mode: .wholeFolder),
                    ScanRoot(url: caches.appendingPathComponent("Firefox"), mode: .wholeFolder),
                    ScanRoot(url: caches.appendingPathComponent("Microsoft Edge"), mode: .wholeFolder),
                    ScanRoot(url: caches.appendingPathComponent("BraveSoftware"), mode: .wholeFolder),
                ]),

            CleanCategory(
                id: "xcode-derived", title: "Xcode DerivedData",
                detail: "Build products and indexes. Xcode regenerates them.",
                group: .developer, defaultEnabled: false,
                caution: "Next build of each project will be a full rebuild.",
                roots: [ScanRoot(url: h("Library/Developer/Xcode/DerivedData"), mode: .eachChild)]),
            CleanCategory(
                id: "simulator-caches", title: "Simulator caches",
                detail: "~/Library/Developer/CoreSimulator/Caches.",
                group: .developer, defaultEnabled: false, caution: nil,
                roots: [ScanRoot(url: h("Library/Developer/CoreSimulator/Caches"), mode: .eachChild)]),
            CleanCategory(
                id: "device-support", title: "Xcode iOS DeviceSupport",
                detail: "Debug symbols copied from connected devices.",
                group: .developer, defaultEnabled: false,
                caution: "Re-downloaded (slowly) the next time you connect that device.",
                roots: [ScanRoot(url: h("Library/Developer/Xcode/iOS DeviceSupport"), mode: .eachChild)]),
            CleanCategory(
                id: "package-caches", title: "Package manager caches",
                detail: "Homebrew downloads, npm, Yarn, pip, Cargo registry and Gradle caches.",
                group: .developer, defaultEnabled: false,
                caution: "Packages are re-downloaded when next needed.",
                roots: [
                    ScanRoot(url: caches.appendingPathComponent("Homebrew"), mode: .eachChild),
                    ScanRoot(url: h(".npm/_cacache"), mode: .wholeFolder),
                    ScanRoot(url: caches.appendingPathComponent("Yarn"), mode: .eachChild),
                    ScanRoot(url: caches.appendingPathComponent("pip"), mode: .wholeFolder),
                    ScanRoot(url: h(".cargo/registry/cache"), mode: .eachChild),
                    ScanRoot(url: h(".gradle/caches"), mode: .eachChild),
                ]),
        ]
    }
}
