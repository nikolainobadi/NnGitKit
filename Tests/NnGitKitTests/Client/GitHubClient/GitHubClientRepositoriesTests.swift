import Testing
import Foundation
import NnGitKit
import NnGitTesting

struct GitHubClientRepositoriesTests {
    @Test
    func `An owner's repositories are read from gh's JSON`() throws {
        let repository = makeRepository()
        let sut = makeSUT(command: listCommand, output: success("[\(try repositoryJSON(repository))]")).sut

        #expect(try sut.repositories(ownedBy: owner) == [repository])
    }

    @Test
    func `A repository without a description has an empty description`() throws {
        let sut = makeSUT(command: listCommand, output: success("[\(try repositoryJSON(makeRepository(), includesDescription: false))]")).sut
        let repository = try #require(try sut.repositories(ownedBy: owner).first)

        #expect(repository.description == "")
    }

    @Test
    func `A repository without a push date has no push date`() throws {
        let sut = makeSUT(command: listCommand, output: success("[\(try repositoryJSON(makeRepository(pushedAt: nil)))]")).sut
        let repository = try #require(try sut.repositories(ownedBy: owner).first)

        #expect(repository.pushedAt == nil)
    }

    @Test
    func `An owner without repositories has an empty list`() throws {
        let sut = makeSUT(command: listCommand, output: success("[]")).sut

        #expect(try sut.repositories(ownedBy: owner) == [])
    }

    @Test
    func `Listing by default leaves out archived repositories and allows up to 1000`() throws {
        let (sut, runner) = makeSUT(command: listCommand, output: success("[]"))

        _ = try sut.repositories(ownedBy: owner)

        #expect(runner.gitHubCommands == [.repoList(owner: owner, limit: 1000, includeArchived: false)])
    }

    @Test
    func `Listing can include archived repositories with a custom limit`() throws {
        let command = GitHubCommand.repoList(owner: owner, limit: 50, includeArchived: true)
        let (sut, runner) = makeSUT(command: command, output: success("[]"))

        _ = try sut.repositories(ownedBy: owner, limit: 50, includeArchived: true)

        #expect(runner.gitHubCommands == [command])
    }

    @Test
    func `A failed list throws with gh's output`() {
        let sut = makeSUT(command: listCommand, output: failure("HTTP 401: Bad credentials")).sut

        #expect(throws: GitHubError.commandFailed(command: listCommand, exitCode: 1, output: "HTTP 401: Bad credentials")) {
            try sut.repositories(ownedBy: owner)
        }
    }

    @Test
    func `A list in an unexpected shape throws`() {
        let sut = makeSUT(command: listCommand, output: success("not json")).sut

        #expect(throws: GitHubError.unexpectedOutput(command: listCommand, output: "not json")) {
            try sut.repositories(ownedBy: owner)
        }
    }
}

// MARK: - Single Repository
extension GitHubClientRepositoriesTests {
    @Test
    func `A single repository is read from gh's JSON`() throws {
        let repository = makeRepository()
        let sut = makeSUT(command: detailsCommand, output: success(try repositoryJSON(repository))).sut

        #expect(try sut.repository(repository.nameWithOwner) == repository)
    }

    @Test
    func `A repository GitHub can't resolve doesn't exist`() throws {
        let sut = makeSUT(command: detailsCommand, output: failure("GraphQL: Could not resolve to a Repository with the name 'nikolainobadi/CodeLaunch'. (repository)")).sut

        #expect(try sut.repository("nikolainobadi/CodeLaunch") == nil)
    }

    @Test
    func `Any other failure throws instead of reporting a missing repository`() {
        let sut = makeSUT(command: detailsCommand, output: failure("HTTP 401: Bad credentials")).sut

        #expect(throws: GitHubError.commandFailed(command: detailsCommand, exitCode: 1, output: "HTTP 401: Bad credentials")) {
            try sut.repository("nikolainobadi/CodeLaunch")
        }
    }

    @Test
    func `A repository in an unexpected shape throws`() {
        let sut = makeSUT(command: detailsCommand, output: success("[]")).sut

        #expect(throws: GitHubError.unexpectedOutput(command: detailsCommand, output: "[]")) {
            try sut.repository("nikolainobadi/CodeLaunch")
        }
    }
}

