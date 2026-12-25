import Testing
import NnGitKit
import NnGitTesting

struct GitClientCommitAllTests {
    @Test
    func `The index is saved before everything is staged and committed`() throws {
        let (sut, runner) = makeSUT()

        try sut.commitAll(message: testMessage, at: testRepoPath)

        #expect(runner.gitCalls == calls([.writeTree, .addAll, commitCommand]))
    }
}

// MARK: - Failures
extension GitClientCommitAllTests {
    @Test
    func `A failed commit restores the index and throws git's error`() throws {
        let refusal = GitCommandOutput(exitCode: 1, output: "The commit hook found a problem.")
        let (sut, runner) = makeSUT(commitOutput: refusal)

        let error = try #require(#expect(throws: GitError.self) {
            try sut.commitAll(message: testMessage, at: testRepoPath)
        })

        #expect(error.localizedDescription == failure(of: commitCommand, output: refusal).localizedDescription)
        #expect(runner.gitCalls == calls([.writeTree, .addAll, commitCommand, restoreCommand]))
    }

    @Test
    func `A failed staging restores the index and throws git's error`() throws {
        let refusal = GitCommandOutput(exitCode: 128, output: "error: open(\"secret.txt\"): Permission denied")
        let (sut, runner) = makeSUT(stagingOutput: refusal)

        let error = try #require(#expect(throws: GitError.self) {
            try sut.commitAll(message: testMessage, at: testRepoPath)
        })

        #expect(error.localizedDescription == failure(of: .addAll, output: refusal).localizedDescription)
        #expect(runner.gitCalls == calls([.writeTree, .addAll, restoreCommand]))
    }

    @Test
    func `Nothing is staged when the index can't be saved`() throws {
        let refusal = GitCommandOutput(exitCode: 128, output: "error: invalid object: file.txt: unmerged")
        let (sut, runner) = makeSUT(savingOutput: refusal)

        let error = try #require(#expect(throws: GitError.self) {
            try sut.commitAll(message: testMessage, at: testRepoPath)
        })

        #expect(error.localizedDescription == failure(of: .writeTree, output: refusal).localizedDescription)
        #expect(runner.gitCalls == calls([.writeTree]))
    }

    @Test
    func `A failed restore is thrown with the original failure`() throws {
        let commitRefusal = GitCommandOutput(exitCode: 1, output: "The commit hook found a problem.")
        let restoreRefusal = GitCommandOutput(exitCode: 128, output: "fatal: Unable to create '/repo/.git/index.lock': File exists.")
        let sut = makeSUT(commitOutput: commitRefusal, restoreOutput: restoreRefusal).sut

        let error = try #require(#expect(throws: GitIndexRestoreError.self) {
            try sut.commitAll(message: testMessage, at: testRepoPath)
        })

        #expect(error.originalError.localizedDescription == failure(of: commitCommand, output: commitRefusal).localizedDescription)
        #expect(error.restoreError.localizedDescription == failure(of: restoreCommand, output: restoreRefusal).localizedDescription)
    }
}

// MARK: - Helpers
private extension GitClientCommitAllTests {
    var testRepoPath: String {
        return "/repo"
    }

    var testMessage: String {
        return "Fix login"
    }

    var testTree: String {
        return "abc123"
    }

    var commitCommand: GitCommand {
        return .commit(message: testMessage)
    }

    var restoreCommand: GitCommand {
        return .readTree(tree: testTree)
    }

    func calls(_ commands: [GitCommand]) -> [RecordingGitCommandRunner.GitCall] {
        return commands.map { .init(command: $0, path: testRepoPath) }
    }

    func failure(of command: GitCommand, output: GitCommandOutput) -> GitError {
        return .commandFailed(command: command, exitCode: output.exitCode, output: output.output)
    }
}

// MARK: - SUT
private extension GitClientCommitAllTests {
    func makeSUT(
        savingOutput: GitCommandOutput? = nil,
        stagingOutput: GitCommandOutput = .init(exitCode: 0, output: ""),
        commitOutput: GitCommandOutput = .init(exitCode: 0, output: ""),
        restoreOutput: GitCommandOutput = .init(exitCode: 0, output: "")
    ) -> (sut: GitClient, runner: RecordingGitCommandRunner) {
        let runner = RecordingGitCommandRunner(
            gitResults: [
                .init(command: .writeTree, path: testRepoPath, output: savingOutput ?? .init(exitCode: 0, output: testTree + "\n")),
                .init(command: .addAll, path: testRepoPath, output: stagingOutput),
                .init(command: commitCommand, path: testRepoPath, output: commitOutput),
                .init(command: restoreCommand, path: testRepoPath, output: restoreOutput)
            ],
            gitHubResults: []
        )

        return (sut: .init(runner: runner), runner: runner)
    }
}
