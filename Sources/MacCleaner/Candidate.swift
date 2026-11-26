import Foundation

struct Candidate: Identifiable, Hashable {
    let url: URL
    let categoryID: String
    let size: Int64
    let modified: Date?
    /// Modified in the last hour: the owning app may be using it right now.
    let isRecent: Bool

    var id: String { url.path }
    var name: String { url.lastPathComponent }
}
