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

    @Test
    func `Every commit with a note in the ref is listed`() throws {
        let (sut, repository) = try makeSUT()
        defer { repository.delete() }
        try repository.git("commit", "--quiet", "--allow-empty", "--message", "Second commit")
        try repository.git("commit", "--quiet", "--allow-empty", "--message", "Third commit")
        let annotated = [try repository.git("rev-parse", "HEAD~2"), try repository.git("rev-parse", "HEAD")]
        try repository.git("notes", "--ref=\(testRef)", "add", "-m", "Looks good", annotated[0])
        try repository.git("notes", "--ref=\(testRef)", "add", "-m", "Looks good", annotated[1])
        try repository.git("notes", "--ref=refs/notes/other", "add", "-m", "Looks good", "HEAD~1")

        #expect(try sut.commitsWithNotes(ref: testRef, at: repository.path).sorted() == annotated.sorted())
    }

    @Test
    func `Each change to a notes ref has a commit date`() throws {
        let (sut, repository) = try makeSUT()
        defer { repository.delete() }
        try repository.git("notes", "--ref=\(testRef)", "add", "-m", "Looks good", "HEAD")
        try repository.git("notes", "--ref=\(testRef)", "append", "-m", "Tested on macOS", "HEAD")

        #expect(try sut.commitDates(reachableFrom: testRef, at: repository.path).count == 2)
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
