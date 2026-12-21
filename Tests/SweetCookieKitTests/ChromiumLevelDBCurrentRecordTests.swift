import Foundation
import Testing
@testable import SweetCookieKit

#if os(macOS)

struct ChromiumLevelDBCurrentRecordTests {
    @Test
    func `plain value`() throws {
        let fixture = try SyntheticLevelDB()
        defer { fixture.remove() }
        try fixture.write("000003.log", data: fixture.batch(sequence: 1, values: ["synthetic-current-session"]))
        #expect(fixture.values() == ["synthetic-current-session"])
    }

    @Test
    func `sequence beats file modification time`() throws {
        let fixture = try SyntheticLevelDB()
        defer { fixture.remove() }
        try fixture.write(
            "000003.log",
            data: fixture.batch(sequence: 1, values: ["synthetic-replaced-session"]),
            time: 200)
        try fixture.write(
            "000004.log",
            data: fixture.batch(sequence: 2, values: ["synthetic-current-session"]),
            time: 100)
        #expect(fixture.values() == ["synthetic-current-session"])
    }

    @Test
    func `sign out deletes value`() throws {
        let fixture = try SyntheticLevelDB()
        defer { fixture.remove() }
        try fixture.write(
            "000003.log",
            data:
            fixture.batch(sequence: 1, values: ["synthetic-session"]) + fixture.batch(sequence: 2, values: [nil]))
        #expect(fixture.values().isEmpty)
    }

    @Test
    func `sign in after deletion restores value`() throws {
        let fixture = try SyntheticLevelDB()
        defer { fixture.remove() }
        try fixture.write(
            "000003.log",
            data:
            fixture.batch(sequence: 1, values: [nil]) + fixture.batch(
                sequence: 2,
                values: ["synthetic-current-session"]))
        #expect(fixture.values() == ["synthetic-current-session"])
    }

    @Test(arguments: [false, true])
    func `each write batch operation advances sequence`(deleted: Bool) throws {
        let fixture = try SyntheticLevelDB()
        defer { fixture.remove() }
        let values: [String?] = deleted ? [nil, "synthetic-session", nil] : ["old", nil, "synthetic-session"]
        try fixture.write("000003.log", data: fixture.batch(sequence: 100, values: values))
        try fixture.write("000004.log", data: fixture.batch(sequence: 101, values: ["intermediate"]), time: 200)
        #expect(fixture.values() == (deleted ? [] : ["synthetic-session"]))
    }

    @Test
    func `batch sequence beats physical record order`() throws {
        let fixture = try SyntheticLevelDB()
        defer { fixture.remove() }
        try fixture.write(
            "000003.log",
            data:
            fixture.batch(sequence: 1 << 40, values: ["new"]) + fixture.batch(sequence: 1, values: ["old"]))
        #expect(fixture.values() == ["new"])
    }

    @Test(arguments: [false, true], [false, true])
    func `table internal keys resolve values and tombstones`(snappy: Bool, deleted: Bool) throws {
        let fixture = try SyntheticLevelDB()
        defer { fixture.remove() }
        let values: [String?] = deleted ? ["old", nil] : [nil, "new"]
        try fixture.write("000005.ldb", data: fixture.table(sequence: 1 << 40, values: values, snappy: snappy))
        #expect(fixture.values() == (deleted ? [] : ["new"]))
    }

