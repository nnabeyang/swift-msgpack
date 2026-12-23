import SwiftUI

/// The host of swift-msgpack's benchmarks, and of the library's tests on Xcode Cloud, which runs only the tests of an app. The tests are in
/// SwiftMsgpackBenchmarksTests, and the app shows nothing else.
@main
struct SwiftMsgpackBenchmarksApp: App {
    var body: some Scene {
        WindowGroup {
            Text("swift-msgpack benchmarks")
                .padding()
        }
    }
}
