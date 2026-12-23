# BenchmarkApp

The benchmarks of swift-msgpack, as the tests of an app (`SwiftMsgpackBenchmarks`), so that GitHub Actions and Xcode Cloud can run them. They run on macOS, iOS and the iOS Simulator, all 27 or later.

Each benchmark measures two versions of swift-msgpack in the same run, one after the other: the working tree's (`Current`) and a baseline (`Baseline`), which is the merge base of `HEAD` and `origin/main` by default. The machines that run the benchmarks differ, so compare a benchmark's values only with the other version's values of the same run.

## Running

1. Extract the baseline into `Packages/Baseline` (git ignores it). Xcode can't resolve the packages without it.

   ```sh
   scripts/prepare-baseline.sh          # the merge base of HEAD and origin/main
   scripts/prepare-baseline.sh 1.2.1    # or any commit or tag
   ```

   Run it again whenever the baseline should change. GitHub Actions runs it from `.github/workflows/benchmarks.yml`, and Xcode Cloud from `ci_scripts/ci_post_clone.sh`.
2. Open `BenchmarkApp.xcodeproj`, choose the scheme `SwiftMsgpackBenchmarks` and a destination, and run the tests. The scheme tests in the Release configuration.

The benchmarks of a pull request run on Xcode Cloud. On the pull request, the owner's comment `/xcode-cloud` starts a build of the pull request's branch on Xcode Cloud (`.github/workflows/xcode-cloud.yml`, with `scripts/start-xcode-cloud-build.py`), and the reply has the number and the ID of the build. When the build finishes, `.github/workflows/benchmark-report.yml` comments a table of the two versions' clock times, which the default branch's `scripts/benchmark-report.py` writes, on the pull request; a later build updates the comment, which is apart from the comment of GitHub Actions. `scripts/fetch-xcode-cloud-results.py <build ID> --download <directory>` saves the result bundle of the build's tests, from which `xcrun xcresulttool get test-results metrics` reads the measurements. The virtual machines don't count CPU instructions, so compare the time or the CPU time.

The owner's comment `/benchmarks` runs them on GitHub Actions instead (`.github/workflows/benchmarks.yml`), as a fallback: the times vary more there, and GitHub cancels a job that gets no runner with Xcode 27 for a while. The job comments the table that `scripts/benchmark-report.py` writes with `--runner github-actions`, and a later run updates the comment; the run keeps the result bundle as an artifact for 14 days. The pull request's own copy of the script writes the table, so a change of the table can be checked in the pull request that makes it. The job downloads `Packages/BenchmarkAssets` with a token of the GitHub App in the secrets `MSGPACK_ASSETS_APP_CLIENT_ID` and `MSGPACK_ASSETS_APP_PRIVATE_KEY`, which the browser benchmark uses too, so a pull request from a fork doesn't run them.

The inputs come from two places: the real-world corpora are the binary target `MsgPackBenchmarkCorpora` of `Packages/BenchmarkAssets`, and the synthetic fixtures are made by `Packages/BenchmarkSupport`.

## Testing the library

The project also has the scheme `SwiftMsgpackTests`, which runs the library's own tests (`Tests/SwiftMsgpackTests`) on macOS and the iOS Simulator. It tests in the Debug configuration, because the tests use `@testable import`. It is here because Xcode Cloud tests an app and can't build a package alone, so the scheme builds the app too, and its test plan of the same name has the package's tests. The workflow `Tests` of Xcode Cloud runs it on macOS.

`.github/workflows/xcode-cloud.yml` starts `Tests` once, when a pull request to `main` that changes `Sources`, `Tests` or `Package.swift` is opened. A later push doesn't start it: the owner's comment `/tests` does.

GitHub Actions runs the tests of a pull request on Linux only, while GitHub's macOS runners are short. Starting `.github/workflows/main.yml` by hand, with `gh workflow run main.yml --ref <branch>`, runs them on iOS and macOS too. Run the tests on iOS that way or locally when an `@available` changes and before a release.

The check of `Tests` isn't required for merging, because a pull request without a build would wait for it forever. Before merging a change of the library, look at its result for the last commit. Xcode Cloud doesn't build pull requests from forks, so run the tests of those locally.

## Layout

- `Packages/BenchmarkSupport` links both versions. `scripts/prepare-baseline.sh` writes the baseline as a package whose only target, `SwiftMsgpackBaseline`, is the baseline's `Sources/SwiftMsgpack`, with the baseline's platforms. It refuses a baseline whose `Package.swift` has settings, which that package doesn't carry. `BenchmarkSubject` hides which version a benchmark runs, and `Current.swift` and `Baseline.swift` are the same but for the import.
- `SwiftMsgpackBenchmarksTests/Benchmarks` holds the benchmarks, measured with XCTest's `measure(metrics:)`. Each benchmark is a pair of test methods, `test_<name>_1_baseline` and `test_<name>_2_current`. `BenchmarkApp.xctestplan` runs all the tests three times, each in a new process, because a process can favor one version of a benchmark by up to 12%; compare the values of all three.
- `SwiftMsgpackBenchmarksTests/*Tests.swift` check the inputs with Swift Testing: the fingerprints of the fixtures, and that both versions read and write them.

The benchmarks use only the API that both versions have. A benchmark of a new API can come once the API is on `main`.
