import XCTest
@testable import MacCleaner

final class SafetyTests: XCTestCase {
    var home: URL!
    var cats: [CleanCategory]!
    var guardian: SafetyGuard!

    override func setUpWithError() throws {
        home = FileManager.default.temporaryDirectory.appendingPathComponent("mc-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        home = home.resolvingSymlinksInPath()
        cats = CleanCategory.all(home: home)
        guardian = SafetyGuard(home: home)
    }
    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: home) }

    private func make(_ rel: String, bytes: Int = 4096) throws -> URL {
        let u = home.appendingPathComponent(rel)
        try FileManager.default.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(count: bytes).write(to: u)
        return u
    }
    private func cat(_ id: String) -> CleanCategory { cats.first { $0.id == id }! }

    func testAcceptsDirectChildOfCaches() throws {
        let f = try make("Library/Caches/com.foo/data")
        XCTAssertNil(guardian.rejectionReason(for: f.deletingLastPathComponent(), category: cat("app-caches")))
    }
    func testRejectsRootItself() throws {
        _ = try make("Library/Caches/com.foo/data")
        XCTAssertNotNil(guardian.rejectionReason(for: home.appendingPathComponent("Library/Caches"), category: cat("app-caches")))
    }
    func testRejectsGrandchild() throws {
        let f = try make("Library/Caches/com.foo/data")
        XCTAssertNotNil(guardian.rejectionReason(for: f, category: cat("app-caches")))
    }
    func testRejectsDocumentsAndOutsideHome() throws {
        let d = try make("Documents/x.txt")
        XCTAssertNotNil(guardian.rejectionReason(for: d, category: cat("app-caches")))
        XCTAssertNotNil(guardian.rejectionReason(for: URL(fileURLWithPath: "/System/Library"), category: cat("app-caches")))
    }
    func testRejectsExcludedAndSymlink() throws {
        let f = try make("Library/Caches/Homebrew/x")
        XCTAssertNotNil(guardian.rejectionReason(for: f.deletingLastPathComponent(), category: cat("app-caches")))
        let target = try make("Documents/secret")
        let link = home.appendingPathComponent("Library/Caches/evil")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)
        XCTAssertNotNil(guardian.rejectionReason(for: link, category: cat("app-caches")))
    }
    func testScannerSkipsSymlinksAndExcluded() throws {
        _ = try make("Library/Caches/com.foo/data")
        _ = try make("Library/Caches/Homebrew/x")
        let target = try make("Documents/secret")
        try FileManager.default.createSymbolicLink(at: home.appendingPathComponent("Library/Caches/evil"), withDestinationURL: target)
        let names = CandidateScanner.scan(cat("app-caches")).map(\.name)
        XCTAssertEqual(names, ["com.foo"])
    }
    func testDryRunChangesNothingAndRealRunTrashes() throws {
        let f = try make("Library/Caches/com.foo/data")
        let c = CandidateScanner.scan(cat("app-caches"))
        let lookup = Dictionary(uniqueKeysWithValues: cats.map { ($0.id, $0) })
        let dry = Trasher.trash(c, categories: lookup, guard: guardian, dryRun: true, logURL: nil)
        XCTAssertEqual(dry.trashed.count, 1)
        XCTAssertTrue(FileManager.default.fileExists(atPath: f.path))
        let real = Trasher.trash(c, categories: lookup, guard: guardian, dryRun: false, logURL: nil)
        XCTAssertEqual(real.trashed.count, 1, "\(real.failed)")
        XCTAssertFalse(FileManager.default.fileExists(atPath: f.path))
    }
}
