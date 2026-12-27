import Testing
import NnGitKit

struct GitIndexRestoreErrorTests {
    @Test
    func `The message gives the original failure and then the restore failure`() {
        let error = GitIndexRestoreError(
            originalError: GitError.commandFailed(command: .addAll, exitCode: 128, output: "permission denied"),
            restoreError: GitError.commandFailed(command: .readTree(tree: "abc123"), exitCode: 1, output: "index is locked")
        )

        #expect(error.localizedDescription == "`git add --all` failed with exit code 128.\npermission denied\nThe index couldn't be restored: `git read-tree abc123` failed with exit code 1.\nindex is locked")
    }
}
