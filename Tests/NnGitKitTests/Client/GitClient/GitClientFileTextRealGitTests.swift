import Testing
import NnGitKit

struct GitClientFileTextRealGitTests {
    @Test
    func `A file is read as it was at an earlier commit`() throws {
        let (sut, repository) = try makeSUT()
        defer { repository.delete() }
        try repository.write("newer\n", to: "Docs/Guide.md")
        try repository.git("commit", "--quiet", "--all", "--message", "Update the guide")

        #expect(try sut.fileText(of: "Docs/Guide.md", atRevision: "HEAD~1", at: repository.path) == "older\n")
    }

    @Test
    func `A missing file has no text`() throws {
        let (sut, repository) = try makeSUT()
        defer { repository.delete() }

        #expect(try sut.fileText(of: "Docs/Missing.md", atRevision: "HEAD", at: repository.path) == nil)
    }

    @Test
    func `An unknown revision is thrown`() throws {
        let (sut, repository) = try makeSUT()
        defer { repository.delete() }

        #expect(throws: GitError.self) {
            try sut.fileText(of: "Docs/Guide.md", atRevision: "unknown", at: repository.path)
        }
    }

    @Test
    func `A folder is thrown instead of listed`() throws {
        let (sut, repository) = try makeSUT()
        defer { repository.delete() }

        #expect(throws: GitError.self) {
            try sut.fileText(of: "Docs", atRevision: "HEAD", at: repository.path)
        }
    }
}

// MARK: - SUT
private extension GitClientFileTextRealGitTests {
    func makeSUT() throws -> (sut: GitClient, repository: TemporaryGitRepository) {
        let repository = try TemporaryGitRepository()

        try repository.write("older\n", to: "Docs/Guide.md")
        try repository.git("add", "--all")
        try repository.git("commit", "--quiet", "--message", "Add the guide")

        return (sut: .init(runner: ProcessGitRunner()), repository: repository)
    }
}
