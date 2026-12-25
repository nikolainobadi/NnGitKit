// MARK: - Clones
extension GitClient {
    /// Clones `repository` into `clonePath` without copying its history or checking out any files. Both paths must be absolute.
    ///
    /// The clone borrows the repository's objects, so it stops working if the repository is deleted or prunes them.
    /// The caller deletes the clone.
    public func createSharedClone(of repository: String, at clonePath: String) throws {
        try runExpectingSuccess(.cloneShared(repository: repository, destination: clonePath), at: repository)
    }

    public func checkOutDetached(_ commit: String, discardingChanges: Bool = false, runningHooks: Bool = true, at path: String) throws {
        throw CancellationError()
    }
}
