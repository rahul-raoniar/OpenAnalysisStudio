/// Unpacks raw DEFLATE data (RFC 1951), which is what ZIP stores. For platforms without Apple's Compression framework.
struct Inflate {
    /// Codes of up to 15 bits. The next `width` bits of the input give the place of an entry: the symbol times 16, plus the length
    /// of its code. Zero marks bits that are no code.
    private struct Codes {
        private(set) var table: [UInt16] = [0]
        private(set) var width = 0

        init(lengths: some Collection<UInt8>, mayBeIncomplete: Bool) throws {
            var counts = [Int](repeating: 0, count: 16)
            for length in lengths { counts[Int(length)] += 1 }
            counts[0] = 0
            guard let longest = counts.lastIndex(where: { $0 > 0 }) else {
                // A block of literals alone needs no distances.
                guard mayBeIncomplete else { throw Inflate.invalid }
                return
            }
            var next = [Int](repeating: 0, count: 16), code = 0, free = 1
            for length in 1...15 {
                code = (code + counts[length - 1]) << 1
                next[length] = code
                free = free << 1 - counts[length]
                guard free >= 0 else { throw Inflate.invalid }
            }
            // Only a single code of one bit may leave others unused.
            guard free == 0 || (mayBeIncomplete && longest == 1) else { throw Inflate.invalid }

            width = longest
            table = [UInt16](repeating: 0, count: 1 << longest)
            for (symbol, length) in lengths.enumerated() where length > 0 {
                let bits = Int(length)
                // Codes start with their highest bit, and the input with its lowest.
                var place = 0
                for i in 0..<bits where next[bits] >> i & 1 == 1 { place |= 1 << (bits - 1 - i) }
                next[bits] += 1
                while place < table.count {
                    table[place] = UInt16(symbol) << 4 | UInt16(length)
                    place += 1 << bits
                }
            }
        }
    }

