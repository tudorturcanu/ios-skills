---
name: ios-localization-audit
description: "Audit or fix iOS localization extraction, String Catalog coverage, pluralization, formatting, RTL behavior, and text expansion. Use for localization defects or readiness checks, not unsolicited translation of an entire app."
---

# iOS Localization Audit

If there is a String Catalog, check all of it with the bundled script before reading any of it. Run from this skill's folder:

```sh
python3 scripts/catalog_check.py path/to/Localizable.xcstrings --locale de --locale ru --locale ar
```

Pass the locales the app ships, so a language that is missing entirely is reported. Without `--locale` it checks those already in the catalog. It prints one line per finding:

- `crash`: argument type or position differs from the source, an extra argument, or a missing substitution.
- `wrong-output`: missing plural categories, a dropped argument, an unescaped `%`, an empty value, 32-bit for 64-bit.
- `incomplete`: missing localization or a state other than translated.
- `review`: identical to the source text. Judge these; names and cognates are often fine.

Report every `crash` and `wrong-output` line unless the call site shows it is not a format string. For large catalogs, group by cause rather than pasting the list. Repeat for every catalog, including `InfoPlist.xcstrings` and those inside packages and extensions.

## What the script cannot see

The script is a floor. It checks structure, not meaning, so read the translations too: a number or name hard-coded in a plural form, two plural forms swapped, the wrong noun form for a category, text that belongs to a different key, and untranslated text in a device variation.

- **Strings that never reach the catalog:** concatenated sentences, `String` variables passed to `Text` (not localized), `Text(verbatim:)`, manual `count == 1` plurals, and fixed date, number or currency formats.
- **Right key, wrong bundle:** a fallback shown although the translation exists usually means a package or extension looks up the wrong `bundle:` or `tableName:`. Check the built bundle for the `.lproj`.
- **Rendering:** run with expanding text (German), right-to-left (`-AppleLanguages '(ar)'`) and the largest text sizes.
- **Translation quality:** that needs a fluent reader. Do not mark machine drafts as translated to clear a finding.

`scripts/catalog_inventory.py` gives a JSON inventory of translation states, and `scripts/check_format_arguments.py` compares named keys strictly; see [format arguments](references/format-arguments.md).

Make scoped fixes, keep comments and unrelated translations, rerun the check, and say what was not verified.
