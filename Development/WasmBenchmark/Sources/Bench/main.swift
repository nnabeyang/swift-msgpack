import JavaScriptKit

// Hands the page `globalThis.swiftBench`, whose functions read and write the inputs with swift-msgpack's
// SwiftSerialization trait. The page (bench.ts) times them against @msgpack/msgpack.

let performance = JSObject.global.performance.object!

func now() -> Double {
    performance.now!().number!
}

/// Copies a `Uint8Array` into wasm's memory.
func copyBytes(_ value: JSValue) -> [UInt8] {
    let array = JSTypedArray<UInt8>(unsafelyWrapping: value.object!)
    let count = array.length
    return [UInt8](unsafeUninitializedCapacity: count) { buffer, initialized in
        if count > 0 {
            array.copyMemory(to: buffer)
        }
        initialized = count
    }
}

func lookup(_ value: JSValue) -> Case {
    cases[Int(value.number!)].case
}

let bench = JSObject.global.Object.function!.new()
var functions: [JSClosure] = []

func export(_ name: String, _ body: @escaping ([JSValue]) -> JSValue) {
    let closure = JSClosure(body)
    bench[name] = .object(closure)
    functions.append(closure)
}

// id(name): the index of the input, which the other functions take.
export("id") { arguments in
    let name = arguments[0].string!
    return .number(Double(cases.firstIndex { $0.name == name }!))
}
// decodeLoop(id, bytes, n): copies the bytes once, reads them n times; returns the milliseconds of the reads.
export("decodeLoop") { arguments in
    let decode = lookup(arguments[0]).decode
    let bytes = copyBytes(arguments[1])
    let count = Int(arguments[2].number!)
    let start = now()
    for _ in 0 ..< count {
        decode(bytes)
    }
    return .number(now() - start)
}
// decodeOnce(id, bytes): copies the bytes and reads them.
export("decodeOnce") { arguments in
    lookup(arguments[0]).decode(copyBytes(arguments[1]))
    return .undefined
}
// copyOnce(bytes): copies the bytes.
export("copyOnce") { arguments in
    sink(copyBytes(arguments[0]))
    return .undefined
}
// noop(bytes): nothing, for the cost of a call.
export("noop") { _ in .undefined }
// prepare(id, bytes): reads the bytes and keeps the value for the encode functions.
export("prepare") { arguments in
    lookup(arguments[0]).prepare(copyBytes(arguments[1]))
    return .undefined
}
// encodes(id): whether the input is written too, rather than only read.
export("encodes") { arguments in
    .boolean(lookup(arguments[0]).encode != nil)
}
// encodeLoop(id, n): writes the kept value n times; returns the milliseconds.
export("encodeLoop") { arguments in
    let encode = lookup(arguments[0]).encode!
    let count = Int(arguments[1].number!)
    let start = now()
    for _ in 0 ..< count {
        sink(encode())
    }
    return .number(now() - start)
}
// encodeOnce(id): writes the kept value into a new Uint8Array and returns it.
export("encodeOnce") { arguments in
    .object(lookup(arguments[0]).encodeToJS!())
}
// check(id, bytes): null if the bytes read, write and read back as the same value (for an input that is only read, if
// the value read is right); otherwise what went wrong.
export("check") { arguments in
    if let problem = lookup(arguments[0]).check(copyBytes(arguments[1])) {
        return .string(problem)
    }
    return .null
}

JSObject.global.swiftBench = .object(bench)
