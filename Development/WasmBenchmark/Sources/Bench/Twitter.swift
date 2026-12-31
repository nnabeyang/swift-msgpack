import SwiftMsgpack
import Serialization

// twitter: the model of swift-serialization's benchmarks (Benchmarks/Benchmarks/JSON/Twitter.swift at 0.1.0; here
// Development/BenchmarkFixtures/Sources/RealWorldModels/Twitter.swift) without its
// Codable and JSON conformances, which Embedded Swift can't compile. As with canada, the structs use the macros rather
// than upstream's hand-written conformances. Changed:
// - `Status` is a struct, and `retweeted_status` an `Indirect<Status>?`: upstream's `Status` is a class, so that it
//   can hold itself, and the macros only take structs and enums.
// - `LanguageCode`, `ResultType` and `Resize` are enums with raw values, which the library reads and writes as them.
// - `IntString` reads its digits in Swift rather than with `strtol`.
// - `Media.sizes` is written, as the Codable variant writes it (upstream's Common variant leaves it out).

typealias LongId = UInt64
typealias ShortId = UInt32
typealias Color = String

@CommonSerializable
@CommonDeserializable
struct Twitter: Equatable {
    let statuses: [Status]
    let search_metadata: SearchMetadata
}

@CommonSerializable
@CommonDeserializable
struct Status: Equatable {
    let metadata: Metadata
    let created_at: String
    let id: LongId
    let id_str: IntString<LongId>
    let text: String
    let source: String
    let truncated: Bool
    let in_reply_to_status_id: LongId?
    let in_reply_to_status_id_str: IntString<LongId>?
    let in_reply_to_user_id: ShortId?
    let in_reply_to_user_id_str: IntString<ShortId>?
    let in_reply_to_screen_name: String?
    let user: User
    let retweeted_status: Indirect<Status>?
    let retweet_count: UInt32
    let favorite_count: UInt32
    let entities: StatusEntities
    let favorited: Bool
    let retweeted: Bool
    let possibly_sensitive: Bool?
    let lang: LanguageCode
}

@CommonSerializable
@CommonDeserializable
struct Metadata: Equatable {
    let result_type: ResultType
    let iso_language_code: LanguageCode
}

@CommonSerializable
@CommonDeserializable
struct User: Equatable {
    let id: ShortId
    let id_str: IntString<ShortId>
    let name: String
    let screen_name: String
    let location: String
    let description: String
    let url: String?
    let entities: UserEntities
    let protected: Bool
    let followers_count: UInt32
    let friends_count: UInt32
    let listed_count: UInt32
    let created_at: String
    let favourites_count: UInt32
    let utc_offset: Int32?
    let time_zone: String?
    let geo_enabled: Bool
    let verified: Bool
    let statuses_count: UInt32
    let lang: LanguageCode
    let contributors_enabled: Bool
    let is_translator: Bool
    let is_translation_enabled: Bool
    let profile_background_color: Color
    let profile_background_image_url: String
    let profile_background_image_url_https: String
    let profile_background_tile: Bool
    let profile_image_url: String
    let profile_image_url_https: String
    let profile_banner_url: String?
    let profile_link_color: Color
    let profile_sidebar_border_color: Color
    let profile_sidebar_fill_color: Color
    let profile_text_color: Color
    let profile_use_background_image: Bool
    let default_profile: Bool
    let default_profile_image: Bool
    let following: Bool
    let follow_request_sent: Bool
    let notifications: Bool
}

@CommonSerializable
@CommonDeserializable
struct UserEntities: Equatable {
    let url: UserUrl?
    let description: UserEntitiesDescription
}

@CommonSerializable
@CommonDeserializable
struct UserUrl: Equatable {
    let urls: [Url]
}

@CommonSerializable
@CommonDeserializable
struct Url: Equatable {
    let url: String
    let expanded_url: String
    let display_url: String
    let indices: Indices
}

@CommonSerializable
@CommonDeserializable
struct UserEntitiesDescription: Equatable {
    let urls: [Url]
}

@CommonSerializable
@CommonDeserializable
struct StatusEntities: Equatable {
    let hashtags: [Hashtag]
    let symbols: [String]
    let urls: [Url]
    let user_mentions: [UserMention]
    let media: [Media]?
}

@CommonSerializable
@CommonDeserializable
struct Hashtag: Equatable {
    let text: String
    let indices: Indices
}

