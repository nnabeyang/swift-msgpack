// The synthetic inputs of the benchmarks, as Development/BenchmarkApp/Packages/BenchmarkSupport/Models.swift has
// them, without the versions that the app measures, so that ExportFixtures can write them alone. The fingerprints are
// the same.

import Foundation
import SwiftMsgpack

struct Item: Codable, Equatable {
    let id: Int
    let name: String
    let active: Bool

    init(id: Int, name: String, active: Bool) {
        self.id = id
        self.name = name
        self.active = active
    }
}

struct MixedPayload: Codable, Equatable {
    let optional: Int?
    let bools: [Bool]
    let signed: [Int64]
    let unsigned: [UInt64]
    let floats: [Double]
    let shortASCII: String
    let unicode: String
    let longString: String
    let smallData: Data
    let largeData: Data
    let timestamps: [MsgPackTimestamp]
}

struct DynamicKey: CodingKey {
    let stringValue: String
    var intValue: Int? { nil }

    init(stringValue: String) {
        self.stringValue = stringValue
    }

    init?(intValue _: Int) {
        nil
    }
}

struct OrderedStringMap: Encodable {
    let entries: [(String, String)]

    init(entries: [(String, String)]) {
        self.entries = entries
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: DynamicKey.self)
        for (key, value) in entries {
            try container.encode(value, forKey: DynamicKey(stringValue: key))
        }
    }
}

struct OrderedStringMapOfMap: Encodable {
    let entries: [(String, [(String, String)])]

    init(entries: [(String, [(String, String)])]) {
        self.entries = entries
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: DynamicKey.self)
        for (key, value) in entries {
            try container.encode(
                OrderedStringMap(entries: value),
                forKey: DynamicKey(stringValue: key)
            )
        }
    }
}

struct OrderedAnyMap: Encodable {
    let entries: [(String, AnyCodable)]

    init(entries: [(String, AnyCodable)]) {
        self.entries = entries
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: DynamicKey.self)
        for (key, value) in entries {
            try container.encode(value, forKey: DynamicKey(stringValue: key))
        }
    }
}

protocol PickCount {
    static var count: Int { get }
}

enum Pick3: PickCount {
    static let count = 3
}

enum Pick30: PickCount {
    static let count = 30
}

enum Pick100: PickCount {
    static let count = 100
}

struct PartialPick<Count: PickCount>: Decodable, Equatable {
    let entries: [String: String]

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: DynamicKey.self)
        var values: [String: String] = [:]
        values.reserveCapacity(Count.count)
        for index in 0 ..< Count.count {
            let key = DynamicKey(stringValue: "key_\(index)")
            values[key.stringValue] = try container.decode(String.self, forKey: key)
        }
        entries = values
    }
}
