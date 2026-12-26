import Foundation

public enum VBKVError: Error, LocalizedError, Equatable {
    case invalidMagic
    case truncatedHeader
    case crcMismatch(expected: UInt32, actual: UInt32)
    case unexpectedEOF(offset: Int)
    case unsupportedType(UInt8, offset: Int)
    case invalidTitleNUL
    case matchNotFound(UInt64)

    public var errorDescription: String? {
        switch self {
        case .invalidMagic:
            return "File does not start with VBKV magic bytes."
        case .truncatedHeader:
            return "VBKV file is shorter than 8 bytes."
        case let .crcMismatch(expected, actual):
            return String(format: "VBKV CRC-32 mismatch (header 0x%08X != computed 0x%08X).", expected, actual)
        case let .unexpectedEOF(offset):
            return "Unexpected end of VBKV data at offset \(offset)."
        case let .unsupportedType(typeByte, offset):
            return String(format: "Unsupported VBKV value type 0x%02X at offset %d.", typeByte, offset)
        case .invalidTitleNUL:
            return "Replay title cannot contain NUL characters."
        case let .matchNotFound(matchID):
            return "Match \(matchID) not found in replay index."
        }
    }
}

public indirect enum VBKVValue: Equatable, Sendable {
    case section([VBKVEntry])
    case string(String)
    case int32(Int32)
    case float32(Float32)
    case pointer(UInt32)
    case color(UInt8, UInt8, UInt8, UInt8)
    case uint64(UInt64)
    case int64(Int64)

    public var sectionEntries: [VBKVEntry]? {
        if case let .section(entries) = self { return entries }
        return nil
    }

    public var stringValue: String? {
        if case let .string(value) = self { return value }
        return nil
    }

    public var int32Value: Int32? {
        if case let .int32(value) = self { return value }
        return nil
    }

    public var uint64Value: UInt64? {
        switch self {
        case let .uint64(value): return value
        case let .int64(value) where value >= 0: return UInt64(value)
        case let .int32(value) where value >= 0: return UInt64(value)
        default: return nil
        }
    }

    public var intValue: Int? {
        switch self {
        case let .int32(value): return Int(value)
        case let .int64(value): return Int(value)
        case let .uint64(value): return Int(exactly: value)
        default: return nil
        }
    }
}

public struct VBKVEntry: Equatable, Sendable {
    public var key: String
    public var value: VBKVValue

    public init(key: String, value: VBKVValue) {
        self.key = key
        self.value = value
    }
}

public extension Array where Element == VBKVEntry {
    subscript(key: String) -> VBKVValue? {
        first(where: { $0.key == key })?.value
    }
}

public enum VBKVCodec {
    private static let magic: [UInt8] = [0x56, 0x42, 0x4B, 0x56] // "VBKV"
    private static let endOfSection: UInt8 = 0x0B

    public static func crc32(_ data: Data) -> UInt32 {
        var value: UInt32 = 0xFFFF_FFFF
        for byte in data {
            value ^= UInt32(byte)
            for _ in 0..<8 {
                let mask = (value & 1) != 0 ? UInt32(0xEDB8_8320) : 0
                value = (value >> 1) ^ mask
            }
        }
        return value ^ 0xFFFF_FFFF
    }

    public static func decode(_ data: Data) throws -> [VBKVEntry] {
        guard data.count >= 8 else { throw VBKVError.truncatedHeader }
        let bytes = [UInt8](data)
        guard Array(bytes[0..<4]) == magic else { throw VBKVError.invalidMagic }

        let expectedCRC = readUInt32LE(bytes, at: 4)
        let payload = data.subdata(in: 8..<data.count)
        let actualCRC = crc32(payload)
        guard expectedCRC == actualCRC else {
            throw VBKVError.crcMismatch(expected: expectedCRC, actual: actualCRC)
        }

        var offset = 8
        return try parseSection(bytes, offset: &offset)
    }

