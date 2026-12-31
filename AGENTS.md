# Working on GitNest

GitNest is a macOS window app that finds unfinished local Git work. Keep it
independent from other apps.

## Project conventions

- Swift 6, strict concurrency, macOS 14+, bundle ID `com.3tonua.gitnest`.
  Use XcodeGen with a root `project.yml` and a shared `GitNest` scheme.
  Keep generated projects out of Git. Use local ad hoc signing for Debug.
- `App/` owns the window, optional menu bar summary, settings and lifecycle.
  Keep UI state on the main actor.
- `Packages/GitNestCore/` is a local Swift package. It owns typed models,
  scanning, Git parsing and queries. Keep it free of AppKit and SwiftUI.
  Inject clock, storage and process execution where needed.
- Prefer Apple frameworks and small testable components. Keep UI strings
  localizable. Use English for public docs, identifiers and commit messages.

## Safety and privacy

- Public repository. Use invented examples in tests, screenshots and docs.
  Never commit real repository paths, remotes with credentials or account data.
- v1 is read-only. Do not commit, checkout, pull, push, reset, clean, prune
  or delete branches or worktrees.
- Invoke system Git with an argument array, never through a shell. Disable
  interactive prompts, optional locks, hooks and external diff drivers.
- Do not fetch remotes. Ahead/behind compares against local remote-tracking refs.
- Demo and test runs must work offline on synthetic repositories only.

## Validation once the scaffold exists

```sh
swift test --package-path Packages/GitNestCore
xcodegen generate
xcodebuild -project GitNest.xcodeproj -scheme GitNest -configuration Debug \
  -destination 'platform=macOS' -derivedDataPath "$PWD/.build/DerivedData" build
git diff --check
```
