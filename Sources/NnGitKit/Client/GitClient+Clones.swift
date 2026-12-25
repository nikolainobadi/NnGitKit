// MARK: - Clones
extension GitClient {
    public func createSharedClone(of repository: String, at clonePath: String) throws {
        throw CancellationError()
    }
}
