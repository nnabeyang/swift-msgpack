# BenchmarkApp

The benchmarks of swift-msgpack, as the tests of an app (`SwiftMsgpackBenchmarks`), so that they run on devices too. They run on macOS, iOS and the iOS Simulator, all 27 or later.

Each benchmark measures two versions of swift-msgpack in the same run, one after the other: the working tree's (`Current`) and a baseline (`Baseline`), which is the merge base of `HEAD` and `origin/main` by default. The machines that run the benchmarks differ, so compare a benchmark's values only with the other version's values of the same run.

## Running

1. Extract the baseline into `Packages/Baseline` (git ignores it). Xcode can't resolve the packages without it.

   ```sh
   scripts/prepare-baseline.sh          # the merge base of HEAD and origin/main
   scripts/prepare-baseline.sh 1.2.1    # or any commit or tag
   ```

   Run it again whenever the baseline should change. Xcode Cloud runs it from `ci_scripts/ci_post_clone.sh`.
2. Open `BenchmarkApp.xcodeproj`, choose the scheme `SwiftMsgpackBenchmarks` and a destination, and run the tests. The scheme tests in the Release configuration.

CI doesn't run the benchmarks: virtual machines, such as Xcode Cloud's, count no CPU instructions, and their times vary too much from one run to another.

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
