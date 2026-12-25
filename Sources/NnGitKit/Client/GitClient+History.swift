// MARK: - History
extension GitClient {
    public func commits(from start: String, to end: String, at path: String) throws -> [CommitRecord] {
        throw CancellationError()
    }
}
