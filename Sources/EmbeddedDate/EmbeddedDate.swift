// `Date` in every environment: the real one where it is available, otherwise the copy in Date.swift.
//
// In Embedded Swift only `FoundationEssentials` counts: there `canImport(Foundation)` is true on macOS, but the
// import fails. Keep the condition in step with Date.swift.

#if canImport(FoundationEssentials)
@_exported import FoundationEssentials
#elseif canImport(Foundation) && !hasFeature(Embedded)
@_exported import Foundation
#endif
