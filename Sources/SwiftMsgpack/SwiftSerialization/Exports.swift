#if MSGPACK_SERIALIZATION
// Makes `Date` available with `import SwiftMsgpack`, also in Embedded Swift, where Foundation isn't.
@_exported import EmbeddedDate
#endif