@CommonSerializable
@CommonDeserializable
struct UserMention: Equatable {
    let screen_name: String
    let name: String
    let id: ShortId
    let id_str: IntString<ShortId>
    let indices: Indices
}

@CommonSerializable
@CommonDeserializable
struct Media: Equatable {
    let id: LongId
    let id_str: IntString<LongId>
    let indices: Indices
    let media_url: String
    let media_url_https: String
    let url: String
    let display_url: String
    let expanded_url: String
    let type: String
    let sizes: Sizes
    let source_status_id: LongId?
    let source_status_id_str: IntString<LongId>?
}

@CommonSerializable
@CommonDeserializable
struct Sizes: Equatable {
    let medium: Size
    let small: Size
    let thumb: Size
    let large: Size
}

@CommonSerializable
@CommonDeserializable
struct Size: Equatable {
    let h: UInt64
    let w: UInt64
    let resize: Resize
}

@CommonSerializable
@CommonDeserializable
struct SearchMetadata: Equatable {
    let completed_in: Float
    let max_id: LongId
    let max_id_str: IntString<LongId>
    let next_results: String
    let query: String
    let refresh_url: String
    let count: UInt8
    let since_id: LongId
    let since_id_str: IntString<LongId>
}

enum Resize: String, Equatable, CommonSerializable, CommonDeserializable {
    case fit
    case crop
}

enum LanguageCode: String, Equatable, CommonSerializable, CommonDeserializable {
    case zh_cn = "zh-cn"
    case en
    case es
    case it
    case ja
    case zh
}

enum ResultType: String, Equatable, CommonSerializable, CommonDeserializable {
    case recent
}

/// Holds a value out of line, so that a struct can hold itself.
final class Indirect<Value: Equatable & CommonSerializable & CommonDeserializable>: Equatable, CommonSerializable,
    CommonDeserializable
{
    let value: Value

    init(_ value: Value) {
        self.value = value
    }

    static func == (lhs: Indirect, rhs: Indirect) -> Bool {
        lhs.value == rhs.value
    }

    static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Self {
        Self(try Value.deserialize(from: deserializer))
    }

    func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try value.serialize(to: serializer)
    }
}

/// `[start, end]`, as upstream's `Indices`.
struct Indices: Equatable, CommonSerializable, CommonDeserializable {
    let _0: UInt8
    let _1: UInt8

    static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Self {
        var first: UInt8?
        var second: UInt8?
        try deserializer.deserializeArray { array throws(DeserializationError) in
            first = try array.deserializeNext(UInt8.self)
            second = try array.deserializeNext(UInt8.self)
        }
        guard let first, let second else {
            throw .dataCorrupted(message: "Missing required fields")
        }
        return Indices(_0: first, _1: second)
    }

    func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        var array = try serializer.beginArray(elementCount: 2)
        try array.serialize(_0)
        try array.serialize(_1)
        try array.finish()
    }
}

/// An integer written as its decimal digits, as upstream's `IntString`.
struct IntString<T: FixedWidthInteger>: Equatable, CommonSerializable, CommonDeserializable {
    let integer: T

    struct Visitor: DeserializationStringVisitor {
        typealias DeserializedValue = IntString

        func visitUTF8Bytes(_ buffer: UTF8Span) throws(DeserializationError) -> IntString {
            let digits = buffer.span
            guard !digits.isEmpty else {
                throw .dataCorrupted(message: "Bad integer string")
            }
            var integer: T = 0
            for i in digits.indices {
                let digit = digits[i] &- UInt8(ascii: "0")
                guard digit < 10 else {
                    throw .dataCorrupted(message: "Bad integer string")
                }
                let (product, overflow1) = integer.multipliedReportingOverflow(by: 10)
                let (sum, overflow2) = product.addingReportingOverflow(T(digit))
                guard !overflow1, !overflow2 else {
                    throw .dataCorrupted(message: "Bad integer string")
                }
                integer = sum
            }
            return IntString(integer: integer)
        }
    }

    static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Self {
        try deserializer.deserializeString(Visitor())
    }

    func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        var serializer: Optional = serializer  // Closures can't consume a captured parameter.
        try integer.withDecimalDescriptionSpan { span throws(SerializationError) in
            try serializer.take()!.serializeString(unsafe UTF8Span(unchecked: span, isKnownASCII: true))
        }
    }
}
