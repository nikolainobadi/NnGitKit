public struct CommitHistoryEntry: Sendable, Equatable {
    public let sha: String
    public let parentShas: [String]
    public let message: String

    public init(sha: String, parentShas: [String], message: String) {
        self.sha = sha
        self.parentShas = parentShas
        self.message = message
    }
}
