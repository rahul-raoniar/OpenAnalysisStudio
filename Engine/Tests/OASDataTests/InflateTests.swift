import Foundation
import Testing
@testable import OASData

/// The DEFLATE reader for platforms without Apple's Compression framework. The packed data come from zlib, in Python.
@Suite struct InflateTests {
    static let numbers = Array((0..<300).map { "\($0 * $0 % 97)," }.joined().utf8)
    /// A block with codes of its own.
    static let ownCodes = "7ZDbjcUgDAUbmo/YBgP9N7YDJez3lSKUhPP+CAaHaHJSzTj0YAdFDsZiJUkFnRwRxfqIZBZHtFwFfB/Mj01PcrE3c5DJVk2pSQS7aRmbSkIkp9iTdVie9Z736U+v+oKESpAmOZ6QcooqrYE2mmm5r7kRbpB4ofoGNKZhjWzwfiXy1rGU1eqWtKqF65V3guMWwffb5LfJ/zf5Aw=="

    func unpack(_ text: String, size: Int) throws -> [UInt8] {
        try Inflate.unpack([UInt8](try #require(Data(base64Encoded: text)))[...], size: size)
    }

    @Test func everyKindOfBlock() throws {
        #expect(try unpack("AQ8A8P9zdG9yZWQgYXMgaXQgaXM=", size: 15) == Array("stored as it is".utf8))
        #expect(try unpack("S8usSE1RSM5PSS3WUUhDcAA=", size: 24) == Array("fixed codes, fixed codes".utf8))
        #expect(try unpack(Self.ownCodes, size: Self.numbers.count) == Self.numbers)
        #expect(try unpack("AwA=", size: 0) == [])
    }

    @Test func severalBlocks() throws {
        #expect(try unpack("ys9L1VEAAAAA//8qKc/XUQAAAAD//yrJKEpNBQAAAP//AwA=", size: 15) == Array("one, two, three".utf8))
    }

    /// Copies that include bytes they have just written.
    @Test func longRepeats() throws {
        let text = "7cIxDQAAAAKgrNo/hDU8GKQBAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAATg0="
        #expect(try unpack(text, size: 100_000) == (0..<100_000).map { $0 % 2 == 0 ? 97 : 98 })
    }

    @Test func damagedData() throws {
        let packed = [UInt8](try #require(Data(base64Encoded: Self.ownCodes))), size = Self.numbers.count
        for count in 0..<packed.count {
            #expect(throws: ExcelError.self) { try Inflate.unpack(packed[..<count], size: size) }
        }
        #expect(throws: ExcelError.self) { try Inflate.unpack(packed[...], size: size - 1) }
        #expect(throws: ExcelError.self) { try Inflate.unpack(packed[...], size: size + 1) }
        #expect(throws: ExcelError.self) { try Inflate.unpack(packed[...], size: 1 << 30) }
        // A kind of block that does not exist, a stored block whose length fails its check, and a copy from before the start.
        for bytes: [UInt8] in [[0x07], [0x01, 0x01, 0x00, 0x00, 0x00, 0x61], [0x03, 0x02, 0x00]] {
            #expect(throws: ExcelError.self) { try Inflate.unpack(bytes[...], size: 3) }
        }
        // Any changed byte gives an error or other bytes, never a crash.
        for i in packed.indices {
            for flip: UInt8 in [1, 16, 255] {
                var changed = packed
                changed[i] ^= flip
                _ = try? Inflate.unpack(changed[...], size: size)
            }
        }
    }
}
