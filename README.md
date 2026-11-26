# Mac Cleaner

A small, safety-first macOS app (SwiftUI) that finds regenerable junk — app caches, logs, browser caches, Xcode build data, package-manager caches — and moves it to the **Trash**. Nothing is permanently deleted, no admin privileges are requested, and scanning never modifies a file.

## Requirements

- macOS 13 (Ventura) or later
- Xcode Command Line Tools (Swift 5.9+): `xcode-select --install`

## Build

```sh
# Build + package a double-clickable, ad-hoc-signed MacCleaner.app
./Scripts/build_app.sh
```

The script runs `swift build -c release`, assembles `MacCleaner.app` in the project root, and ad-hoc signs it.

Other useful commands:

```sh
swift build            # debug build
swift run MacCleaner   # run directly from the terminal
swift test             # run the safety tests
```

## Install & open

```sh
open MacCleaner.app            # run in place
cp -R MacCleaner.app /Applications/   # optional: install
```

Because the app is ad-hoc signed (not notarized), the first launch may be blocked by Gatekeeper. If so, right-click the app → **Open** → **Open**, or run:

```sh
xattr -dr com.apple.quarantine MacCleaner.app
```

## Use

1. **Pick categories** in the sidebar. "App caches" and "App logs & crash reports" are on by default; browser and developer categories are opt-in.
2. Click **Scan**. This is read-only and lists each candidate with its size. Items modified in the last hour are flagged.
3. **Review** the list. Tick or untick individual items, or use *Select all / Select none* per category.
4. Optionally tick **Dry run** to see what *would* be moved without touching anything.
5. Click **Review & Move to Trash…**, confirm, and the selected items go to the Trash. Restore anything from the Trash if needed.

### What it can clean

| Group | Category | Location |
|---|---|---|
| System & Apps | App caches | `~/Library/Caches/*` |
| System & Apps | App logs & crash reports | `~/Library/Logs/*` |
| Browsers | Browser caches (Safari, Chrome, Firefox, Edge, Brave) | `~/Library/Caches/<browser>` — not history, passwords or bookmarks |
| Developer | Xcode DerivedData | `~/Library/Developer/Xcode/DerivedData/*` |
| Developer | Simulator caches | `~/Library/Developer/CoreSimulator/Caches/*` |
| Developer | Xcode iOS DeviceSupport | `~/Library/Developer/Xcode/iOS DeviceSupport/*` |
| Developer | Package manager caches | Homebrew, npm, Yarn, pip, Cargo registry, Gradle |

## Safety design

- **Fixed allowlist** — only the locations above can ever become candidates (`Categories.swift`).
- **Re-validated before every delete** — `SafetyGuard` rejects symlinks, anything outside your home folder, protected folders (Documents, Desktop, Downloads, Pictures, Keychains, Application Support, Mail, Messages, iCloud, etc.), and anything not in an approved location.
- **Trash only** — uses `FileManager.trashItem`; never `rm`, never `sudo`.
- **Audit log** — every action is appended to `~/Library/Application Support/MacCleaner/cleanup.log`.

## Project layout

```
Sources/MacCleaner/   App code (SwiftUI views, view model, scanner, SafetyGuard, Trasher)
Tests/                Safety tests
Scripts/build_app.sh  Builds and signs MacCleaner.app
Scripts/make_icon.swift  Generates the app icon
Resources/AppIcon.icns
```
