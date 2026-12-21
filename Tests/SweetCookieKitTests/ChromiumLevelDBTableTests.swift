import Foundation
import Testing
@testable import SweetCookieKit

#if os(macOS)

struct ChromiumLevelDBTableTests {
    @Test(arguments: [(true, "access_token", "token-123"), (false, "session", "value-raw")])
    func `reads compressed and raw tables`(snappy: Bool, name: String, value: String) throws {
        let fixture = try SyntheticLevelDB()
        defer { fixture.remove() }
        let key = fixture.localStorageKey(storageKey: "https://example.com", key: name)
        let internalKey = fixture.levelDBInternalKey(userKey: key, valueType: 1, sequence: 1)
        try fixture.writeTable(entries: [(internalKey, fixture.localStorageValue(value))], useSnappy: snappy)

        let entries = ChromiumLocalStorageReader.readEntries(for: "https://example.com", in: fixture.directory)
        #expect(entries.map(\.key) == [name])
        #expect(entries.map(\.value) == [value])
    }

    @Test
    func `ignores out of range block handles`() throws {
        let fixture = try SyntheticLevelDB()
        defer { fixture.remove() }
        var footer = Data([0, 0]) + fixture.varint(UInt64.max) + fixture.varint(UInt64.max)
        footer += Data(repeating: 0, count: 48 - footer.count)
        try fixture.write("000005.ldb", data: footer)

        #expect(fixture.values().isEmpty)
    }
}

#endif
