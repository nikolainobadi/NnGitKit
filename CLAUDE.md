# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Build & Test Commands

```bash
swift build                                              # Build all targets
swift test                                               # Run all tests
swift test --filter NnGitKitTests.GitClientBranchesTests # Run a single test suite
```

`.nnci/nnci.json` configures the `NnGitKit-Package` scheme for macOS arm64.

## Skill Documentation

`Skills/nn-git-kit/` holds the API-reference skill for this package (`SKILL.md`, `ApiReference.md`,
`TestingReference.md`). It lives here so the API and its documentation change in the same PR.

- **Any PR changing the public API must update `Skills/`.** Nothing enforces this in CI, so check it
  by hand whenever a PR touches `public` declarations in `Sources/`. `ApiReference.md` lists the
  `GitCommand`/`GitHubCommand` case each client method runs and how it treats non-zero exits, so
  changing either one is an API change for the docs too.
- **`Skills/nn-git-kit/.claude-plugin/plugin.json` deliberately has no `version` field.**
- **SwiftPM ignores `Skills/`.** It is not a target and must not become one.
- `Skills/nn-git-kit/skills/nn-git-kit/manifest.json` pins the sha and per-file hashes of the `Sources/`
  state the docs describe. Regenerate it when the docs are updated.

`.claude/settings.json` enables the `nn-git-kit` and `nn-testing` plugins for this repository.

Requires Swift 6.4 tools and macOS 15+. Every target treats warnings as errors.

## Architecture

NnGitKit is a dependency-free Swift package (macOS-only, SPM-only) with two library targets:

**NnGitKit**: typed commands plus clients that run and parse them.
- `Running/`: `GitCommand` and `GitHubCommand` enums model each `git`/`gh` invocation. `GitCommand.arguments(at:)` produces `["-C", path, ...]`, and `GitHubCommand.arguments` produces the `gh` argument list. `GitCommandRunner` is the protocol consumers implement. It returns `GitCommandOutput(exitCode:output:)` and does not throw for non-zero exits.
- `Client/`: `GitClient` and `GitHubClient` are `Sendable` structs wrapping a runner. Each feature area is its own extension file (`GitClient+Branches`, `+Status`, `+Commits`, `+History`, `+Notes`, `+Clones`, `+Remotes`, `+Tracking`, `+Stash`, `+Worktrees`, `+Discard`, `+Reset`, `+Tags`, `+Config`, `+Init`, and `GitHubClient+Repos`, `+PullRequests`, `+Releases`), along with the value types they return. Failures surface as `GitError` and `GitHubError`, plus `GitIndexRestoreError` from `commitAll` (all `LocalizedError`).
- `DefaultBranch/`: helpers for detecting a repo's default branch from candidate refs.

**NnGitTesting**: test doubles that re-export NnGitKit.
- `MockGitCommandRunner` returns the first scripted result matched by command and path, and throws `UnexpectedCommand` for anything unscripted. Results are not consumed; repeated matching calls return the same result.
- `RecordingGitCommandRunner` wraps the mock and records every call, including unscripted ones. `gitCalls`/`gitHubCalls` include paths; `gitCommands`/`gitHubCommands` contain commands only.

## Key Patterns

- **The package never launches processes.** All execution goes through a consumer-supplied `GitCommandRunner`. NnGitKit must stay free of any shell or process dependency.
- **Arguments, not shell strings.** Every value is passed as its own argument, so names containing shell metacharacters stay literal.
- **Exit codes are data.** Runners report non-zero exits, and clients decide whether that is an error (`runExpectingSuccess`) or a meaningful answer (for example, `isAncestor`, or a 404 from the GitHub API meaning "not found").
- **GitHub repository reads have distinct output contracts.** `repositories(ownedBy:limit:includeArchived:)` decodes a JSON array and defaults to 1,000 results with archived repositories excluded. `repository(_:)` decodes one JSON object and returns `nil` when a failed lookup contains `Could not resolve to a Repository`. Both throw `GitHubError.unexpectedOutput` for undecodable JSON.
- **Clone URLs follow gh’s configured transport.** `GitHubClient.gitTransport()` reads `gh config get git_protocol` and returns `nil` for a non-zero exit, empty output, or an unrecognized value. `GitHubRepository.cloneURL(for:)` uses `sshURL` for `.ssh` and appends `.git` to `url` for `.https` or `nil`.
- **Cloning runs in the destination's parent folder.** `GitClient.clone(url:to:)` takes an absolute destination, with an existing parent folder and no existing destination. It runs `.clone(url:destination:)` at that parent path; mock results must use the parent path too.
- **`commitAll` puts the index back when it fails.** `commitAll(message:at:)` saves the index with `.writeTree`, then stages and commits everything. If either fails, it restores the index with `.readTree` and throws the original error, or `GitIndexRestoreError` with both errors if the restore fails too. If `.writeTree` fails, nothing has been staged. Files changed by hooks keep those changes, and restoring the saved tree leaves intent-to-add files untracked.
- **Shared clones run in the source repository.** `createSharedClone(of:at:)` runs `.cloneShared` at the source's path, so mock results must use that path. The clone starts without a checkout and borrows objects from the source. The caller deletes the clone and must keep the source objects available while using it. `checkOutDetached` keeps plain git's behavior unless the caller opts in to discarding changes or skipping hooks.
- **Range reads and full history walk different commits.** `commits(from:to:at:)` follows first parents oldest first and runs `.diffTreePaths` for each non-merge commit. `history(from:at:)` includes all reachable commits and lists each commit before its parents.
- **Use `untrimmedOutput` for whitespace-sensitive git output.** `runExpectingSuccess` trims successful output. `fileText(of:atRevision:at:)` preserves the runner's output and follows a failed blob read with `.lsTreeNames` to distinguish a missing repository-relative path from an invalid revision.
- **Use full names for notes refs.** `commitDates(reachableFrom:at:)` needs the full notes ref, such as `refs/notes/commits`, because `git log` does not expand short notes names the way `git notes` does.
- **Ignored path listings differ.** `ignoredTrackedPaths(at:)` finds tracked files matching `.gitignore`; `ignoredUntrackedPaths(at:)` uses all standard exclude sources and collapses fully ignored folders into entries ending in `/`. Its output is NUL-separated and paths are not trimmed.
- New git or gh functionality means adding a `GitCommand`/`GitHubCommand` case with its arguments, a client method that runs and parses it, and tests at both levels.

## Testing Conventions

- `Tests/NnGitKitTests/` is organized by component: `Client/GitClient/`, `Client/GitHubClient/`, `Client/Models/`, `DefaultBranch/`, `Running/`, and `NnGitTesting/`, with shared helpers in `Helpers/`.
- Uses Swift Testing (`import Testing`, `@Test`, `#expect`), not XCTest.
- Client tests script runner results with `MockGitCommandRunner.GitResult`/`GitHubResult` and assert the exact command sequence through `RecordingGitCommandRunner`.
- `GitHubClientRepositoriesTests` scripts `.repoList`, `.repoDetails`, and `.gitTransport` with a `nil` runner path. Repository fixtures use gh’s JSON field names, including `sshUrl`, and ISO 8601 timestamps for `pushedAt`.
- `*RealGitTests` suites check behavior that mocks can't show. They run `/usr/bin/git` through `ProcessGitRunner`, isolated from the developer's git settings. Use `defer` to delete the `TemporaryGitRepository` and any shared clone created by the test. Both helpers are in `Tests/NnGitKitTests/Helpers/` and must stay in the test target, because the library never launches processes.
- `CommandArgumentsTests` verifies the argument list produced for each command case.
