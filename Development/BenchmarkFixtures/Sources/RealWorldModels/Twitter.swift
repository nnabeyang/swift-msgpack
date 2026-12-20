// swift-format-ignore-file
// Copied unchanged from swift-serialization's Benchmarks/Benchmarks/JSON/Twitter.swift (0.1.0, a2d09835c5b49f0e9ef8232d29ed11c8b853b716).

//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift.org open source project
//
// Copyright (c) 2026 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
// See https://swift.org/CONTRIBUTORS.txt for the list of Swift project authors
//
//===----------------------------------------------------------------------===//


#if canImport(Darwin)
import Darwin
#elseif canImport(Bionic)
import Bionic
#elseif canImport(Glibc)
@preconcurrency import Glibc
#elseif canImport(Musl)
@preconcurrency import Musl
#elseif canImport(ucrt)
import ucrt
#elseif canImport(WASILibc)
@preconcurrency import WASILibc
#endif

import Serialization
import SerializationJSON

public struct Indices {
    let _0: UInt8
    let _1: UInt8
}

extension Indices: Encodable, Decodable {
    public init(from decoder: any Decoder) throws {
        var container = try decoder.unkeyedContainer()
        guard container.count == 2 else { throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Wrong number of elements")) }
        let (first, second) = try (container.decode(UInt8.self), container.decode(UInt8.self))
        self = .init(_0: first, _1: second)
    }
    
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.unkeyedContainer()
        try container.encode(_0)
        try container.encode(_1)
    }
}

extension Indices: JSONSerializable {
    public func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        var arraySerializer = try serializer.beginArray(elementCount: 2)
        try arraySerializer.serialize(_0)
        try arraySerializer.serialize(_1)
        try arraySerializer.finish()
    }
}

extension Indices: JSONDeserializable {
    public static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Self {
        let arr = try deserializer.deserialize(InlineArray<2, UInt8>.self)
        return .init(_0: arr[0], _1: arr[1])
    }
}

struct IntString<T: FixedWidthInteger> {
    let integer: T
}

extension IntString: Codable {
    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let string = try container.decode(String.self)
        guard let i = T(string) else {
            throw DeserializationError.dataCorrupted(message: "Bad integer string")
        }
        self.integer = i
    }
    
    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(integer.description)
    }
}

extension IntString: JSONDeserializable {
    struct JSONVisitor: DeserializationStringVisitor {
        typealias DeserializedValue = IntString
        
        func visitUTF8Bytes(_ buffer: UTF8Span) throws(DeserializationError) -> DeserializedValue {
            buffer.span.withUnsafeBytes {
                var end: UnsafeMutablePointer<CChar>? = UnsafeMutablePointer(mutating: $0.baseAddress!.assumingMemoryBound(to: CChar.self) + $0.count)
                return .init(integer: T(strtol($0.baseAddress!, &end, 10)))
            }
        }
    }
    
//    @_specialize(where D == JSONParserDeserializer, T == ShortId)
//    @_specialize(where D == JSONParserDeserializer, T == LongId)
//    @_specialize(where D == JSONPrimitiveDeserializer, T == ShortId)
//    @_specialize(where D == JSONPrimitiveDeserializer, T == LongId)
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        try deserializer.deserializeString(JSONVisitor())
    }
}

extension IntString: JSONSerializable {
    func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        var serializer: Optional = serializer // Closures can't consume a captured parameter.
        try integer.withDecimalDescriptionSpan { span throws(SerializationError) in
            try serializer.take()!.serializeString(UTF8Span(unchecked: span, isKnownASCII: true))
        }
    }
}

struct Twitter: Decodable, Encodable {
    let statuses: [Status]
    let search_metadata: SearchMetadata

    init(statuses: [Status], search_metadata: SearchMetadata) {
        self.statuses = statuses
        self.search_metadata = search_metadata
    }
}

extension Twitter: JSONDeserializable {
    enum Field: Int, JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
        case statuses
        case search_metadata
        
        @_transparent
        var staticString: StaticString {
            switch self {
            case .statuses: "statuses"
            case .search_metadata: "search_metadata"
            }
        }
        
        static func field(for key: UTF8Span) throws(DeserializationError) -> Field {
            switch UTF8SpanComparator(key) {
            case "statuses": .statuses
            case "search_metadata": .search_metadata
            default: throw .unknownKey(key)
            }
        }
    }
    
    //    @_specialize(where D == JSONParserDeserializer)
    //    @_specialize(where D == JSONPrimitiveDeserializer)
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Twitter {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var statuses: [Status]?
            var search_metadata: SearchMetadata?
            while let field = try structDeserializer.nextField(Field.self) {
                switch field {
                case .statuses: statuses = try structDeserializer.nextValue().deserialize([Status].self)
                case .search_metadata: search_metadata = try structDeserializer.nextValue().deserialize(SearchMetadata.self)
                }
            }
            guard let statuses, let search_metadata else {
                throw .dataCorrupted(message: "Missing required fields")
            }
            return Twitter(statuses: statuses, search_metadata: search_metadata)
        }
    }
}

extension Twitter: JSONSerializable {
    func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        var dictSerializer = try serializer.beginDictionary()
        try dictSerializer.serialize(field: Field.statuses, value: statuses)
        try dictSerializer.serialize(field: Field.search_metadata, value: search_metadata)
        try dictSerializer.finish()
    }
}

typealias LongId = UInt64
typealias ShortId = UInt32
typealias Color = String

final class Status: Decodable, Encodable {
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
//    let geo: ()
//    let coordinates: ()
//    let place: ()
//    let contributors: ()
    let retweeted_status: Status?
    let retweet_count: UInt32
    let favorite_count: UInt32
    let entities: StatusEntities
    let favorited: Bool
    let retweeted: Bool
    let possibly_sensitive: Bool?
    let lang: LanguageCode

    init(metadata: Metadata, created_at: String, id: LongId, id_str: IntString<LongId>, text: String, source: String, truncated: Bool, in_reply_to_status_id: LongId?, in_reply_to_status_id_str: IntString<LongId>?, in_reply_to_user_id: ShortId?, in_reply_to_user_id_str: IntString<ShortId>?, in_reply_to_screen_name: String?, user: User, retweeted_status: Status?, retweet_count: UInt32, favorite_count: UInt32, entities: StatusEntities, favorited: Bool, retweeted: Bool, possibly_sensitive: Bool?, lang: LanguageCode) {
        self.metadata = metadata
        self.created_at = created_at
        self.id = id
        self.id_str = id_str
        self.text = text
        self.source = source
        self.truncated = truncated
        self.in_reply_to_status_id = in_reply_to_status_id
        self.in_reply_to_status_id_str = in_reply_to_status_id_str
        self.in_reply_to_user_id = in_reply_to_user_id
        self.in_reply_to_user_id_str = in_reply_to_user_id_str
        self.in_reply_to_screen_name = in_reply_to_screen_name
        self.user = user
        self.retweeted_status = retweeted_status
        self.retweet_count = retweet_count
        self.favorite_count = favorite_count
        self.entities = entities
        self.favorited = favorited
        self.retweeted = retweeted
        self.possibly_sensitive = possibly_sensitive
        self.lang = lang
    }
}

extension Status: JSONDeserializable {
    enum Field: Int, JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
        case metadata
        case created_at
        case id
        case id_str
        case text
        case source
        case truncated
        case in_reply_to_status_id
        case in_reply_to_status_id_str
        case in_reply_to_user_id
        case in_reply_to_user_id_str
        case in_reply_to_screen_name
        case user
        case retweeted_status
        case retweet_count
        case favorite_count
        case entities
        case favorited
        case retweeted
        case possibly_sensitive
        case lang
        case unknown
        
        @_transparent
        var staticString: StaticString {
            switch self {
            case .metadata: "metadata"
            case .created_at: "created_at"
            case .id: "id"
            case .id_str: "id_str"
            case .text: "text"
            case .source: "source"
            case .truncated: "truncated"
            case .in_reply_to_status_id: "in_reply_to_status_id"
            case .in_reply_to_status_id_str: "in_reply_to_status_id_str"
            case .in_reply_to_user_id: "in_reply_to_user_id"
            case .in_reply_to_user_id_str: "in_reply_to_user_id_str"
            case .in_reply_to_screen_name: "in_reply_to_screen_name"
            case .user: "user"
            case .retweeted_status: "retweeted_status"
            case .retweet_count: "retweet_count"
            case .favorite_count: "favorite_count"
            case .entities: "entities"
            case .favorited: "favorited"
            case .retweeted: "retweeted"
            case .possibly_sensitive: "possibly_sensitive"
            case .lang: "lang"
            case .unknown: "unknown"
            }
        }
        
