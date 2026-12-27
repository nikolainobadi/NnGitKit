import Testing
import NnGitKit
import NnGitTesting

struct GitClientFileTextTests {
    @Test
    func `A file's text is returned untrimmed`() throws {
        let text = "\n  let a = 1\n\nlet b = 2\n\n"
        let sut = makeSUT(blob: .init(exitCode: 0, output: text))

        #expect(try sut.fileText(of: testFilePath, atRevision: "abc123", at: testRepoPath) == text)
    }

    @Test
    func `A file that doesn't exist at the revision has no text`() throws {
        let sut = makeSUT(blob: missingBlob, listing: "")

        #expect(try sut.fileText(of: testFilePath, atRevision: "abc123", at: testRepoPath) == nil)
    }

    @Test
    func `A file that exists but can't be read is thrown`() {
        let sut = makeSUT(blob: missingBlob, listing: testFilePath + "\0")

        let error = #expect(throws: GitError.self) {
            try sut.fileText(of: testFilePath, atRevision: "abc123", at: testRepoPath)
        }

        guard case .commandFailed(let command, let exitCode, let output) = error else {
            Issue.record("Expected a failed command")
            return
        }

        #expect(command == .catFileBlob(revision: "abc123", path: testFilePath))
        #expect(exitCode == missingBlob.exitCode)
        #expect(output == missingBlob.output)
    }
}

// MARK: - Helpers
private extension GitClientFileTextTests {
    var testRepoPath: String {
        return "/repo"
    }

    var testFilePath: String {
        return "Sources/Login.swift"
    }

    var missingBlob: GitCommandOutput {
        return .init(exitCode: 128, output: "fatal: Not a valid object name")
    }
}

// MARK: - SUT
private extension GitClientFileTextTests {
    func makeSUT(blob: GitCommandOutput, listing: String? = nil) -> GitClient {
        let blobResult = MockGitCommandRunner.GitResult(command: .catFileBlob(revision: "abc123", path: testFilePath), path: testRepoPath, output: blob)
        let listingResult = listing.map { output in
            return MockGitCommandRunner.GitResult(command: .lsTreeNames(revision: "abc123", path: testFilePath), path: testRepoPath, output: .init(exitCode: 0, output: output))
        }

        return .init(runner: MockGitCommandRunner(gitResults: [blobResult] + [listingResult].compactMap({ $0 }), gitHubResults: []))
    }
}