    private static let invalid = ExcelError.damaged("some of its compressed data cannot be read")
    private static let lengthBase = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258]
    private static let lengthExtra = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0]
    private static let distanceBase = [
        1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289,
        16385, 24577,
    ]
    private static let distanceExtra = [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13]
    /// The order in which a block lists the lengths of the codes for its code lengths.
    private static let lengthOrder = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15]

    private let source: UnsafeBufferPointer<UInt8>
    private let target: UnsafeMutableBufferPointer<UInt8>
    private var position = 0
    private var written = 0
    private var bits: UInt64 = 0
    private var bitCount = 0

    /// The unpacked bytes. Throws if the data are damaged or do not unpack to exactly `size` bytes.
    static func unpack(_ packed: ArraySlice<UInt8>, size: Int) throws -> [UInt8] {
        // No DEFLATE data unpack to more than 1,032 times their size, so a false size cannot claim much memory.
        guard size >= 0, size <= packed.count * 1032 else { throw invalid }
        return try packed.withUnsafeBufferPointer { source in
            try [UInt8](unsafeUninitializedCapacity: size) { target, count in
                // The buffer can be larger than asked for.
                var inflate = Inflate(source: source, target: UnsafeMutableBufferPointer(rebasing: target[..<size]))
                try inflate.run()
                guard inflate.written == size else { throw invalid }
                count = size
            }
        }
    }

    private init(source: UnsafeBufferPointer<UInt8>, target: UnsafeMutableBufferPointer<UInt8>) {
        self.source = source
        self.target = target
    }

    private mutating func run() throws {
        var isLast = false
        while !isLast {
            isLast = try take(1) == 1
            switch try take(2) {
            case 0: try copyStored()
            case 1:
                let lengths = (0..<288).map { (i: Int) -> UInt8 in i < 144 ? 8 : i < 256 ? 9 : i < 280 ? 7 : 8 }
                try copyCoded(
                    Codes(lengths: lengths, mayBeIncomplete: false),
                    Codes(lengths: [UInt8](repeating: 5, count: 32), mayBeIncomplete: false))
            case 2:
                let (symbols, distances) = try readCodes()
                try copyCoded(symbols, distances)
            default: throw Self.invalid
            }
        }
    }

    // MARK: Bits

    private mutating func fill() {
        while bitCount <= 56, position < source.count {
            bits |= UInt64(source[position]) << UInt64(bitCount)
            position += 1
            bitCount += 8
        }
    }

    private mutating func take(_ count: Int) throws -> Int {
        if bitCount < count { fill() }
        guard bitCount >= count else { throw Self.invalid }
        let value = Int(bits & (1 << UInt64(count) - 1))
        bits >>= UInt64(count)
        bitCount -= count
        return value
    }

    private mutating func symbol(_ codes: borrowing Codes) throws -> Int {
        if bitCount < codes.width { fill() }
        let entry = codes.table[Int(bits & (1 << UInt64(codes.width) - 1))], length = Int(entry & 15)
        guard length > 0, length <= bitCount else { throw Self.invalid }
        bits >>= UInt64(length)
        bitCount -= length
        return Int(entry >> 4)
    }

    // MARK: Blocks

    private mutating func copyStored() throws {
        _ = try take(bitCount % 8)
        let count = try take(16), check = try take(16)
        guard count == ~check & 0xFFFF else { throw Self.invalid }
        // Give back the whole bytes that were read ahead.
        position -= bitCount / 8
        bits = 0
        bitCount = 0
        guard count <= source.count - position, count <= target.count - written else { throw Self.invalid }
        for i in 0..<count { target[written + i] = source[position + i] }
        position += count
        written += count
    }

    private mutating func readCodes() throws -> (symbols: Codes, distances: Codes) {
        let symbolCount = try take(5) + 257, distanceCount = try take(5) + 1, lengthCount = try take(4) + 4
        guard symbolCount <= 286, distanceCount <= 30 else { throw Self.invalid }
        var short = [UInt8](repeating: 0, count: 19)
        for i in 0..<lengthCount { short[Self.lengthOrder[i]] = UInt8(try take(3)) }
        let codes = try Codes(lengths: short, mayBeIncomplete: false)

        var lengths: [UInt8] = []
        while lengths.count < symbolCount + distanceCount {
            let next = try symbol(codes)
            switch next {
            case 0..<16: lengths.append(UInt8(next))
            case 16:
                guard let last = lengths.last else { throw Self.invalid }
                lengths.append(contentsOf: repeatElement(last, count: try take(2) + 3))
            case 17: lengths.append(contentsOf: repeatElement(0, count: try take(3) + 3))
            default: lengths.append(contentsOf: repeatElement(0, count: try take(7) + 11))
            }
        }
        // Without a code for its end, a block could not stop.
        guard lengths.count == symbolCount + distanceCount, lengths[256] > 0 else { throw Self.invalid }
        return (
            try Codes(lengths: lengths[..<symbolCount], mayBeIncomplete: true),
            try Codes(lengths: lengths[symbolCount...], mayBeIncomplete: true))
    }

    private mutating func copyCoded(_ symbols: Codes, _ distances: Codes) throws {
        while true {
            let next = try symbol(symbols)
            if next < 256 {
                guard written < target.count else { throw Self.invalid }
                target[written] = UInt8(next)
                written += 1
            } else if next == 256 {
                return
            } else {
                guard next - 257 < Self.lengthBase.count else { throw Self.invalid }
                let length = Self.lengthBase[next - 257] + (try take(Self.lengthExtra[next - 257]))
                let place = try symbol(distances)
                guard place < Self.distanceBase.count else { throw Self.invalid }
                let distance = Self.distanceBase[place] + (try take(Self.distanceExtra[place]))
                guard distance <= written, length <= target.count - written else { throw Self.invalid }
                // One byte at a time, because a copy may include bytes that it has just written.
                for i in written..<(written + length) { target[i] = target[i - distance] }
                written += length
            }
        }
    }
}
