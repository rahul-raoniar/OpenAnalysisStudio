import Foundation
#if canImport(Compression)
import Compression
#endif

/// Reads entries from a ZIP file held in memory: just enough for .xlsx.
struct ZipArchive {
    private struct Entry {
        let method: UInt16
        let crc: UInt32
        let compressedSize: Int
        let size: Int
        let headerOffset: Int
    }

    private let bytes: [UInt8]
    private var entries: [String: Entry] = [:]
    /// Refuse anything that would unpack to more than this (a "zip bomb").
    private static let maximumEntrySize = 1 << 30

    init(_ data: Data) throws {
        bytes = [UInt8](data)
        guard bytes.count >= 22 else { throw ExcelError.notAnExcelFile }

        // The end-of-directory record is within the last 64 KB.
        var end = bytes.count - 22
        let limit = max(0, end - 65_535)
        while end >= limit, u32(end) != 0x0605_4B50 { end -= 1 }
        guard end >= limit else { throw ExcelError.notAnExcelFile }

        var offset = Int(u32(end + 16))
        for _ in 0..<Int(u16(end + 10)) {
            guard offset + 46 <= bytes.count, u32(offset) == 0x0201_4B50 else {
                throw ExcelError.damaged("its table of contents is unreadable")
            }
            let nameLength = Int(u16(offset + 28))
            let next = offset + 46 + nameLength + Int(u16(offset + 30)) + Int(u16(offset + 32))
            guard next <= bytes.count else { throw ExcelError.damaged("its table of contents is cut short") }
            let name = String(decoding: bytes[(offset + 46)..<(offset + 46 + nameLength)], as: UTF8.self)
            entries[name.lowercased()] = Entry(
                method: u16(offset + 10), crc: u32(offset + 16),
                compressedSize: Int(u32(offset + 20)), size: Int(u32(offset + 24)),
                headerOffset: Int(u32(offset + 42)))
            offset = next
        }
    }

    func contains(_ name: String) -> Bool { entries[name.lowercased()] != nil }

    func read(_ name: String) throws -> Data {
        guard let entry = entries[name.lowercased()] else {
            throw ExcelError.damaged("\(name) is missing")
        }
        let header = entry.headerOffset
        guard header + 30 <= bytes.count, u32(header) == 0x0403_4B50 else {
            throw ExcelError.damaged("\(name) is unreadable")
        }
        let start = header + 30 + Int(u16(header + 26)) + Int(u16(header + 28))
        guard start + entry.compressedSize <= bytes.count, entry.size <= Self.maximumEntrySize else {
            throw ExcelError.damaged("\(name) has an invalid size")
        }
        let packed = bytes[start..<(start + entry.compressedSize)]
        let result: [UInt8]
        switch entry.method {
        case 0: result = Array(packed)
        case 8: result = try Self.inflate(packed, size: entry.size)
        default: throw ExcelError.damaged("\(name) uses an unsupported compression method")
        }
        guard result.count == entry.size, Self.crc32(result) == entry.crc else {
            throw ExcelError.damaged("\(name) fails its integrity check")
        }
        return Data(result)
    }

    private func u16(_ i: Int) -> UInt16 { UInt16(bytes[i]) | UInt16(bytes[i + 1]) << 8 }
    private func u32(_ i: Int) -> UInt32 { UInt32(u16(i)) | UInt32(u16(i + 2)) << 16 }

    private static func inflate(_ packed: ArraySlice<UInt8>, size: Int) throws -> [UInt8] {
        guard size > 0 else { return [] }
        #if canImport(Compression)
        // COMPRESSION_ZLIB is raw DEFLATE, which is what ZIP stores.
        return packed.withUnsafeBufferPointer { source in
            [UInt8](unsafeUninitializedCapacity: size) { target, count in
                count = compression_decode_buffer(
                    target.baseAddress!, size, source.baseAddress!, source.count, nil, COMPRESSION_ZLIB)
            }
        }
        #else
        return try Inflate.unpack(packed, size: size)
        #endif
    }

    private static let crcTable: [UInt32] = (0..<256).map { n in
        (0..<8).reduce(UInt32(n)) { c, _ in c & 1 == 1 ? 0xEDB8_8320 ^ (c >> 1) : c >> 1 }
    }

    private static func crc32(_ data: [UInt8]) -> UInt32 {
        let table = crcTable
        return ~data.reduce(~UInt32(0)) { table[Int(($0 ^ UInt32($1)) & 0xFF)] ^ ($0 >> 8) }
    }
}