        static func field(for key: UTF8Span) throws(DeserializationError) -> Field {
            return switch UTF8SpanComparator(key) {
            case "metadata": .metadata
            case "created_at": .created_at
            case "id": .id
            case "id_str": .id_str
            case "text": .text
            case "source": .source
            case "truncated": .truncated
            case "in_reply_to_status_id": .in_reply_to_status_id
            case "in_reply_to_status_id_str": .in_reply_to_status_id_str
            case "in_reply_to_user_id": .in_reply_to_user_id
            case "in_reply_to_user_id_str": .in_reply_to_user_id_str
            case "in_reply_to_screen_name": .in_reply_to_screen_name
            case "user": .user
            case "retweeted_status": .retweeted_status
            case "retweet_count": .retweet_count
            case "favorite_count": .favorite_count
            case "entities": .entities
            case "favorited": .favorited
            case "retweeted": .retweeted
            case "possibly_sensitive": .possibly_sensitive
            case "lang": .lang
            default: .unknown
            }
        }
    }
    
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Status {
        if D.self == JSONParserDeserializer.self {
            return try deserialize(from: deserializer._asJSONParserDeserializer())
        }
        
        return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var metadata: Metadata?
            var created_at: String?
            var id: LongId?
            var id_str: IntString<LongId>?
            var text: String?
            var source: String?
            var truncated: Bool?
            var in_reply_to_status_id: LongId?
            var in_reply_to_status_id_str: IntString<LongId>?
            var in_reply_to_user_id: ShortId?
            var in_reply_to_user_id_str: IntString<ShortId>?
            var in_reply_to_screen_name: String?
            var user: User?
            var retweeted_status: Status?
            var retweet_count: UInt32?
            var favorite_count: UInt32?
            var entities: StatusEntities?
            var favorited: Bool?
            var retweeted: Bool?
            var possibly_sensitive: Bool?
            var lang: LanguageCode?
            
            while let field = try structDeserializer.nextField(Field.self) {
                switch field {
                case .metadata:
                    metadata = try structDeserializer.nextValue().deserialize(Metadata.self)
                case .created_at:
                    created_at = try structDeserializer.nextValue().deserialize(String.self)
                case .id:
                    id = try structDeserializer.nextValue().deserialize(LongId.self)
                case .id_str:
                    id_str = try structDeserializer.nextValue().deserialize(IntString<LongId>.self)
                case .text:
                    text = try structDeserializer.nextValue().deserialize(String.self)
                case .source:
                    source = try structDeserializer.nextValue().deserialize(String.self)
                case .truncated:
                    truncated = try structDeserializer.nextValue().deserialize(Bool.self)
                case .in_reply_to_status_id:
                    in_reply_to_status_id = try structDeserializer.nextValue().deserialize(LongId?.self)
                case .in_reply_to_status_id_str:
                    in_reply_to_status_id_str = try structDeserializer.nextValue().deserialize(IntString<LongId>?.self)
                case .in_reply_to_user_id:
                    in_reply_to_user_id = try structDeserializer.nextValue().deserialize(ShortId?.self)
                case .in_reply_to_user_id_str:
                    in_reply_to_user_id_str = try structDeserializer.nextValue().deserialize(IntString<ShortId>?.self)
                case .in_reply_to_screen_name:
                    in_reply_to_screen_name = try structDeserializer.nextValue().deserialize(String?.self)
                case .user:
                    user = try structDeserializer.nextValue().deserialize(User?.self)
                case .retweeted_status:
                    retweeted_status = try structDeserializer.nextValue().deserialize(Status?.self)
                case .retweet_count:
                    retweet_count = try structDeserializer.nextValue().deserialize(UInt32.self)
                case .favorite_count:
                    favorite_count = try structDeserializer.nextValue().deserialize(UInt32.self)
                case .entities:
                    entities = try structDeserializer.nextValue().deserialize(StatusEntities.self)
                case .favorited:
                    favorited = try structDeserializer.nextValue().deserialize(Bool.self)
                case .retweeted:
                    retweeted = try structDeserializer.nextValue().deserialize(Bool.self)
                case .possibly_sensitive:
                    possibly_sensitive = try structDeserializer.nextValue().deserialize(Bool?.self)
                case .lang:
                    lang = try structDeserializer.nextValue().deserialize(LanguageCode.self)
                default: try structDeserializer.nextValue().skip()
                }
            }
            guard let id, let id_str, let lang, let text, let source, let metadata, let user, let created_at, let retweet_count, let favorite_count, let entities, let truncated, let favorited, let retweeted else {
                throw .dataCorrupted(message: "Missing required fields")
            }
            return Status(metadata: metadata, created_at: created_at, id: id, id_str: id_str, text: text, source: source, truncated: truncated, in_reply_to_status_id: in_reply_to_status_id, in_reply_to_status_id_str: in_reply_to_status_id_str, in_reply_to_user_id: in_reply_to_user_id, in_reply_to_user_id_str: in_reply_to_user_id_str, in_reply_to_screen_name: in_reply_to_screen_name, user: user, retweeted_status: retweeted_status, retweet_count: retweet_count, favorite_count: favorite_count, entities: entities, favorited: favorited, retweeted: retweeted, possibly_sensitive: possibly_sensitive, lang: lang)
        }
    }
    
    @usableFromInline
    struct JSONBuilder: ~Copyable, ~Escapable {
        var metadata: Exclusive<Metadata>?
        var created_at: Exclusive<String>?
        var id: LongId?
        var id_str: IntString<LongId>?
        var text: Exclusive<String>?
        var source: Exclusive<String>?
        var truncated: Bool?
        var in_reply_to_status_id: LongId?
        var in_reply_to_status_id_str: IntString<LongId>?
        var in_reply_to_user_id: ShortId?
        var in_reply_to_user_id_str: IntString<ShortId>?
        var in_reply_to_screen_name: Exclusive<String>?
        var user: Exclusive<User>?
        var retweeted_status: Exclusive<Status>?
        var retweet_count: UInt32?
        var favorite_count: UInt32?
        var entities: Exclusive<StatusEntities>?
        var favorited: Bool?
        var retweeted: Bool?
        var possibly_sensitive: Bool?
        var lang: LanguageCode?
        
        @inline(__always)
        @_lifetime(immortal)
        init() { }
        
        enum ExtraFields: Int, JSONOptimizedDeserializationField {
            case geo
            case coordinates
            case place
            case contributors
            case unknown
            
            @_transparent
            var staticString: StaticString {
                switch self {
                case .geo: "geo"
                case .coordinates: "coordinates"
                case .place: "place"
                case .contributors: "contributors"
                case .unknown: "unknown"
                }
            }
            
            static func field(for key: UTF8Span) -> ExtraFields {
                return switch UTF8SpanComparator(key) {
                case "geo": .geo
                case "coordinates": .coordinates
                case "place": .place
                case "contributors": .contributors
                default: .unknown
                }
            }
        }
        
        struct NullMatcher: JSONDeserializable {
            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
                guard try deserializer.deserializeNil() else {
                    throw .dataCorrupted(message: "Expected null")
                }
                return .init()
            }
        }
        
        @inline(__always)
        @_lifetime(self: copy self)
        mutating func tryExpectedOrder(using deserializer: consuming JSONParserDeserializer.StructDeserializer) throws(DeserializationError) {
            var ordered = deserializer.beginExpectedOrder(Field.self)
            if let vd = try ordered.expect(.metadata) { self.metadata = Exclusive(try vd.deserialize(Metadata.self)) }
            if let vd = try ordered.expect(.created_at) { self.created_at = Exclusive(try vd.deserialize(String.self)) }
            if let vd = try ordered.expect(.id) { self.id = try vd.deserialize(LongId.self) }
            if let vd = try ordered.expect(.id_str) { self.id_str = try vd.deserialize(IntString<LongId>.self) }
            if let vd = try ordered.expect(.text) { self.text = Exclusive(try vd.deserialize(String.self)) }
            if let vd = try ordered.expect(.source) { self.source = Exclusive(try vd.deserialize(String.self)) }
            if let vd = try ordered.expect(.truncated) { self.truncated = try vd.deserialize(Bool.self) }
            if let vd = try ordered.expect(.in_reply_to_status_id, required: false) { self.in_reply_to_status_id = try vd.deserialize(LongId?.self) }
            if let vd = try ordered.expect(.in_reply_to_status_id_str, required: false) { self.in_reply_to_status_id_str = try vd.deserialize(IntString<LongId>?.self) }
            if let vd = try ordered.expect(.in_reply_to_user_id, required: false) { self.in_reply_to_user_id = try vd.deserialize(ShortId?.self) }
            if let vd = try ordered.expect(.in_reply_to_user_id_str, required: false) { self.in_reply_to_user_id_str = try vd.deserialize(IntString<ShortId>?.self) }
            if let vd = try ordered.expect(.in_reply_to_screen_name, required: false) { self.in_reply_to_screen_name = try vd.deserialize(String?.self).exclusive() }
            if let vd = try ordered.expect(.user) { self.user = try vd.deserialize(User?.self).exclusive() }
            if let vd = try ordered.expect(ExtraFields.geo) { _ = try vd.deserialize(NullMatcher.self) }
            if let vd = try ordered.expect(ExtraFields.coordinates) { _ = try vd.deserialize(NullMatcher.self) }
            if let vd = try ordered.expect(ExtraFields.place) { _ = try vd.deserialize(NullMatcher.self) }
            if let vd = try ordered.expect(ExtraFields.contributors) { _ = try vd.deserialize(NullMatcher.self) }
            if let vd = try ordered.expect(.retweeted_status, required: false) { self.retweeted_status = try vd.deserialize(Status?.self).exclusive() }
            if let vd = try ordered.expect(.retweet_count) { self.retweet_count = try vd.deserialize(UInt32.self) }
            if let vd = try ordered.expect(.favorite_count) { self.favorite_count = try vd.deserialize(UInt32.self) }
            if let vd = try ordered.expect(.entities) { self.entities = Exclusive(try vd.deserialize(StatusEntities.self)) }
            if let vd = try ordered.expect(.favorited) { self.favorited = try vd.deserialize(Bool.self) }
            if let vd = try ordered.expect(.retweeted) { self.retweeted = try vd.deserialize(Bool.self) }
            if let vd = try ordered.expect(.possibly_sensitive, required: false) { self.possibly_sensitive = try vd.deserialize(Bool?.self) }
            if let vd = try ordered.expect(.lang) { self.lang = try vd.deserialize(LanguageCode.self) }
            
            if var structDeserializer = try ordered.resumeUnorderedFields() {
                while let field = try structDeserializer.nextField(Field.self) {
                    _ = try self.accept(field: field, deserializer: try structDeserializer.nextValue())
                }
                try structDeserializer.finish()
            }
        }
        
        @inline(never)
        @_lifetime(self: copy self)
        mutating func accept(field: Field, deserializer valueDeserializer: consuming JSONParserDeserializer) throws(DeserializationError) -> Bool {
            switch field {
            case .metadata:
                metadata = Exclusive(try valueDeserializer.deserialize(Metadata.self))
            case .created_at:
                created_at = Exclusive(try valueDeserializer.deserialize(String.self))
            case .id:
                id = try valueDeserializer.deserialize(LongId.self)
            case .id_str:
                id_str = try valueDeserializer.deserialize(IntString<LongId>.self)
            case .text:
                text = Exclusive(try valueDeserializer.deserialize(String.self))
            case .source:
                source = Exclusive(try valueDeserializer.deserialize(String.self))
            case .truncated:
                truncated = try valueDeserializer.deserialize(Bool.self)
            case .in_reply_to_status_id:
                in_reply_to_status_id = try valueDeserializer.deserialize(LongId?.self)
            case .in_reply_to_status_id_str:
                in_reply_to_status_id_str = try valueDeserializer.deserialize(IntString<LongId>?.self)
            case .in_reply_to_user_id:
                in_reply_to_user_id = try valueDeserializer.deserialize(ShortId?.self)
            case .in_reply_to_user_id_str:
                in_reply_to_user_id_str = try valueDeserializer.deserialize(IntString<ShortId>?.self)
            case .in_reply_to_screen_name:
                in_reply_to_screen_name = try valueDeserializer.deserialize(String?.self).exclusive()
            case .user:
                user = try valueDeserializer.deserialize(User?.self).exclusive()
            case .retweeted_status:
                retweeted_status = try valueDeserializer.deserialize(Status?.self).exclusive()
            case .retweet_count:
                retweet_count = try valueDeserializer.deserialize(UInt32.self)
            case .favorite_count:
                favorite_count = try valueDeserializer.deserialize(UInt32.self)
            case .entities:
                entities = Exclusive(try valueDeserializer.deserialize(StatusEntities.self))
            case .favorited:
                favorited = try valueDeserializer.deserialize(Bool.self)
            case .retweeted:
                retweeted = try valueDeserializer.deserialize(Bool.self)
            case .possibly_sensitive:
                possibly_sensitive = try valueDeserializer.deserialize(Bool?.self)
            case .lang:
                lang = try valueDeserializer.deserialize(LanguageCode.self)
            default:
                //                        print("Unknown key: \(key)")
                return false
            }
            return true
        }
        
        consuming func build() throws(DeserializationError) -> Status {
            guard let id, let id_str, let lang, let text, let source, let metadata, let user, let created_at, let retweet_count, let favorite_count, let entities, let truncated, let favorited, let retweeted else {
                throw .dataCorrupted(message: "Missing required fields")
            }
            return Status(metadata: metadata.take(), created_at: created_at.take(), id: id, id_str: id_str, text: text.take(), source: source.take(), truncated: truncated, in_reply_to_status_id: in_reply_to_status_id, in_reply_to_status_id_str: in_reply_to_status_id_str, in_reply_to_user_id: in_reply_to_user_id, in_reply_to_user_id_str: in_reply_to_user_id_str, in_reply_to_screen_name: in_reply_to_screen_name?.take(), user: user.take(), retweeted_status: retweeted_status?.take(), retweet_count: retweet_count, favorite_count: favorite_count, entities: entities.take(), favorited: favorited, retweeted: retweeted, possibly_sensitive: possibly_sensitive, lang: lang)
        }
    }

    static func deserialize(from deserializer: consuming JSONParserDeserializer) throws(DeserializationError) -> Status {
        let structDeserializer = try deserializer.beginStruct()
        var builder = JSONBuilder()
        try builder.tryExpectedOrder(using: structDeserializer)
        let result = try builder.build()
        return result
    }
}

extension Status: JSONSerializable {
    
    func serialize<D: JSONDictionarySerializer & ~Copyable & ~Escapable>(to dictionary: inout D) throws(SerializationError) {
        try dictionary.serialize(field: Field.metadata, value: metadata)
        try dictionary.serialize(field: Field.created_at, value: created_at)
        try dictionary.serialize(field: Field.id, value: id)
        try dictionary.serialize(field: Field.id_str, value: id_str)
        try dictionary.serialize(field: Field.text, value: text)
        try dictionary.serialize(field: Field.source, value: source)
        try dictionary.serialize(field: Field.truncated, value: truncated)
        try dictionary.serialize(field: Field.in_reply_to_status_id, value: in_reply_to_status_id)
        try dictionary.serialize(field: Field.in_reply_to_status_id_str, value: in_reply_to_status_id_str)
        try dictionary.serialize(field: Field.in_reply_to_user_id, value: in_reply_to_user_id)
        try dictionary.serialize(field: Field.in_reply_to_user_id_str, value: in_reply_to_user_id_str)
        try dictionary.serialize(field: Field.in_reply_to_screen_name, value: in_reply_to_screen_name)
        try dictionary.serialize(field: Field.user, value: user)
        try dictionary.serialize(field: Field.retweeted_status, value: retweeted_status)
        try dictionary.serialize(field: Field.retweet_count, value: retweet_count)
        try dictionary.serialize(field: Field.favorite_count, value: favorite_count)
        try dictionary.serialize(field: Field.entities, value: entities)
        try dictionary.serialize(field: Field.favorited, value: favorited)
        try dictionary.serialize(field: Field.retweeted, value: retweeted)
        try dictionary.serialize(field: Field.possibly_sensitive, value: possibly_sensitive)
        try dictionary.serialize(field: Field.lang, value: lang)
    }
    
    func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        var dictSerializer = try serializer.beginDictionary()
        try self.serialize(to: &dictSerializer)
        try dictSerializer.finish()
    }
}


struct Metadata: Decodable, Encodable {
    let result_type: ResultType
    let iso_language_code: LanguageCode

    init(result_type: ResultType, iso_language_code: LanguageCode) {
        self.result_type = result_type
        self.iso_language_code = iso_language_code
    }
}

