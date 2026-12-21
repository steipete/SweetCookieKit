# SweetCookieKit

SweetCookieKit extracts browser cookies on macOS and returns them as normalized records or
`HTTPCookie` values. It supports Safari, Chromium-based browsers, Firefox
Release/Beta/Developer Edition/Nightly, and Zen.

Use it when you need to:

- Select a specific browser or profile.
- Filter by domain (contains/suffix/exact).
- Convert results into `HTTPCookie` values for WebKit or `URLRequest`.

## Permissions & prompts

- Safari cookie access may require Full Disk Access.
- Chromium imports can trigger a Keychain prompt for “Chrome Safe Storage”.

## Requirements

- macOS 13+
- Swift 6.2 or newer

## Cookie scope

A record keeps the distinction between a host-only cookie and one scoped to a domain.
This example uses a synthetic record and requires no browser access.

```swift
import SweetCookieKit

let record = BrowserCookieRecord(
    domain: "example.com", name: "theme", path: "/", value: "dark",
    expires: nil, isSecure: true, isHTTPOnly: false, scope: .hostOnly)
```

## Errors

Most failures surface as ``BrowserCookieError``. For example, missing cookie stores report `.notFound`,
and permission issues report `.accessDenied` with a user-facing hint in ``BrowserCookieError/accessDeniedHint``.

## Topics

### Browser selection

- ``Browser``
- ``BrowserCookieDefaults``
- ``BrowserProfile``
- ``BrowserCookieStore``
- ``BrowserCookieStoreKind``

### Querying

- ``BrowserCookieClient``
- ``BrowserCookieQuery``
- ``BrowserCookieDomainMatch``
- ``BrowserCookieRecord``
- ``BrowserCookieScope``
- ``BrowserCookieStoreRecords``
- ``BrowserCookieOriginStrategy``
