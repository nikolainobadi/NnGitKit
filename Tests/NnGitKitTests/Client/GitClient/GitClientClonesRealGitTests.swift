import Testing
import NnGitKit
import Foundation

struct GitClientClonesRealGitTests {
    @Test
    func `A shared clone has the history but no files and leaves the source unchanged`() throws {
        let (sut, repository, clonePath) = try makeSUT()
        defer { delete(repository, clonePath: clonePath) }
        let history = try repository.git("rev-list", "HEAD")
        let stateBefore = try state(of: repository)

        try sut.createSharedClone(of: repository.path, at: clonePath)

        #expect(try repository.git("-C", clonePath, "rev-list", "HEAD") == history)
        #expect(try FileManager.default.contentsOfDirectory(atPath: clonePath) == [".git"])
        #expect(try state(of: repository) == stateBefore)
    }
}

// MARK: - Helpers
private extension GitClientClonesRealGitTests {
    func state(of repository: TemporaryGitRepository) throws -> [String] {
        return [
            try repository.git("status", "--porcelain", "--branch"),
            try repository.git("for-each-ref"),
            try repository.git("worktree", "list", "--porcelain"),
            try repository.git("config", "--local", "--list")
        ]
    }

    func delete(_ repository: TemporaryGitRepository, clonePath: String) {
        repository.delete()
        try? FileManager.default.removeItem(atPath: clonePath)
    }
}

// MARK: - SUT
private extension GitClientClonesRealGitTests {
    func makeSUT() throws -> (sut: GitClient, repository: TemporaryGitRepository, clonePath: String) {
        let repository = try TemporaryGitRepository()

        for text in ["first", "second"] {
            try repository.write(text, to: "file.txt")
            try repository.git("add", "--all")
            try repository.git("commit", "--quiet", "--message", "Write \(text)")
        }

        return (sut: .init(runner: ProcessGitRunner()), repository: repository, clonePath: repository.path + "-clone")
    }
}
