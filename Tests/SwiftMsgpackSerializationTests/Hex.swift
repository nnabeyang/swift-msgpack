#if MSGPACK_SERIALIZATION
extension [UInt8] {
    init(hex: String) {
        var bytes: [UInt8] = []
        var utf8 = hex.utf8.makeIterator()
        while let high = utf8.next(), let low = utf8.next() {
            bytes.append(UInt8(String(decoding: [high, low], as: UTF8.self), radix: 16)!)
        }
        self = bytes
    }

    var hexDescription: String {
        map { ($0 < 0x10 ? "0" : "") + String($0, radix: 16) }.joined()
    }
}
#endif
