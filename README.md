# GitNest

Find unfinished work across local Git repositories and worktrees.

GitNest is a macOS window app. Choose one or more folders. GitNest finds normal repositories and linked worktrees, then shows uncommitted files, unpublished commits and leftover working copies. GitHub authorization is not required.

Version 0.1.0 is read-only. It never commits, checks out, pulls, pushes, fetches, resets, cleans, prunes or deletes branches or worktrees.

Ahead/behind counts compare against local remote-tracking refs such as `origin/main`. GitNest does not fetch, so those counts are not a live view of the server.

## Screenshots

Window captures from this candidate. Demo mode uses fictional repositories. Real mode was scanned from a temporary fixture.

### Demo, light

![GitNest demo window in light appearance](docs/screenshots/demo-light.png)

### Demo, dark

![GitNest demo window in dark appearance](docs/screenshots/demo-dark.png)

### Real fixture, light

![GitNest real window in light appearance](docs/screenshots/real-light.png)

### Real fixture, dark

![GitNest real window in dark appearance](docs/screenshots/real-dark.png)

## Requirements

- macOS 14 or later
- Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen)
- A system Git installation

## Build

```sh
xcodegen generate
xcodebuild -project GitNest.xcodeproj -scheme GitNest -configuration Debug \
  -destination 'platform=macOS' -derivedDataPath "$PWD/.build/DerivedData" build
```

The Debug app is written to `.build/DerivedData/Build/Products/Debug/GitNest.app`.

## Run

```sh
open .build/DerivedData/Build/Products/Debug/GitNest.app
```

Demo mode uses fictional repositories and does not scan your folders:

```sh
open .build/DerivedData/Build/Products/Debug/GitNest.app --args --demo
```

## First scan

1. Open GitNest.
2. Choose **Add Folder** and pick a directory that contains several projects.
3. Use the sidebar filters for uncommitted files, unpushed commits and worktrees.
4. Select a row to inspect staged, modified, untracked and conflicted files.
5. Use **Reveal in Finder** to open the working copy.

`Cmd+R` refreshes. Search matches repository name, branch and path.

## Tests

```sh
swift test --package-path Packages/GitNestCore
```

Tests create temporary repositories with a local bare remote. They do not scan your home folder.

## Package

```sh
./scripts/package.sh
```

See [docs/RELEASE.md](docs/RELEASE.md) for candidate limits. Local zips are ad hoc signed and are not a public installable release.

## Privacy

GitNest reads Git metadata in folders you select. It does not upload repository content, use accounts or include telemetry. Remote URLs are shown without credentials.

## License

MIT. See [LICENSE](LICENSE).
