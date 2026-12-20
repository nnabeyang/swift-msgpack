// swift-format-ignore-file
// Copied unchanged from swift-serialization's Benchmarks/Benchmarks/JSON/Catalog.swift (0.1.0, a2d09835c5b49f0e9ef8232d29ed11c8b853b716).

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

import Serialization
import SerializationJSON

struct Catalog : Codable, Equatable {
    let areaNames : [String:String]
    let audienceSubCategoryNames : [String:String]
    let blockNames : [String:String]
    let events : [String:Event]
    let performances : [Performance]
    let seatCategoryNames : [String:String]
    let subTopicNames : [String:String]
    let subjectNames : [String:String]
    let topicNames : [String:String]
    let topicSubTopics : [String:[UInt64]]
    let venueNames : [String:String]

    init(areaNames: [String:String], audienceSubCategoryNames: [String:String], blockNames: [String:String], events: [String:Event], performances: [Performance], seatCategoryNames: [String:String], subTopicNames: [String:String], subjectNames: [String:String], topicNames: [String:String], topicSubTopics: [String:[UInt64]], venueNames: [String:String]) {
        self.areaNames = areaNames
        self.audienceSubCategoryNames = audienceSubCategoryNames
        self.blockNames = blockNames
        self.events = events
        self.performances = performances
        self.seatCategoryNames = seatCategoryNames
        self.subTopicNames = subTopicNames
        self.subjectNames = subjectNames
        self.topicNames = topicNames
        self.topicSubTopics = topicSubTopics
        self.venueNames = venueNames
    }

    struct Event : Codable, Equatable {
        let description : String?
        let id : UInt64
        let logo : String?
        let name : String?
        let subTopicIds : [UInt64]
        let subjectCode : String?
        let subtitle: String?
        let topicIDs : [UInt64]?

        internal init(description: String? = nil, id: UInt64, logo: String? = nil, name: String? = nil, subTopicIds: [UInt64], subjectCode: String? = nil, subtitle: String? = nil, topicIDs: [UInt64]? = nil) {
            self.description = description
            self.id = id
            self.logo = logo
            self.name = name
            self.subTopicIds = subTopicIds
            self.subjectCode = subjectCode
            self.subtitle = subtitle
            self.topicIDs = topicIDs
        }
    }

    struct Performance : Codable, Equatable {
        let eventId : UInt64
        let id : UInt64
        let logo : String?
        let name : String?
        let prices : [Price]
        let seatCategories : [SeatCategory]
        let seatMapImage : String?
        let start : UInt64
        let venueCode : String

        init(eventId: UInt64, id: UInt64, logo: String? = nil, name: String? = nil, prices: [Price], seatCategories: [SeatCategory], seatMapImage: String? = nil, start: UInt64, venueCode: String) {
            self.eventId = eventId
            self.id = id
            self.logo = logo
            self.name = name
            self.prices = prices
            self.seatCategories = seatCategories
            self.seatMapImage = seatMapImage
            self.start = start
            self.venueCode = venueCode
        }
        
        struct SeatCategory : Codable, Equatable {
            let seatCategoryId : UInt64
            let areas : [SeatArea]

            init(seatCategoryId: UInt64, areas: [SeatArea]) {
                self.seatCategoryId = seatCategoryId
                self.areas = areas
            }
        }

        struct SeatArea : Codable, Equatable {
            let areaId : UInt64
            let blockIds : [UInt64]

            init(areaId: UInt64, blockIds: [UInt64]) {
                self.areaId = areaId
                self.blockIds = blockIds
            }
        }
        
        struct Price : Codable, Equatable {
            let amount: UInt32
            let audienceSubCategoryId: UInt32
            let seatCategoryId: UInt32
            
            init(amount: UInt32, audienceSubCategoryId: UInt32, seatCategoryId: UInt32) {
                self.amount = amount
                self.audienceSubCategoryId = audienceSubCategoryId
                self.seatCategoryId = seatCategoryId
            }
        }
    }
}

