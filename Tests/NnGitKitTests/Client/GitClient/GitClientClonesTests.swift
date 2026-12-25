import Testing
import NnGitKit
import NnGitTesting

struct GitClientClonesTests {
    @Test
    func `A shared clone runs in the source repository`() throws {
        let (sut, runner) = makeSUT()

        try sut.createSharedClone(of: testRepoPath, at: testClonePath)

        #expect(runner.gitCalls == [.init(command: cloneCommand, path: testRepoPath)])
    }

    @Test
    func `A refused shared clone is thrown`() {
        let refusal = GitCommandOutput(exitCode: 128, output: "fatal: destination path '/clone' already exists and is not an empty directory.")
        let sut = makeSUT(cloneOutput: refusal).sut

        let error = #expect(throws: GitError.self) {
            try sut.createSharedClone(of: testRepoPath, at: testClonePath)
        }

        guard case .commandFailed(let command, let exitCode, let output) = error else {
            Issue.record("Expected a failed command")
            return
        }

        #expect(command == cloneCommand)
        #expect(exitCode == refusal.exitCode)
        #expect(output == refusal.output)
    }
}

// MARK: - Detached Checkouts
extension GitClientClonesTests {
    @Test
    func `A detached checkout keeps changes and runs hooks by default`() throws {
        let (sut, runner) = makeSUT()

        try sut.checkOutDetached(testCommit, at: testClonePath)

        #expect(runner.gitCalls == [.init(command: checkoutCommand(), path: testClonePath)])
    }

    @Test
    func `Discarding changes and skipping hooks are passed on separately`() throws {
        let (sut, runner) = makeSUT()

        try sut.checkOutDetached(testCommit, discardingChanges: true, at: testClonePath)
        try sut.checkOutDetached(testCommit, runningHooks: false, at: testClonePath)

        #expect(runner.gitCalls == [
            .init(command: checkoutCommand(force: true), path: testClonePath),
            .init(command: checkoutCommand(skipsHooks: true), path: testClonePath)
        ])
    }
}

// MARK: - Helpers
private extension GitClientClonesTests {
    var testRepoPath: String {
        return "/repo"
    }

    var testClonePath: String {
        return "/clone"
    }

    var testCommit: String {
        return "abc123"
    }

    var cloneCommand: GitCommand {
        return .cloneShared(repository: testRepoPath, destination: testClonePath)
    }

    func checkoutCommand(force: Bool = false, skipsHooks: Bool = false) -> GitCommand {
        return .checkoutDetached(commit: testCommit, force: force, skipsHooks: skipsHooks)
    }
}

// MARK: - SUT
private extension GitClientClonesTests {
    func makeSUT(cloneOutput: GitCommandOutput = .init(exitCode: 0, output: "")) -> (sut: GitClient, runner: RecordingGitCommandRunner) {
        let runner = RecordingGitCommandRunner(
            gitResults: [
                .init(command: cloneCommand, path: testRepoPath, output: cloneOutput),
                .init(command: checkoutCommand(), path: testClonePath, output: .init(exitCode: 0, output: "")),
                .init(command: checkoutCommand(force: true), path: testClonePath, output: .init(exitCode: 0, output: "")),
                .init(command: checkoutCommand(skipsHooks: true), path: testClonePath, output: .init(exitCode: 0, output: ""))
            ],
            gitHubResults: []
        )

        return (sut: .init(runner: runner), runner: runner)
    }
}
