import Foundation

#if os(macOS)

func withPrivateTemporaryDirectory<Value>(prefix: String, _ operation: (URL) throws -> Value) throws -> Value {
    let files = FileManager.default
    let directory = files.temporaryDirectory
        .appendingPathComponent("\(prefix)-\(UUID().uuidString)", isDirectory: true)
    try files.createDirectory(
        at: directory, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])

    // A partial copy is sensitive too. Finish cleanup before returning either outcome.
    let result = Result { try operation(directory) }
    try files.removeItem(at: directory)
    return try result.get()
}

#endif
