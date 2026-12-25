import Foundation

// MARK: - History
extension GitClient {
    /// The commits after `start` up to and including `end`, oldest first, following first parents only.
    ///
    /// A renamed file gives both its old and its new path. A merge, which has more than one parent, gives no paths.
    /// This runs one extra git command for each commit that isn't a merge.
    public func commits(from start: String, to end: String, at path: String) throws -> [CommitRecord] {
        let command = GitCommand.logCommitRecords(range: "\(start)..\(end)")

        return try records(of: command, fieldCount: 6, at: path) { fields in
            guard let authoredAt = TimeInterval(fields[3]), let committedAt = TimeInterval(fields[4]) else {
                return nil
            }

            let parentShas = parentShas(from: fields[2])

            return .init(
                sha: fields[0],
                shortSha: fields[1],
                parentShas: parentShas,
                authoredAt: Date(timeIntervalSince1970: authoredAt),
                committedAt: Date(timeIntervalSince1970: committedAt),
                message: message(from: fields[5]),
                paths: parentShas.count > 1 ? [] : try changedPaths(ofCommit: fields[0], at: path)
            )
        }
    }

    /// Every commit reachable from `revision`, newest first, with a commit always before its parents.
    ///
    /// Merges are included. To leave them out, keep only the entries with at most one parent.
    public func history(from revision: String = "HEAD", at path: String) throws -> [CommitHistoryEntry] {
        return try records(of: .logHistory(revision: revision), fieldCount: 3, at: path) { fields in
            return .init(sha: fields[0], parentShas: parentShas(from: fields[1]), message: message(from: fields[2]))
        }
    }

    /// The file's text at `revision`, exactly as the runner gave it, or nil when the file doesn't exist there.
    ///
    /// `filePath` is relative to the repository root. This is for text files; a binary file's contents may not survive as a `String`.
    /// An unknown revision throws, and so does a path to a folder.
    public func fileText(of filePath: String, atRevision revision: String, at path: String) throws -> String? {
        do {
            return try untrimmedOutput(of: .catFileBlob(revision: revision, path: filePath), at: path)
        } catch let error as GitError {
            guard try isMissing(filePath, atRevision: revision, at: path) else {
                throw error
            }

            return nil
        }
    }

    /// The full name of every ref under `prefix`, such as `refs/heads/main`.
    ///
    /// Git matches whole path components: `refs/notes` matches `refs/notes/review`, but `refs/notes/rev` doesn't.
    public func refNames(under prefix: String, at path: String) throws -> [String] {
        return try lines(of: runExpectingSuccess(.refNames(prefix: prefix), at: path))
    }

    /// The commit time of every commit reachable from `revision`, in git's log order, newest first.
    ///
    /// This works for any ref. For example, each change to a notes ref is a commit, so passing `refs/notes/commits` shows how often and when its notes changed.
    /// Pass a notes ref by its full name, because git doesn't expand a short one here.
    public func commitDates(reachableFrom revision: String, at path: String) throws -> [Date] {
        let command = GitCommand.logCommitDates(revision: revision)

        return try lines(of: runExpectingSuccess(command, at: path)).map { line in
            guard let seconds = TimeInterval(line) else {
                throw GitError.unreadableOutput(command: command, output: line)
            }

            return Date(timeIntervalSince1970: seconds)
        }
    }
}

// MARK: - Private Methods
private extension GitClient {
    /// Splits a log into its records and their NUL-separated fields. The last field may hold anything, such as a whole message.
    /// Throws when a record has too few fields or `makeRecord` returns nil for it.
    func records<Record>(of command: GitCommand, fieldCount: Int, at path: String, makeRecord: ([String]) throws -> Record?) throws -> [Record] {
        return try untrimmedOutput(of: command, at: path).split(separator: "\u{1e}").map { record in
            let fields = record.split(separator: "\0", maxSplits: fieldCount - 1, omittingEmptySubsequences: false).map(String.init)

            guard fields.count == fieldCount, let result = try makeRecord(fields) else {
                throw GitError.unreadableOutput(command: command, output: String(record))
            }

            return result
        }
    }

    func parentShas(from field: String) -> [String] {
        return field.split(separator: " ").map(String.init)
    }

    func message(from field: String) -> String {
        return field.trimmingCharacters(in: .newlines)
    }

    /// Git fails the same way for a missing file and an unknown revision. Listing the path succeeds, with no output, only for a missing file.
    func isMissing(_ filePath: String, atRevision revision: String, at path: String) throws -> Bool {
        let listing = try runner.runGit(.lsTreeNames(revision: revision, path: filePath), at: path)

        return listing.exitCode == 0 && listing.output.isEmpty
    }

    func changedPaths(ofCommit sha: String, at path: String) throws -> [String] {
        return try untrimmedOutput(of: .diffTreePaths(commit: sha), at: path).split(separator: "\0").map(String.init)
    }
}