extension Catalog: JSONDeserializable {
    enum Field: Int, JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
        case areaNames
        case audienceSubCategoryNames
        case blockNames
        case events
        case performances
        case seatCategoryNames
        case subTopicNames
        case subjectNames
        case topicNames
        case topicSubTopics
        case venueNames
        
        @_transparent
        var staticString: StaticString {
            switch self {
            case .areaNames: "areaNames"
            case .audienceSubCategoryNames: "audienceSubCategoryNames"
            case .blockNames: "blockNames"
            case .events: "events"
            case .performances: "performances"
            case .seatCategoryNames: "seatCategoryNames"
            case .subTopicNames: "subTopicNames"
            case .subjectNames: "subjectNames"
            case .topicNames: "topicNames"
            case .topicSubTopics: "topicSubTopics"
            case .venueNames: "venueNames"
            }
        }
        
        static func field(for key: UTF8Span) throws(DeserializationError) -> Field {
            switch UTF8SpanComparator(key) {
            case "areaNames": .areaNames
            case "audienceSubCategoryNames": .audienceSubCategoryNames
            case "blockNames": .blockNames
            case "events": .events
            case "performances": .performances
            case "seatCategoryNames": .seatCategoryNames
            case "subTopicNames": .subTopicNames
            case "subjectNames": .subjectNames
            case "topicNames": .topicNames
            case "topicSubTopics": .topicSubTopics
            case "venueNames": .venueNames
            default: throw .unknownKey(key)
            }
        }
    }
    
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        var structDeserializer = try deserializer.beginStruct()
        var areaNames : [String:String]?
        var audienceSubCategoryNames : [String:String]?
        var blockNames : [String:String]?
        var events : [String:Event]?
        var performances : [Performance]?
        var seatCategoryNames : [String:String]?
        var subTopicNames : [String:String]?
        var subjectNames : [String:String]?
        var topicNames : [String:String]?
        var topicSubTopics : [String:[UInt64]]?
        var venueNames : [String:String]?
        
        while let field = try structDeserializer.nextField(Field.self) {
            switch field {
            case .areaNames: areaNames = try structDeserializer.nextValue().deserialize([String:String].self)
            case .audienceSubCategoryNames: audienceSubCategoryNames = try structDeserializer.nextValue().deserialize([String:String].self)
            case .blockNames: blockNames = try structDeserializer.nextValue().deserialize([String:String].self)
            case .events: events = try structDeserializer.nextValue().deserialize([String:Event].self)
            case .performances: performances = try structDeserializer.nextValue().deserialize([Performance].self)
            case .seatCategoryNames: seatCategoryNames = try structDeserializer.nextValue().deserialize([String:String].self)
            case .subTopicNames: subTopicNames = try structDeserializer.nextValue().deserialize([String:String].self)
            case .subjectNames: subjectNames = try structDeserializer.nextValue().deserialize([String:String].self)
            case .topicNames: topicNames = try structDeserializer.nextValue().deserialize([String:String].self)
            case .topicSubTopics: topicSubTopics = try structDeserializer.nextValue().deserialize([String:[UInt64]].self)
            case .venueNames: venueNames = try structDeserializer.nextValue().deserialize([String:String].self)
            }
        }
        try structDeserializer.finish()
        guard let areaNames, let audienceSubCategoryNames, let blockNames, let events, let performances, let seatCategoryNames, let subTopicNames, let subjectNames, let topicNames, let topicSubTopics, let venueNames else {
            throw .dataCorrupted(message: "Missing required fields")
        }
        return .init(areaNames: areaNames, audienceSubCategoryNames: audienceSubCategoryNames, blockNames: blockNames, events: events, performances: performances, seatCategoryNames: seatCategoryNames, subTopicNames: subTopicNames, subjectNames: subjectNames, topicNames: topicNames, topicSubTopics: topicSubTopics, venueNames: venueNames)
    }
}