// MARK: - Git Transport
extension GitHubClientRepositoriesTests {
    @Test(arguments: [GitTransport.https, .ssh])
    func `The git transport is read from gh's config`(gitTransport: GitTransport) throws {
        let sut = makeSUT(command: .gitTransport, output: success("\(gitTransport.rawValue)\n")).sut

        #expect(try sut.gitTransport() == gitTransport)
    }

    @Test(arguments: [
        GitCommandOutput(exitCode: 0, output: ""),
        GitCommandOutput(exitCode: 0, output: "telnet"),
        GitCommandOutput(exitCode: 1, output: "unknown key")
    ])
    func `A git transport that can't be read is unknown`(output: GitCommandOutput) throws {
        let sut = makeSUT(command: .gitTransport, output: output).sut

        #expect(try sut.gitTransport() == nil)
    }
}

// MARK: - Clone URL
extension GitHubClientRepositoriesTests {
    @Test
    func `An SSH transport clones from the SSH URL`() {
        let repository = makeRepository()

        #expect(repository.cloneURL(for: .ssh) == repository.sshURL)
    }

    @Test(arguments: [GitTransport.https, nil])
    func `Any other transport clones from the HTTPS URL ending in git`(gitTransport: GitTransport?) {
        let repository = makeRepository()

        #expect(repository.cloneURL(for: gitTransport) == repository.url + ".git")
    }
}

// MARK: - Helpers
private extension GitHubClientRepositoriesTests {
    var owner: String {
        return "nikolainobadi"
    }

    var listCommand: GitHubCommand {
        return .repoList(owner: owner, limit: 1000, includeArchived: false)
    }

    var detailsCommand: GitHubCommand {
        return .repoDetails(repo: "nikolainobadi/CodeLaunch")
    }

    func makeRepository(pushedAt: Date? = Date(timeIntervalSince1970: 1_780_000_000)) -> GitHubRepository {
        return .init(
            name: "CodeLaunch",
            nameWithOwner: "nikolainobadi/CodeLaunch",
            description: "Launch projects",
            isArchived: false,
            isFork: false,
            url: "https://github.com/nikolainobadi/CodeLaunch",
            sshURL: "git@github.com:nikolainobadi/CodeLaunch.git",
            pushedAt: pushedAt
        )
    }

    func repositoryJSON(_ repository: GitHubRepository, includesDescription: Bool = true) throws -> String {
        let fields: [String: Any] = [
            "name": repository.name,
            "nameWithOwner": repository.nameWithOwner,
            "description": includesDescription ? repository.description : NSNull(),
            "isArchived": repository.isArchived,
            "isFork": repository.isFork,
            "url": repository.url,
            "sshUrl": repository.sshURL,
            "pushedAt": repository.pushedAt.map({ ISO8601DateFormatter().string(from: $0) as Any }) ?? NSNull()
        ]

        return String(decoding: try JSONSerialization.data(withJSONObject: fields), as: UTF8.self)
    }

    func success(_ output: String) -> GitCommandOutput {
        return .init(exitCode: 0, output: output)
    }

    func failure(_ output: String) -> GitCommandOutput {
        return .init(exitCode: 1, output: output)
    }
}

// MARK: - SUT
private extension GitHubClientRepositoriesTests {
    func makeSUT(command: GitHubCommand, output: GitCommandOutput) -> (sut: GitHubClient, runner: RecordingGitCommandRunner) {
        let runner = RecordingGitCommandRunner(gitResults: [], gitHubResults: [.init(command: command, path: nil, output: output)])

        return (.init(runner: runner), runner)
    }
}
