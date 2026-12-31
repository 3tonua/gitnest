# GitNest 0.1.0 candidate

This document describes a local candidate build. It is not a public GitHub Release.

## What 0.1.0 includes

- Native macOS window app for unfinished local Git work.
- Read-only scans of folders the user chooses.
- Demo mode: `GitNest --demo`.
- Window screenshots in `docs/screenshots/`. `--appearance light|dark` sets GitNest appearance only and does not change the system appearance.

## What 0.1.0 does not include

- GitHub authorization, pull requests or remote operations.
- Fetch, commit, checkout, pull, push, reset, clean, prune or worktree deletion.
- Mac App Store packaging, notarization or a Homebrew cask.
- A claim that ahead/behind counts match the server. Counts compare local remote-tracking refs only.

## Local package

From the repository root:

```sh
./scripts/package.sh
```

The script writes `dist/GitNest-0.1.0.zip` and a SHA-256 file. The app is ad hoc signed (`CODE_SIGN_IDENTITY = "-"`). That is enough for local Debug and Release checks. It is not a public installable build.

## Validation

```sh
swift test --package-path Packages/GitNestCore
xcodegen generate
xcodebuild -project GitNest.xcodeproj -scheme GitNest -configuration Debug \
  -destination 'platform=macOS' -derivedDataPath "$PWD/.build/DerivedData" build
xcodebuild -project GitNest.xcodeproj -scheme GitNest -configuration Release \
  -destination 'platform=macOS' -derivedDataPath "$PWD/.build/DerivedData" build
```

Use `/Users/3ton/WEB/.grok-four-apps/scripts/with-mac-lock.sh GitNest` before builds and tests on the shared Mac.

## Acceptance scan times

On 2026-12-31 the isolated fixture set in `ScanAcceptanceTests` produced:

- Full scan: 1.642 s
- Repeat scan: 1.625 s
- Working copies found: 8

These times are from `swift test --package-path Packages/GitNestCore` on this Mac. They are not a product guarantee.
