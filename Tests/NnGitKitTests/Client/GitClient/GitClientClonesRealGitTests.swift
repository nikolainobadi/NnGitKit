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

// MARK: - Detached Checkouts
extension GitClientClonesRealGitTests {
    @Test
    func `Each commit's files appear in a shared clone`() throws {
        let (sut, repository, clonePath) = try makeSUT()
        defer { delete(repository, clonePath: clonePath) }
        try sut.createSharedClone(of: repository.path, at: clonePath)

        try sut.checkOutDetached(try repository.git("rev-parse", "HEAD~1"), at: clonePath)
        let olderText = try fileText(in: clonePath)
        try sut.checkOutDetached(try repository.git("rev-parse", "HEAD"), at: clonePath)
        let newerText = try fileText(in: clonePath)

        #expect(olderText == "first")
        #expect(newerText == "second")
    }

    @Test
    func `Uncommitted changes stop a checkout unless they are discarded`() throws {
        let (sut, repository, clonePath) = try makeSUT()
        defer { delete(repository, clonePath: clonePath) }
        let uncommittedText = "uncommitted"
        let olderCommit = try repository.git("rev-parse", "HEAD~1")
        try sut.createSharedClone(of: repository.path, at: clonePath)
        try repository.git("-C", clonePath, "checkout", "--quiet", "--detach", "HEAD")
        try uncommittedText.write(toFile: clonePath + "/file.txt", atomically: true, encoding: .utf8)

        #expect(throws: GitError.self) {
            try sut.checkOutDetached(olderCommit, at: clonePath)
        }
        #expect(try fileText(in: clonePath) == uncommittedText)

        try sut.checkOutDetached(olderCommit, discardingChanges: true, at: clonePath)

        #expect(try fileText(in: clonePath) == "first")
    }

    @Test
    func `A checkout hook runs unless hooks are turned off`() throws {
        let (sut, repository, clonePath) = try makeSUT()
        defer { delete(repository, clonePath: clonePath) }
        let hookOutputPath = clonePath + "/.git/hook-ran"
        try sut.createSharedClone(of: repository.path, at: clonePath)
        try addCheckoutHook("touch '\(hookOutputPath)'", in: clonePath)

        try sut.checkOutDetached("HEAD", runningHooks: false, at: clonePath)
        let ranWhenTurnedOff = FileManager.default.fileExists(atPath: hookOutputPath)
        try sut.checkOutDetached("HEAD", at: clonePath)
        let ranByDefault = FileManager.default.fileExists(atPath: hookOutputPath)

        #expect(!ranWhenTurnedOff)
        #expect(ranByDefault)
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

    func fileText(in folder: String) throws -> String {
        return try String(contentsOfFile: folder + "/file.txt", encoding: .utf8)
    }

    func addCheckoutHook(_ script: String, in clonePath: String) throws {
        let folder = clonePath + "/.git/hooks"
        let hook = folder + "/post-checkout"

        try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        try "#!/bin/sh\n\(script)\n".write(toFile: hook, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: hook)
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