extension Catalog: JSONSerializable {
    func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        var dictSerializer = try serializer.beginDictionary()
        try dictSerializer.serialize(field: Field.areaNames) { ve throws(SerializationError) in try ve.serialize(areaNames) }
        try dictSerializer.serialize(field: Field.audienceSubCategoryNames) { ve throws(SerializationError) in try ve.serialize(audienceSubCategoryNames) }
        try dictSerializer.serialize(field: Field.blockNames) { ve throws(SerializationError) in try ve.serialize(blockNames) }
        try dictSerializer.serialize(field: Field.events) { ve throws(SerializationError) in try ve.serialize(events) }
        try dictSerializer.serialize(field: Field.performances) { ve throws(SerializationError) in try ve.serialize(performances) }
        try dictSerializer.serialize(field: Field.seatCategoryNames) { ve throws(SerializationError) in try ve.serialize(seatCategoryNames) }
        try dictSerializer.serialize(field: Field.subTopicNames) { ve throws(SerializationError) in try ve.serialize(subTopicNames) }
        try dictSerializer.serialize(field: Field.subjectNames) { ve throws(SerializationError) in try ve.serialize(subjectNames) }
        try dictSerializer.serialize(field: Field.topicNames) { ve throws(SerializationError) in try ve.serialize(topicNames) }
        try dictSerializer.serialize(field: Field.topicSubTopics) { ve throws(SerializationError) in try ve.serialize(topicSubTopics) }
        try dictSerializer.serialize(field: Field.venueNames) { ve throws(SerializationError) in try ve.serialize(venueNames) }
        try dictSerializer.finish()
    }
}

extension Catalog.Event: JSONDeserializable {
    enum Field: Int, JSONOptimizedDeserializationField {
        case description
        case id
        case logo
        case name
        case subTopicIds
        case subjectCode
        case subtitle
        case topicIds

        var staticString: StaticString {
            switch self {
            case .description: "description"
            case .id: "id"
            case .logo: "logo"
            case .name: "name"
            case .subTopicIds: "subTopicIds"
            case .subjectCode: "subjectCode"
            case .subtitle: "subtitle"
            case .topicIds: "topicIds"
            }
        }
        
        static func field(for key: UTF8Span) throws(DeserializationError) -> Field {
            switch UTF8SpanComparator(key) {
            case "description": .description
            case "id": .id
            case "logo": .logo
            case "name": .name
            case "subTopicIds": .subTopicIds
            case "subjectCode": .subjectCode
            case "subtitle": .subtitle
            case "topicIds": .topicIds
            default: throw .unknownKey(key)
            }
        }
    }
    
    @usableFromInline
    struct JSONBuilder: ~Copyable, ~Escapable {
        var description : String?
        var id : UInt64?
        var logo : String?
        var name : String?
        var subTopicIds : [UInt64]?
        var subjectCode : String?
        var subtitle: String?
        var topicIds : [UInt64]?

        @inline(__always)
        @_lifetime(immortal)
        init() { }
        
        @inline(__always)
        @_lifetime(self: copy self)
        mutating func buildTryingExpectedOrder(using deserializer: consuming JSONParserDeserializer.StructDeserializer) throws(DeserializationError) -> Catalog.Event {
            var ordered = deserializer.beginExpectedOrder(Field.self)
            if let vd = try ordered.expect(.description) { self.description = try vd.deserialize(String?.self) }
            if let vd = try ordered.expect(.id) { self.id = try vd.deserialize(UInt64.self) }
            if let vd = try ordered.expect(.logo) { self.logo = try vd.deserialize(String?.self) }
            if let vd = try ordered.expect(.name) { self.name = try vd.deserialize(String?.self) }
            if let vd = try ordered.expect(.subTopicIds) { self.subTopicIds = try vd.deserialize([UInt64].self) }
            if let vd = try ordered.expect(.subjectCode) { self.subjectCode = try vd.deserialize(String?.self) }
            if let vd = try ordered.expect(.subtitle) { self.subtitle = try vd.deserialize(String?.self) }
            if let vd = try ordered.expect(.topicIds) { self.topicIds = try vd.deserialize([UInt64]?.self) }
            if var structDeserializer = try ordered.resumeUnorderedFields() {
                while let field = try structDeserializer.nextField(Field.self) {
                    _ = try self.accept(field: field, deserializer: try structDeserializer.nextValue())
                }
                try structDeserializer.finish()
            }
            
            return try self.build()
        }
        
