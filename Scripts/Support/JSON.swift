import Foundation

/// A JSON value that keeps what the extractors wrote: the order of an object's members, and
/// whether a number was whole or decimal. Generated Swift depends on both, and Foundation's
/// JSON types keep neither.
package enum JSON: Equatable, Sendable {
    case null
    case bool(Bool)
    case int(Int)
    case decimal(Double)
    case string(String)
    case array([JSON])
    case object(Object)

    package struct Object: Equatable, Sendable, ExpressibleByDictionaryLiteral {
        /// In the order they were written.
        package private(set) var names: [String] = []
        private var values: [String: JSON] = [:]

        package init() {}

        package init(dictionaryLiteral members: (String, JSON)...) {
            for (name, value) in members {
                let isNew = append(name, value)
                precondition(isNew, "Repeated member \(name)")
            }
        }

        /// False when the name is already there; the object is then unchanged.
        package mutating func append(_ name: String, _ value: JSON) -> Bool {
            guard values[name] == nil else { return false }
            names.append(name)
            values[name] = value
            return true
        }

        package subscript(name: String) -> JSON? { values[name] }

        package var isEmpty: Bool { names.isEmpty }

        /// Members in name order.
        package var sorted: [(name: String, value: JSON)] {
            names.sorted(by: inCodeOrder).map { ($0, values[$0]!) }
        }

        /// Members whose names are numbers, in number order.
        package var byNumber: [(number: Int, value: JSON)] {
            get throws {
                try names.map { name -> (number: Int, value: JSON) in
                    guard let number = Int(name) else { throw ToolError("Expected a number, found \(name)") }
                    return (number, values[name]!)
                }.sorted { $0.number < $1.number }
            }
        }

        /// The order of members carries no meaning of its own.
        package static func == (first: Object, second: Object) -> Bool {
            first.values == second.values
        }
    }
}

/// Code point order, whatever the Mac's language settings.
package func inCodeOrder(_ first: String, _ second: String) -> Bool {
    first.unicodeScalars.lexicographicallyPrecedes(second.unicodeScalars)
}

// MARK: - Reading

extension JSON {
    package subscript(name: String) -> JSON {
        get throws {
            guard let value = try object[name] else { throw ToolError("Missing \(name) in \(excerpt)") }
            return value
        }
    }

    /// Nil when the member is absent or null.
    package func optional(_ name: String) throws -> JSON? {
        let value = try object[name]
        return value == .null ? nil : value
    }

    package var object: Object {
        get throws {
            guard case .object(let value) = self else { throw unexpected("an object") }
            return value
        }
    }

    package var array: [JSON] {
        get throws {
            guard case .array(let value) = self else { throw unexpected("an array") }
            return value
        }
    }

    package var string: String {
        get throws {
            guard case .string(let value) = self else { throw unexpected("text") }
            return value
        }
    }

    package var bool: Bool {
        get throws {
            guard case .bool(let value) = self else { throw unexpected("true or false") }
            return value
        }
    }

    /// A number written without a decimal part.
    package var int: Int {
        get throws {
            guard case .int(let value) = self else { throw unexpected("a whole number") }
            return value
        }
    }

    /// Any number.
    package var number: Double {
        get throws {
            switch self {
            case .int(let value): return Double(value)
            case .decimal(let value) where value.isFinite: return value
            default: throw unexpected("a number")
            }
        }
    }

    private func unexpected(_ expected: String) -> ToolError {
        ToolError("Expected \(expected), found \(excerpt)")
    }

    private var excerpt: String {
        switch self {
        case .object(let object): "an object with \(object.names.prefix(8).joined(separator: ", "))"
        case .array(let elements): "an array of \(elements.count)"
        default: String(text().prefix(80))
        }
    }
}

// MARK: - Writing

