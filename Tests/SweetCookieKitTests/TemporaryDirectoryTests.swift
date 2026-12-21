import Foundation
import Testing
@testable import SweetCookieKit

#if os(macOS)
struct TemporaryDirectoryTests {
    @Test(arguments: [false, true])
    func removesPrivateFilesEvenWhenCopyFails(failCopy: Bool) throws {
        let files = FileManager.default
        var created: URL?
        do {
            try withPrivateTemporaryDirectory(prefix: "synthetic-copy") { directory in
                created = directory
                let attributes = try files.attributesOfItem(atPath: directory.path)
                #expect(attributes[.posixPermissions] as? Int == 0o700)
                let partial = directory.appendingPathComponent("partial")
                try Data("synthetic".utf8).write(to: partial)
                if failCopy {
                    try files.copyItem(
                        at: directory.appendingPathComponent("missing"),
                        to: directory.appendingPathComponent("copy"))
                }
            }
            #expect(!failCopy)
        } catch let error as CocoaError where failCopy {
            #expect(error.code == .fileNoSuchFile || error.code == .fileReadNoSuchFile)
        }
        let directory = try #require(created)
        #expect(!files.fileExists(atPath: directory.path))
    }
}
#endif
