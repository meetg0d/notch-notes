import Foundation

/// A place for one test to keep its notes, gone once the test is over.
final class TemporaryFolder {
    let url = FileManager.default.temporaryDirectory.appending(path: "notch-notes-\(UUID().uuidString)")

    deinit { try? FileManager.default.removeItem(at: url) }
}
