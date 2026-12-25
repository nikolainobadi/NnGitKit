import Testing
import NnGitKit
import NnGitTesting

struct GitClientNotesTests {
    @Test
    func `Adding a note runs one command in the repository`() throws {
        let (sut, runner) = makeSUT()

        try sut.addNote(testNote, to: testCommit, ref: testRef, at: testRepoPath)

        #expect(runner.gitCalls == [.init(command: addCommand, path: testRepoPath)])
    }

    @Test
    func `A refused note is thrown`() {
        let refusal = GitCommandOutput(exitCode: 1, output: "error: Cannot add notes. Found existing notes for object abc123")
        let sut = makeSUT(addOutput: refusal).sut

        let error = #expect(throws: GitError.self) {
            try sut.addNote(testNote, to: testCommit, ref: testRef, at: testRepoPath)
        }

        guard case .commandFailed(let command, let exitCode, let output) = error else {
            Issue.record("Expected a failed command")
            return
        }

        #expect(command == addCommand)
        #expect(exitCode == refusal.exitCode)
        #expect(output == refusal.output)
    }
}

// MARK: - Helpers
private extension GitClientNotesTests {
    var testRepoPath: String {
        return "/repo"
    }

    var testRef: String {
        return "refs/notes/review"
    }

    var testCommit: String {
        return "abc123"
    }

    var testNote: String {
        return "Reviewed-by: Jane Doe"
    }

    var addCommand: GitCommand {
        return .notesAdd(ref: testRef, message: testNote, commit: testCommit)
    }
}

// MARK: - SUT
private extension GitClientNotesTests {
    func makeSUT(addOutput: GitCommandOutput = .init(exitCode: 0, output: "")) -> (sut: GitClient, runner: RecordingGitCommandRunner) {
        let runner = RecordingGitCommandRunner(
            gitResults: [
                .init(command: addCommand, path: testRepoPath, output: addOutput)
            ],
            gitHubResults: []
        )

        return (sut: .init(runner: runner), runner: runner)
    }
}
