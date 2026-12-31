# BenchmarkApp

The benchmarks of swift-msgpack, as the tests of an app (`SwiftMsgpackBenchmarks`), so that they run on devices too. They run on macOS, iOS and the iOS Simulator, all 27 or later.

The benchmarks measure the working tree's version. CI doesn't run them: virtual machines, such as Xcode Cloud's, count no CPU instructions, and their times vary too much from one run to another.

## Running

Open `BenchmarkApp.xcodeproj`, choose the scheme `SwiftMsgpackBenchmarks` and a destination, and run the tests. The scheme tests in the Release configuration.

## Comparing two versions

Run both versions on the same Mac, one after the other, and compare the CPU instructions, which vary less than the times. For a change that has to be faster, or must not be slower, compare the times on a device at the end.

1. Check out the version before the change in another folder, with `git worktree add <folder> <commit>`. If its benchmarks differ from the ones of the change, copy `Development` there, so that both versions run the same benchmarks.
2. In `Development/BenchmarkApp` of each folder, run the benchmarks with nothing else running. For a device, use `-destination 'platform=iOS,name=<device>'`.

   ```sh
   xcodebuild test -project BenchmarkApp.xcodeproj -scheme SwiftMsgpackBenchmarks -destination 'platform=macOS' \
       -skipMacroValidation -resultBundlePath <before or after>.xcresult
   ```

3. Print the medians of both runs and the changes.

   ```sh
   scripts/compare-results.py <before>.xcresult <after>.xcresult
   ```

When the same version ran twice on a Mac, the instructions differed by up to 1.2%, and the times by up to 4.2%. A change of that size may be noise.

## Inputs

The inputs come from two places: the real-world corpora are the binary target `MsgPackBenchmarkCorpora` of `Packages/BenchmarkAssets`, and the synthetic fixtures are made by `Packages/BenchmarkSupport`.

## Testing the library

The project also has the scheme `SwiftMsgpackTests`, which runs the library's own tests, those of the SwiftSerialization trait too, on macOS and the iOS Simulator. It tests in the Debug configuration, because the tests use `@testable import`. It is here because Xcode Cloud tests an app and can't build a package alone, so the scheme builds the app too, and its test plan of the same name has the package's tests. The workflow `Tests` of Xcode Cloud runs it on macOS.

`.github/workflows/xcode-cloud.yml` starts `Tests` once, when a pull request that changes `Sources`, `Tests` or a manifest of the package is opened. A later push doesn't start it: the owner's comment `/tests` does.

GitHub Actions runs the tests of a pull request on Linux only, while GitHub's macOS runners are short. Starting `.github/workflows/main.yml` by hand, with `gh workflow run main.yml --ref <branch>`, runs them on iOS and macOS too. Run the tests on iOS that way or locally when an `@available` changes and before a release.

The check of `Tests` isn't required for merging, because a pull request without a build would wait for it forever. Before merging a change of the library, look at its result for the last commit. Xcode Cloud doesn't build pull requests from forks, so run the tests of those locally.

## Layout

- `Packages/BenchmarkSupport` has the synthetic fixtures, their models, and `Codec`, the encoder and decoder that the benchmarks use. It builds the library with the SwiftSerialization trait too.
- `SwiftMsgpackBenchmarksTests/Benchmarks` holds the benchmarks, measured with XCTest's `measure(metrics:)`. `BenchmarkApp.xctestplan` runs all the tests three times, each in a new process, because a process can favor a benchmark for as long as it runs; `scripts/compare-results.py` takes the medians over all three. `SerializationDecodeBenchmarks` measures the SwiftSerialization trait, and repeats each decode as many times as `LazyDecodeBenchmarks` does; the class says what each variant reads.
- `SwiftMsgpackBenchmarksTests/*Tests.swift` check the inputs with Swift Testing: the fingerprints of the fixtures, and that the encoder and the decoder write and read them.
- `ci_scripts` and the other scripts are for the library's tests on Xcode Cloud.
