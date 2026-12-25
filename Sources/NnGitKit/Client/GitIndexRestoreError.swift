public struct GitIndexRestoreError: Error, Sendable {
    public let originalError: any Error
    public let restoreError: any Error

    public init(originalError: any Error, restoreError: any Error) {
        self.originalError = originalError
        self.restoreError = restoreError
    }
}