        @inline(__always)
        @_lifetime(self: copy self)
        mutating func accept(field: Field, deserializer valueDeserializer: consuming JSONParserDeserializer) throws(DeserializationError) -> Bool {
            switch field {
            case .description: description = try valueDeserializer.deserialize(String?.self)
            case .id: id = try valueDeserializer.deserialize(UInt64.self)
            case .logo: logo = try valueDeserializer.deserialize(String?.self)
            case .name: name = try valueDeserializer.deserialize(String?.self)
            case .subTopicIds: subTopicIds = try valueDeserializer.deserialize([UInt64].self)
            case .subjectCode: subjectCode = try valueDeserializer.deserialize(String?.self)
            case .subtitle: subtitle = try valueDeserializer.deserialize(String?.self)
            case .topicIds: topicIds = try valueDeserializer.deserialize([UInt64]?.self)
            }
            return true
        }
        
        @inline(__always)
        func build() throws(DeserializationError) -> Catalog.Event {
            guard let id, let subTopicIds else {
                throw .dataCorrupted(message: "Missing required fields")
            }
            return .init(description: description, id: id, logo: logo, name: name, subTopicIds: subTopicIds, subjectCode: subjectCode, subtitle: subtitle, topicIDs: topicIds)
        }
    }

//    @_specialize(where D == JSONParserDeserializer)
//    @_specialize(where D == JSONPrimitiveDeserializer)
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        if D.self == JSONParserDeserializer.self {
            return try deserialize(from: deserializer._asJSONParserDeserializer())
        }
        
        var structDeserializer = try deserializer.beginStruct()
        var description : String?
        var id : UInt64?
        var logo : String?
        var name : String?
        var subTopicIds : [UInt64]?
        var subjectCode : String?
        var subtitle: String?
        var topicIds : [UInt64]?
        
        while let field = try structDeserializer.nextField(Field.self) {
            switch field {
            case .description: description = try structDeserializer.nextValue().deserialize(String?.self)
            case .id: id = try structDeserializer.nextValue().deserialize(UInt64.self)
            case .logo: logo = try structDeserializer.nextValue().deserialize(String?.self)
            case .name: name = try structDeserializer.nextValue().deserialize(String?.self)
            case .subTopicIds: subTopicIds = try structDeserializer.nextValue().deserialize([UInt64].self)
            case .subjectCode: subjectCode = try structDeserializer.nextValue().deserialize(String?.self)
            case .subtitle: subtitle = try structDeserializer.nextValue().deserialize(String?.self)
            case .topicIds: topicIds = try structDeserializer.nextValue().deserialize([UInt64]?.self)
            }
        }
        try structDeserializer.finish()
        guard let id, let subTopicIds else {
            throw .dataCorrupted(message: "Missing required fields")
        }
        return .init(description: description, id: id, logo: logo, name: name, subTopicIds: subTopicIds, subjectCode: subjectCode, subtitle: subtitle, topicIDs: topicIds)
    }
    
    static func deserialize(from deserializer: consuming JSONParserDeserializer) throws(DeserializationError) -> Self {
        let structDeserializer = try deserializer.beginStruct()
        var builder = JSONBuilder()
        return try builder.buildTryingExpectedOrder(using: structDeserializer)
    }
}

extension Catalog.Event: JSONSerializable {
    func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        var dictSerializer = try serializer.beginDictionary()
        try dictSerializer.serialize(field: Field.description) { ve throws(SerializationError) in try ve.serialize(description) }
        try dictSerializer.serialize(field: Field.id) { ve throws(SerializationError) in try ve.serialize(id) }
        try dictSerializer.serialize(field: Field.logo) { ve throws(SerializationError) in try ve.serialize(logo) }
        try dictSerializer.serialize(field: Field.name) { ve throws(SerializationError) in try ve.serialize(name) }
        try dictSerializer.serialize(field: Field.subTopicIds) { ve throws(SerializationError) in try ve.serialize(subTopicIds) }
        try dictSerializer.serialize(field: Field.subjectCode) { ve throws(SerializationError) in try ve.serialize(subjectCode) }
        try dictSerializer.serialize(field: Field.subtitle) { ve throws(SerializationError) in try ve.serialize(subtitle) }
        try dictSerializer.serialize(field: Field.topicIds) { ve throws(SerializationError) in try ve.serialize(topicIDs) }
        try dictSerializer.finish()
    }
}

