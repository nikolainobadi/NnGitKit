import Testing
import Foundation
import NnGitKit
import NnGitTesting

struct GitClientHistoryTests {
    @Test
    func `Commits keep git's order and each lists its own paths`() throws {
        let older = makeRecord(sha: "aaa111", paths: ["Old.swift", "New name.swift"])
        let newer = makeRecord(sha: "bbb222", parentShas: ["aaa111"], paths: ["Other.swift"])
        let sut = makeSUT(records: [older, newer])

        #expect(try sut.commits(from: "v1.0", to: "HEAD", at: testRepoPath) == [older, newer])
    }

    @Test
    func `A root commit has no parents`() throws {
        let sut = makeSUT(records: [makeRecord(parentShas: [])])

        let commit = try #require(try sut.commits(from: "v1.0", to: "HEAD", at: testRepoPath).first)

        #expect(commit.parentShas.isEmpty)
    }

    @Test
    func `A merge lists both parents and no paths`() throws {
        let merge = makeRecord(parentShas: ["aaa111", "bbb222"], paths: [])
        let sut = makeSUT(records: [merge])

        #expect(try sut.commits(from: "v1.0", to: "HEAD", at: testRepoPath) == [merge])
    }

    @Test
    func `Author and commit times are read separately`() throws {
        let authoredAt = Date(timeIntervalSince1970: 1_000)
        let committedAt = Date(timeIntervalSince1970: 2_000)
        let sut = makeSUT(records: [makeRecord(authoredAt: authoredAt, committedAt: committedAt)])

        let commit = try #require(try sut.commits(from: "v1.0", to: "HEAD", at: testRepoPath).first)

        #expect(commit.authoredAt == authoredAt)
        #expect(commit.committedAt == committedAt)
    }

    @Test
    func `A message keeps its blank lines`() throws {
        let message = "Fix login\n\nKeep the session open.\n\nReviewed-by: Jane Doe"
        let sut = makeSUT(records: [makeRecord(message: message)])

        #expect(try sut.commits(from: "v1.0", to: "HEAD", at: testRepoPath).map(\.message) == [message])
    }

    @Test
    func `A path keeps its leading space`() throws {
        let paths = [" notes.txt", "README.md"]
        let sut = makeSUT(records: [makeRecord(paths: paths)])

        #expect(try sut.commits(from: "v1.0", to: "HEAD", at: testRepoPath).map(\.paths) == [paths])
    }

    @Test
    func `A range without commits gives an empty list`() throws {
        let sut = makeSUT(records: [])

        #expect(try sut.commits(from: "v1.0", to: "HEAD", at: testRepoPath).isEmpty)
    }

    @Test
    func `A commit record that can't be read is thrown as unreadable`() {
        let sut = makeSUT(logOutput: "\u{1e}aaa111")

        let error = #expect(throws: GitError.self) {
            try sut.commits(from: "v1.0", to: "HEAD", at: testRepoPath)
        }

        guard case .unreadableOutput(let command, let unreadable) = error else {
            Issue.record("Expected unreadable output")
            return
        }

        #expect(command == .logCommitRecords(range: "v1.0..HEAD"))
        #expect(unreadable == "aaa111")
    }
}

// MARK: - Full History
extension GitClientHistoryTests {
    @Test
    func `The history is read newest first with each commit's parents`() throws {
        let merge = CommitHistoryEntry(sha: "ccc333", parentShas: ["aaa111", "bbb222"], message: "Merge side\n\nReviewed-by: Jane Doe")
        let older = CommitHistoryEntry(sha: "aaa111", parentShas: ["fff999"], message: "Fix login")
        let sut = makeSUT(history: [merge, older])

        #expect(try sut.history(at: testRepoPath) == [merge, older])
    }

    @Test
    func `A root commit in the history has no parents`() throws {
        let root = CommitHistoryEntry(sha: "aaa111", parentShas: [], message: "First commit")
        let sut = makeSUT(history: [root])

        #expect(try sut.history(at: testRepoPath) == [root])
    }

    @Test
    func `A history entry that can't be read is thrown as unreadable`() {
        let sut = makeSUT(logOutput: "\u{1e}aaa111")

        let error = #expect(throws: GitError.self) {
            try sut.history(at: testRepoPath)
        }

        guard case .unreadableOutput(let command, let unreadable) = error else {
            Issue.record("Expected unreadable output")
            return
        }

