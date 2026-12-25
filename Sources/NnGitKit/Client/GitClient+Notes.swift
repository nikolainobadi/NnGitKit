// MARK: - Notes
extension GitClient {
    /// Attaches a note to `commit` in the notes ref `ref`.
    ///
    /// Throws when the commit already has a note in that ref, because git is never told to overwrite one.
    /// Pass a full ref, such as `refs/notes/commits`, which is git's default. Git expands a short name for notes commands but not for a log.
    public func addNote(_ text: String, to commit: String, ref: String, at path: String) throws {
        try runExpectingSuccess(.notesAdd(ref: ref, message: text, commit: commit), at: path)
    }

    public func noteText(for commit: String, ref: String, at path: String) throws -> String? {
        throw CancellationError()
    }
}