extension Metadata: JSONDeserializable {
    enum Field: Int, JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
        case result_type
        case iso_language_code
        case unknown
        
        @_transparent
        var staticString: StaticString {
            switch self {
            case .result_type: "result_type"
            case .iso_language_code: "iso_language_code"
            case .unknown: "unknown"
            }
        }
        
        static func field(for key: UTF8Span) throws(DeserializationError) -> Field {
            switch UTF8SpanComparator(key) {
            case "result_type": .result_type
            case "iso_language_code": .iso_language_code
            default: .unknown
            }
        }
    }
    
    //    @_specialize(where D == JSONParserDeserializer)
    //    @_specialize(where D == JSONPrimitiveDeserializer)
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var result_type: ResultType?
            var iso_language_code: LanguageCode?
            
            while let field = try structDeserializer.nextField(Field.self) {
                switch field {
                case .result_type: result_type = try structDeserializer.nextValue().deserialize(ResultType.self)
                case .iso_language_code: iso_language_code = try structDeserializer.nextValue().deserialize(LanguageCode.self)
                default: try structDeserializer.nextValue().skip()
                }
            }
            guard let result_type, let iso_language_code else {
                throw .dataCorrupted(message: "Missing required fields")
            }
            return Metadata(result_type: result_type, iso_language_code: iso_language_code)
        }
    }
}

extension Metadata: JSONSerializable {
    func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        var dictSerializer = try serializer.beginDictionary()
        try dictSerializer.serialize(field: Field.result_type, value: result_type)
        try dictSerializer.serialize(field: Field.iso_language_code, value: iso_language_code)
        try dictSerializer.finish()
    }
}


struct User: Decodable, Encodable {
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

    init(id: ShortId, id_str: IntString<ShortId>, name: String, screen_name: String, location: String, description: String, url: String?, entities: UserEntities, protected: Bool, followers_count: UInt32, friends_count: UInt32, listed_count: UInt32, created_at: String, favourites_count: UInt32, utc_offset: Int32?, time_zone: String?, geo_enabled: Bool, verified: Bool, statuses_count: UInt32, lang: LanguageCode, contributors_enabled: Bool, is_translator: Bool, is_translation_enabled: Bool, profile_background_color: Color, profile_background_image_url: String, profile_background_image_url_https: String, profile_background_tile: Bool, profile_image_url: String, profile_image_url_https: String, profile_banner_url: String?, profile_link_color: Color, profile_sidebar_border_color: Color, profile_sidebar_fill_color: Color, profile_text_color: Color, profile_use_background_image: Bool, default_profile: Bool, default_profile_image: Bool, following: Bool, follow_request_sent: Bool, notifications: Bool) {
        self.id = id
        self.id_str = id_str
        self.name = name
        self.screen_name = screen_name
        self.location = location
        self.description = description
        self.url = url
        self.entities = entities
        self.protected = protected
        self.followers_count = followers_count
        self.friends_count = friends_count
        self.listed_count = listed_count
        self.created_at = created_at
        self.favourites_count = favourites_count
        self.utc_offset = utc_offset
        self.time_zone = time_zone
        self.geo_enabled = geo_enabled
        self.verified = verified
        self.statuses_count = statuses_count
        self.lang = lang
        self.contributors_enabled = contributors_enabled
        self.is_translator = is_translator
        self.is_translation_enabled = is_translation_enabled
        self.profile_background_color = profile_background_color
        self.profile_background_image_url = profile_background_image_url
        self.profile_background_image_url_https = profile_background_image_url_https
        self.profile_background_tile = profile_background_tile
        self.profile_image_url = profile_image_url
        self.profile_image_url_https = profile_image_url_https
        self.profile_banner_url = profile_banner_url
        self.profile_link_color = profile_link_color
        self.profile_sidebar_border_color = profile_sidebar_border_color
        self.profile_sidebar_fill_color = profile_sidebar_fill_color
        self.profile_text_color = profile_text_color
        self.profile_use_background_image = profile_use_background_image
        self.default_profile = default_profile
        self.default_profile_image = default_profile_image
        self.following = following
        self.follow_request_sent = follow_request_sent
        self.notifications = notifications
    }
}

extension User: JSONDeserializable {
    enum Field: Int, JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
        case id
        case id_str
        case name
        case screen_name
        case location
        case description
        case url
        case entities
        case protected
        case followers_count
        case friends_count
        case listed_count
        case created_at
        case favourites_count
        case utc_offset
        case time_zone
        case geo_enabled
        case verified
        case statuses_count
        case lang
        case contributors_enabled
        case is_translator
        case is_translation_enabled
        case profile_background_color
        case profile_background_image_url
        case profile_background_image_url_https
        case profile_background_tile
        case profile_image_url
        case profile_image_url_https
        case profile_banner_url
        case profile_link_color
        case profile_sidebar_border_color
        case profile_sidebar_fill_color
        case profile_text_color
        case profile_use_background_image
        case default_profile
        case default_profile_image
        case following
        case follow_request_sent
        case notifications
        case unknown
        
        @_transparent
        var staticString: StaticString {
            switch self {
            case .id: "id"
            case .id_str: "id_str"
            case .name: "name"
            case .screen_name: "screen_name"
            case .location: "location"
            case .description: "description"
            case .url: "url"
            case .entities: "entities"
            case .protected: "protected"
            case .followers_count: "followers_count"
            case .friends_count: "friends_count"
            case .listed_count: "listed_count"
            case .created_at: "created_at"
            case .favourites_count: "favourites_count"
            case .utc_offset: "utc_offset"
            case .time_zone: "time_zone"
            case .geo_enabled: "geo_enabled"
            case .verified: "verified"
            case .statuses_count: "statuses_count"
            case .lang: "lang"
            case .contributors_enabled: "contributors_enabled"
            case .is_translator: "is_translator"
            case .is_translation_enabled: "is_translation_enabled"
            case .profile_background_color: "profile_background_color"
            case .profile_background_image_url: "profile_background_image_url"
            case .profile_background_image_url_https: "profile_background_image_url_https"
            case .profile_background_tile: "profile_background_tile"
            case .profile_image_url: "profile_image_url"
            case .profile_image_url_https: "profile_image_url_https"
            case .profile_banner_url: "profile_banner_url"
            case .profile_link_color: "profile_link_color"
            case .profile_sidebar_border_color: "profile_sidebar_border_color"
            case .profile_sidebar_fill_color: "profile_sidebar_fill_color"
            case .profile_text_color: "profile_text_color"
            case .profile_use_background_image: "profile_use_background_image"
            case .default_profile: "default_profile"
            case .default_profile_image: "default_profile_image"
            case .following: "following"
            case .follow_request_sent: "follow_request_sent"
            case .notifications: "notifications"
            case .unknown: "unknown"
            }
        }
        
