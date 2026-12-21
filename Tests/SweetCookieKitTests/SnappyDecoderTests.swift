import Foundation
import Testing
@testable import SweetCookieKit

#if os(macOS)

struct SnappyDecoderTests {
    @Test(arguments: [
        [0x80, 0x80, 0x80, 0x80, 0x10],
        [0x81, 0x80, 0x80, 0x80, 0x10, 0, 65],
    ] as [[UInt8]])
    func rejectsOverflowingDeclaredLength(_ bytes: [UInt8]) {
        #expect(SnappyDecoder.decompress(Data(bytes)) == nil)
    }

    @Test(arguments: [
        (Data([5, 16]), "hello"),
        (Data([70, 240, 69]), String(repeating: "a", count: 70)),
        (Data([0x81, 0x02, 244, 0, 1]), String(repeating: "b", count: 257)),
    ])
    func decompressesLiteralBlock(header: Data, payload: String) {
        let bytes = Data(payload.utf8)
        #expect(SnappyDecoder.decompress(header + bytes) == bytes)
    }

    private static let copies: [(Data, String)] = [
        (Data([9, 8]) + Data("abc".utf8) + Data([9, 3]), "abcabcabc"),
        (Data([8, 12]) + Data("abcd".utf8) + Data([14, 4, 0]), "abcdabcd"),
        (Data([10, 16]) + Data("hello".utf8) + Data([19, 5, 0, 0, 0]), "hellohello"),
    ]

    @Test(arguments: Self.copies)
    func decompressesCopyTags(block: Data, expected: String) {
        #expect(SnappyDecoder.decompress(block) == Data(expected.utf8))
    }

    private static let malformed: [Data] = [
        Data([5, 16]) + Data("hell".utf8),
        Data([6, 16]) + Data("hello".utf8),
        Data([0xFF, 0xFF, 0xFF, 0xFF, 0x0F]),
        Data([1, 240, 69]) + Data(repeating: 65, count: 70),
        Data([1, 244, 0]),
        Data([1, 0, 65, 1, 1]),
    ]

    @Test(arguments: Self.malformed)
    func rejectsTruncatedOrMismatchedBlocks(_ data: Data) {
        #expect(SnappyDecoder.decompress(data) == nil)
    }

    @Test(arguments: [Data([1, 1]), Data([14, 1, 0]), Data([15, 1, 0, 0, 0])])
    func checksEveryCopyOffset(_ tag: Data) {
        let prefix = Data([5, 0, 65])
        #expect(SnappyDecoder.decompress(prefix + tag) == Data(repeating: 65, count: 5))
        #expect(SnappyDecoder.decompress(prefix + tag.dropLast()) == nil)
        for distance: UInt8 in [0, 2] {
            var invalid = tag
            invalid[1] = distance
            #expect(SnappyDecoder.decompress(prefix + invalid) == nil)
        }
    }
}

#endif