extension JSON {
    /// Object members are always sorted, so equal values have equal text. Hashes of this text are
    /// recorded in `source.json` and in the library's cache identities: changing the format
    /// changes them. `asciiOnly` writes every other character as a `\u` escape.
    package func text(indented: Bool = false, asciiOnly: Bool = true) -> String {
        var text = ""
        write(to: &text, line: indented ? "\n" : nil, asciiOnly: asciiOnly)
        return text
    }

    /// `line` is the line break and indentation of the enclosing value, or nil for one line.
    private func write(to text: inout String, line: String?, asciiOnly: Bool) {
        switch self {
        case .null: text += "null"
        case .bool(let value): text += value ? "true" : "false"
        case .int(let value): text += value.description
        case .decimal(let value): text += value.description
        case .string(let value): Self.write(value, to: &text, asciiOnly: asciiOnly)
        case .array(let elements):
            Self.write(elements, between: ("[", "]"), to: &text, line: line) { element, text, line in
                element.write(to: &text, line: line, asciiOnly: asciiOnly)
            }
        case .object(let object):
            Self.write(object.sorted, between: ("{", "}"), to: &text, line: line) { member, text, line in
                Self.write(member.name, to: &text, asciiOnly: asciiOnly)
                text += line == nil ? ":" : ": "
                member.value.write(to: &text, line: line, asciiOnly: asciiOnly)
            }
        }
    }

    private static func write<Item>(_ items: [Item], between ends: (String, String), to text: inout String,
                                    line: String?, item write: (Item, inout String, String?) -> Void) {
        let inner = line.map { $0 + "  " }
        text += ends.0
        for (index, item) in items.enumerated() {
            if index > 0 { text += "," }
            if let inner { text += inner }
            write(item, &text, inner)
        }
        if let line, !items.isEmpty { text += line }
        text += ends.1
    }

    private static func write(_ string: String, to text: inout String, asciiOnly: Bool) {
        text += "\""
        for scalar in string.unicodeScalars {
            switch scalar {
            case "\"": text += "\\\""
            case "\\": text += "\\\\"
            case "\n": text += "\\n"
            case "\r": text += "\\r"
            case "\t": text += "\\t"
            case "\u{8}": text += "\\b"
            case "\u{c}": text += "\\f"
            case _ where scalar.value < 0x20 || (asciiOnly && scalar.value > 0x7e):
                for unit in String(scalar).utf16 {
                    let digits = String(unit, radix: 16)
                    text += "\\u" + String(repeating: "0", count: 4 - digits.count) + digits
                }
            default: text.unicodeScalars.append(scalar)
            }
        }
        text += "\""
    }
}

// MARK: - Parsing

extension JSON {
    package init(contentsOf file: URL) throws {
        try self.init(parsing: Data(contentsOf: file))
    }

    package init(parsing data: Data) throws {
        var parser = Parser(bytes: [UInt8](data))
        self = try parser.document()
    }
}

private struct Parser {
    let bytes: [UInt8]
    var index = 0

    mutating func document() throws -> JSON {
        let result = try value()
        skipSpace()
        guard index == bytes.count else { throw failure("text after the end") }
        return result
    }

    mutating func value() throws -> JSON {
        skipSpace()
        switch try peek() {
        case UInt8(ascii: "{"):
            var object = JSON.Object()
            try items(until: UInt8(ascii: "}")) { parser in
                let name = try parser.string()
                parser.skipSpace()
                try parser.expect(":")
                guard try object.append(name, parser.value()) else {
                    throw parser.failure("a second member named \(name)")
                }
            }
            return .object(object)
        case UInt8(ascii: "["):
            var elements = [JSON]()
            try items(until: UInt8(ascii: "]")) { parser in elements.append(try parser.value()) }
            return .array(elements)
        case UInt8(ascii: "\""): return .string(try string())
        case UInt8(ascii: "t"): try expect("true"); return .bool(true)
        case UInt8(ascii: "f"): try expect("false"); return .bool(false)
        case UInt8(ascii: "n"): try expect("null"); return .null
        default: return try number()
        }
    }

