import Foundation
import NnGitKit

/// A repository on `main`, without commits, in a temporary folder of its own.
/// Call `delete()` when the test ends.
struct TemporaryGitRepository {
    let path: String

    private let runner = ProcessGitRunner()

    init() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("NnGitKitTests-\(UUID().uuidString)")

        self.path = folder.path

        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try git("init", "--quiet", "--initial-branch", "main")
    }
}

// MARK: - Actions
extension TemporaryGitRepository {
    /// Runs git in the repository, throwing when it exits with a failure.
    @discardableResult
    func git(_ arguments: String...) throws -> String {
        let result = try runner.run(["-C", path] + arguments)

        guard result.exitCode == 0 else {
            throw SetupFailure(arguments: arguments, output: result.output)
        }

        return result.output.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func write(_ text: String, to filePath: String) throws {
        let file = URL(fileURLWithPath: path).appendingPathComponent(filePath)

        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: file, atomically: true, encoding: .utf8)
    }

    func delete() {
        try? FileManager.default.removeItem(atPath: path)
    }
}

// MARK: - Dependencies
extension TemporaryGitRepository {
    struct SetupFailure: Error {
        let arguments: [String]
        let output: String
    }
}