    @Test(arguments: [false, true], [false, true])
    func `compacted table and stale orphan lose to newer log`(snappy: Bool, manifest: Bool) throws {
        let fixture = try SyntheticLevelDB()
        defer { fixture.remove() }
        try fixture.write("000005.ldb", data: fixture.table(sequence: 10, values: ["compacted"]), time: 300)
        try fixture.write("000002.sst", data: fixture.table(sequence: 1, values: ["stale"], snappy: snappy), time: 400)
        try fixture.write("000006.log", data: fixture.batch(sequence: 11, values: ["synthetic-current-session"]))
        if manifest {
            try fixture.write("MANIFEST-000001", data: fixture.version(log: 6, added: [5]))
            try fixture.write("CURRENT", data: Data("MANIFEST-000001\n".utf8))
        }
        #expect(fixture.values() == ["synthetic-current-session"])
        #expect(ChromiumLevelDBReader.readTextEntries(in: fixture.directory)
            .map(\.value) == ["synthetic-current-session"])
        #expect(ChromiumLevelDBReader.readTokenCandidates(in: fixture.directory, minimumLength: 15)
            == ["synthetic-current-session"])
    }

    @Test(arguments: [false, true])
    func `newer table sequence beats an older log value or deletion`(deleted: Bool) throws {
        let fixture = try SyntheticLevelDB()
        defer { fixture.remove() }
        try fixture.write("000005.sst", data: fixture.table(sequence: 20, values: [deleted ? nil : "new"]))
        try fixture.write("000003.log", data: fixture.batch(sequence: 1, values: [deleted ? "old" : nil]), time: 200)
        #expect(fixture.values() == (deleted ? [] : ["new"]))
    }

    @Test
    func `current manifest excludes deleted and orphan tables and obsolete logs`() throws {
        let fixture = try SyntheticLevelDB()
        defer { fixture.remove() }
        try fixture.write("000005.sst", data: fixture.table(sequence: 10, values: ["live"], snappy: true))
        try fixture.write("000004.ldb", data: fixture.table(sequence: 30, values: ["deleted-table"]), time: 300)
        try fixture.write("000099.ldb", data: fixture.table(sequence: 90, values: ["orphan"]), time: 400)
        try fixture.write("000003.log", data: fixture.batch(sequence: 100, values: ["obsolete-log"]), time: 500)
        let first = fixture.version(log: 6, added: [4, 5])
        let second = fixture.record(Data([6, 0, 4]))
        try fixture.write("MANIFEST-000001", data: first + second)
        try fixture.write("MANIFEST-000002", data: fixture.version(log: 3, added: [99]), time: 600)
        try fixture.write("CURRENT", data: Data("MANIFEST-000001\n".utf8))
        #expect(fixture.values() == ["live"])
        // CURRENT replacement must invalidate both the raw memo and origin results.
        try fixture.write("CURRENT", data: Data("MANIFEST-000002\n".utf8))
        #expect(fixture.values() == ["obsolete-log"])
    }

    @Test
    func `manifest includes previous current and newer recovery logs`() throws {
        let fixture = try SyntheticLevelDB()
        defer { fixture.remove() }
        try fixture.write("MANIFEST-000001", data: fixture.version(log: 6, previousLog: 4))
        try fixture.write("CURRENT", data: Data("MANIFEST-000001\n".utf8))
        try fixture.write("000003.log", data: fixture.batch(sequence: 100, values: ["obsolete"]))
        try fixture.write("000004.log", data: fixture.batch(sequence: 10, values: ["previous"]))
        #expect(fixture.values() == ["previous"])
        try fixture.write("000006.log", data: fixture.batch(sequence: 11, values: ["current"]))
        #expect(fixture.values() == ["current"])
        try fixture.write("000007.log", data: fixture.batch(sequence: 12, values: ["recovered"]))
        #expect(fixture.values() == ["recovered"])
    }

    @Test
    func `fragmented manifest replays later edits and rejects a truncated tail`() throws {
        let fixture = try SyntheticLevelDB()
        defer { fixture.remove() }
        try fixture.write("000005.ldb", data: fixture.table(sequence: 10, values: ["live"]))
        var edit = Data(fixture.version(log: 6).dropFirst(7))
        edit += Data([5, 0]) + fixture.slice(Data(repeating: 65, count: 33000))
        let split = ChromiumLocalStorageReader.blockSize - 7
        var manifest = fixture.record(Data(edit.prefix(split)), type: 2)
        manifest += fixture.record(Data(edit.dropFirst(split)), type: 4)
        manifest += fixture.version(log: 6, added: [5])
        try fixture.write("MANIFEST-000001", data: manifest)
        try fixture.write("CURRENT", data: Data("MANIFEST-000001\n".utf8))
        #expect(fixture.values() == ["live"])
        manifest += fixture.record(Data([6, 0, 5])).dropLast()
        try fixture.write("MANIFEST-000001", data: manifest)
        #expect(fixture.values().isEmpty)
    }

    @Test
    func `deleted current value is absent from every reader`() throws {
        let fixture = try SyntheticLevelDB()
        defer { fixture.remove() }
        try fixture.write("000005.ldb", data: fixture.table(sequence: 1, values: ["synthetic-old-session"]))
        try fixture.write("000006.log", data: fixture.batch(sequence: 2, values: [nil]))
        #expect(fixture.values().isEmpty)
        #expect(ChromiumLevelDBReader.readTextEntries(in: fixture.directory).isEmpty)
        #expect(ChromiumLevelDBReader.readTokenCandidates(in: fixture.directory, minimumLength: 5).isEmpty)
    }

    @Test(arguments: ["CURRENT", "MANIFEST-000001"])
    func `malformed manifest metadata does not scan orphan files`(name: String) throws {
        let fixture = try SyntheticLevelDB()
        defer { fixture.remove() }
        try fixture.write("000003.log", data: fixture.batch(sequence: 1, values: ["orphan"]))
        try fixture.write("MANIFEST-000001", data: fixture.version(log: 4))
        try fixture.write("CURRENT", data: Data("MANIFEST-000001\n".utf8))
        try fixture.write(name, data: Data([0xFF]))
        #expect(fixture.values().isEmpty)
    }

    @Test
    func `truncated tables and logs retain a complete older record without crashing`() throws {
        let fixture = try SyntheticLevelDB()
        defer { fixture.remove() }
        try fixture.write("000003.log", data: fixture.batch(sequence: 1, values: ["intact"]))
        let log = fixture.batch(sequence: 2, values: [nil, "incomplete"])
        for length in 1..<log.count {
            try fixture.write("000004.log", data: Data(log.prefix(length)))
            #expect(fixture.values() == ["intact"])
        }
        let table = fixture.table(sequence: 3, values: ["incomplete"], snappy: true)
        for length in 1..<table.count {
            try fixture.write("000005.sst", data: Data(table.prefix(length)))
            #expect(fixture.values() == ["intact"])
        }
    }

    @Test(arguments: ["count", "sequence", "trailing", "varint"])
    func `malformed batches cannot replace a valid value`(kind: String) throws {
        let fixture = try SyntheticLevelDB()
        defer { fixture.remove() }
        try fixture.write("000003.log", data: fixture.batch(sequence: 1, values: ["intact"]))
        var batch = Data(fixture.batch(sequence: 2, values: ["invalid"]).dropFirst(7))
        switch kind {
        case "count": batch[8] = 2
        case "sequence": batch.replaceSubrange(0..<8, with: fixture.littleEndian(UInt64.max))
        case "trailing": batch.append(0)
        default: batch.replaceSubrange(13..<14, with: Data([0xFF, 0xFF, 0xFF, 0xFF, 0x7F]))
        }
        try fixture.write("000004.log", data: fixture.record(batch))
        #expect(fixture.values() == ["intact"])
    }
}

#endif