    private mutating func items(until end: UInt8, _ item: (inout Parser) throws -> Void) throws {
        index += 1
        skipSpace()
        if try peek() == end { index += 1; return }
        while true {
            try item(&self)
            skipSpace()
            let next = try peek()
            if next == end { index += 1; return }
            try expect(",")
            skipSpace()
        }
    }

    /// Swift's own conversions also take +1, 01 and 1e999, which JSON doesn't have or a game value can't be.
    private mutating func number() throws -> JSON {
        let start = index
        if isNext("-") { index += 1 }
        let startsWithZero = isNext("0"), whole = index
        try digits()
        guard !startsWithZero || index == whole + 1 else { throw failure("a number that starts with 0") }
        var isWhole = true
        if isNext(".") {
            index += 1
            try digits()
            isWhole = false
        }
        if isNext("eE") {
            index += 1
            if isNext("+-") { index += 1 }
            try digits()
            isWhole = false
        }
        let text = String(decoding: bytes[start..<index], as: UTF8.self)
        if isWhole, let value = Int(text) { return .int(value) }
        if !isWhole, let value = Double(text), value.isFinite { return .decimal(value) }
        throw failure("a number that is too large")
    }

    private mutating func digits() throws {
        guard isNext("0123456789") else { throw failure("something that isn't a value") }
        while isNext("0123456789") { index += 1 }
    }

    private func isNext(_ characters: String) -> Bool {
        index < bytes.count && characters.utf8.contains(bytes[index])
    }

    private mutating func string() throws -> String {
        try expect("\"")
        var text = [UInt8]()
        while true {
            let byte = try peek()
            index += 1
            switch byte {
            case UInt8(ascii: "\""):
                guard let string = String(validating: text, as: UTF8.self) else { throw failure("broken UTF-8") }
                return string
            case UInt8(ascii: "\\"): text += try escapedCharacter()
            case ..<0x20: throw failure("a control character inside text")
            default: text.append(byte)
            }
        }
    }

    private mutating func escapedCharacter() throws -> [UInt8] {
        let byte = try peek()
        index += 1
        switch byte {
        case UInt8(ascii: "\""), UInt8(ascii: "\\"), UInt8(ascii: "/"): return [byte]
        case UInt8(ascii: "b"): return [0x08]
        case UInt8(ascii: "f"): return [0x0c]
        case UInt8(ascii: "n"): return [0x0a]
        case UInt8(ascii: "r"): return [0x0d]
        case UInt8(ascii: "t"): return [0x09]
        case UInt8(ascii: "u"):
            var units = [try codeUnit()]
            if UTF16.isLeadSurrogate(units[0]) {
                try expect("\\u")
                units.append(try codeUnit())
            }
            guard let character = String(validating: units, as: UTF16.self) else { throw failure("half a character") }
            return Array(character.utf8)
        default: throw failure("an unknown escape")
        }
    }

    private mutating func codeUnit() throws -> UInt16 {
        let digits = bytes[index...].prefix(4)
        guard digits.count == 4, digits.allSatisfy({ "0123456789abcdefABCDEF".utf8.contains($0) }),
              let unit = UInt16(String(decoding: digits, as: UTF8.self), radix: 16) else {
            throw failure("an incomplete escape")
        }
        index += 4
        return unit
    }

    private mutating func skipSpace() {
        while index < bytes.count, " \n\r\t".utf8.contains(bytes[index]) { index += 1 }
    }

    private mutating func expect(_ text: String) throws {
        guard bytes[index...].starts(with: text.utf8) else { throw failure("something other than \(text)") }
        index += text.utf8.count
    }

    private func peek() throws -> UInt8 {
        guard index < bytes.count else { throw failure("the end") }
        return bytes[index]
    }

    private func failure(_ found: String) -> ToolError {
        ToolError("Invalid JSON: found \(found) at byte \(index)")
    }
}
