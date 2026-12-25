// MARK: - Notes
extension GitClient {
    public func addNote(_ text: String, to commit: String, ref: String, at path: String) throws {
        throw CancellationError()
    }
}
