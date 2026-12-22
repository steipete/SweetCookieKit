import Testing
@testable import SweetCookieCLI

struct OptionsTests {
    @Test(arguments: ["--domain", "--domains", "--browser", "--profile", "--kind", "--format", "--domain-match"])
    func `reject missing values in every mode`(flag: String) {
        for mode in [[], ["--list-stores"], ["--list-browsers"]] {
            for value in [[], [""], [" \t"], ["--include-expired"], ["-h"]] {
                #expect(throws: (any Error).self) {
                    try Options.parse(["cli"] + mode + [flag] + value)
                }
            }
        }
    }

    @Test
    func `reject empty list entries and empty normalized domains`() {
        for args in [
            ["--domains", ","], ["--domains", "example.com, "], ["--browser", ",chrome"],
            ["--browser", "chrome,,safari"], ["--domain", "."], [" "], ["--domains", "example.com,."],
        ] {
            #expect(throws: (any Error).self) { try Options.parse(["cli"] + args) }
        }
    }

    @Test
    func `omitted and valid filters still work`() throws {
        #expect(try Options.parse(["cli"]).domains.isEmpty)
        let options = try Options.parse(["cli", "--browser", "chrome, firefox", "--domains", "example.com, .test"])
        #expect(options.browserTokens == ["chrome", "firefox"])
        #expect(options.domains == ["example.com", ".test"])
        #expect(try Options.parse(["cli", "--list-stores", "--help"]).showHelp)
    }
}