        static func field(for key: UTF8Span) throws(DeserializationError) -> Field {
            switch UTF8SpanComparator(key) {
            case "id": .id
            case "id_str": .id_str
            case "name": .name
            case "screen_name": .screen_name
            case "location": .location
            case "description": .description
            case "url": .url
            case "entities": .entities
            case "protected": .protected
            case "followers_count": .followers_count
            case "friends_count": .friends_count
            case "listed_count": .listed_count
            case "created_at": .created_at
            case "favourites_count": .favourites_count
            case "utc_offset": .utc_offset
            case "time_zone": .time_zone
            case "geo_enabled": .geo_enabled
            case "verified": .verified
            case "statuses_count": .statuses_count
            case "lang": .lang
            case "contributors_enabled": .contributors_enabled
            case "is_translator": .is_translator
            case "is_translation_enabled": .is_translation_enabled
            case "profile_background_color": .profile_background_color
            case "profile_background_image_url": .profile_background_image_url
            case "profile_background_image_url_https": .profile_background_image_url_https
            case "profile_background_tile": .profile_background_tile
            case "profile_image_url": .profile_image_url
            case "profile_image_url_https": .profile_image_url_https
            case "profile_banner_url": .profile_banner_url
            case "profile_link_color": .profile_link_color
            case "profile_sidebar_border_color": .profile_sidebar_border_color
            case "profile_sidebar_fill_color": .profile_sidebar_fill_color
            case "profile_text_color": .profile_text_color
            case "profile_use_background_image": .profile_use_background_image
            case "default_profile": .default_profile
            case "default_profile_image": .default_profile_image
            case "following": .following
            case "follow_request_sent": .follow_request_sent
            case "notifications": .notifications
            default: .unknown
            }
        }
    }
    
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        if D.self == JSONParserDeserializer.self {
            return try deserialize(from: deserializer._asJSONParserDeserializer())
        }
        
        return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var id: ShortId?
            var id_str: IntString<ShortId>?
            var name: String?
            var screen_name: String?
            var location: String?
            var description: String?
            var url: String?
            var entities: UserEntities?
            var protected: Bool?
            var followers_count: UInt32?
            var friends_count: UInt32?
            var listed_count: UInt32?
            var created_at: String?
            var favourites_count: UInt32?
            var utc_offset: Int32?
            var time_zone: String?
            var geo_enabled: Bool?
            var verified: Bool?
            var statuses_count: UInt32?
            var lang: LanguageCode?
            var contributors_enabled: Bool?
            var is_translator: Bool?
            var is_translation_enabled: Bool?
            var profile_background_color: Color?
            var profile_background_image_url: String?
            var profile_background_image_url_https: String?
            var profile_background_tile: Bool?
            var profile_image_url: String?
            var profile_image_url_https: String?
            var profile_banner_url: String?
            var profile_link_color: Color?
            var profile_sidebar_border_color: Color?
            var profile_sidebar_fill_color: Color?
            var profile_text_color: Color?
            var profile_use_background_image: Bool?
            var default_profile: Bool?
            var default_profile_image: Bool?
            var following: Bool?
            var follow_request_sent: Bool?
            var notifications: Bool?

            while let field = try structDeserializer.nextField(Field.self) {
                switch field {
                case .id: id = try structDeserializer.nextValue().deserialize(ShortId.self)
                case .id_str: id_str = try structDeserializer.nextValue().deserialize(IntString<ShortId>.self)
                case .name: name = try structDeserializer.nextValue().deserialize(String.self)
                case .screen_name: screen_name = try structDeserializer.nextValue().deserialize(String.self)
                case .location: location = try structDeserializer.nextValue().deserialize(String.self)
                case .description: description = try structDeserializer.nextValue().deserialize(String.self)
                case .url: url = try structDeserializer.nextValue().deserialize(String?.self)
                case .entities: entities = try structDeserializer.nextValue().deserialize(UserEntities.self)
                case .protected: protected = try structDeserializer.nextValue().deserialize(Bool.self)
                case .followers_count: followers_count = try structDeserializer.nextValue().deserialize(UInt32.self)
                case .friends_count: friends_count = try structDeserializer.nextValue().deserialize(UInt32.self)
                case .listed_count: listed_count = try structDeserializer.nextValue().deserialize(UInt32.self)
                case .created_at: created_at = try structDeserializer.nextValue().deserialize(String.self)
                case .favourites_count: favourites_count = try structDeserializer.nextValue().deserialize(UInt32.self)
                case .utc_offset: utc_offset = try structDeserializer.nextValue().deserialize(Int32?.self)
                case .time_zone: time_zone = try structDeserializer.nextValue().deserialize(String?.self)
                case .geo_enabled: geo_enabled = try structDeserializer.nextValue().deserialize(Bool.self)
                case .verified: verified = try structDeserializer.nextValue().deserialize(Bool.self)
                case .statuses_count: statuses_count = try structDeserializer.nextValue().deserialize(UInt32.self)
                case .lang: lang = try structDeserializer.nextValue().deserialize(LanguageCode.self)
                case .contributors_enabled: contributors_enabled = try structDeserializer.nextValue().deserialize(Bool.self)
                case .is_translator: is_translator = try structDeserializer.nextValue().deserialize(Bool.self)
                case .is_translation_enabled: is_translation_enabled = try structDeserializer.nextValue().deserialize(Bool.self)
                case .profile_background_color: profile_background_color = try structDeserializer.nextValue().deserialize(String.self)
                case .profile_background_image_url: profile_background_image_url = try structDeserializer.nextValue().deserialize(String.self)
                case .profile_background_image_url_https: profile_background_image_url_https = try structDeserializer.nextValue().deserialize(String.self)
                case .profile_background_tile: profile_background_tile = try structDeserializer.nextValue().deserialize(Bool.self)
                case .profile_image_url: profile_image_url = try structDeserializer.nextValue().deserialize(String?.self)
                case .profile_image_url_https: profile_image_url_https = try structDeserializer.nextValue().deserialize(String?.self)
                case .profile_banner_url: profile_banner_url = try structDeserializer.nextValue().deserialize(String?.self)
                case .profile_link_color: profile_link_color = try structDeserializer.nextValue().deserialize(String.self)
                case .profile_sidebar_border_color: profile_sidebar_border_color = try structDeserializer.nextValue().deserialize(String.self)
                case .profile_sidebar_fill_color: profile_sidebar_fill_color = try structDeserializer.nextValue().deserialize(String.self)
                case .profile_text_color: profile_text_color = try structDeserializer.nextValue().deserialize(String.self)
                case .profile_use_background_image: profile_use_background_image = try structDeserializer.nextValue().deserialize(Bool.self)
                case .default_profile: default_profile = try structDeserializer.nextValue().deserialize(Bool.self)
                case .default_profile_image: default_profile_image = try structDeserializer.nextValue().deserialize(Bool.self)
                case .following: following = try structDeserializer.nextValue().deserialize(Bool.self)
                case .follow_request_sent: follow_request_sent = try structDeserializer.nextValue().deserialize(Bool.self)
                case .notifications: notifications = try structDeserializer.nextValue().deserialize(Bool.self)
                default: try structDeserializer.nextValue().skip()
                }

            }
            guard let created_at, let default_profile, let description, let favourites_count, let followers_count, let friends_count, let id, let id_str, let lang, let name, let profile_background_color, let profile_background_image_url, let profile_use_background_image, let screen_name, let statuses_count, let verified, let entities, let protected, let listed_count, let contributors_enabled, let profile_link_color, let profile_background_image_url_https, let default_profile_image, let follow_request_sent, let notifications, let following, let profile_text_color, let profile_sidebar_fill_color, let profile_sidebar_border_color, let profile_image_url_https, let profile_background_tile, let profile_image_url, let is_translation_enabled, let is_translator, let geo_enabled, let location else {
                throw .dataCorrupted(message: "Missing required fields")
            }
            return User(id: id, id_str: id_str, name: name, screen_name: screen_name, location: location, description: description, url: url, entities: entities, protected: protected, followers_count: followers_count, friends_count: friends_count, listed_count: listed_count, created_at: created_at, favourites_count: favourites_count, utc_offset: utc_offset, time_zone: time_zone, geo_enabled: geo_enabled, verified: verified, statuses_count: statuses_count, lang: lang, contributors_enabled: contributors_enabled, is_translator: is_translator, is_translation_enabled: is_translation_enabled, profile_background_color: profile_background_color, profile_background_image_url: profile_background_image_url, profile_background_image_url_https: profile_background_image_url_https, profile_background_tile: profile_background_tile, profile_image_url: profile_image_url, profile_image_url_https: profile_image_url_https, profile_banner_url: profile_banner_url, profile_link_color: profile_link_color, profile_sidebar_border_color: profile_sidebar_border_color, profile_sidebar_fill_color: profile_sidebar_fill_color, profile_text_color: profile_text_color, profile_use_background_image: profile_use_background_image, default_profile: default_profile, default_profile_image: default_profile_image, following: following, follow_request_sent: follow_request_sent, notifications: notifications)
        }

    }
    
    struct JSONBuilder: ~Copyable, ~Escapable {
        var id: ShortId?
        var id_str: IntString<ShortId>?
        var name: Exclusive<String>?
        var screen_name: Exclusive<String>?
        var location: Exclusive<String>?
        var description: Exclusive<String>?
        var url: Exclusive<String>?
        var entities: Exclusive<UserEntities>?
        var protected: Bool?
        var followers_count: UInt32?
        var friends_count: UInt32?
        var listed_count: UInt32?
        var created_at: Exclusive<String>?
        var favourites_count: UInt32?
        var utc_offset: Int32?
        var time_zone: Exclusive<String>?
        var geo_enabled: Bool?
        var verified: Bool?
        var statuses_count: UInt32?
        var lang: LanguageCode?
        var contributors_enabled: Bool?
        var is_translator: Bool?
        var is_translation_enabled: Bool?
        var profile_background_color: Exclusive<Color>?
        var profile_background_image_url: Exclusive<String>?
        var profile_background_image_url_https: Exclusive<String>?
        var profile_background_tile: Bool?
        var profile_image_url: Exclusive<String>?
        var profile_image_url_https: Exclusive<String>?
        var profile_banner_url: Exclusive<String>?
        var profile_link_color: Exclusive<Color>?
        var profile_sidebar_border_color: Exclusive<Color>?
        var profile_sidebar_fill_color: Exclusive<Color>?
        var profile_text_color: Exclusive<Color>?
        var profile_use_background_image: Bool?
        var default_profile: Bool?
        var default_profile_image: Bool?
        var following: Bool?
        var follow_request_sent: Bool?
        var notifications: Bool?

//        @inline(__always)
        @inline(never)
        @_lifetime(immortal)
        init() { }
        
        @inline(never)
        @_lifetime(self: copy self)
        mutating func tryExpectedOrder(using deserializer: consuming JSONParserDeserializer.StructDeserializer) throws(DeserializationError) {
            var ordered = deserializer.beginExpectedOrder(Field.self)
            if let vd = try ordered.expect(.id) { self.id = try vd.deserialize(ShortId.self) }
            if let vd = try ordered.expect(.id_str) { self.id_str = try vd.deserialize(IntString<ShortId>.self) }
            if let vd = try ordered.expect(.name) { self.name = Exclusive(try vd.deserialize(String.self)) }
            if let vd = try ordered.expect(.screen_name) { self.screen_name = Exclusive(try vd.deserialize(String.self)) }
            if let vd = try ordered.expect(.location) { self.location = Exclusive(try vd.deserialize(String.self)) }
            if let vd = try ordered.expect(.description) { self.description = Exclusive(try vd.deserialize(String.self)) }
            if let vd = try ordered.expect(.url) { self.url = try vd.deserialize(String?.self).exclusive() }
            if let vd = try ordered.expect(.entities) { self.entities = Exclusive(try vd.deserialize(UserEntities.self)) }
            if let vd = try ordered.expect(.protected) { self.protected = try vd.deserialize(Bool.self) }
            if let vd = try ordered.expect(.followers_count) { self.followers_count = try vd.deserialize(UInt32.self) }
            if let vd = try ordered.expect(.friends_count) { self.friends_count = try vd.deserialize(UInt32.self) }
            if let vd = try ordered.expect(.listed_count) { self.listed_count = try vd.deserialize(UInt32.self) }
            if let vd = try ordered.expect(.created_at) { self.created_at = Exclusive(try vd.deserialize(String.self)) }
            if let vd = try ordered.expect(.favourites_count) { self.favourites_count = try vd.deserialize(UInt32.self) }
            if let vd = try ordered.expect(.utc_offset) { self.utc_offset = try vd.deserialize(Int32?.self) }
            if let vd = try ordered.expect(.time_zone) { self.time_zone = try vd.deserialize(String?.self).exclusive() }
            if let vd = try ordered.expect(.geo_enabled) { self.geo_enabled = try vd.deserialize(Bool.self) }
            if let vd = try ordered.expect(.verified) { self.verified = try vd.deserialize(Bool.self) }
            if let vd = try ordered.expect(.statuses_count) { self.statuses_count = try vd.deserialize(UInt32.self) }
            if let vd = try ordered.expect(.lang) { self.lang = try vd.deserialize(LanguageCode.self) }
            if let vd = try ordered.expect(.contributors_enabled) { self.contributors_enabled = try vd.deserialize(Bool.self) }
            if let vd = try ordered.expect(.is_translator) { self.is_translator = try vd.deserialize(Bool.self) }
            if let vd = try ordered.expect(.is_translation_enabled) { self.is_translation_enabled = try vd.deserialize(Bool.self) }
            if let vd = try ordered.expect(.profile_background_color) { self.profile_background_color = Exclusive(try vd.deserialize(String.self)) }
            if let vd = try ordered.expect(.profile_background_image_url) { self.profile_background_image_url = Exclusive(try vd.deserialize(String.self)) }
            if let vd = try ordered.expect(.profile_background_image_url_https) { self.profile_background_image_url_https = Exclusive(try vd.deserialize(String.self)) }
            if let vd = try ordered.expect(.profile_background_tile) { self.profile_background_tile = try vd.deserialize(Bool.self) }
            if let vd = try ordered.expect(.profile_image_url) { self.profile_image_url = try vd.deserialize(String?.self).exclusive() }
            if let vd = try ordered.expect(.profile_image_url_https) { self.profile_image_url_https = try vd.deserialize(String?.self).exclusive() }
            if let vd = try ordered.expect(.profile_banner_url, required: false) { self.profile_banner_url = try vd.deserialize(String?.self).exclusive() }
            if let vd = try ordered.expect(.profile_link_color) { self.profile_link_color = Exclusive(try vd.deserialize(String.self)) }
            if let vd = try ordered.expect(.profile_sidebar_border_color) { self.profile_sidebar_border_color = Exclusive(try vd.deserialize(String.self)) }
            if let vd = try ordered.expect(.profile_sidebar_fill_color) { self.profile_sidebar_fill_color = Exclusive(try vd.deserialize(String.self)) }
            if let vd = try ordered.expect(.profile_text_color) { self.profile_text_color = Exclusive(try vd.deserialize(String.self)) }
            if let vd = try ordered.expect(.profile_use_background_image) { self.profile_use_background_image = try vd.deserialize(Bool.self) }
            if let vd = try ordered.expect(.default_profile) { self.default_profile = try vd.deserialize(Bool.self) }
            if let vd = try ordered.expect(.default_profile_image) { self.default_profile_image = try vd.deserialize(Bool.self) }
            if let vd = try ordered.expect(.following) { self.following = try vd.deserialize(Bool.self) }
            if let vd = try ordered.expect(.follow_request_sent) { self.follow_request_sent = try vd.deserialize(Bool.self) }
            if let vd = try ordered.expect(.notifications) { self.notifications = try vd.deserialize(Bool.self) }
            
            if var structDeserializer = try ordered.resumeUnorderedFields() {
                while let field = try structDeserializer.nextField(Field.self) {
                    _ = try self.accept(field: field, deserializer: try structDeserializer.nextValue())
                }
                try structDeserializer.finish()
            }
        }
        
        @inline(never)
        @_lifetime(self: copy self)
        mutating func accept(field: Field, deserializer valueDeserializer: consuming JSONParserDeserializer) throws(DeserializationError) -> Bool {
            switch field {
            case .id: id = try valueDeserializer.deserialize(ShortId.self)
            case .id_str: id_str = try valueDeserializer.deserialize(IntString<ShortId>.self)
            case .name: name = Exclusive(try valueDeserializer.deserialize(String.self))
            case .screen_name: screen_name = Exclusive(try valueDeserializer.deserialize(String.self))
            case .location: location = Exclusive(try valueDeserializer.deserialize(String.self))
            case .description: description = Exclusive(try valueDeserializer.deserialize(String.self))
            case .url: url = try valueDeserializer.deserialize(String?.self).exclusive()
            case .entities: entities = Exclusive(try valueDeserializer.deserialize(UserEntities.self))
            case .protected: protected = try valueDeserializer.deserialize(Bool.self)
            case .followers_count: followers_count = try valueDeserializer.deserialize(UInt32.self)
            case .friends_count: friends_count = try valueDeserializer.deserialize(UInt32.self)
            case .listed_count: listed_count = try valueDeserializer.deserialize(UInt32.self)
            case .created_at: created_at = Exclusive(try valueDeserializer.deserialize(String.self))
            case .favourites_count: favourites_count = try valueDeserializer.deserialize(UInt32.self)
            case .utc_offset: utc_offset = try valueDeserializer.deserialize(Int32?.self)
            case .time_zone: time_zone = try valueDeserializer.deserialize(String?.self).exclusive()
            case .geo_enabled: geo_enabled = try valueDeserializer.deserialize(Bool.self)
            case .verified: verified = try valueDeserializer.deserialize(Bool.self)
            case .statuses_count: statuses_count = try valueDeserializer.deserialize(UInt32.self)
            case .lang: lang = try valueDeserializer.deserialize(LanguageCode.self)
            case .contributors_enabled: contributors_enabled = try valueDeserializer.deserialize(Bool.self)
            case .is_translator: is_translator = try valueDeserializer.deserialize(Bool.self)
            case .is_translation_enabled: is_translation_enabled = try valueDeserializer.deserialize(Bool.self)
            case .profile_background_color: profile_background_color = Exclusive(try valueDeserializer.deserialize(String.self))
            case .profile_background_image_url: profile_background_image_url = Exclusive(try valueDeserializer.deserialize(String.self))
            case .profile_background_image_url_https: profile_background_image_url_https = Exclusive(try valueDeserializer.deserialize(String.self))
            case .profile_background_tile: profile_background_tile = try valueDeserializer.deserialize(Bool.self)
            case .profile_image_url: profile_image_url = try valueDeserializer.deserialize(String?.self).exclusive()
            case .profile_image_url_https: profile_image_url_https = try valueDeserializer.deserialize(String?.self).exclusive()
            case .profile_banner_url: profile_banner_url = try valueDeserializer.deserialize(String?.self).exclusive()
            case .profile_link_color: profile_link_color = Exclusive(try valueDeserializer.deserialize(String.self))
            case .profile_sidebar_border_color: profile_sidebar_border_color = Exclusive(try valueDeserializer.deserialize(String.self))
            case .profile_sidebar_fill_color: profile_sidebar_fill_color = Exclusive(try valueDeserializer.deserialize(String.self))
            case .profile_text_color: profile_text_color = Exclusive(try valueDeserializer.deserialize(String.self))
            case .profile_use_background_image: profile_use_background_image = try valueDeserializer.deserialize(Bool.self)
            case .default_profile: default_profile = try valueDeserializer.deserialize(Bool.self)
            case .default_profile_image: default_profile_image = try valueDeserializer.deserialize(Bool.self)
            case .following: following = try valueDeserializer.deserialize(Bool.self)
            case .follow_request_sent: follow_request_sent = try valueDeserializer.deserialize(Bool.self)
            case .notifications: notifications = try valueDeserializer.deserialize(Bool.self)
            default:
                //                        print("Unknown key: \(key)")
                return false
            }
            return true
        }
        
//        @inline(__always)
        @inline(never)
        consuming func build() throws(DeserializationError) -> User {
            guard let created_at, let default_profile, let description, let favourites_count, let followers_count, let friends_count, let id, let id_str, let lang, let name, let profile_background_color, let profile_background_image_url, let profile_use_background_image, let screen_name, let statuses_count, let verified, let entities, let protected, let listed_count, let contributors_enabled, let profile_link_color, let profile_background_image_url_https, let default_profile_image, let follow_request_sent, let notifications, let following, let profile_text_color, let profile_sidebar_fill_color, let profile_sidebar_border_color, let profile_image_url_https, let profile_background_tile, let profile_image_url, let is_translation_enabled, let is_translator, let geo_enabled, let location else {
                throw .dataCorrupted(message: "Missing required fields")
            }
            return User(id: id, id_str: id_str, name: name.take(), screen_name: screen_name.take(), location: location.take(), description: description.take(), url: url?.take(), entities: entities.take(), protected: protected, followers_count: followers_count, friends_count: friends_count, listed_count: listed_count, created_at: created_at.take(), favourites_count: favourites_count, utc_offset: utc_offset, time_zone: time_zone?.take(), geo_enabled: geo_enabled, verified: verified, statuses_count: statuses_count, lang: lang, contributors_enabled: contributors_enabled, is_translator: is_translator, is_translation_enabled: is_translation_enabled, profile_background_color: profile_background_color.take(), profile_background_image_url: profile_background_image_url.take(), profile_background_image_url_https: profile_background_image_url_https.take(), profile_background_tile: profile_background_tile, profile_image_url: profile_image_url.take(), profile_image_url_https: profile_image_url_https.take(), profile_banner_url: profile_banner_url?.take(), profile_link_color: profile_link_color.take(), profile_sidebar_border_color: profile_sidebar_border_color.take(), profile_sidebar_fill_color: profile_sidebar_fill_color.take(), profile_text_color: profile_text_color.take(), profile_use_background_image: profile_use_background_image, default_profile: default_profile, default_profile_image: default_profile_image, following: following, follow_request_sent: follow_request_sent, notifications: notifications)
        }
    }
    
    @inline(never)
    static func deserialize(from deserializer: consuming JSONParserDeserializer) throws(DeserializationError) -> Self {
        let structDeserializer = try deserializer.beginStruct()
        var builder = JSONBuilder()
        try builder.tryExpectedOrder(using: structDeserializer)
        let result = try builder.build()
        return result
    }
}


