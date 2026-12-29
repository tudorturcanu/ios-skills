---
name: ios-deeplink-doctor
description: "Diagnose and fix iOS universal-link and custom URL routing failures across cold launch, authentication, scenes, tabs, and sheets. Use for broken deep links or requested routing verification, not ordinary navigation styling."
---

# iOS Deep Link Doctor

Trace the link from delivery to the intended screen before changing routing architecture.

If there is an `apple-app-site-association` file and a failing URL, evaluate them before reading app code. Run from this skill's folder:

```sh
python3 scripts/aasa_match.py apple-app-site-association --url 'https://shop.example.com/item/1?ref=x'
python3 scripts/aasa_match.py apple-app-site-association --urls-file urls.txt
```

It prints which app ID each URL opens and which rule decided, plus warnings about rules that block or shadow others. Read the warnings even when the URL in question matches. Do not work out matching by hand: these rules are easy to get wrong.

- A query item that is absent counts as an empty string. `"?": {"preview": "*"}` therefore matches every URL, and with `"exclude": true` it turns universal links off. Use `"?*"` to require a value.
- Every occurrence of a repeated query item must match.
- The first matching component wins, so exclusions must come before the broader rule they carve out of.
- A substitution variable's values cannot use other variables.

The tool follows Apple's documentation, not the system's code. To confirm with the system, the user can run `sudo swcutil verify -d <domain> -j <file> -u <url>` on a Mac. What devices receive is Apple's CDN copy, which can lag the server: `https://app-site-association.cdn-apple.com/a/v1/<domain>`.

For the app identifier and domain entries, use `python3 scripts/aasa_inspect.py <aasa> --entitlements signed.plist --host <host>` with entitlements extracted from the signed build (`codesign -d --entitlements - --xml App.app`).

## When the file is right and the link still fails

- The host in the entitlement must match exactly; `www` and the bare domain each need an entry and their own file, served over HTTPS without redirects.
- Tapping a link to the same domain the browser is already on, or typing it in the address bar, stays in the browser by design.
- A long press in Notes shows whether the system offers the app, and choosing an option there changes the device's preference.
- `xcrun simctl openurl booted '<url>'` exercises delivery and routing, not the association on a real device.

In the app, check `onOpenURL` and `onContinueUserActivity` (or the scene delegate callbacks), and follow the route through cold launch, login and data loading. Keep the pending route until it can be shown; avoid sleeps. A link must not bypass authorization.

Report the failing boundary (website file, delivery, parsing, authorization, navigation), the evidence, the smallest fix, and what was not tested.