    public static func encode(_ rootEntries: [VBKVEntry]) -> Data {
        var payload = Data()
        writeSection(rootEntries, to: &payload)

        var output = Data(magic)
        var checksum = crc32(payload).littleEndian
        withUnsafeBytes(of: &checksum) { output.append(contentsOf: $0) }
        output.append(payload)
        return output
    }

    /// Updates, inserts, or removes the `title` field for a match record in a VBKV root tree.
    public static func updatingTitle(
        in rootEntries: [VBKVEntry],
        matchID: UInt64,
        newTitle: String?
    ) throws -> [VBKVEntry] {
        let trimmed = newTitle?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let trimmed, trimmed.contains("\0") {
            throw VBKVError.invalidTitleNUL
        }

        var updatedRoot = rootEntries
        guard let downloadsIdx = updatedRoot.firstIndex(where: { $0.key == "DownloadsInfo" }),
              case var .section(downloads) = updatedRoot[downloadsIdx].value else {
            throw VBKVError.matchNotFound(matchID)
        }

        var found = false
        for idx in downloads.indices {
            guard case var .section(recordEntries) = downloads[idx].value else { continue }
            guard let matchSection = recordEntries["match"]?.sectionEntries,
                  let recordMatchID = matchSection["match_id"]?.uint64Value,
                  recordMatchID == matchID else {
                continue
            }

            found = true
            let existingTitleIdx = recordEntries.firstIndex(where: { $0.key == "title" })
            if let trimmed, !trimmed.isEmpty {
                if let existingTitleIdx {
                    recordEntries[existingTitleIdx].value = .string(trimmed)
                } else {
                    // Insert right after "match" (matching Dota 2's canonical field order).
                    if let matchIdx = recordEntries.firstIndex(where: { $0.key == "match" }) {
                        recordEntries.insert(VBKVEntry(key: "title", value: .string(trimmed)), at: matchIdx + 1)
                    } else {
                        recordEntries.append(VBKVEntry(key: "title", value: .string(trimmed)))
                    }
                }
            } else if let existingTitleIdx {
                recordEntries.remove(at: existingTitleIdx)
            }

            downloads[idx].value = .section(recordEntries)
            break
        }

        guard found else { throw VBKVError.matchNotFound(matchID) }
        updatedRoot[downloadsIdx].value = .section(downloads)
        return updatedRoot
    }

    /// Safely updates a replay title on disk after creating a timestamped backup and re-verifying CRC-32.
    @discardableResult
    public static func writeUpdatedTitle(
        at indexURL: URL,
        matchID: UInt64,
        newTitle: String?
    ) throws -> URL {
        let originalData = try Data(contentsOf: indexURL)
        let rootEntries = try decode(originalData)
        let updatedRoot = try updatingTitle(in: rootEntries, matchID: matchID, newTitle: newTitle)
        let encoded = encode(updatedRoot)

        // Verify the newly encoded payload parses cleanly before touching disk.
        _ = try decode(encoded)

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd'T'HH-mm-ss-SSS'Z'"
        let stamp = formatter.string(from: Date())
        let backupURL = indexURL.deletingLastPathComponent()
            .appendingPathComponent("\(indexURL.lastPathComponent).bak-\(stamp)")

        try FileManager.default.copyItem(at: indexURL, to: backupURL)
        try encoded.write(to: indexURL, options: .atomic)

        // Re-read and verify on-disk integrity.
        let verifyData = try Data(contentsOf: indexURL)
        _ = try decode(verifyData)
        return backupURL
    }

    // MARK: - Private parsing / writing helpers

