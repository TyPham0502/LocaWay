/// BLAKE2s (RFC 7693). WireGuard cần hàm băm này mà CryptoKit không có.
enum Blake2s {
    private static let iv: [UInt32] = [
        0x6A09E667, 0xBB67AE85, 0x3C6EF372, 0xA54FF53A, 0x510E527F, 0x9B05688C, 0x1F83D9AB, 0x5BE0CD19,
    ]
    private static let order: [[Int]] = [
        [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15],
        [14, 10, 4, 8, 9, 15, 13, 6, 1, 12, 0, 2, 11, 7, 5, 3],
        [11, 8, 12, 0, 5, 2, 15, 13, 10, 14, 3, 6, 7, 1, 9, 4],
        [7, 9, 3, 1, 13, 12, 11, 14, 2, 6, 5, 10, 4, 0, 15, 8],
        [9, 0, 5, 7, 2, 4, 10, 15, 14, 1, 11, 12, 6, 8, 3, 13],
        [2, 12, 6, 10, 0, 11, 8, 3, 4, 13, 7, 5, 15, 14, 1, 9],
        [12, 5, 1, 15, 14, 13, 4, 10, 0, 7, 6, 3, 9, 2, 8, 11],
        [13, 11, 7, 14, 12, 1, 3, 9, 5, 0, 15, 4, 8, 6, 2, 10],
        [6, 15, 14, 9, 11, 3, 0, 8, 12, 2, 13, 7, 1, 4, 10, 5],
        [10, 2, 8, 4, 7, 6, 1, 5, 15, 11, 9, 14, 3, 12, 13, 0],
    ]

    static func hash(_ message: [UInt8], key: [UInt8] = [], length: Int = 32) -> [UInt8] {
        var state = iv
        state[0] ^= 0x01010000 ^ UInt32(key.count) << 8 ^ UInt32(length)
        // Có khóa thì khóa chiếm trọn khối đầu.
        let input = key.isEmpty ? message : key + [UInt8](repeating: 0, count: 64 - key.count) + message
        var offset = 0
        while input.count - offset > 64 {
            compress(&state, input[offset..<offset + 64], count: UInt64(offset + 64), isLast: false)
            offset += 64
        }
        let rest = Array(input[offset...])
        compress(&state, (rest + [UInt8](repeating: 0, count: 64 - rest.count))[...], count: UInt64(input.count), isLast: true)
        return Array(state.flatMap { word in (0..<4).map { UInt8(truncatingIfNeeded: word >> (8 * UInt32($0))) } }.prefix(length))
    }

    static func hmac(key: [UInt8], _ message: [UInt8]) -> [UInt8] {
        let block = key + [UInt8](repeating: 0, count: 64 - key.count)
        return hash(block.map { $0 ^ 0x5C } + hash(block.map { $0 ^ 0x36 } + message))
    }

    /// HKDF theo cách WireGuard dùng: mỗi khóa sinh từ khóa trước.
    static func keys(_ count: Int, chain: [UInt8], input: [UInt8]) -> [[UInt8]] {
        let secret = hmac(key: chain, input)
        var output: [[UInt8]] = []
        for index in 1...count { output.append(hmac(key: secret, (output.last ?? []) + [UInt8(index)])) }
        return output
    }

    private static func compress(_ state: inout [UInt32], _ block: ArraySlice<UInt8>, count: UInt64, isLast: Bool) {
        let words = (0..<16).map { index -> UInt32 in
            let start = block.startIndex + index * 4
            return UInt32(block[start]) | UInt32(block[start + 1]) << 8 | UInt32(block[start + 2]) << 16 | UInt32(block[start + 3]) << 24
        }
        var v = state + iv
        v[12] ^= UInt32(truncatingIfNeeded: count)
        v[13] ^= UInt32(truncatingIfNeeded: count >> 32)
        if isLast { v[14] = ~v[14] }

        func rotate(_ value: UInt32, _ bits: UInt32) -> UInt32 { value >> bits | value << (32 - bits) }
        func mix(_ a: Int, _ b: Int, _ c: Int, _ d: Int, _ x: UInt32, _ y: UInt32) {
            v[a] = v[a] &+ v[b] &+ x
            v[d] = rotate(v[d] ^ v[a], 16)
            v[c] = v[c] &+ v[d]
            v[b] = rotate(v[b] ^ v[c], 12)
            v[a] = v[a] &+ v[b] &+ y
            v[d] = rotate(v[d] ^ v[a], 8)
            v[c] = v[c] &+ v[d]
            v[b] = rotate(v[b] ^ v[c], 7)
        }
        for s in order {
            mix(0, 4, 8, 12, words[s[0]], words[s[1]])
            mix(1, 5, 9, 13, words[s[2]], words[s[3]])
            mix(2, 6, 10, 14, words[s[4]], words[s[5]])
            mix(3, 7, 11, 15, words[s[6]], words[s[7]])
            mix(0, 5, 10, 15, words[s[8]], words[s[9]])
            mix(1, 6, 11, 12, words[s[10]], words[s[11]])
            mix(2, 7, 8, 13, words[s[12]], words[s[13]])
            mix(3, 4, 9, 14, words[s[14]], words[s[15]])
        }
        for index in 0..<8 { state[index] ^= v[index] ^ v[index + 8] }
    }
}
