import Foundation
import Testing
@testable import SweetCookieKit

#if os(macOS)

@Suite
struct ChromiumProfileLocatorTests {
    @Test(arguments: [
        (Browser.helium, "net.imput.helium"),
        (.dia, "Dia/User Data"),
        (.egoLite, "Citro Labs/ego lite"),
    ])
    func chromiumProfilePaths(browser: Browser, path: String) {
        #expect(browser.chromiumProfileRelativePath == path)
    }

    @Test(arguments: [Browser.safari, .firefox, .zen])
    func nonChromiumBrowsersHaveNoChromiumPath(browser: Browser) {
        #expect(browser.chromiumProfileRelativePath == nil)
    }

    @Test
    func roots_dedupesHomesAndBuildsExpectedPaths() {
        let home = URL(fileURLWithPath: "/Users/test")
        let roots = ChromiumProfileLocator.roots(
            for: [.chrome, .helium],
            homeDirectories: [home, home])

        #expect(roots.count == 2)

        let chromePath = roots.first { $0.browser == .chrome }?.url.path
        #expect(chromePath == "/Users/test/Library/Application Support/Google/Chrome")

        let heliumPath = roots.first { $0.browser == .helium }?.url.path
        #expect(heliumPath == "/Users/test/Library/Application Support/net.imput.helium")
    }
}

#endif