    private static func parseSection(_ bytes: [UInt8], offset: inout Int) throws -> [VBKVEntry] {
        var entries: [VBKVEntry] = []
        while offset < bytes.count {
            let typeByte = bytes[offset]
            offset += 1
            if typeByte == endOfSection {
                return entries
            }
            let key = try readCString(bytes, offset: &offset)
            let value: VBKVValue
            switch typeByte {
            case 0x00:
                value = .section(try parseSection(bytes, offset: &offset))
            case 0x01:
                value = .string(try readCString(bytes, offset: &offset))
            case 0x02:
                guard offset + 4 <= bytes.count else { throw VBKVError.unexpectedEOF(offset: offset) }
                value = .int32(Int32(bitPattern: readUInt32LE(bytes, at: offset)))
                offset += 4
            case 0x03:
                guard offset + 4 <= bytes.count else { throw VBKVError.unexpectedEOF(offset: offset) }
                value = .float32(Float32(bitPattern: readUInt32LE(bytes, at: offset)))
                offset += 4
            case 0x04:
                guard offset + 4 <= bytes.count else { throw VBKVError.unexpectedEOF(offset: offset) }
                value = .pointer(readUInt32LE(bytes, at: offset))
                offset += 4
            case 0x06:
                guard offset + 4 <= bytes.count else { throw VBKVError.unexpectedEOF(offset: offset) }
                value = .color(bytes[offset], bytes[offset + 1], bytes[offset + 2], bytes[offset + 3])
                offset += 4
            case 0x07:
                guard offset + 8 <= bytes.count else { throw VBKVError.unexpectedEOF(offset: offset) }
                value = .uint64(readUInt64LE(bytes, at: offset))
                offset += 8
            case 0x0A:
                guard offset + 8 <= bytes.count else { throw VBKVError.unexpectedEOF(offset: offset) }
                value = .int64(Int64(bitPattern: readUInt64LE(bytes, at: offset)))
                offset += 8
            default:
                throw VBKVError.unsupportedType(typeByte, offset: offset - 1)
            }
            entries.append(VBKVEntry(key: key, value: value))
        }
        return entries
    }

    private static func writeSection(_ entries: [VBKVEntry], to data: inout Data) {
        for entry in entries {
            switch entry.value {
            case let .section(children):
                data.append(0x00)
                writeCString(entry.key, to: &data)
                writeSection(children, to: &data)
            case let .string(str):
                data.append(0x01)
                writeCString(entry.key, to: &data)
                writeCString(str, to: &data)
            case let .int32(val):
                data.append(0x02)
                writeCString(entry.key, to: &data)
                var le = val.littleEndian
                withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
            case let .float32(val):
                data.append(0x03)
                writeCString(entry.key, to: &data)
                var le = val.bitPattern.littleEndian
                withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
            case let .pointer(val):
                data.append(0x04)
                writeCString(entry.key, to: &data)
                var le = val.littleEndian
                withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
            case let .color(r, g, b, a):
                data.append(0x06)
                writeCString(entry.key, to: &data)
                data.append(contentsOf: [r, g, b, a])
            case let .uint64(val):
                data.append(0x07)
                writeCString(entry.key, to: &data)
                var le = val.littleEndian
                withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
            case let .int64(val):
                data.append(0x0A)
                writeCString(entry.key, to: &data)
                var le = val.littleEndian
                withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
            }
        }
        data.append(endOfSection)
    }

    private static func readCString(_ bytes: [UInt8], offset: inout Int) throws -> String {
        var end = offset
        while end < bytes.count, bytes[end] != 0 {
            end += 1
        }
        guard end < bytes.count else { throw VBKVError.unexpectedEOF(offset: offset) }
        let slice = bytes[offset..<end]
        offset = end + 1
        return String(decoding: slice, as: UTF8.self)
    }

    private static func writeCString(_ string: String, to data: inout Data) {
        data.append(contentsOf: string.utf8)
        data.append(0x00)
    }

    private static func readUInt32LE(_ bytes: [UInt8], at offset: Int) -> UInt32 {
        UInt32(bytes[offset])
            | (UInt32(bytes[offset + 1]) << 8)
            | (UInt32(bytes[offset + 2]) << 16)
            | (UInt32(bytes[offset + 3]) << 24)
    }

    private static func readUInt64LE(_ bytes: [UInt8], at offset: Int) -> UInt64 {
        let low = UInt64(readUInt32LE(bytes, at: offset))
        let high = UInt64(readUInt32LE(bytes, at: offset + 4))
        return low | (high << 32)
    }
}
