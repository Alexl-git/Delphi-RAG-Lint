; `TA = TFoo;` is a plain alias: both names are the same type. `TA = type TFoo;` makes a distinct type (kType sits between
; kEq and the type node, so it does not match). Aliases of built-in simple types are a documentation idiom and stay
; silent; generic instantiations, pointers, class-of, arrays and sets are other nodes. Default OFF (FP risk M).
((declType name: (_) . (kEq) . type: (type (typeref . [(identifier) (typerefDot)] @t .))) @warn
 (#not-match? @t "^(?i)(System\\.)?(Integer|Cardinal|Int64|UInt64|NativeInt|NativeUInt|Byte|Word|SmallInt|ShortInt|LongInt|LongWord|Single|Double|Extended|Currency|Boolean|Char|AnsiChar|WideChar|string|AnsiString|WideString|UnicodeString|RawByteString|Pointer|TDateTime|TDate|TTime|Variant|OleVariant)$")
 (#not-match? @t "^_"))
