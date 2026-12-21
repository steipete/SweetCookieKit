import Foundation
import Testing
@testable import SweetCookieKit

struct ChromiumLocalStorageReaderTests {
    @Test
    func `reads host only storage key without prefix`() throws {
        let fixture = try SyntheticLevelDB()
        defer { fixture.remove() }
        let key = fixture.localStorageKey(
            storageKey: "minimax.io",
            key: "access_token",
            includePrefix: false)
        let value = fixture.localStorageValue("token-abc")
        try fixture.writeLog(entries: [(key, value, false)])

        let entries = ChromiumLocalStorageReader.readEntries(
            for: "https://minimax.io",
            in: fixture.directory)

        #expect(entries.count == 1)
        #expect(entries.first?.key == "access_token")
        #expect(entries.first?.value == "token-abc")
    }

    @Test(arguments: ["https://example.com", "https://example.com/^0https://top.example"])
    func `reads prefixed and partitioned storage keys`(origin: String) throws {
        let fixture = try SyntheticLevelDB()
        defer { fixture.remove() }
        let key = fixture.localStorageKey(storageKey: origin, key: "pref")
        try fixture.writeLog(entries: [(key, fixture.localStorageValue("value"), false)])

        let entries = ChromiumLocalStorageReader.readEntries(for: "https://example.com", in: fixture.directory)
        #expect(entries.map(\.key) == ["pref"])
        #expect(entries.map(\.value) == ["value"])
    }

    @Test
    func `ignores non origin keys without prefix`() throws {
        let fixture = try SyntheticLevelDB()
        defer { fixture.remove() }
        let key = fixture.localStorageKey(storageKey: "not-an-origin", key: "pref", includePrefix: false)
        let value = fixture.localStorageValue("value-ignored")
        try fixture.writeLog(entries: [(key, value, false)])

        let entries = ChromiumLocalStorageReader.readEntries(
            for: "https://example.com",
            in: fixture.directory)

        #expect(entries.isEmpty)
    }

    @Test
    func `prefers deletion tombstone from log`() throws {
        let fixture = try SyntheticLevelDB()
        defer { fixture.remove() }
        let key = fixture.localStorageKey(storageKey: "https://example.com", key: "pref")
        let value = fixture.localStorageValue("value-2")
        try fixture.writeLog(entries: [(key, value, false), (key, Data(), true)])

        let entries = ChromiumLocalStorageReader.readEntries(
            for: "https://example.com",
            in: fixture.directory)

        #expect(entries.isEmpty)
    }

    @Test
    func `reads token candidates from level DB`() throws {
        let fixture = try SyntheticLevelDB()
        defer { fixture.remove() }
        let token = String(repeating: "a", count: 25) + "." + String(repeating: "b", count: 25) + ".ccc"
        let key = fixture.localStorageKey(storageKey: "https://example.com", key: "pref")
        let value = Data(token.utf8)
        try fixture.writeLog(entries: [(key, value, false)])

        let tokens = ChromiumLevelDBReader.readTokenCandidates(
            in: fixture.directory,
            minimumLength: 40)

        #expect(tokens.contains(token))
    }

    @Test
    func `ignores empty level DB keys`() throws {
        let fixture = try SyntheticLevelDB()
        defer { fixture.remove() }
        try fixture.writeLog(entries: [(Data(), fixture.localStorageValue("ignored"), false)])

        let entries = ChromiumLocalStorageReader.readEntries(
            for: "https://example.com",
            in: fixture.directory)

        #expect(entries.isEmpty)
    }

    @Test(arguments: ["http://example.com", "https://example.com", "HTTPS://example.com",
                      "https://example.com:8443"])
    func `public reader separates schemes and ports while preserving host only keys`(requested: String) throws {
        let fixture = try SyntheticLevelDB()
        defer { fixture.remove() }
        let fixtures = [
            ("http://example.com", "http"),
            ("https://example.com", "https"),
            ("https://example.com:8443", "port"),
            ("example.com", "host-only"),
            ("https://other.example", "other-host"),
        ]
        let rows = fixtures.map { origin, value in
            (fixture.localStorageKey(storageKey: origin, key: value), fixture.localStorageValue(value), false)
        }
        try fixture.writeLog(entries: rows)

        let entries = ChromiumLocalStorageReader.readEntries(for: requested, in: fixture.directory)
        let expected: Set<String>
        switch requested.lowercased() {
        case "http://example.com": expected = ["http", "host-only"]
        case "https://example.com": expected = ["https", "host-only"]
        default: expected = ["port"]
        }
        #expect(Set(entries.map(\.value)) == expected)
        #expect(entries.count == expected.count)
    }
}
