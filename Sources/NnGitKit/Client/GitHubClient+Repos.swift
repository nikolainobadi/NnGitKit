import Foundation

// MARK: - Repos
extension GitHubClient {
    public func isAuthenticated() throws -> Bool {
        return try runner.runGitHub(.authStatus, at: nil).exitCode == 0
    }

    public func authenticatedLogin() throws -> String? {
        let endpoint = "user"

        return try readAPI(.apiRead(endpoint: endpoint, jq: ".login"), endpoint: endpoint).flatMap(nonEmpty)
    }

    public func gitTransport() throws -> GitTransport? {
        let result = try runner.runGitHub(.gitTransport, at: nil)

        guard result.exitCode == 0, let value = nonEmpty(result.output) else {
            return nil
        }

        return GitTransport(rawValue: value)
    }

    public func repoExists(_ repo: String) throws -> Bool {
        let endpoint = "repos/\(repo)"

        return try readAPI(.apiRead(endpoint: endpoint, jq: ".full_name"), endpoint: endpoint) != nil
    }

    public func repositoryOwner(at path: String) throws -> String? {
        return nonEmpty(try runExpectingSuccess(.repoOwner, at: path))
    }

    public func repositoryNameWithOwner(at path: String) throws -> String? {
        let result = try runner.runGitHub(.repoNameWithOwner, at: path)

        guard result.exitCode == 0 else {
            return nil
        }

        return nonEmpty(result.output)
    }

    public func repositoryVisibility(of repo: String) throws -> RepoVisibility {
        let output = try runExpectingSuccess(.repoVisibility(repo: repo), at: nil)

        guard let visibility = RepoVisibility(rawValue: output.lowercased()) else {
            throw GitHubError.unexpectedOutput(command: .repoVisibility(repo: repo), output: output)
        }

        return visibility
    }

    public func defaultBranch(of repo: String) throws -> String {
        let command = GitHubCommand.repoDefaultBranch(repo: repo)

        guard let branch = nonEmpty(try runExpectingSuccess(command, at: nil)) else {
            throw GitHubError.unexpectedOutput(command: command, output: "")
        }

        return branch
    }

    public func repositories(ownedBy owner: String, limit: Int = 1000, includeArchived: Bool = false) throws -> [GitHubRepository] {
        let command = GitHubCommand.repoList(owner: owner, limit: limit, includeArchived: includeArchived)
        let output = try runExpectingSuccess(command, at: nil)

        let repositories: [RepositoryJSON] = try decodeJSON(output, command: command)

        return repositories.map(\.repository)
    }

    public func repository(_ repo: String) throws -> GitHubRepository? {
        let command = GitHubCommand.repoDetails(repo: repo)
        guard let result = try runAllowingMissing(command, missingMarker: Self.unresolvedRepositoryMarker) else {
            return nil
        }

        guard result.exitCode == 0 else {
            throw GitHubError.commandFailed(command: command, exitCode: result.exitCode, output: result.output)
        }

        let repository: RepositoryJSON = try decodeJSON(result.output, command: command)

        return repository.repository
    }

    public func fileContents(atPath path: String, in repo: String) throws -> String? {
        let endpoint = "repos/\(repo)/contents/\(path)"

        return try readAPI(.apiReadRaw(endpoint: endpoint), endpoint: endpoint)
    }

    public func licenseSPDX(in repo: String) throws -> String? {
        let endpoint = "repos/\(repo)/license"

        guard let spdx = try readAPI(.apiRead(endpoint: endpoint, jq: ".license.spdx_id"), endpoint: endpoint).flatMap(nonEmpty) else {
            return nil
        }

        return spdx == "NOASSERTION" ? nil : spdx
    }

    public func createRepo(_ repo: String, visibility: RepoVisibility, license: String?) throws {
        try runExpectingSuccess(.createRepo(repo: repo, visibility: visibility, license: license), at: nil)
    }

    public func createRepo(_ repo: String, visibility: RepoVisibility, description: String, sourcePath: String, remote: String) throws {
        try runExpectingSuccess(.createRepoFromSource(repo: repo, visibility: visibility, description: description, sourcePath: sourcePath, remote: remote), at: nil)
    }

    public func cloneRepo(_ repo: String, into destinationPath: String) throws {
        try runExpectingSuccess(.cloneRepo(repo: repo, destinationPath: destinationPath), at: nil)
    }
}

// MARK: - Private Methods
private extension GitHubClient {
    static let unresolvedRepositoryMarker = "Could not resolve to a Repository"

    func decodeJSON<Value: Decodable>(_ output: String, command: GitHubCommand) throws -> Value {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        do {
            return try decoder.decode(Value.self, from: Data(output.utf8))
        } catch {
            throw GitHubError.unexpectedOutput(command: command, output: output)
        }
    }
}

// MARK: - Dependencies
private struct RepositoryJSON: Decodable {
    let name: String
    let nameWithOwner: String
    let description: String?
    let isArchived: Bool
    let isFork: Bool
    let url: String
    let sshUrl: String
    let pushedAt: Date?

    var repository: GitHubRepository {
        return .init(name: name, nameWithOwner: nameWithOwner, description: description ?? "", isArchived: isArchived, isFork: isFork, url: url, sshURL: sshUrl, pushedAt: pushedAt)
    }
}
