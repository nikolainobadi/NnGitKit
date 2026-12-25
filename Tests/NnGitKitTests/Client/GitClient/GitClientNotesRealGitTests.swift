import Testing
import NnGitKit

struct GitClientNotesRealGitTests {
    @Test
    func `A second note for the same commit is refused and the first one kept`() throws {
        let (sut, repository) = try makeSUT()
        defer { repository.delete() }
        let firstNote = "Reviewed-by: Jane Doe"
        try sut.addNote(firstNote, to: "HEAD", ref: testRef, at: repository.path)

        #expect(throws: GitError.self) {
            try sut.addNote("Reviewed-by: John Doe", to: "HEAD", ref: testRef, at: repository.path)
        }
        #expect(try repository.git("notes", "--ref=\(testRef)", "show", "HEAD") == firstNote)
    }

    @Test
    func `A missing note has no text and an unknown commit is thrown`() throws {
        let (sut, repository) = try makeSUT()
        defer { repository.delete() }

        #expect(try sut.noteText(for: "HEAD", ref: testRef, at: repository.path) == nil)
        #expect(throws: GitError.self) {
            try sut.noteText(for: "unknown", ref: testRef, at: repository.path)
        }
    }
}

// MARK: - Helpers
private extension GitClientNotesRealGitTests {
    var testRef: String {
        return "refs/notes/review"
    }
}

// MARK: - SUT
private extension GitClientNotesRealGitTests {
    func makeSUT() throws -> (sut: GitClient, repository: TemporaryGitRepository) {
        let repository = try TemporaryGitRepository()

        try repository.git("commit", "--quiet", "--allow-empty", "--message", "First commit")

        return (sut: .init(runner: ProcessGitRunner()), repository: repository)
    }
}
