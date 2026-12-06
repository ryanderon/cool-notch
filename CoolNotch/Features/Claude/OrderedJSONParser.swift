import Foundation

nonisolated enum OrderedJSONError: Error, Equatable {
    case unexpectedEnd
    case unexpectedByte(UInt8, offset: Int)
    case invalidNumber(String)
    case invalidEscape(offset: Int)
    case invalidText
    case nestedTooDeep
    case trailingContent(offset: Int)
}

nonisolated extension OrderedJSON {
    /// Strict JSON only (RFC 8259): a file with comments or trailing commas throws, and the caller leaves it alone.
    init(parsing data: Data) throws {
        var parser = OrderedJSONParser(bytes: Array(data))
        self = try parser.parseDocument()
    }
}

/// A small recursive-descent parser. It exists because Foundation's parsers do not report key order.
private nonisolated struct OrderedJSONParser {
    /// Deeper than any real settings file; stops a hostile document from overflowing the stack.
    private static let maximumDepth = 64

    let bytes: [UInt8]
    private var offset = 0

    init(bytes: [UInt8]) {
        self.bytes = bytes
    }

    mutating func parseDocument() throws -> OrderedJSON {
        let value = try parseValue(depth: 0)
        skipWhitespace()
        guard offset == bytes.count else { throw OrderedJSONError.trailingContent(offset: offset) }
        return value
    }

    private mutating func parseValue(depth: Int) throws -> OrderedJSON {
        guard depth <= Self.maximumDepth else { throw OrderedJSONError.nestedTooDeep }
        skipWhitespace()
        guard let byte = peek() else { throw OrderedJSONError.unexpectedEnd }
        switch byte {
        case UInt8(ascii: "{"): return try parseObject(depth: depth)
        case UInt8(ascii: "["): return try parseArray(depth: depth)
        case UInt8(ascii: "\""): return .string(try parseString())
        case UInt8(ascii: "t"): return try parseLiteral("true", as: .bool(true))
        case UInt8(ascii: "f"): return try parseLiteral("false", as: .bool(false))
        case UInt8(ascii: "n"): return try parseLiteral("null", as: .null)
        default: return try parseNumber()
        }
    }

    private mutating func parseObject(depth: Int) throws -> OrderedJSON {
        offset += 1
        var members: [OrderedJSON.Member] = []
        skipWhitespace()
        if peek() == UInt8(ascii: "}") {
            offset += 1
            return .object(members)
        }
        while true {
            skipWhitespace()
            let key = try parseString()
            skipWhitespace()
            try expect(UInt8(ascii: ":"))
            members.append(OrderedJSON.Member(key: key, value: try parseValue(depth: depth + 1)))
            if try !continuesAfterItem(closing: UInt8(ascii: "}")) { return .object(members) }
        }
    }

    private mutating func parseArray(depth: Int) throws -> OrderedJSON {
        offset += 1
        var elements: [OrderedJSON] = []
        skipWhitespace()
        if peek() == UInt8(ascii: "]") {
            offset += 1
            return .array(elements)
        }
        while true {
            elements.append(try parseValue(depth: depth + 1))
            if try !continuesAfterItem(closing: UInt8(ascii: "]")) { return .array(elements) }
        }
    }

    /// Consumes the comma or the closing bracket after an item; true means another item follows.
    private mutating func continuesAfterItem(closing: UInt8) throws -> Bool {
        skipWhitespace()
        guard let byte = peek() else { throw OrderedJSONError.unexpectedEnd }
        offset += 1
        if byte == UInt8(ascii: ",") { return true }
        if byte == closing { return false }
        throw OrderedJSONError.unexpectedByte(byte, offset: offset - 1)
    }

    private mutating func parseString() throws -> String {
        try expect(UInt8(ascii: "\""))
        var content: [UInt8] = []
        while let byte = peek() {
            offset += 1
            switch byte {
            case UInt8(ascii: "\""):
                guard let text = String(bytes: content, encoding: .utf8) else { throw OrderedJSONError.invalidText }
                return text
            case UInt8(ascii: "\\"):
                content.append(contentsOf: try parseEscape())
            case 0..<0x20:
                throw OrderedJSONError.unexpectedByte(byte, offset: offset - 1)
            default:
                content.append(byte)
            }
        }
        throw OrderedJSONError.unexpectedEnd
    }

    private static let simpleEscapes: [UInt8: UInt8] = [
        UInt8(ascii: "\""): 0x22, UInt8(ascii: "\\"): 0x5C, UInt8(ascii: "/"): 0x2F, UInt8(ascii: "b"): 0x08,
        UInt8(ascii: "f"): 0x0C, UInt8(ascii: "n"): 0x0A, UInt8(ascii: "r"): 0x0D, UInt8(ascii: "t"): 0x09
    ]

    private mutating func parseEscape() throws -> [UInt8] {
        guard let byte = peek() else { throw OrderedJSONError.unexpectedEnd }
        offset += 1
        if byte == UInt8(ascii: "u") {
            return Array(String(try parseUnicodeEscape()).utf8)
        }
        guard let unescaped = Self.simpleEscapes[byte] else {
            throw OrderedJSONError.invalidEscape(offset: offset - 1)
        }
        return [unescaped]
    }

    /// `\uXXXX`, including a surrogate pair written as two escapes.
    private mutating func parseUnicodeEscape() throws -> Unicode.Scalar {
        let start = offset
        let first = try parseHexQuad()
        var codePoint = UInt32(first)
        if UTF16.isLeadSurrogate(first) {
            try expect(UInt8(ascii: "\\"))
            try expect(UInt8(ascii: "u"))
            let second = try parseHexQuad()
            guard UTF16.isTrailSurrogate(second) else { throw OrderedJSONError.invalidEscape(offset: start) }
            codePoint = 0x10000 + ((UInt32(first) - 0xD800) << 10) + (UInt32(second) - 0xDC00)
        }
        guard let scalar = Unicode.Scalar(codePoint) else { throw OrderedJSONError.invalidEscape(offset: start) }
        return scalar
    }

    private mutating func parseHexQuad() throws -> UInt16 {
        guard offset + 4 <= bytes.count else { throw OrderedJSONError.unexpectedEnd }
        let digits = String(decoding: bytes[offset..<offset + 4], as: UTF8.self)
        guard let value = UInt16(digits, radix: 16) else { throw OrderedJSONError.invalidEscape(offset: offset) }
        offset += 4
        return value
    }

    private mutating func parseLiteral(_ literal: String, as value: OrderedJSON) throws -> OrderedJSON {
        let expected = Array(literal.utf8)
        guard offset + expected.count <= bytes.count else { throw OrderedJSONError.unexpectedEnd }
        guard Array(bytes[offset..<offset + expected.count]) == expected else {
            throw OrderedJSONError.unexpectedByte(bytes[offset], offset: offset)
        }
        offset += expected.count
        return value
    }

    private mutating func parseNumber() throws -> OrderedJSON {
        let start = offset
        while let byte = peek(), Self.numberBytes.contains(byte) {
            offset += 1
        }
        guard offset > start else { throw OrderedJSONError.unexpectedByte(bytes[start], offset: start) }
        let literal = String(decoding: bytes[start..<offset], as: UTF8.self)
        guard Double(literal) != nil, literal.first != "+", literal.last?.isNumber == true else {
            throw OrderedJSONError.invalidNumber(literal)
        }
        return .number(literal)
    }

    private static let numberBytes = Set("+-0123456789.eE".utf8)

    private mutating func expect(_ byte: UInt8) throws {
        guard let next = peek() else { throw OrderedJSONError.unexpectedEnd }
        guard next == byte else { throw OrderedJSONError.unexpectedByte(next, offset: offset) }
        offset += 1
    }

    private mutating func skipWhitespace() {
        while let byte = peek(), byte == 0x20 || byte == 0x09 || byte == 0x0A || byte == 0x0D {
            offset += 1
        }
    }

    private func peek() -> UInt8? {
        offset < bytes.count ? bytes[offset] : nil
    }
}
