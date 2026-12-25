// MARK: - Notes
extension GitClient {
    /// Attaches a note to `commit` in the notes ref `ref`.
    ///
    /// Throws when the commit already has a note in that ref, because git is never told to overwrite one.
    /// Pass a full ref, such as `refs/notes/commits`, which is git's default. Git expands a short name for notes commands but not for a log.
    public func addNote(_ text: String, to commit: String, ref: String, at path: String) throws {
        try runExpectingSuccess(.notesAdd(ref: ref, message: text, commit: commit), at: path)
    }

    /// The text of the commit's note in the notes ref `ref`, without leading or trailing whitespace, or nil when it has none there.
    ///
    /// An unknown commit throws. Pass a full ref, such as `refs/notes/commits`.
    public func noteText(for commit: String, ref: String, at path: String) throws -> String? {
        do {
            return try runExpectingSuccess(.notesShow(ref: ref, commit: commit), at: path)
        } catch GitError.commandFailed(_, exitCode: 1, _) {
            return nil
        }
    }

    public func commitsWithNotes(ref: String, at path: String) throws -> [String] {
        throw CancellationError()
    }
}
