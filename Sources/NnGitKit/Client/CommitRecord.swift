import Foundation

public struct CommitRecord: Sendable, Equatable {
    public let sha: String
    public let shortSha: String
    public let parentShas: [String]
    public let authoredAt: Date
    public let committedAt: Date
    public let message: String
    public let paths: [String]

    public init(
        sha: String,
        shortSha: String,
        parentShas: [String],
        authoredAt: Date,
        committedAt: Date,
        message: String,
        paths: [String]
    ) {
        self.sha = sha
        self.shortSha = shortSha
        self.parentShas = parentShas
        self.authoredAt = authoredAt
        self.committedAt = committedAt
        self.message = message
        self.paths = paths
    }
}
