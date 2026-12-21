import Foundation

#if os(macOS)

enum SnappyDecoder {
    static func decompress(_ data: Data) -> Data? {
        var input = ArraySlice(data)
        guard let expectedLength = self.readLength(&input) else { return nil }
        var output: [UInt8] = []

        while let tag = input.popFirst() {
            let type = tag & 0x03
            let remaining = expectedLength - output.count
            let length: Int
            let offset: Int
            switch type {
            case 0:
                let literal = Int(tag >> 2)
                if literal < 60 {
                    length = literal + 1
                } else {
                    guard let size = self.readLittleEndian(&input, count: literal - 59) else { return nil }
                    length = size + 1
                }
                guard length <= remaining, length <= input.count else { return nil }
                output.append(contentsOf: input.prefix(length))
                input.removeFirst(length)
                continue
            case 1:
                guard let low = input.popFirst() else { return nil }
                length = Int((tag >> 2) & 0x07) + 4
                offset = (Int(tag >> 5) << 8) | Int(low)
            default:
                guard let distance = self.readLittleEndian(&input, count: type == 2 ? 2 : 4) else { return nil }
                length = Int(tag >> 2) + 1
                offset = distance
            }

            guard offset > 0, offset <= output.count, length <= remaining else { return nil }
            // Overlapping copies may refer to bytes appended by this same tag.
            for _ in 0..<length {
                output.append(output[output.count - offset])
            }
        }

        guard output.count == expectedLength else { return nil }
        return Data(output)
    }

    private static func readLittleEndian(_ input: inout ArraySlice<UInt8>, count: Int) -> Int? {
        var result = 0
        for index in 0..<count {
            guard let byte = input.popFirst() else { return nil }
            result |= Int(byte) << (8 * index)
        }
        return result
    }

    private static func readLength(_ input: inout ArraySlice<UInt8>) -> Int? {
        var result = 0
        for shift in stride(from: 0, through: 28, by: 7) {
            guard let byte = input.popFirst(), shift < 28 || byte <= 0x0F else { return nil }
            result |= Int(byte & 0x7F) << shift
            if byte & 0x80 == 0 { return result }
        }
        return nil
    }
}

#endif