extension Catalog.Performance: JSONDeserializable {
    enum Field: Int, JSONOptimizedDeserializationField {
        case eventId
        case id
        case logo
        case name
        case prices
        case seatCategories
        case seatMapImage
        case start
        case venueCode
        
        var staticString: StaticString {
            switch self {
            case .eventId: "eventId"
            case .id: "id"
            case .logo: "logo"
            case .name: "name"
            case .prices: "prices"
            case .seatCategories: "seatCategories"
            case .seatMapImage: "seatMapImage"
            case .start: "start"
            case .venueCode: "venueCode"
            }
        }
        
        static func field(for key: UTF8Span) throws(DeserializationError) -> Field {
            switch UTF8SpanComparator(key) {
            case "eventId": .eventId
            case "id": .id
            case "logo": .logo
            case "name": .name
            case "prices": .prices
            case "seatCategories": .seatCategories
            case "seatMapImage": .seatMapImage
            case "start": .start
            case "venueCode": .venueCode
            default: throw .unknownKey(key)
            }
        }
    }
    
    @usableFromInline
    struct JSONBuilder: ~Copyable, ~Escapable {
        var eventId : UInt64?
        var id : UInt64?
        var logo : String?
        var name : String?
        var prices : [Price]?
        var seatCategories : [SeatCategory]?
        var seatMapImage : String?
        var start : UInt64?
        var venueCode : String?

        @inline(__always)
        @_lifetime(immortal)
        init() { }
        
        @inline(__always)
        @_lifetime(self: copy self)
        mutating func buildTryingExpectedOrder(using deserializer: consuming JSONParserDeserializer.StructDeserializer) throws(DeserializationError) -> Catalog.Performance {
            var ordered = deserializer.beginExpectedOrder(Field.self)
            if let vd = try ordered.expect(.eventId) { self.eventId = try vd.deserialize(UInt64.self) }
            if let vd = try ordered.expect(.id) { self.id = try vd.deserialize(UInt64.self) }
            if let vd = try ordered.expect(.logo) { self.logo = try vd.deserialize(String?.self) }
            if let vd = try ordered.expect(.name) { self.name = try vd.deserialize(String?.self) }
            if let vd = try ordered.expect(.prices) { self.prices = try vd.deserialize([Price].self) }
            if let vd = try ordered.expect(.seatCategories) { self.seatCategories = try vd.deserialize([SeatCategory].self) }
            if let vd = try ordered.expect(.seatMapImage) { self.seatMapImage = try vd.deserialize(String?.self) }
            if let vd = try ordered.expect(.start) { self.start = try vd.deserialize(UInt64.self) }
            if let vd = try ordered.expect(.venueCode) { self.venueCode = try vd.deserialize(String.self) }
            if var structDeserializer = try ordered.resumeUnorderedFields() {
                while let field = try structDeserializer.nextField(Field.self) {
                    _ = try self.accept(field: field, deserializer: try structDeserializer.nextValue())
                }
                try structDeserializer.finish()
            }
            
            return try self.build()
        }
        
        @inline(__always)
        @_lifetime(self: copy self)
        mutating func accept(field: Field, deserializer valueDeserializer: consuming JSONParserDeserializer) throws(DeserializationError) -> Bool {
            switch field {
            case .eventId: eventId = try valueDeserializer.deserialize(UInt64.self)
            case .id: id = try valueDeserializer.deserialize(UInt64.self)
            case .logo: logo = try valueDeserializer.deserialize(String?.self)
            case .name: name = try valueDeserializer.deserialize(String?.self)
            case .prices: prices = try valueDeserializer.deserialize([Price].self)
            case .seatCategories: seatCategories = try valueDeserializer.deserialize([SeatCategory].self)
            case .seatMapImage: seatMapImage = try valueDeserializer.deserialize(String?.self)
            case .start: start = try valueDeserializer.deserialize(UInt64.self)
            case .venueCode: venueCode = try valueDeserializer.deserialize(String.self)
            }
            return true
        }
        