extension User: JSONSerializable {
    func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        var dictSerializer = try serializer.beginDictionary()
        try dictSerializer.serialize(field: Field.id, value: id)
        try dictSerializer.serialize(field: Field.id_str, value: id_str)
        try dictSerializer.serialize(field: Field.name, value: name)
        try dictSerializer.serialize(field: Field.screen_name, value: screen_name)
        try dictSerializer.serialize(field: Field.location, value: location)
        try dictSerializer.serialize(field: Field.description, value: description)
        try dictSerializer.serialize(field: Field.url, value: url)
        try dictSerializer.serialize(field: Field.entities, value: entities)
        try dictSerializer.serialize(field: Field.protected, value: protected)
        try dictSerializer.serialize(field: Field.followers_count, value: followers_count)
        try dictSerializer.serialize(field: Field.friends_count, value: friends_count)
        try dictSerializer.serialize(field: Field.listed_count, value: listed_count)
        try dictSerializer.serialize(field: Field.created_at, value: created_at)
        try dictSerializer.serialize(field: Field.favourites_count, value: favourites_count)
        try dictSerializer.serialize(field: Field.utc_offset, value: utc_offset)
        try dictSerializer.serialize(field: Field.time_zone, value: time_zone)
        try dictSerializer.serialize(field: Field.geo_enabled, value: geo_enabled)
        try dictSerializer.serialize(field: Field.verified, value: verified)
        try dictSerializer.serialize(field: Field.statuses_count, value: statuses_count)
        try dictSerializer.serialize(field: Field.lang, value: lang)
        try dictSerializer.serialize(field: Field.contributors_enabled, value: contributors_enabled)
        try dictSerializer.serialize(field: Field.is_translator, value: is_translator)
        try dictSerializer.serialize(field: Field.is_translation_enabled, value: is_translation_enabled)
        try dictSerializer.serialize(field: Field.profile_background_color, value: profile_background_color)
        try dictSerializer.serialize(field: Field.profile_background_image_url, value: profile_background_image_url)
        try dictSerializer.serialize(field: Field.profile_background_image_url_https, value: profile_background_image_url_https)
        try dictSerializer.serialize(field: Field.profile_background_tile, value: profile_background_tile)
        try dictSerializer.serialize(field: Field.profile_image_url, value: profile_image_url)
        try dictSerializer.serialize(field: Field.profile_image_url_https, value: profile_image_url_https)
        try dictSerializer.serialize(field: Field.profile_banner_url, value: profile_banner_url)
        try dictSerializer.serialize(field: Field.profile_link_color, value: profile_link_color)
        try dictSerializer.serialize(field: Field.profile_sidebar_border_color, value: profile_sidebar_border_color)
        try dictSerializer.serialize(field: Field.profile_sidebar_fill_color, value: profile_sidebar_fill_color)
        try dictSerializer.serialize(field: Field.profile_text_color, value: profile_text_color)
        try dictSerializer.serialize(field: Field.profile_use_background_image, value: profile_use_background_image)
        try dictSerializer.serialize(field: Field.default_profile, value: default_profile)
        try dictSerializer.serialize(field: Field.default_profile_image, value: default_profile_image)
        try dictSerializer.serialize(field: Field.following, value: following)
        try dictSerializer.serialize(field: Field.follow_request_sent, value: follow_request_sent)
        try dictSerializer.serialize(field: Field.notifications, value: notifications)
        try dictSerializer.finish()
    }
}


struct UserEntities: Decodable, Encodable {
    let url: UserUrl?
    let description: UserEntitiesDescription

    init(url: UserUrl?, description: UserEntitiesDescription) {
        self.url = url
        self.description = description
    }
}

extension UserEntities: JSONDeserializable {
    enum Field: Int, JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
        case url
        case description
        
        @_transparent
        var staticString: StaticString {
            switch self {
            case .url: "url"
            case .description: "description"
            }
        }
        
        static func field(for key: UTF8Span) throws(DeserializationError) -> Field {
            switch UTF8SpanComparator(key) {
            case "url": .url
            case "description": .description
            default: throw .unknownKey(key)
            }
        }
    }
    
    //    @_specialize(where D == JSONParserDeserializer)
    //    @_specialize(where D == JSONPrimitiveDeserializer)
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var urls: UserUrl?
            var description: UserEntitiesDescription?

            while let field = try structDeserializer.nextField(Field.self) {
                switch field {
                case .url: urls = try structDeserializer.nextValue().deserialize(UserUrl?.self)
                case .description: description = try structDeserializer.nextValue().deserialize(UserEntitiesDescription.self)
                }
            }
            guard let description else {
                throw .dataCorrupted(message: "Missing required fields")
            }
            return UserEntities(url: urls, description: description)
        }
    }

}

extension UserEntities: JSONSerializable {
    func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        var dictSerializer = try serializer.beginDictionary()
        try dictSerializer.serialize(field: Field.url, value: url)
        try dictSerializer.serialize(field: Field.description, value: description)
        try dictSerializer.finish()
    }
}


struct UserUrl: Decodable, Encodable {
    let urls: [Url]

    init(urls: [Url]) {
        self.urls = urls
    }
}

extension UserUrl: JSONDeserializable {
    enum Field: Int, JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
        case urls
        case unknown
        
        @_transparent
        var staticString: StaticString {
            switch self {
            case .urls: "urls"
            default: fatalError()
            }
        }
        
        static func field(for key: UTF8Span) throws(DeserializationError) -> Field {
            switch UTF8SpanComparator(key) {
            case "urls": .urls
            default: .unknown
            }
        }
    }
    
    //    @_specialize(where D == JSONParserDeserializer)
    //    @_specialize(where D == JSONPrimitiveDeserializer)
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var urls: [Url]?
            
            while let field = try structDeserializer.nextField(Field.self) {
                switch field {
                case .urls: urls = try structDeserializer.nextValue().deserialize([Url].self)
                default: try structDeserializer.nextValue().skip()
                }
            }
            guard let urls else {
                throw .dataCorrupted(message: "Missing required fields")
            }
            return UserUrl(urls: urls)
        }
    }
}

extension UserUrl: JSONSerializable {
    func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        var dictSerializer = try serializer.beginDictionary()
        try dictSerializer.serialize(field: Field.urls, value: urls)
        try dictSerializer.finish()
    }
}

struct Url: Decodable, Encodable {
    let url: String
    let expanded_url: String
    let display_url: String
    let indices: Indices

    init(url: String, expanded_url: String, display_url: String, indices: Indices) {
        self.url = url
        self.expanded_url = expanded_url
        self.display_url = display_url
        self.indices = indices
    }
}

extension Url: JSONDeserializable {
    enum Field: Int, JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
        case url
        case expanded_url
        case display_url
        case indices
        case unknown
        
        @_transparent
        var staticString: StaticString {
            switch self {
            case .url: "url"
            case .expanded_url: "expanded_url"
            case .display_url: "display_url"
            case .indices: "indices"
            case .unknown: fatalError()
            }
        }
        
        static func field(for key: UTF8Span) throws(DeserializationError) -> Field {
            switch UTF8SpanComparator(key) {
            case "url": .url
            case "expanded_url": .expanded_url
            case "display_url": .display_url
            case "indices": .indices
            default: .unknown
            }
        }
    }
    
    //    @_specialize(where D == JSONParserDeserializer)
    //    @_specialize(where D == JSONPrimitiveDeserializer)
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var url: String?
            var expanded_url: String?
            var display_url: String?
            var indices: Indices?
            
            while let field = try structDeserializer.nextField(Field.self) {
                switch field {
                case .url: url = try structDeserializer.nextValue().deserialize(String.self)
                case .expanded_url: expanded_url = try structDeserializer.nextValue().deserialize(String.self)
                case .display_url: display_url = try structDeserializer.nextValue().deserialize(String.self)
                case .indices: indices = try structDeserializer.nextValue().deserialize(Indices.self)
                default: try structDeserializer.nextValue().skip()
                }
            }
            guard let url, let expanded_url, let display_url, let indices else {
                throw .dataCorrupted(message: "Missing required fields")
            }
            return Url(url: url, expanded_url: expanded_url, display_url: display_url, indices: indices)
        }
    }
}

extension Url: JSONSerializable {
    func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        var dictSerializer = try serializer.beginDictionary()
        try dictSerializer.serialize(field: Field.url, value: url)
        try dictSerializer.serialize(field: Field.expanded_url, value: expanded_url)
        try dictSerializer.serialize(field: Field.display_url, value: display_url)
        try dictSerializer.serialize(field: Field.indices, value: indices)
        try dictSerializer.finish()
    }
}

struct UserEntitiesDescription: Decodable, Encodable {
    let urls: [Url]

    init(urls: [Url]) {
        self.urls = urls
    }
}

extension UserEntitiesDescription: JSONDeserializable {
    enum Field: Int, JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
        case urls
        case unknown
        