        #expect(command == .logHistory(revision: "HEAD"))
        #expect(unreadable == "aaa111")
    }
}

// MARK: - Ref Names
extension GitClientHistoryTests {
    @Test
    func `Each ref under a prefix is listed`() throws {
        let refs = ["refs/notes/commits", "refs/notes/review"]
        let sut = makeSUT(refs: refs)

        #expect(try sut.refNames(under: "refs/notes", at: testRepoPath) == refs)
    }

    @Test
    func `A prefix without refs gives an empty list`() throws {
        let sut = makeSUT(refs: [])

        #expect(try sut.refNames(under: "refs/notes", at: testRepoPath).isEmpty)
    }
}

// MARK: - Commit Dates
extension GitClientHistoryTests {
    @Test
    func `Commit dates are read newest first`() throws {
        let dates = [Date(timeIntervalSince1970: 2_000), Date(timeIntervalSince1970: 1_000)]
        let sut = makeSUT(dates: dates)

        #expect(try sut.commitDates(reachableFrom: "HEAD", at: testRepoPath) == dates)
    }

    @Test
    func `A commit date that isn't a time is thrown as unreadable`() {
        let sut = makeSUT(logOutput: "2000\nyesterday\n")

        let error = #expect(throws: GitError.self) {
            try sut.commitDates(reachableFrom: "HEAD", at: testRepoPath)
        }

        guard case .unreadableOutput(let command, let unreadable) = error else {
            Issue.record("Expected unreadable output")
            return
        }

        #expect(command == .logCommitDates(revision: "HEAD"))
        #expect(unreadable == "yesterday")
    }
}

// MARK: - Helpers
private extension GitClientHistoryTests {
    var testRepoPath: String {
        return "/repo"
    }

    func makeRecord(
        sha: String = "abc123def",
        parentShas: [String] = ["fff999"],
        authoredAt: Date = Date(timeIntervalSince1970: 100),
        committedAt: Date = Date(timeIntervalSince1970: 100),
        message: String = "Fix login",
        paths: [String] = ["Login.swift"]
    ) -> CommitRecord {
        return .init(
            sha: sha,
            shortSha: String(sha.prefix(4)),
            parentShas: parentShas,
            authoredAt: authoredAt,
            committedAt: committedAt,
            message: message,
            paths: paths
        )
    }

    func logEntry(_ record: CommitRecord) -> String {
        let fields = [
            record.sha,
            record.shortSha,
            record.parentShas.joined(separator: " "),
            String(Int(record.authoredAt.timeIntervalSince1970)),
            String(Int(record.committedAt.timeIntervalSince1970)),
            record.message + "\n"
        ]

        return "\u{1e}" + fields.joined(separator: "\0") + "\n"
    }

    func historyLogEntry(_ entry: CommitHistoryEntry) -> String {
        let fields = [entry.sha, entry.parentShas.joined(separator: " "), entry.message + "\n"]

        return "\u{1e}" + fields.joined(separator: "\0") + "\n"
    }

    func result(for command: GitCommand, output: String) -> MockGitCommandRunner.GitResult {
        return .init(command: command, path: testRepoPath, output: .init(exitCode: 0, output: output))
    }

    func pathsResult(for record: CommitRecord) -> MockGitCommandRunner.GitResult {
        let output = record.paths.map({ $0 + "\0" }).joined()

        return result(for: .diffTreePaths(commit: record.sha), output: output)
    }
}

// MARK: - SUT
private extension GitClientHistoryTests {
    func makeSUT(
        records: [CommitRecord] = [],
        history: [CommitHistoryEntry] = [],
        refs: [String] = [],
        dates: [Date] = [],
        logOutput: String? = nil
    ) -> GitClient {
        let logs = [
            result(for: .logCommitRecords(range: "v1.0..HEAD"), output: logOutput ?? records.map(logEntry).joined()),
            result(for: .logHistory(revision: "HEAD"), output: logOutput ?? history.map(historyLogEntry).joined()),
            result(for: .logCommitDates(revision: "HEAD"), output: logOutput ?? dates.map({ "\(Int($0.timeIntervalSince1970))\n" }).joined())
        ]
        let refNames = result(for: .refNames(prefix: "refs/notes"), output: refs.map({ $0 + "\n" }).joined())
        let paths = records.filter({ $0.parentShas.count < 2 }).map(pathsResult)

        return .init(runner: MockGitCommandRunner(gitResults: logs + paths + [refNames], gitHubResults: []))
    }
}
