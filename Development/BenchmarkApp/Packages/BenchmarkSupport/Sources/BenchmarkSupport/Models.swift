import Foundation
import SwiftMsgpack

public struct Item: Codable, Equatable, Sendable {
    public let id: Int
    public let name: String
    public let active: Bool

    public init(id: Int, name: String, active: Bool) {
        self.id = id
        self.name = name
        self.active = active
    }
}

/// A value of each kind that MessagePack has, with a timestamp.
public struct MixedPayload: Codable, Equatable {
    public let optional: Int?
    public let bools: [Bool]
    public let signed: [Int64]
    public let unsigned: [UInt64]
    public let floats: [Double]
    public let shortASCII: String
    public let unicode: String
    public let longString: String
    public let smallData: Data
    public let largeData: Data
    public let timestamps: [MsgPackTimestamp]
}

public struct DynamicKey: CodingKey {
    public let stringValue: String
    public var intValue: Int? { nil }

    public init(stringValue: String) {
        self.stringValue = stringValue
    }

    public init?(intValue _: Int) {
        nil
    }
}

public struct OrderedStringMap: Encodable {
    public let entries: [(String, String)]

    public init(entries: [(String, String)]) {
        self.entries = entries
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: DynamicKey.self)
        for (key, value) in entries {
            try container.encode(value, forKey: DynamicKey(stringValue: key))
        }
    }
}

public struct OrderedStringMapOfMap: Encodable {
    public let entries: [(String, [(String, String)])]

    public init(entries: [(String, [(String, String)])]) {
        self.entries = entries
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: DynamicKey.self)
        for (key, value) in entries {
            try container.encode(
                OrderedStringMap(entries: value),
                forKey: DynamicKey(stringValue: key)
            )
        }
    }
}

public struct OrderedAnyMap: Encodable {
    public let entries: [(String, AnyCodable)]

    public init(entries: [(String, AnyCodable)]) {
        self.entries = entries
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: DynamicKey.self)
        for (key, value) in entries {
            try container.encode(value, forKey: DynamicKey(stringValue: key))
        }
    }
}

public protocol PickCount {
    static var count: Int { get }
}

public enum Pick3: PickCount {
    public static let count = 3
}

public enum Pick30: PickCount {
    public static let count = 30
}

public enum Pick100: PickCount {
    public static let count = 100
}

public struct PartialPick<Count: PickCount>: Decodable, Equatable {
    public let entries: [String: String]

    public init(from decoder: Decoder) throws {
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