        @_transparent
        var staticString: StaticString {
            switch self {
            case .urls: "urls"
            case .unknown: fatalError()
            }
        }
        
        static func field(for key: UTF8Span) throws(DeserializationError) -> Field {
            switch UTF8SpanComparator(key) {
            case "urls": .urls
            default: .unknown
            }
        }
    }
    
    //    @_specialize(where D == JSONParserDeserializer)
    //    @_specialize(where D == JSONPrimitiveDeserializer)
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var urls: [Url]?
            
            while let field = try structDeserializer.nextField(Field.self) {
                switch field {
                case .urls: urls = try structDeserializer.nextValue().deserialize([Url].self)
                default: try structDeserializer.nextValue().skip()
                }
            }
            guard let urls else {
                throw .dataCorrupted(message: "Missing required fields")
            }
            return UserEntitiesDescription(urls: urls)
        }
    }
}

extension UserEntitiesDescription: JSONSerializable {
    func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        var dictSerializer = try serializer.beginDictionary()
        try dictSerializer.serialize(field: Field.urls, value: urls)
        try dictSerializer.finish()
    }
}

struct StatusEntities: Decodable, Encodable {
    let hashtags: [Hashtag]
    let symbols: [String]
    let urls: [Url]
    let user_mentions: [UserMention]
    let media: [Media]?

    init(hashtags: [Hashtag], symbols: [String], urls: [Url], user_mentions: [UserMention], media: [Media]?) {
        self.hashtags = hashtags
        self.symbols = symbols
        self.urls = urls
        self.user_mentions = user_mentions
        self.media = media
    }
}

extension StatusEntities: JSONDeserializable {
    enum Field: Int, JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
        case hashtags
        case symbols
        case urls
        case user_mentions
        case media
        case unknown
        
        @_transparent
        var staticString: StaticString {
            switch self {
            case .hashtags: "hashtags"
            case .symbols: "symbols"
            case .urls: "urls"
            case .user_mentions: "user_mentions"
            case .media: "media"
            case .unknown: fatalError()
            }
        }
        
        static func field(for key: UTF8Span) throws(DeserializationError) -> Field {
            switch UTF8SpanComparator(key) {
            case "hashtags": .hashtags
            case "symbols": .symbols
            case "urls": .urls
            case "user_mentions": .user_mentions
            case "media": .media
            default: .unknown
            }
        }
    }
    
    @usableFromInline
    struct JSONBuilder: ~Copyable, ~Escapable {
        var hashtags: Exclusive<[Hashtag]>?
        var symbols: Exclusive<[String]>?
        var urls: Exclusive<[Url]>?
        var user_mentions: Exclusive<[UserMention]>?
        var media: Exclusive<[Media]>?

        @inline(__always)
        @_lifetime(immortal)
        init() { }
        
        @inline(__always)
        @_lifetime(self: copy self)
        mutating func tryExpectedOrder(using deserializer: consuming JSONParserDeserializer.StructDeserializer) throws(DeserializationError) {
            var ordered = deserializer.beginExpectedOrder(Field.self)
            if let vd = try ordered.expect(.hashtags) { self.hashtags = Exclusive(try vd.deserialize([Hashtag].self)) }
            if let vd = try ordered.expect(.symbols) { self.symbols = Exclusive(try vd.deserialize([String].self)) }
            if let vd = try ordered.expect(.urls) { self.urls = Exclusive(try vd.deserialize([Url].self)) }
            if let vd = try ordered.expect(.user_mentions) { self.user_mentions = Exclusive(try vd.deserialize([UserMention].self)) }
            if let vd = try ordered.expect(.media, required: false) { self.media = try vd.deserialize([Media]?.self).exclusive() }
            
            if var structDeserializer = try ordered.resumeUnorderedFields() {
                while let field = try structDeserializer.nextField(Field.self) {
                    _ = try self.accept(field: field, deserializer: try structDeserializer.nextValue())
                }
                try structDeserializer.finish()
            }
        }
        
        @inline(never)
        @_lifetime(self: copy self)
        mutating func accept(field: Field, deserializer valueDeserializer: consuming JSONParserDeserializer) throws(DeserializationError) -> Bool {
            switch field {
            case .hashtags: hashtags = Exclusive(try valueDeserializer.deserialize([Hashtag].self))
            case .symbols: symbols = Exclusive(try valueDeserializer.deserialize([String].self))
            case .urls: urls = Exclusive(try valueDeserializer.deserialize([Url].self))
            case .user_mentions: user_mentions = Exclusive(try valueDeserializer.deserialize([UserMention].self))
            case .media: media = try valueDeserializer.deserialize([Media]?.self).exclusive()
            default:
                return false
            }
            return true
        }
        
        @inline(__always)
        consuming func build() throws(DeserializationError) -> StatusEntities {
            guard let hashtags, let symbols, let urls, let user_mentions else {
                throw .dataCorrupted(message: "Missing required fields")
            }
            return StatusEntities(hashtags: hashtags.take(), symbols: symbols.take(), urls: urls.take(), user_mentions: user_mentions.take(), media: media?.take())
        }
    }

    //    @_specialize(where D == JSONParserDeserializer)
    //    @_specialize(where D == JSONPrimitiveDeserializer)
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        if D.self == JSONParserDeserializer.self {
            return try deserialize(from: deserializer._asJSONParserDeserializer())
        }
        
        return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var hashtags: [Hashtag]?
            var symbols: [String]?
            var urls: [Url]?
            var user_mentions: [UserMention]?
            var media: [Media]?
            
            while let field = try structDeserializer.nextField(Field.self) {
                switch field {
                case .hashtags: hashtags = try structDeserializer.nextValue().deserialize([Hashtag].self)
                case .symbols: symbols = try structDeserializer.nextValue().deserialize([String].self)
                case .urls: urls = try structDeserializer.nextValue().deserialize([Url].self)
                case .user_mentions: user_mentions = try structDeserializer.nextValue().deserialize([UserMention].self)
                case .media: media = try structDeserializer.nextValue().deserialize([Media]?.self)
                default: try structDeserializer.nextValue().skip()
                }
            }
            guard let hashtags, let symbols, let urls, let user_mentions else {
                throw .dataCorrupted(message: "Missing required fields")
            }
            return StatusEntities(hashtags: hashtags, symbols: symbols, urls: urls, user_mentions: user_mentions, media: media)
        }
    }
    
    static func deserialize(from deserializer: consuming JSONParserDeserializer) throws(DeserializationError) -> Self {
        let structDeserializer = try deserializer.beginStruct()
        var builder = JSONBuilder()
        try builder.tryExpectedOrder(using: structDeserializer)
        let result = try builder.build()
        return result
    }
}

extension StatusEntities: JSONSerializable {
    func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        var dictSerializer = try serializer.beginDictionary()
        try dictSerializer.serialize(field: Field.hashtags, value: hashtags)
        try dictSerializer.serialize(field: Field.symbols, value: symbols)
        try dictSerializer.serialize(field: Field.urls, value: urls)
        try dictSerializer.serialize(field: Field.user_mentions, value: user_mentions)
        try dictSerializer.serialize(field: Field.media, value: media)
        try dictSerializer.finish()
    }
}


struct Hashtag: Decodable, Encodable {
    let text: String
    let indices: Indices

    init(text: String, indices: Indices) {
        self.text = text
        self.indices = indices
    }
}

extension Hashtag: JSONDeserializable {
    enum Field: Int, JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
        case text
        case indices
        case unknown
        
        @_transparent
        var staticString: StaticString {
            switch self {
            case .text: "text"
            case .indices: "indices"
            case .unknown: fatalError()
            }
        }
        
        static func field(for key: UTF8Span) throws(DeserializationError) -> Field {
            switch UTF8SpanComparator(key) {
            case "text": .text
            case "indices": .indices
            default: .unknown
            }
        }
    }
    
    //    @_specialize(where D == JSONParserDeserializer)
    //    @_specialize(where D == JSONPrimitiveDeserializer)
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var text: String?
            var indices: Indices?

            while let field = try structDeserializer.nextField(Field.self) {
                switch field {
                case .text: text = try structDeserializer.nextValue().deserialize(String.self)
                case .indices: indices = try structDeserializer.nextValue().deserialize(Indices.self)
                default: try structDeserializer.nextValue().skip()
                }
            }
            guard let text, let indices else {
                throw .dataCorrupted(message: "Missing required fields")
            }
            return Hashtag(text: text, indices: indices)
        }
    }
}

extension Hashtag: JSONSerializable {
    func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        var dictSerializer = try serializer.beginDictionary()
        try dictSerializer.serialize(field: Field.text, value: text)
        try dictSerializer.serialize(field: Field.indices, value: indices)
        try dictSerializer.finish()
    }
}

struct UserMention: Decodable, Encodable {
    let screen_name: String
    let name: String
    let id: ShortId
    let id_str: IntString<ShortId>
    let indices: Indices

    init(screen_name: String, name: String, id: ShortId, id_str: IntString<ShortId>, indices: Indices) {
        self.screen_name = screen_name
        self.name = name
        self.id = id
        self.id_str = id_str
        self.indices = indices
    }
}

extension UserMention: JSONDeserializable {
    enum Field: Int, JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
        case screen_name
        case name
        case id
        case id_str
        case indices
        case unknown
        
        @_transparent
        var staticString: StaticString {
            switch self {
            case .screen_name: "screen_name"
            case .name: "name"
            case .id: "id"
            case .id_str: "id_str"
            case .indices: "indices"
            case .unknown: fatalError()
            }
        }
        
        static func field(for key: UTF8Span) throws(DeserializationError) -> Field {
            switch UTF8SpanComparator(key) {
            case "screen_name": .screen_name
            case "name": .name
            case "id": .id
            case "id_str": .id_str
            case "indices": .indices
            default: .unknown
            }
        }
    }
    
//    @_specialize(where D == JSONParserDeserializer)
//    @_specialize(where D == JSONPrimitiveDeserializer)
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var screen_name: String?
            var name: String?
            var id: ShortId?
            var id_str: IntString<ShortId>?
            var indices: Indices?

            while let field = try structDeserializer.nextField(Field.self) {
                switch field {
                case .screen_name: screen_name = try structDeserializer.nextValue().deserialize(String.self)
                case .name: name = try structDeserializer.nextValue().deserialize(String.self)
                case .id: id = try structDeserializer.nextValue().deserialize(ShortId.self)
                case .id_str: id_str = try structDeserializer.nextValue().deserialize(IntString<ShortId>.self)
                case .indices: indices = try structDeserializer.nextValue().deserialize(Indices.self)
                default: try structDeserializer.nextValue().skip()
                }
            }
            guard let screen_name, let name, let id, let id_str, let indices else {
                throw .dataCorrupted(message: "Missing required fields")
            }
            return UserMention(screen_name: screen_name, name: name, id: id, id_str: id_str, indices: indices)
        }
    }
}

extension UserMention: JSONSerializable {
    func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        var dictSerializer = try serializer.beginDictionary()
        try dictSerializer.serialize(field: Field.screen_name, value: screen_name)
        try dictSerializer.serialize(field: Field.name, value: name)
        try dictSerializer.serialize(field: Field.id, value: id)
        try dictSerializer.serialize(field: Field.id_str, value: id_str)
        try dictSerializer.serialize(field: Field.indices, value: indices)
        try dictSerializer.finish()
    }
}

struct Media: Decodable, Encodable {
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

    init(id: LongId, id_str: IntString<LongId>, indices: Indices, media_url: String, media_url_https: String, url: String, display_url: String, expanded_url: String, type: String, sizes: Sizes, source_status_id: LongId?, source_status_id_str: IntString<LongId>?) {
        self.id = id
        self.id_str = id_str
        self.indices = indices
        self.media_url = media_url
        self.media_url_https = media_url_https
        self.url = url
        self.display_url = display_url
        self.expanded_url = expanded_url
        self.type = type
        self.sizes = sizes
        self.source_status_id = source_status_id
        self.source_status_id_str = source_status_id_str
    }
}

extension Media: JSONDeserializable {
    enum Field: Int, JSONOptimizedDeserializationField {
        case id
        case id_str
        case indices
        case media_url
        case media_url_https
        case url
        case display_url
        case expanded_url
        case type
        case sizes
        case source_status_id
        case source_status_id_str
        case unknown
        
        @_transparent
        var staticString: StaticString {
            switch self {
            case .id: "id"
            case .id_str: "id_str"
            case .indices: "indices"
            case .media_url: "media_url"
            case .media_url_https: "media_url_https"
            case .url: "url"
            case .display_url: "display_url"
            case .expanded_url: "expanded_url"
            case .type: "type"
            case .sizes: "sizes"
            case .source_status_id: "source_status_id"
            case .source_status_id_str: "source_status_id_str"
            case .unknown: fatalError()
            }
        }
        
