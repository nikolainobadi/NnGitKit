import Testing
import NnGitKit

struct GitClientHistoryRealGitTests {
    @Test
    func `A rename gives its old and new path`() throws {
        let (sut, repository) = try makeSUT()
        defer { repository.delete() }
        try repository.git("mv", "Old name.txt", "Nëw.txt")
        try repository.git("commit", "--quiet", "--message", "Rename the file")

        let commit = try #require(try sut.commits(from: "HEAD~1", to: "HEAD", at: repository.path).first)

        #expect(commit.paths.sorted() == ["Nëw.txt", "Old name.txt"])
    }

    @Test
    func `A merge is read as one commit after the commits before it`() throws {
        let (sut, repository) = try makeSUT()
        defer { repository.delete() }
        try repository.git("switch", "--quiet", "--create", "side")
        try repository.git("commit", "--quiet", "--allow-empty", "--message", "Side work")
        try repository.git("switch", "--quiet", "main")
        try repository.git("commit", "--quiet", "--allow-empty", "--message", "Main work")
        try repository.git("merge", "--quiet", "--no-ff", "--message", "Merge side", "side")

        let commits = try sut.commits(from: "HEAD~2", to: "HEAD", at: repository.path)

        #expect(commits.map(\.message) == ["Main work", "Merge side"])
        #expect(commits.map(\.parentShas.count) == [1, 2])
    }
}

// MARK: - Full History
extension GitClientHistoryRealGitTests {
    @Test
    func `The history includes merges and the commits they brought in`() throws {
        let (sut, repository) = try makeSUT()
        defer { repository.delete() }
        try repository.git("switch", "--quiet", "--create", "side")
        try repository.git("commit", "--quiet", "--allow-empty", "--message", "Side work")
        try repository.git("switch", "--quiet", "main")
        try repository.git("merge", "--quiet", "--no-ff", "--message", "Merge side", "side")

        let history = try sut.history(at: repository.path)

        #expect(history.map(\.message) == ["Merge side", "Side work", "First commit"])
        #expect(history.map(\.parentShas.count) == [2, 1, 0])
    }

    @Test
    func `The history starts at the given revision`() throws {
        let (sut, repository) = try makeSUT()
        defer { repository.delete() }
        try repository.git("commit", "--quiet", "--allow-empty", "--message", "Second commit")

        #expect(try sut.history(from: "HEAD~1", at: repository.path).map(\.message) == ["First commit"])
    }
}

// MARK: - Ref Names
extension GitClientHistoryRealGitTests {
    @Test
    func `Branches, tags and notes refs are listed by their full names`() throws {
        let (sut, repository) = try makeSUT()
        defer { repository.delete() }
        try repository.git("tag", "v1.0")
        try repository.git("notes", "--ref=refs/notes/review", "add", "-m", "Looks good", "HEAD")

        #expect(try sut.refNames(under: "refs", at: repository.path) == ["refs/heads/main", "refs/notes/review", "refs/tags/v1.0"])
    }
}

// MARK: - SUT
private extension GitClientHistoryRealGitTests {
    func makeSUT() throws -> (sut: GitClient, repository: TemporaryGitRepository) {
        let repository = try TemporaryGitRepository()

        try repository.write("text\n", to: "Old name.txt")
        try repository.git("add", "--all")
        try repository.git("commit", "--quiet", "--message", "First commit")

        return (sut: .init(runner: ProcessGitRunner()), repository: repository)
    }
}
