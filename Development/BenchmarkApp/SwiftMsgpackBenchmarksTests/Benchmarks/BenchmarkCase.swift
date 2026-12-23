import BenchmarkSupport
import Foundation
import XCTest

/// The base of the benchmarks, which XCTest measures: Swift Testing has no API to measure performance.
///
/// The benchmarks measure the working tree's version only. To compare two versions, run each on the same machine, and
/// compare the CPU instructions, which vary less than the times (see README.md).
///
/// The test plan runs all the tests three times, each time in a new process, and a benchmark's values are those of all
/// three: a process can favor a benchmark for as long as it runs, for how its memory is laid out.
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
    /// Choose `count` so that an iteration takes 10 to 30 ms on an Apple silicon Mac: shorter iterations vary by 10% and
    /// more, and longer ones make the run long.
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

    func measureDecode<T: Decodable>(
        _ type: T.Type, lazy: Bool, from data: Data, repeat count: Int
    ) {
        let codec = Codec(lazy: lazy)
        measureBenchmark(repeat: count) {
            blackHole(try codec.decode(type, from: data))
        }
    }

    func measureEncode(_ value: some Encodable, repeat count: Int) {
        let codec = Codec(lazy: false)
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
