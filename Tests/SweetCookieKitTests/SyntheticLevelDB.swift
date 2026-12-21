import Foundation
import Testing
@testable import SweetCookieKit

#if os(macOS)
import Darwin

struct SyntheticLevelDB: Sendable {
    let directory: URL
    let key = Data("_https://example.com\0".utf8) + Data([1]) + Data("access_token".utf8)

    init() throws {
        let temporary = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: temporary, withIntermediateDirectories: true)
        // Canonicalize only this generated root, never the symlinks created by individual tests.
        guard let physical = realpath(temporary.path, nil) else {
            let error = POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
            try? FileManager.default.removeItem(at: temporary)
            throw error
        }
        defer { free(physical) }
        self.directory = URL(fileURLWithPath: String(cString: physical), isDirectory: true)
    }

    func remove() {
        do {
            try FileManager.default.removeItem(at: self.directory)
        } catch {
            Issue.record(error)
        }
    }

    func values() -> [String] {
        ChromiumLocalStorageReader.readEntries(for: "https://example.com", in: self.directory).map(\.value)
    }

    func write(_ name: String, data: Data, time: TimeInterval = 100) throws {
        let url = self.directory.appendingPathComponent(name)
        try data.write(to: url)
        try FileManager.default.setAttributes(
            [.modificationDate: Date(timeIntervalSince1970: time)],
            ofItemAtPath: url.path)
    }

    func batch(sequence: UInt64, values: [String?]) -> Data {
        var data = self.littleEndian(sequence) + self.littleEndian(UInt32(values.count))
        for value in values {
            data.append(value == nil ? 0 : 1)
            data.append(self.slice(self.key))
            if let value {
                data.append(self.slice(Data([1]) + Data(value.utf8)))
            }
        }
        return self.record(data)
    }

    func record(_ data: Data, type: UInt8 = 1) -> Data {
        self.checksum(Data([type]) + data) + self.littleEndian(UInt16(data.count)) + Data([type]) + data
    }

    func checksum(_ data: Data) -> Data {
        var crc: UInt32 = 0xFFFF_FFFF
        for byte in data {
            crc ^= UInt32(byte)
            for _ in 0..<8 {
                crc = (crc >> 1) ^ (crc & 1 == 1 ? 0x82F6_3B78 : 0)
            }
        }
        crc = ~crc
        return self.littleEndian(((crc >> 15) | (crc << 17)) &+ 0xA282_EAD8)
    }

    func slice(_ data: Data) -> Data {
        self.varint(UInt64(data.count)) + data
    }

    func varint(_ value: UInt64) -> Data {
        var remaining = value
        var result = Data()
        while remaining >= 128 {
            result.append(UInt8(remaining & 127) | 128)
            remaining >>= 7
        }
        result.append(UInt8(remaining))
        return result
    }

    func littleEndian(_ value: some FixedWidthInteger) -> Data {
        var value = value.littleEndian
        return withUnsafeBytes(of: &value) { Data($0) }
    }

    func version(log: UInt64, previousLog: UInt64 = 0, added: [UInt64] = []) -> Data {
        var edit = Data([1]) + self.slice(Data("leveldb.BytewiseComparator".utf8))
        edit += Data([2]) + self.varint(log) + Data([9]) + self.varint(previousLog)
        edit += Data([3, 110, 4, 100])
        let internalKey = self.key + self.littleEndian(UInt64(1))
        for number in added {
            edit += Data([7, 0]) + self.varint(number) + self.varint(100)
            edit += self.slice(internalKey) + self.slice(internalKey)
        }
        return self.record(edit)
    }

    func table(sequence: UInt64, values: [String?], snappy: Bool = false) -> Data {
        let entries = values.enumerated().reversed().map { index, value in
            let tag = ((sequence + UInt64(index)) << 8) | (value == nil ? 0 : 1)
            return (self.key + self.littleEndian(tag), value.map { Data([1]) + Data($0.utf8) } ?? Data())
        }
        let raw = self.block(entries)
        let payload = snappy ? self.snappyLiteralBlock(raw) : raw
        let compression: UInt8 = snappy ? 1 : 0
        var table = payload + Data([compression]) + self.checksum(payload + Data([compression]))
        let metaOffset = table.count
        let meta = self.block([])
        table += meta + Data([0]) + self.checksum(meta + Data([0]))
        let indexOffset = table.count
        let index = self.block([(entries.last?.0 ?? self.key, Data([0]) + self.varint(UInt64(payload.count)))])
        table += index + Data([0]) + self.checksum(index + Data([0]))
        var footer = self.varint(UInt64(metaOffset)) + self.varint(UInt64(meta.count))
        footer += self.varint(UInt64(indexOffset)) + self.varint(UInt64(index.count))
        footer += Data(repeating: 0, count: 40 - footer.count)
        footer += self.littleEndian(UInt64(0xDB47_7524_8B80_FB57))
        return table + footer
    }

    func block(_ entries: [(Data, Data)]) -> Data {
        var data = Data()
        for (key, value) in entries {
            data += Data([0]) + self.varint(UInt64(key.count)) + self.varint(UInt64(value.count)) + key + value
        }
        return data + self.littleEndian(UInt32(0)) + self.littleEndian(UInt32(1))
    }

    func localStorageKey(storageKey: String, key: String, includePrefix: Bool = true) -> Data {
        var data = Data()
        if includePrefix {
            data.append(0x5F)
        }
        data.append(contentsOf: storageKey.utf8)
        data.append(0x00)
        data.append(contentsOf: key.utf8)
        return data
    }

    func localStorageValue(_ value: String) -> Data {
        Data([1]) + Data(value.utf8)
    }

    // Deliberately omit checksums in these fixtures to exercise best-effort reads.
    func writeLog(entries: [(key: Data, value: Data, isDeletion: Bool)]) throws {
        var batch = self.littleEndian(UInt64(0)) + self.littleEndian(UInt32(entries.count))
        for entry in entries {
            batch.append(entry.isDeletion ? 0 : 1)
            batch += self.slice(entry.key)
            if !entry.isDeletion {
                batch += self.slice(entry.value)
            }
        }
        var record = Data(repeating: 0, count: 4)
        record += self.littleEndian(UInt16(batch.count)) + Data([1]) + batch
        try record.write(to: self.directory.appendingPathComponent("000003.log"))
    }

    func levelDBInternalKey(userKey: Data, valueType: UInt8, sequence: UInt64) -> Data {
        userKey + self.littleEndian((sequence << 8) | UInt64(valueType))
    }

    func writeTable(entries: [(Data, Data)], useSnappy: Bool) throws {
        let raw = self.block(entries)
        let payload = useSnappy ? self.snappyLiteralBlock(raw) : raw
        var table = payload + Data([useSnappy ? 1 : 0, 0, 0, 0, 0])
        let handle = Data([0]) + self.varint(UInt64(payload.count))
        let index = self.block([(Data("index".utf8), handle)])
        let indexOffset = table.count
        table += index + Data(repeating: 0, count: 5)
        var footer = Data([0, 0]) + self.varint(UInt64(indexOffset)) + self.varint(UInt64(index.count))
        footer += Data(repeating: 0, count: 48 - footer.count)
        try (table + footer).write(to: self.directory.appendingPathComponent("000005.ldb"))
    }

    private func snappyLiteralBlock(_ data: Data) -> Data {
        var output = self.varint(UInt64(data.count))
        let length = data.count - 1
        if length < 60 {
            output.append(UInt8(length << 2))
        } else {
            var bytes = self.littleEndian(UInt32(length))
            while bytes.last == 0 { bytes.removeLast() }
            output.append(UInt8((59 + bytes.count) << 2))
            output += bytes
        }
        return output + data
    }
}

#endif