        static func field(for key: UTF8Span) throws(DeserializationError) -> Field {
            switch UTF8SpanComparator(key) {
            case "id": .id
            case "id_str": .id_str
            case "indices": .indices
            case "media_url": .media_url
            case "media_url_https": .media_url_https
            case "url": .url
            case "display_url": .display_url
            case "expanded_url": .expanded_url
            case "type": .type
            case "sizes": .sizes
            case "source_status_id": .source_status_id
            case "source_status_id_str": .source_status_id_str
            default: .unknown
            }
        }
    }
    
    @usableFromInline
    struct JSONBuilder: ~Copyable, ~Escapable {
        var id: LongId?
        var id_str: IntString<LongId>?
        var indices: Indices?
        var media_url: Exclusive<String>?
        var media_url_https: Exclusive<String>?
        var url: Exclusive<String>?
        var display_url: Exclusive<String>?
        var expanded_url: Exclusive<String>?
        var type: Exclusive<String>?
        var sizes: Sizes?
        var source_status_id: LongId?
        var source_status_id_str: IntString<LongId>?

        @inline(__always)
        @_lifetime(immortal)
        init() { }
        
        @inline(__always)
        @_lifetime(self: copy self)
        mutating func tryExpectedOrder(using deserializer: consuming JSONParserDeserializer.StructDeserializer) throws(DeserializationError) {
            var ordered = deserializer.beginExpectedOrder(Field.self)
            if let vd = try ordered.expect(.id) { self.id = try vd.deserialize(LongId.self) }
            if let vd = try ordered.expect(.id_str) { self.id_str = try vd.deserialize(IntString<LongId>.self) }
            if let vd = try ordered.expect(.indices) { self.indices = try vd.deserialize(Indices.self) }
            if let vd = try ordered.expect(.media_url) { self.media_url = Exclusive(try vd.deserialize(String.self)) }
            if let vd = try ordered.expect(.media_url_https) { self.media_url_https = Exclusive(try vd.deserialize(String.self)) }
            if let vd = try ordered.expect(.url) { self.url = Exclusive(try vd.deserialize(String.self)) }
            if let vd = try ordered.expect(.display_url) { self.display_url = Exclusive(try vd.deserialize(String.self)) }
            if let vd = try ordered.expect(.expanded_url) { self.expanded_url = Exclusive(try vd.deserialize(String.self)) }
            if let vd = try ordered.expect(.type) { self.type = Exclusive(try vd.deserialize(String.self)) }
            if let vd = try ordered.expect(.sizes) { self.sizes = try vd.deserialize(Sizes.self) }
            if let vd = try ordered.expect(.source_status_id, required: false) { self.source_status_id = try vd.deserialize(LongId?.self) }
            if let vd = try ordered.expect(.source_status_id_str, required: false) { self.source_status_id_str = try vd.deserialize(IntString<LongId>?.self) }
            
            if var structDeserializer = try ordered.resumeUnorderedFields() {
                while let field = try structDeserializer.nextField(Field.self) {
                    _ = try self.accept(field: field, deserializer: try structDeserializer.nextValue())
                }
                try structDeserializer.finish()
            }
        }
        
        @inline(never)
        @_lifetime(self: copy self)
        mutating func accept(field: Field, deserializer valueDeserializer: consuming JSONParserDeserializer) throws(DeserializationError) -> Bool {
            switch field {
            case .id: id = try valueDeserializer.deserialize(LongId.self)
            case .id_str: id_str = try valueDeserializer.deserialize(IntString<LongId>.self)
            case .indices: indices = try valueDeserializer.deserialize(Indices.self)
            case .media_url: media_url = Exclusive(try valueDeserializer.deserialize(String.self))
            case .media_url_https: media_url_https = Exclusive(try valueDeserializer.deserialize(String.self))
            case .url: url = Exclusive(try valueDeserializer.deserialize(String.self))
            case .display_url: display_url = Exclusive(try valueDeserializer.deserialize(String.self))
            case .expanded_url: expanded_url = Exclusive(try valueDeserializer.deserialize(String.self))
            case .type: type = Exclusive(try valueDeserializer.deserialize(String.self))
            case .sizes: sizes = try valueDeserializer.deserialize(Sizes.self)
            case .source_status_id: source_status_id = try valueDeserializer.deserialize(LongId?.self)
            case .source_status_id_str: source_status_id_str = try valueDeserializer.deserialize(IntString<LongId>?.self)
            default:
                //                        print("Unknown key: \(key)")
                return false
            }
            return true
        }
        
        @inline(__always)
        consuming func build() throws(DeserializationError) -> Media {
            guard let id, let id_str, let indices, let media_url, let media_url_https, let url, let display_url, let expanded_url, let type, let sizes else {
                throw .dataCorrupted(message: "Missing required fields")
            }
            return Media(id: id, id_str: id_str, indices: indices, media_url: media_url.take(), media_url_https: media_url_https.take(), url: url.take(), display_url: display_url.take(), expanded_url: expanded_url.take(), type: type.take(), sizes: sizes, source_status_id: source_status_id, source_status_id_str: source_status_id_str)
        }
    }

    //    @_specialize(where D == JSONParserDeserializer)
    //    @_specialize(where D == JSONPrimitiveDeserializer)
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        if D.self == JSONParserDeserializer.self {
            return try deserialize(from: deserializer._asJSONParserDeserializer())
        }
        
        return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var id: LongId?
            var id_str: IntString<LongId>?
            var indices: Indices?
            var media_url: String?
            var media_url_https: String?
            var url: String?
            var display_url: String?
            var expanded_url: String?
            var type: String?
            var sizes: Sizes?
            var source_status_id: LongId?
            var source_status_id_str: IntString<LongId>?
            
            while let field = try structDeserializer.nextField(Field.self) {
                switch field {
                case .id: id = try structDeserializer.nextValue().deserialize(LongId.self)
                case .id_str: id_str = try structDeserializer.nextValue().deserialize(IntString<LongId>.self)
                case .indices: indices = try structDeserializer.nextValue().deserialize(Indices.self)
                case .media_url: media_url = try structDeserializer.nextValue().deserialize(String.self)
                case .media_url_https: media_url_https = try structDeserializer.nextValue().deserialize(String.self)
                case .url: url = try structDeserializer.nextValue().deserialize(String.self)
                case .display_url: display_url = try structDeserializer.nextValue().deserialize(String.self)
                case .expanded_url: expanded_url = try structDeserializer.nextValue().deserialize(String.self)
                case .type: type = try structDeserializer.nextValue().deserialize(String.self)
                case .sizes: sizes = try structDeserializer.nextValue().deserialize(Sizes.self)
                case .source_status_id: source_status_id = try structDeserializer.nextValue().deserialize(LongId?.self)
                case .source_status_id_str: source_status_id_str = try structDeserializer.nextValue().deserialize(IntString<LongId>?.self)
                default: try structDeserializer.nextValue().skip()
                }
            }
            
            guard let id, let id_str, let indices, let media_url, let media_url_https, let url, let display_url, let expanded_url, let type, let sizes else {
                throw .dataCorrupted(message: "Missing required fields")
            }
            return Media(id: id, id_str: id_str, indices: indices, media_url: media_url, media_url_https: media_url_https, url: url, display_url: display_url, expanded_url: expanded_url, type: type, sizes: sizes, source_status_id: source_status_id, source_status_id_str: source_status_id_str)
        }
    }
    
    static func deserialize(from deserializer: consuming JSONParserDeserializer) throws(DeserializationError) -> Self {
        let structDeserializer = try deserializer.beginStruct()
        var builder = JSONBuilder()
        try builder.tryExpectedOrder(using: structDeserializer)
        let result = try builder.build()
        return result
    }
}

extension Media: JSONSerializable {
    func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        var dictSerializer = try serializer.beginDictionary()
        try dictSerializer.serialize(field: Field.id) { ve throws(SerializationError) in try ve.serialize(id) }
        try dictSerializer.serialize(field: Field.id_str) { ve throws(SerializationError) in try ve.serialize(id_str) }
        try dictSerializer.serialize(field: Field.indices) { ve throws(SerializationError) in try ve.serialize(indices) }
        try dictSerializer.serialize(field: Field.media_url) { ve throws(SerializationError) in try ve.serialize(media_url) }
        try dictSerializer.serialize(field: Field.media_url_https) { ve throws(SerializationError) in try ve.serialize(media_url_https) }
        try dictSerializer.serialize(field: Field.url) { ve throws(SerializationError) in try ve.serialize(url) }
        try dictSerializer.serialize(field: Field.display_url) { ve throws(SerializationError) in try ve.serialize(display_url) }
        try dictSerializer.serialize(field: Field.expanded_url) { ve throws(SerializationError) in try ve.serialize(expanded_url) }
        try dictSerializer.serialize(field: Field.type) { ve throws(SerializationError) in try ve.serialize(type) }
        try dictSerializer.serialize(field: Field.sizes) { ve throws(SerializationError) in try ve.serialize(sizes) }
        try dictSerializer.serialize(field: Field.source_status_id) { ve throws(SerializationError) in try ve.serialize(source_status_id) }
        try dictSerializer.serialize(field: Field.source_status_id_str) { ve throws(SerializationError) in try ve.serialize(source_status_id_str) }
        try dictSerializer.finish()
    }
}

struct Sizes: Codable, Equatable {
    let medium: Size
    let small: Size
    let thumb: Size
    let large: Size
    
    init(medium: Size, small: Size, thumb: Size, large: Size) {
        self.medium = medium
        self.small = small
        self.thumb = thumb
        self.large = large
    }
}

extension Sizes: JSONDeserializable {
    enum Field: Int, JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
        case medium
        case small
        case thumb
        case large
        
        @_transparent
        var staticString: StaticString {
            switch self {
            case .medium: "medium"
            case .small: "small"
            case .thumb: "thumb"
            case .large: "large"
            }
        }
        
        static func field(for key: UTF8Span) throws(DeserializationError) -> Field {
            switch UTF8SpanComparator(key) {
            case "medium": .medium
            case "small": .small
            case "thumb": .thumb
            case "large": .large
            default: throw .unknownKey(key)
            }
        }
    }
    
    //    @_specialize(where D == JSONParserDeserializer)
    //    @_specialize(where D == JSONPrimitiveDeserializer)
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var medium: Size?
            var small: Size?
            var thumb: Size?
            var large: Size?

            while let field = try structDeserializer.nextField(Field.self) {
                switch field {
                case .medium: medium = try structDeserializer.nextValue().deserialize(Size.self)
                case .small: small = try structDeserializer.nextValue().deserialize(Size.self)
                case .thumb: thumb = try structDeserializer.nextValue().deserialize(Size.self)
                case .large: large = try structDeserializer.nextValue().deserialize(Size.self)
                }
            }
            guard let medium, let small, let thumb, let large else {
                throw .dataCorrupted(message: "Missing required fields")
            }
            return Sizes(medium: medium, small: small, thumb: thumb, large: large)
        }
    }
}

extension Sizes: JSONSerializable {
    func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        var dictSerializer = try serializer.beginDictionary(pairCount: 4)
        try dictSerializer.serialize(field: Field.medium) { ve throws(SerializationError) in try ve.serialize(medium) }
        try dictSerializer.serialize(field: Field.small) { ve throws(SerializationError) in try ve.serialize(small) }
        try dictSerializer.serialize(field: Field.thumb) { ve throws(SerializationError) in try ve.serialize(thumb) }
        try dictSerializer.serialize(field: Field.large) { ve throws(SerializationError) in try ve.serialize(large) }
        try dictSerializer.finish()
    }
}

struct Size : Codable, Equatable {
    let h : UInt64
    let w : UInt64
    let resize : Resize

    init(h: UInt64, w: UInt64, resize: Resize) {
        self.h = h
        self.w = w
        self.resize = resize
    }
}

extension Size: JSONDeserializable {
    enum Field: Int, JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
        case h
        case w
        case resize
        
        @_transparent
        var staticString: StaticString {
            switch self {
            case .h: "h"
            case .w: "w"
            case .resize: "resize"
            }
        }
        
