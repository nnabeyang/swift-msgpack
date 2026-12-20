import BenchmarkSupport
import Foundation
import XCTest

/// The base of the benchmarks, which XCTest measures: Swift Testing has no API to measure performance.
///
/// Each benchmark is a pair of test methods, `test_<name>_1_baseline` and `test_<name>_2_current`, which run the same
/// code on `Baseline` and on `Current`. XCTest runs the methods of a class in the order of their names, so the two
/// versions of a benchmark are measured one after the other on the same machine. Compare a benchmark's values only
/// with the other version's values of the same run: the machines that run the benchmarks differ.
///
/// The test plan runs all the tests three times, each time in a new process, and a version's values are those of all
/// three: a process can favor one version in a benchmark for as long as it runs, for how its memory is laid out, and the
/// order of the tests in a process can't cancel that.
///
/// A subclass that only holds shared test methods returns true from `isAbstract`, so that XCTest runs its methods
/// only in the subclasses that set what they share.
class BenchmarkCase: XCTestCase {
    class var isAbstract: Bool { false }

    override class var defaultTestSuite: XCTestSuite {
        isAbstract ? XCTestSuite(name: String(describing: self)) : super.defaultTestSuite
    }

    /// Measures `body`, which runs the benchmark once, run `count` times in each of the iterations.
    ///
    /// Choose `count` so that an iteration takes 20 to 50 ms on Xcode Cloud, whose machines are about 1.7 times as slow
    /// as an Apple silicon Mac: shorter iterations vary by 10% and more, and longer ones make the run long.
    func measureBenchmark(repeat count: Int, _ body: () throws -> Void) {
        let options = XCTMeasureOptions()
        options.iterationCount = 10
        let metrics: [any XCTMetric] = [
            XCTClockMetric(),
            XCTCPUMetric(),
            XCTMemoryMetric(),
        ]
        func iteration() {
            do {
                for _ in 0 ..< count {
                    try body()
                }
            } catch {
                XCTFail("\(error)")
            }
        }
        // Without a warm-up, what the previous test left, such as the state of the heap, reaches the first iterations.
        iteration()
        measure(metrics: metrics, options: options) {
            iteration()
        }
    }

    func measureDecode<S: BenchmarkSubject, T: Decodable>(
        _: S.Type, _ type: T.Type, lazy: Bool, from data: Data, repeat count: Int
    ) {
        let codec = S(lazy: lazy)
        measureBenchmark(repeat: count) {
            blackHole(try codec.decode(type, from: data))
        }
    }

    func measureEncode<S: BenchmarkSubject>(_: S.Type, _ value: some Encodable, repeat count: Int) {
        let codec = S(lazy: false)
        measureBenchmark(repeat: count) {
            blackHole(try codec.encode(value))
        }
    }
}

/// Keeps the optimizer from dropping the work whose result isn't used.
@inline(never)
func blackHole<T>(_ value: T) {
    withExtendedLifetime(value) {}
}
