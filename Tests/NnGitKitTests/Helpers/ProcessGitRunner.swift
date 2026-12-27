import Foundation
import NnGitKit

/// Runs the real git, isolated from the developer's own git settings and environment.
struct ProcessGitRunner: GitCommandRunner {
    func runGit(_ command: GitCommand, at path: String) throws -> GitCommandOutput {
        return try run(command.arguments(at: path))
    }

    func runGitHub(_ command: GitHubCommand, at path: String?) throws -> GitCommandOutput {
        throw GitHubUnavailable()
    }
}

// MARK: - Raw Arguments
extension ProcessGitRunner {
    func run(_ arguments: [String]) throws -> GitCommandOutput {
        let process = Process()
        let pipe = Pipe()

        process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        process.arguments = arguments
        process.environment = environment
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = pipe
        process.standardError = pipe

        try process.run()

        let data = try pipe.fileHandleForReading.readToEnd() ?? Data()

        process.waitUntilExit()

        return .init(exitCode: process.terminationStatus, output: String(decoding: data, as: UTF8.self))
    }
}

// MARK: - Dependencies
extension ProcessGitRunner {
    struct GitHubUnavailable: Error {}
}

// MARK: - Private Methods
private extension ProcessGitRunner {
    var environment: [String: String] {
        let inherited = ProcessInfo.processInfo.environment.filter { !$0.key.hasPrefix("GIT_") }
        let isolated = [
            "GIT_CONFIG_GLOBAL": "/dev/null",
            "GIT_CONFIG_SYSTEM": "/dev/null",
            "GIT_AUTHOR_NAME": "Jane Doe",
            "GIT_AUTHOR_EMAIL": "jane@example.com",
            "GIT_COMMITTER_NAME": "Jane Doe",
            "GIT_COMMITTER_EMAIL": "jane@example.com"
        ]

        return inherited.merging(isolated) { _, new in new }
    }
}
