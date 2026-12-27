import Testing
import NnGitKit
import Foundation

struct GitClientCommitAllRealGitTests {
    @Test
    func `Changed, new and deleted files are committed together`() throws {
        let (sut, repository) = try makeSUT()
        defer { repository.delete() }
        try repository.write("changed", to: "changed.txt")
        try repository.write("new", to: "new.txt")
        try FileManager.default.removeItem(atPath: repository.path + "/deleted.txt")

        try sut.commitAll(message: "Fix login", at: repository.path)

        #expect(try repository.git("show", "--format=%s", "--name-status", "HEAD") == "Fix login\n\nM\tchanged.txt\nD\tdeleted.txt\nA\tnew.txt")
        #expect(try repository.git("status", "--porcelain").isEmpty)
    }

    @Test
    func `A commit a hook rejects leaves staged and unstaged changes as they were`() throws {
        let (sut, repository) = try makeSUT()
        defer { repository.delete() }
        try addRejectingCommitHook(to: repository)
        try repository.write("staged", to: "changed.txt")
        try repository.git("add", "changed.txt")
        try repository.write("unstaged", to: "changed.txt")
        try repository.write("new", to: "new.txt")
        try FileManager.default.removeItem(atPath: repository.path + "/deleted.txt")
        let stateBefore = try state(of: repository)

        #expect(throws: GitError.self) {
            try sut.commitAll(message: "Fix login", at: repository.path)
        }

        #expect(try state(of: repository) == stateBefore)
    }
}

// MARK: - Helpers
private extension GitClientCommitAllRealGitTests {
    func state(of repository: TemporaryGitRepository) throws -> [String] {
        return [
            try repository.git("status", "--porcelain"),
            try repository.git("diff", "--cached"),
            try repository.git("diff"),
            try repository.git("rev-parse", "HEAD")
        ]
    }

    func addRejectingCommitHook(to repository: TemporaryGitRepository) throws {
        let hookPath = ".git/hooks/pre-commit"

        try repository.write("#!/bin/sh\nexit 1\n", to: hookPath)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: repository.path + "/" + hookPath)
    }
}

// MARK: - SUT
private extension GitClientCommitAllRealGitTests {
    func makeSUT() throws -> (sut: GitClient, repository: TemporaryGitRepository) {
        let repository = try TemporaryGitRepository()

        try repository.write("original", to: "changed.txt")
        try repository.write("original", to: "deleted.txt")
        try repository.git("add", "--all")
        try repository.git("commit", "--quiet", "--message", "Add files")

        return (sut: .init(runner: ProcessGitRunner()), repository: repository)
    }
}
