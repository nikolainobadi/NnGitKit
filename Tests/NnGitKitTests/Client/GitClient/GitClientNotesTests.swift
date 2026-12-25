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

// MARK: - Reading a Note
extension GitClientNotesTests {
    @Test
    func `A note keeps its blank lines`() throws {
        let note = "Looks good\n\nTested on macOS.\n\nReviewed-by: Jane Doe"
        let sut = makeSUT(showOutput: .init(exitCode: 0, output: note + "\n")).sut

        let text = try #require(try sut.noteText(for: testCommit, ref: testRef, at: testRepoPath))

        #expect(text == note)
    }

    @Test
    func `A commit without a note has no text`() throws {
        let sut = makeSUT(showOutput: .init(exitCode: 1, output: "error: no note found for object abc123.")).sut

        #expect(try sut.noteText(for: testCommit, ref: testRef, at: testRepoPath) == nil)
    }

    @Test
    func `Any other failure to read a note is thrown`() {
        let failure = GitCommandOutput(exitCode: 128, output: "fatal: failed to resolve 'abc123' as a valid ref.")
        let sut = makeSUT(showOutput: failure).sut

        let error = #expect(throws: GitError.self) {
            try sut.noteText(for: testCommit, ref: testRef, at: testRepoPath)
        }

        guard case .commandFailed(let command, let exitCode, let output) = error else {
            Issue.record("Expected a failed command")
            return
        }

        #expect(command == .notesShow(ref: testRef, commit: testCommit))
        #expect(exitCode == failure.exitCode)
        #expect(output == failure.output)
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
    func makeSUT(
        addOutput: GitCommandOutput = .init(exitCode: 0, output: ""),
        showOutput: GitCommandOutput = .init(exitCode: 0, output: "")
    ) -> (sut: GitClient, runner: RecordingGitCommandRunner) {
        let runner = RecordingGitCommandRunner(
            gitResults: [
                .init(command: addCommand, path: testRepoPath, output: addOutput),
                .init(command: .notesShow(ref: testRef, commit: testCommit), path: testRepoPath, output: showOutput)
            ],
            gitHubResults: []
        )

        return (sut: .init(runner: runner), runner: runner)
    }
}