        @inline(__always)
        func build() throws(DeserializationError) -> Catalog.Performance {
            guard let eventId, let id, let prices, let seatCategories, let start, let venueCode else {
                throw .dataCorrupted(message: "Missing required fields")
            }
            return .init(eventId: eventId, id: id, logo: logo, name: name, prices: prices, seatCategories: seatCategories, seatMapImage: seatMapImage, start: start, venueCode: venueCode)
        }
    }

//    @_specialize(where D == JSONParserDeserializer)
//    @_specialize(where D == JSONPrimitiveDeserializer)
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        if D.self == JSONParserDeserializer.self {
            return try deserialize(from: deserializer._asJSONParserDeserializer())
        }
        
        var structDeserializer = try deserializer.beginStruct()
        var eventId : UInt64?
        var id : UInt64?
        var logo : String?
        var name : String?
        var prices : [Price]?
        var seatCategories : [SeatCategory]?
        var seatMapImage : String?
        var start : UInt64?
        var venueCode : String?
        
        while let field = try structDeserializer.nextField(Field.self) {
            switch field {
            case .eventId: eventId = try structDeserializer.nextValue().deserialize(UInt64.self)
            case .id: id = try structDeserializer.nextValue().deserialize(UInt64.self)
            case .logo: logo = try structDeserializer.nextValue().deserialize(String?.self)
            case .name: name = try structDeserializer.nextValue().deserialize(String?.self)
            case .prices: prices = try structDeserializer.nextValue().deserialize([Price].self)
            case .seatCategories: seatCategories = try structDeserializer.nextValue().deserialize([SeatCategory].self)
            case .seatMapImage: seatMapImage = try structDeserializer.nextValue().deserialize(String?.self)
            case .start: start = try structDeserializer.nextValue().deserialize(UInt64.self)
            case .venueCode: venueCode = try structDeserializer.nextValue().deserialize(String.self)
            }
        }
        try structDeserializer.finish()
        guard let eventId, let id, let prices, let seatCategories, let start, let venueCode else {
            throw .dataCorrupted(message: "Missing required fields")
        }
        return .init(eventId: eventId, id: id, logo: logo, name: name, prices: prices, seatCategories: seatCategories, seatMapImage: seatMapImage, start: start, venueCode: venueCode)
    }
    
    static func deserialize(from deserializer: consuming JSONParserDeserializer) throws(DeserializationError) -> Self {
        let structDeserializer = try deserializer.beginStruct()
        var builder = JSONBuilder()
        return try builder.buildTryingExpectedOrder(using: structDeserializer)
    }
}

extension Catalog.Performance: JSONSerializable {
    func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        var dictSerializer = try serializer.beginDictionary()
        try dictSerializer.serialize(field: Field.eventId) { ve throws(SerializationError) in try ve.serialize(eventId) }
        try dictSerializer.serialize(field: Field.id) { ve throws(SerializationError) in try ve.serialize(id) }
        try dictSerializer.serialize(field: Field.logo) { ve throws(SerializationError) in try ve.serialize(logo) }
        try dictSerializer.serialize(field: Field.name) { ve throws(SerializationError) in try ve.serialize(name) }
        try dictSerializer.serialize(field: Field.prices) { ve throws(SerializationError) in try ve.serialize(prices) }
        try dictSerializer.serialize(field: Field.seatCategories) { ve throws(SerializationError) in try ve.serialize(seatCategories) }
        try dictSerializer.serialize(field: Field.seatMapImage) { ve throws(SerializationError) in try ve.serialize(seatMapImage) }
        try dictSerializer.serialize(field: Field.start) { ve throws(SerializationError) in try ve.serialize(start) }
        try dictSerializer.serialize(field: Field.venueCode) { ve throws(SerializationError) in try ve.serialize(venueCode) }
        try dictSerializer.finish()
    }
}

extension Catalog.Performance.SeatCategory: JSONDeserializable {
    enum Field: Int, JSONOptimizedDeserializationField {
        case seatCategoryId
        case areas
        
