import Foundation

public struct GitHubRepository: Sendable, Equatable {
    public let name: String
    public let nameWithOwner: String
    public let description: String
    public let isArchived: Bool
    public let isFork: Bool
    public let url: String
    public let sshURL: String
    public let pushedAt: Date?

    public init(name: String, nameWithOwner: String, description: String, isArchived: Bool, isFork: Bool, url: String, sshURL: String, pushedAt: Date?) {
        self.name = name
        self.nameWithOwner = nameWithOwner
        self.description = description
        self.isArchived = isArchived
        self.isFork = isFork
        self.url = url
        self.sshURL = sshURL
        self.pushedAt = pushedAt
    }
}
