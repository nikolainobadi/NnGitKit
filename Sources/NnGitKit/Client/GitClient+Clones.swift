// MARK: - Clones
extension GitClient {
    /// Clones `repository` into `clonePath` without copying its history or checking out any files. Both paths must be absolute.
    ///
    /// The clone borrows the repository's objects, so it stops working if the repository is deleted or prunes them.
    /// The caller deletes the clone.
    public func createSharedClone(of repository: String, at clonePath: String) throws {
        try runExpectingSuccess(.cloneShared(repository: repository, destination: clonePath), at: repository)
    }

    /// Checks out `commit` without a branch, leaving `HEAD` detached.
    ///
    /// By default this acts like plain git: a checkout that would overwrite uncommitted changes throws, and hooks run.
    /// - Warning: Passing true for `discardingChanges` loses uncommitted changes to tracked files, and any untracked files in the way of the commit's files.
    public func checkOutDetached(_ commit: String, discardingChanges: Bool = false, runningHooks: Bool = true, at path: String) throws {
        try runExpectingSuccess(.checkoutDetached(commit: commit, force: discardingChanges, skipsHooks: !runningHooks), at: path)
    }
}