        var staticString: StaticString {
            switch self {
            case .seatCategoryId: "seatCategoryId"
            case .areas: "areas"
            }
        }
        
        static func field(for key: UTF8Span) throws(DeserializationError) -> Field {
            switch UTF8SpanComparator(key) {
            case "seatCategoryId": .seatCategoryId
            case "areas": .areas
            default: throw .unknownKey(key)
            }
        }
    }
    
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        var structDeserializer = try deserializer.beginStruct()
        var seatCategoryId : UInt64?
        var areas : [Catalog.Performance.SeatArea]?
        
        while let field = try structDeserializer.nextField(Field.self) {
            switch field {
            case .seatCategoryId: seatCategoryId = try structDeserializer.nextValue().deserialize(UInt64.self)
            case .areas: areas = try structDeserializer.nextValue().deserialize([Catalog.Performance.SeatArea].self)
            }
        }
        try structDeserializer.finish()
        guard let seatCategoryId, let areas else {
            throw .dataCorrupted(message: "Missing required fields")
        }
        return .init(seatCategoryId: seatCategoryId, areas: areas)
    }
}

extension Catalog.Performance.SeatCategory: JSONSerializable {
    func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        var dictSerializer = try serializer.beginDictionary()
        try dictSerializer.serialize(field: Field.seatCategoryId) { ve throws(SerializationError) in try ve.serialize(seatCategoryId) }
        try dictSerializer.serialize(field: Field.areas) { ve throws(SerializationError) in try ve.serialize(areas) }
        try dictSerializer.finish()
    }
}

extension Catalog.Performance.SeatArea: JSONDeserializable {
    enum Field: Int, JSONOptimizedDeserializationField {
        case areaId
        case blockIds
        
        var staticString: StaticString {
            switch self {
            case .areaId: "areaId"
            case .blockIds: "blockIds"
            }
        }
        
        static func field(for key: UTF8Span) throws(DeserializationError) -> Field {
            switch UTF8SpanComparator(key) {
            case "areaId": .areaId
            case "blockIds": .blockIds
            default: throw .unknownKey(key)
            }
        }
    }
    
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        var structDeserializer = try deserializer.beginStruct()
        var areaId : UInt64?
        var blockIds : [UInt64]?
        
        while let field = try structDeserializer.nextField(Field.self) {
            switch field {
            case .areaId: areaId = try structDeserializer.nextValue().deserialize(UInt64.self)
            case .blockIds: blockIds = try structDeserializer.nextValue().deserialize([UInt64].self)
            }
        }
        try structDeserializer.finish()
        guard let areaId, let blockIds else {
            throw .dataCorrupted(message: "Missing required fields")
        }
        return .init(areaId: areaId, blockIds: blockIds)
    }
}

extension Catalog.Performance.SeatArea: JSONSerializable {
    func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        var dictSerializer = try serializer.beginDictionary()
        try dictSerializer.serialize(field: Field.areaId) { ve throws(SerializationError) in try ve.serialize(areaId) }
        try dictSerializer.serialize(field: Field.blockIds) { ve throws(SerializationError) in try ve.serialize(blockIds) }
        try dictSerializer.finish()
    }
}

extension Catalog.Performance.Price: JSONDeserializable {
    enum Field: Int, JSONOptimizedDeserializationField {
        case amount
        case audienceSubCategoryId
        case seatCategoryId
        
        var staticString: StaticString {
            switch self {
            case .amount: "amount"
            case .audienceSubCategoryId: "audienceSubCategoryId"
            case .seatCategoryId: "seatCategoryId"
            }
        }
        
        static func field(for key: UTF8Span) throws(DeserializationError) -> Field {
            switch UTF8SpanComparator(key) {
            case "amount": .amount
            case "audienceSubCategoryId": .audienceSubCategoryId
            case "seatCategoryId": .seatCategoryId
            default: throw .unknownKey(key)
            }
        }
    }
    
    @usableFromInline
    struct JSONBuilder: ~Copyable, ~Escapable {
        var amount: UInt32?
        var audienceSubCategoryId: UInt32?
        var seatCategoryId: UInt32?