        static func field(for key: UTF8Span) throws(DeserializationError) -> Field {
            switch UTF8SpanComparator(key) {
            case "h": .h
            case "w": .w
            case "resize": .resize
            default: throw .unknownKey(key)
            }
        }
    }
    
    @usableFromInline
    struct JSONBuilder: ~Copyable, ~Escapable {
        var h: UInt64?
        var w: UInt64?
        var resize: Resize?

        @inline(__always)
        @_lifetime(immortal)
        init() { }
        
        @inline(__always)
        @_lifetime(self: copy self)
        mutating func buildTryingExpectedOrder(using structDeserializer: inout JSONParserDeserializer.StructDeserializer) throws(DeserializationError) -> Size {
            var inOrder = true
            if let vd = try structDeserializer.expectField(Field.w, inOrder: &inOrder) { self.w = try vd.deserialize(UInt64.self) }
            if let vd = try structDeserializer.expectField(Field.h, inOrder: &inOrder) { self.h = try vd.deserialize(UInt64.self) }
            if let vd = try structDeserializer.expectField(Field.resize, inOrder: &inOrder) { self.resize = try vd.deserialize(Resize.self) }
            
            if !inOrder {
                while let field = try structDeserializer.nextField(Field.self) {
                    _ = try self.accept(field: field, deserializer: try structDeserializer.nextValue())
                }
            }
            
            return try self.build()
        }
        
        @inline(__always)
        @_lifetime(self: copy self)
        mutating func accept(field: Field, deserializer valueDeserializer: consuming JSONParserDeserializer) throws(DeserializationError) -> Bool {
            switch field {
            case .h: h = try valueDeserializer.deserialize(UInt64.self)
            case .w: w = try valueDeserializer.deserialize(UInt64.self)
            case .resize: resize = try valueDeserializer.deserialize(Resize.self)
            }
            return true
        }
        
        @inline(__always)
        func build() throws(DeserializationError) -> Size {
            guard let h, let w, let resize else {
                throw .dataCorrupted(message: "Missing required fields")
            }
            return Size(h: h, w: w, resize: resize)
        }
    }

    //    @_specialize(where D == JSONParserDeserializer)
    //    @_specialize(where D == JSONPrimitiveDeserializer)
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        if D.self == JSONParserDeserializer.self {
            return try deserialize(from: deserializer._asJSONParserDeserializer())
        }
        
        return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var h: UInt64?
            var w: UInt64?
            var resize: Resize?

            while let field = try structDeserializer.nextField(Field.self) {
                switch field {
                case .h: h = try structDeserializer.nextValue().deserialize(UInt64.self)
                case .w: w = try structDeserializer.nextValue().deserialize(UInt64.self)
                case .resize: resize = try structDeserializer.nextValue().deserialize(Resize.self)
                }
            }
            guard let h, let w, let resize else {
                throw .dataCorrupted(message: "Missing required fields")
            }
            return Size(h: h, w: w, resize: resize)
        }
    }
    
    static func deserialize(from deserializer: consuming JSONParserDeserializer) throws(DeserializationError) -> Self {
        var structDeserializer = try deserializer.beginStruct()
        var builder = JSONBuilder()
        let result = try builder.buildTryingExpectedOrder(using: &structDeserializer)
        try structDeserializer.finish()
        return result
    }
}

extension Size: JSONSerializable {
    func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        var dictSerializer = try serializer.beginDictionary(pairCount: 3)
        try dictSerializer.serialize(field: Field.h) { ve throws(SerializationError) in try ve.serialize(h) }
        try dictSerializer.serialize(field: Field.w) { ve throws(SerializationError) in try ve.serialize(w) }
        try dictSerializer.serialize(field: Field.resize) { ve throws(SerializationError) in try ve.serialize(resize) }
        try dictSerializer.finish()
    }
}

enum Resize: Equatable {
    // All known values. Matches json-benchmark definition.
    case fit
    case crop
}

extension Resize: Codable {
    init(from decoder: any Decoder) throws {
        let cont = try decoder.singleValueContainer()
        let str = try cont.decode(String.self)
        self = switch str {
        case "fit": .fit
        case "crop": .crop
        default: throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Unexpected value"))
        }
    }
    
    func encode(to encoder: any Encoder) throws {
        var cont = encoder.singleValueContainer()
        switch self {
        case .fit: try cont.encode("fit")
        case .crop: try cont.encode("crop")
        }
    }
}

extension Resize: JSONDeserializable {
    struct JSONVisitor: DeserializationStringVisitor {
        typealias DeserializedValue = Resize
        
        func visitUTF8Bytes(_ buffer: UTF8Span) throws(DeserializationError) -> DeserializedValue {
            switch DeserializationFieldUTF8SpanRawByteEquivalenceComparator(buffer) {
            case "fit": .fit
            case "crop": .crop
            default: throw .unknownKey(buffer)
            }
        }
    }
    //    @_specialize(where D == JSONParserDeserializer)
    //    @_specialize(where D == JSONPrimitiveDeserializer)
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        try deserializer.deserializeString(JSONVisitor())
    }
}

extension Resize: JSONSerializable {
    func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        switch self {
        case .fit: try serializer.serialize("fit")
        case .crop: try serializer.serialize("crop")
        }
    }
}

struct SearchMetadata: Decodable, Encodable {
    let completed_in: Float
    let max_id: LongId
    let max_id_str: IntString<LongId>
    let next_results: String
    let query: String
    let refresh_url: String
    let count: UInt8
    let since_id: LongId
    let since_id_str: IntString<LongId>

    init(completed_in: Float, max_id: LongId, max_id_str: IntString<LongId>, next_results: String, query: String, refresh_url: String, count: UInt8, since_id: LongId, since_id_str: IntString<LongId>) {
        self.completed_in = completed_in
        self.max_id = max_id
        self.max_id_str = max_id_str
        self.next_results = next_results
        self.query = query
        self.refresh_url = refresh_url
        self.count = count
        self.since_id = since_id
        self.since_id_str = since_id_str
    }
}

extension SearchMetadata: JSONDeserializable {
    enum Field: Int, JSONOptimizedDeserializationField {
        case completed_in
        case max_id
        case max_id_str
        case next_results
        case query
        case refresh_url
        case count
        case since_id
        case since_id_str
        
        @_transparent
        var staticString: StaticString {
            switch self {
            case .completed_in: "completed_in"
            case .max_id: "max_id"
            case .max_id_str: "max_id_str"
            case .next_results: "next_results"
            case .query: "query"
            case .refresh_url: "refresh_url"
            case .count: "count"
            case .since_id: "since_id"
            case .since_id_str: "since_id_str"
            }
        }
        
        static func field(for key: UTF8Span) throws(DeserializationError) -> Field {
            switch UTF8SpanComparator(key) {
            case "completed_in": .completed_in
            case "max_id": .max_id
            case "max_id_str": .max_id_str
            case "next_results": .next_results
            case "query": .query
            case "refresh_url": .refresh_url
            case "count": .count
            case "since_id": .since_id
            case "since_id_str": .since_id_str
            default: throw .unknownKey(key)
            }
        }
    }
    
    //    @_specialize(where D == JSONParserDeserializer)
    //    @_specialize(where D == JSONPrimitiveDeserializer)
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var completed_in: Float?
            var max_id: LongId?
            var max_id_str: IntString<LongId>?
            var next_results: String?
            var query: String?
            var refresh_url: String?
            var count: UInt8?
            var since_id: LongId?
            var since_id_str: IntString<LongId>?
            
            while let field = try structDeserializer.nextField(Field.self) {
                switch field {
                case .completed_in: completed_in = try structDeserializer.nextValue().deserialize(Float.self)
                case .max_id: max_id = try structDeserializer.nextValue().deserialize(LongId.self)
                case .max_id_str: max_id_str = try structDeserializer.nextValue().deserialize(IntString<LongId>.self)
                case .next_results: next_results = try structDeserializer.nextValue().deserialize(String.self)
                case .query: query = try structDeserializer.nextValue().deserialize(String.self)
                case .refresh_url: refresh_url = try structDeserializer.nextValue().deserialize(String.self)
                case .count: count = try structDeserializer.nextValue().deserialize(UInt8.self)
                case .since_id: since_id = try structDeserializer.nextValue().deserialize(LongId.self)
                case .since_id_str: since_id_str = try structDeserializer.nextValue().deserialize(IntString<LongId>.self)
                }
            }
            guard let completed_in, let max_id, let max_id_str, let next_results, let query, let refresh_url, let count, let since_id, let since_id_str else {
                throw .dataCorrupted(message: "Missing required fields")
            }
            return SearchMetadata(completed_in: completed_in, max_id: max_id, max_id_str: max_id_str, next_results: next_results, query: query, refresh_url: refresh_url, count: count, since_id: since_id, since_id_str: since_id_str)
        }
    }
}

extension SearchMetadata: JSONSerializable {
    func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        var dictSerializer = try serializer.beginDictionary()
        try dictSerializer.serialize(field: Field.completed_in) { ve throws(SerializationError) in try ve.serialize(completed_in) }
        try dictSerializer.serialize(field: Field.max_id) { ve throws(SerializationError) in try ve.serialize(max_id) }
        try dictSerializer.serialize(field: Field.max_id_str) { ve throws(SerializationError) in try ve.serialize(max_id_str) }
        try dictSerializer.serialize(field: Field.next_results) { ve throws(SerializationError) in try ve.serialize(next_results) }
        try dictSerializer.serialize(field: Field.query) { ve throws(SerializationError) in try ve.serialize(query) }
        try dictSerializer.serialize(field: Field.refresh_url) { ve throws(SerializationError) in try ve.serialize(refresh_url) }
        try dictSerializer.serialize(field: Field.count) { ve throws(SerializationError) in try ve.serialize(count) }
        try dictSerializer.serialize(field: Field.since_id) { ve throws(SerializationError) in try ve.serialize(since_id) }
        try dictSerializer.serialize(field: Field.since_id_str) { ve throws(SerializationError) in try ve.serialize(since_id_str) }
        try dictSerializer.finish()
    }
}

enum LanguageCode: Equatable {
    // All known values. Matches json-benchmark definition.
    case zh_cn
    case en
    case es
    case it
    case ja
    case zh
}

extension LanguageCode: Codable {
    init(from decoder: any Decoder) throws {
        let cont = try decoder.singleValueContainer()
        let str = try cont.decode(String.self)
        self = switch str {
        case "zh-cn": .zh_cn
        case "en": .en
        case "es": .es
        case "it": .it
        case "ja": .ja
        case "zh": .zh
        default: throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Unexpected value"))
        }
    }
    
    func encode(to encoder: any Encoder) throws {
        var cont = encoder.singleValueContainer()
        let str = switch self {
        case .zh_cn: "zh-cn"
        case .en: "en"
        case .es: "es"
        case .it: "it"
        case .ja: "ja"
        case .zh: "zh"
        }
        try cont.encode(str)
    }
}

extension LanguageCode: JSONDeserializable {
    struct JSONVisitor: DeserializationStringVisitor {
        typealias DeserializedValue = LanguageCode
        
        func visitUTF8Bytes(_ buffer: UTF8Span) throws(DeserializationError) -> DeserializedValue {
            switch DeserializationFieldUTF8SpanRawByteEquivalenceComparator(buffer) {
            case "zh-cn": .zh_cn
            case "en": .en
            case "es": .es
            case "it": .it
            case "ja": .ja
            case "zh": .zh
            default: throw .unknownKey(buffer)
            }
        }
    }
    
    //    @_specialize(where D == JSONParserDeserializer)
    //    @_specialize(where D == JSONPrimitiveDeserializer)
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        try deserializer.deserializeString(JSONVisitor())
    }
}

extension LanguageCode: JSONSerializable {
    public func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        let str = switch self {
        case .zh_cn: "zh-cn"
        case .en: "en"
        case .es: "es"
        case .it: "it"
        case .ja: "ja"
        case .zh: "zh"
        }
        try serializer.serialize(str)
    }
}

enum ResultType: Equatable {
    // All known values. Matches json-benchmark definition.
    case recent
}

extension ResultType: Codable {
    init(from decoder: any Decoder) throws {
        let cont = try decoder.singleValueContainer()
        let str = try cont.decode(String.self)
        guard str == "recent" else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Unexpected value"))
        }
        self = .recent
    }
    
    func encode(to encoder: any Encoder) throws {
        var cont = encoder.singleValueContainer()
        try cont.encode("recent")
    }
}

extension ResultType: JSONDeserializable {
    struct JSONVisitor: DeserializationStringVisitor {
        typealias DeserializedValue = ResultType
        
        func visitUTF8Bytes(_ buffer: UTF8Span) throws(DeserializationError) -> DeserializedValue {
            switch DeserializationFieldUTF8SpanRawByteEquivalenceComparator(buffer) {
            case "recent": return .recent
            default: throw .unknownKey(buffer)
            }
        }
    }
    
//    @_specialize(where D == JSONParserDeserializer)
//    @_specialize(where D == JSONPrimitiveDeserializer)
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        try deserializer.deserializeString(JSONVisitor())
    }
}

extension ResultType: JSONSerializable {
    public func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize("recent")
    }
}


