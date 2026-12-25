import Foundation

/// Thrown when a git command fails and the index can't be put back afterwards, so the caller sees both failures.
public struct GitIndexRestoreError: Error, Sendable {
    public let originalError: any Error
    public let restoreError: any Error

    public init(originalError: any Error, restoreError: any Error) {
        self.originalError = originalError
        self.restoreError = restoreError
    }
}

// MARK: - LocalizedError
extension GitIndexRestoreError: LocalizedError {
    public var errorDescription: String? {
        return "\(originalError.localizedDescription)\nThe index couldn't be restored: \(restoreError.localizedDescription)"
    }
}