        @inline(__always)
        @_lifetime(immortal)
        init() { }
        
        @inline(__always)
        @_lifetime(self: copy self)
        mutating func buildTryingExpectedOrder(using deserializer: consuming JSONParserDeserializer.StructDeserializer) throws(DeserializationError) -> Catalog.Performance.Price {
            var ordered = deserializer.beginExpectedOrder(Field.self)
            if let vd = try ordered.expect(.amount) { self.amount = try vd.deserialize(UInt32.self) }
            if let vd = try ordered.expect(.audienceSubCategoryId) { self.audienceSubCategoryId = try vd.deserialize(UInt32.self) }
            if let vd = try ordered.expect(.seatCategoryId) { self.seatCategoryId = try vd.deserialize(UInt32.self) }
            if var structDeserializer = try ordered.resumeUnorderedFields() {
                while let field = try structDeserializer.nextField(Field.self) {
                    _ = try self.accept(field: field, deserializer: try structDeserializer.nextValue())
                }
                try structDeserializer.finish()
            }
            
            return try self.build()
        }
        
        @inline(__always)
        @_lifetime(self: copy self)
        mutating func accept(field: Field, deserializer valueDeserializer: consuming JSONParserDeserializer) throws(DeserializationError) -> Bool {
            switch field {
            case .amount: amount = try valueDeserializer.deserialize(UInt32.self)
            case .audienceSubCategoryId: audienceSubCategoryId = try valueDeserializer.deserialize(UInt32.self)
            case .seatCategoryId: seatCategoryId = try valueDeserializer.deserialize(UInt32.self)
            }
            return true
        }
        
        @inline(__always)
        func build() throws(DeserializationError) -> Catalog.Performance.Price {
            guard let amount, let audienceSubCategoryId, let seatCategoryId else {
                throw .dataCorrupted(message: "Missing required fields")
            }
            return .init(amount: amount, audienceSubCategoryId: audienceSubCategoryId, seatCategoryId: seatCategoryId)

        }
    }

//    @_specialize(where D == JSONParserDeserializer)
//    @_specialize(where D == JSONPrimitiveDeserializer)
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        if D.self == JSONParserDeserializer.self {
            return try deserialize(from: deserializer._asJSONParserDeserializer())
        }
        
        var structDeserializer = try deserializer.beginStruct()
        var amount: UInt32?
        var audienceSubCategoryId: UInt32?
        var seatCategoryId: UInt32?
        
        while let field = try structDeserializer.nextField(Field.self) {
            switch field {
            case .amount: amount = try structDeserializer.nextValue().deserialize(UInt32.self)
            case .audienceSubCategoryId: audienceSubCategoryId = try structDeserializer.nextValue().deserialize(UInt32.self)
            case .seatCategoryId: seatCategoryId = try structDeserializer.nextValue().deserialize(UInt32.self)
            }
        }
        try structDeserializer.finish()
        guard let amount, let audienceSubCategoryId, let seatCategoryId else {
            throw .dataCorrupted(message: "Missing required fields")
        }
        return .init(amount: amount, audienceSubCategoryId: audienceSubCategoryId, seatCategoryId: seatCategoryId)
    }

    static func deserialize(from deserializer: consuming JSONParserDeserializer) throws(DeserializationError) -> Self {
        let structDeserializer = try deserializer.beginStruct()
        var builder = JSONBuilder()
        return try builder.buildTryingExpectedOrder(using: structDeserializer)
    }

}
extension Catalog.Performance.Price: JSONSerializable {
    func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
        var dictSerializer = try serializer.beginDictionary(pairCount: 3)
        try dictSerializer.serialize(field: Field.amount) { ve throws(SerializationError) in try ve.serialize(amount) }
        try dictSerializer.serialize(field: Field.audienceSubCategoryId) { ve throws(SerializationError) in try ve.serialize(audienceSubCategoryId) }
        try dictSerializer.serialize(field: Field.seatCategoryId) { ve throws(SerializationError) in try ve.serialize(seatCategoryId) }
        try dictSerializer.finish()
    }
}
