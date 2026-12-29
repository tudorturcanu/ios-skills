#!/usr/bin/env python3
"""Check every entry of a String Catalog for crashes, wrong output and unfinished text.

Read-only, standard library. Covers format argument types and positions, unescaped percent
signs, CLDR plural categories, translation state, missing and empty values.
"""
import argparse
import json
import re
import sys
from collections import Counter
from pathlib import Path

# Cardinal plural categories that whole numbers can select (CLDR). Categories used only for
# fractions or compact millions (fr/es/it/pt "many", cs/lt "many") are not required.
PLURALS = {}
for codes, categories in [
    ('ja zh ko vi th id ms km lo my', 'other'),
    ('en de nl sv da nb no nn fi et el hu tr bg ca es it pt fr hi bn fa ur sw af az ka kk ml mr ta te gu kn pa sq eu gl is',
     'one other'),
    ('ru uk pl be', 'one few many other'),
    ('cs sk ro lt hr sr bs', 'one few other'),
    ('sl', 'one two few other'),
    ('lv', 'zero one other'),
    ('he iw', 'one two other'),
    ('ga', 'one two few many other'),
    ('mt', 'one two few many other'),
    ('ar cy', 'zero one two few many other'),
]:
    for code in codes.split():
        PLURALS[code] = categories.split()

SPEC = re.compile(r"%(?:(?P<literal>%)|#@(?P<sub>[^@]+)@|(?P<arg>arg)\b|(?:(?P<pos>\d+)\$)?(?P<flags>[-+ #0']*)"
                  r"(?:\d+|\*)?(?:\.(?:\d+|\*))?(?P<length>hh|h|ll|l|q|L|z|t|j)?(?P<conv>[diouxXfFeEgGaAcCsSp@]))")
# Languages where the "one" or "two" category also covers larger numbers (21, 101), so the number must stay.
REPEATING = {'one': {'ru', 'uk', 'be', 'hr', 'sr', 'bs', 'lt', 'lv', 'sl', 'is', 'mk'}, 'two': {'sl'}}
TOKEN = re.compile(r'\{\{?[A-Za-z_][\w.]*\}?\}')
PLACEHOLDER = re.compile(r'\b(TODO|FIXME|TBD|XXX)\b|(?i:lorem ipsum)')  # Spanish "todo" means "all".
MARKDOWN_LINK = re.compile(r'\[[^\]]+\]\([^)\s]+\)')
SEVERITY = ['crash', 'wrong-output', 'incomplete', 'review']


def argument_type(length, conv):
    if conv == '@':
        return 'object'
    if conv in 'diouxX':
        return 'int64' if length in ('l', 'll', 'q', 'z', 't', 'j') else 'int32'
    if conv in 'fFeEgGaA':
        return 'double'
    return {'s': 'c-string', 'S': 'wide-string', 'p': 'pointer'}.get(conv, 'char')


def parse(value, substitutions):
    """Return ({position: type}, problems) for one format string."""
    arguments, problems, styles, index, position = {}, [], set(), 0, 0
    while True:
        start = value.find('%', position)
        if start < 0:
            break
        match = SPEC.match(value, start)
        if not match:
            problems.append(('wrong-output', f'"%" at offset {start} is not a valid specifier; write "%%"'))
            position = start + 1
            continue
        position = match.end()
        if match['literal'] or match['arg']:
            continue
        if match['sub']:
            sub = substitutions.get(match['sub'])
            if not sub:
                problems.append(('crash', f'%#@{match["sub"]}@ has no matching substitution'))
                continue
            number = sub.get('argNum') or index + 1
            index = number
            spec = SPEC.match('%' + sub.get('formatSpecifier', 'lld'))
            arguments[number] = argument_type(spec['length'], spec['conv']) if spec else 'unknown'
            continue
        if ' ' in match['flags']:
            problems.append(('wrong-output', f'"{match[0]}" is read as a format specifier; a literal "%" must be "%%"'))
            continue  # "100% sure" is prose, not an argument.
        if match['pos']:
            number, style = int(match['pos']), 'positional'
        else:
            index += 1
            number, style = index, 'sequential'
        styles.add(style)
        kind = argument_type(match['length'], match['conv'])
        if arguments.get(number, kind) != kind:
            problems.append(('crash', f'argument {number} used as both {arguments[number]} and {kind}'))
        arguments[number] = kind
    if len(styles) > 1:
        problems.append(('crash', 'mixes positional and non-positional specifiers'))
    return arguments, problems


def leaves(node, path=()):
    """Yield (path, stringUnit). A path holds ('plural', category) / ('device', name) steps."""
    if 'stringUnit' in node:
        yield path, node['stringUnit']
    for dimension, cases in node.get('variations', {}).items():
        for case, child in cases.items():
            yield from leaves(child, path + ((dimension, case),))


def plural_nodes(node, path=()):
    variations = node.get('variations', {})
    if 'plural' in variations:
        yield path, set(variations['plural'])
    for dimension, cases in variations.items():
        for case, child in cases.items():
            yield from plural_nodes(child, path + ((dimension, case),))


def label(path):
    return '/'.join(f'{a}.{b}' for a, b in path) or 'value'


def check_entry(key, entry, source_language, locale, report):
    localizations = entry.get('localizations', {})
    source = localizations.get(source_language, {})
    source_subs = source.get('substitutions', {})
    source_values = [u.get('value', '') for _, u in leaves(source)] or [key]
    expected = {}
    for value in source_values:
        expected.update(parse(value, source_subs)[0])
    is_format = bool(expected)

    if (locale == source_language and not list(leaves(source)) and not source_subs
            and re.fullmatch(r'[a-z0-9_]+(\.[A-Za-z0-9_]+)+', key)):
        report('wrong-output', 'missing', 'identifier-style key has no source text; users see the key')

    node = localizations.get(locale)
    if node is None:
        if locale != source_language and any(re.search(r'[^\W\d_]', v) for v in source_values):
            report('incomplete', 'missing', 'no localization; the source text will show')
        return
    subs = node.get('substitutions', {})
    plural_needed = PLURALS.get(locale.split('-')[0].split('_')[0])

    def check_plurals(tree, where):
        for path, present in plural_nodes(tree):
            missing = [c for c in plural_needed or [] if c not in present]
            if 'other' not in present and 'other' not in missing:
                missing.append('other')
            if missing:
                report('wrong-output', 'plural-categories', f'{where}missing plural categories: {", ".join(missing)}')

    check_plurals(node, '')
    for name, sub in subs.items():
        check_plurals(sub, f'substitution {name}: ')
    if (plural_needed and len(plural_needed) > 1 and list(plural_nodes(source))
            and not list(plural_nodes(node)) and not subs):
        report('wrong-output', 'plural-categories', f'source varies by plural but {locale} does not')

    units = list(leaves(node))
    for name, sub in subs.items():
        units += [((('substitution', name),) + p, u) for p, u in leaves(sub)]
    if not units:
        report('incomplete', 'missing', 'localization has no string value')
    for path, unit in units:
        value, state, where = unit.get('value', ''), unit.get('state', 'unspecified'), label(path)
        if locale != source_language and state != 'translated':
            report('incomplete', 'state', f'{where}: state is "{state}"')
        if value == '' and any(source_values):
            report('wrong-output', 'empty', f'{where}: empty value')
            continue
        plural_case = next((c for d, c in path if d == 'plural'), None)
        if PLACEHOLDER.search(value):
            report('incomplete', 'placeholder', f'{where}: placeholder text "{value[:60]}"')
        counterpart = dict(leaves(source)).get(path, {}).get('value') or source_values[0]
        if locale != source_language and counterpart != key:
            lost = sorted(set(TOKEN.findall(counterpart)) - set(TOKEN.findall(value)))
            if lost:
                report('wrong-output', 'token', f'{where}: runtime token(s) {", ".join(lost)} missing or translated')
            if len(MARKDOWN_LINK.findall(value)) < len(MARKDOWN_LINK.findall(counterpart)):
                report('wrong-output', 'markdown', f'{where}: a Markdown link from the source is broken or missing')
            numbers = [sorted(re.findall(r'\d+', SPEC.sub(' ', text))) for text in (counterpart, value)]
            if numbers[0] != numbers[1] and not plural_case:
                report('review', 'numbers', f'{where}: numbers differ from the source ({numbers[0]} vs {numbers[1]})')
        in_substitution = bool(path) and path[0][0] == 'substitution'
        if not is_format and not in_substitution:
            if locale != source_language and value in source_values and ' ' in value.strip():
                report('review', 'same-as-source', f'{where}: identical to the source text')
            # Without source arguments only a real specifier matters; "100% sure" is fine.
            found = parse(value, subs)[0]
            if found:
                report('crash', 'arguments', f'{where}: has format arguments {found} but the source has none')
            continue
        arguments, problems = parse(value, subs)
        for severity, message in problems:
            report(severity, 'format', f'{where}: {message}')
        if in_substitution:
            continue
        for number, kind in sorted(arguments.items()):
            want = expected.get(number)
            if want is None:
                report('crash', 'arguments', f'{where}: uses argument {number} ({kind}) that the source does not pass')
            elif want != kind:
                if {want, kind} == {'int32', 'int64'}:
                    report('wrong-output', 'arguments', f'{where}: argument {number} is {want} in source but {kind} here')
                else:
                    report('crash', 'arguments', f'{where}: argument {number} is {want} in source but {kind} here')
        dropped = sorted(set(expected) - set(arguments))
        single = plural_case in ('zero', 'one', 'two') and locale.split('-')[0] not in REPEATING.get(plural_case, ())
        if dropped and not single:
            report('wrong-output', 'arguments', f'{where}: drops argument(s) {dropped}')
        if locale != source_language and value in source_values and re.search(r'[^\W\d_]{4,}\s+[^\W\d_]{3,}', value):
            report('review', 'same-as-source', f'{where}: identical to the source text')


def check(data, locales=None):
    if not isinstance(data, dict) or not isinstance(data.get('strings'), dict):
        raise ValueError('Expected a String Catalog with a strings dictionary')
    source = data.get('sourceLanguage')
    if not isinstance(source, str):
        raise ValueError('Expected sourceLanguage')
    if not locales:
        locales = sorted({l for e in data['strings'].values() for l in e.get('localizations', {})})
    findings = []
    for key, entry in sorted(data['strings'].items()):
        if entry.get('shouldTranslate') is False:
            continue
        for locale in locales:
            found = {}

            def report(severity, kind, message):
                found.setdefault((severity, kind, message), None)

            check_entry(key, entry, source, locale, report)
            for severity, kind, message in found:
                findings.append({'severity': severity, 'key': key, 'locale': locale, 'kind': kind, 'message': message})
    findings.sort(key=lambda f: (SEVERITY.index(f['severity']), f['key'], f['locale']))
    unknown = [l for l in locales if l.split('-')[0].split('_')[0] not in PLURALS]
    return {'source_language': source, 'locales': locales, 'entries': len(data['strings']),
            'counts': dict(Counter(f['severity'] for f in findings)), 'no_plural_rule_for': unknown,
            'findings': findings}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('catalog', type=Path)
    parser.add_argument('--locale', action='append', help='Default: every locale in the catalog')
    parser.add_argument('--json', action='store_true', help='Full JSON instead of one line per finding')
    args = parser.parse_args()
    try:
        result = check(json.loads(args.catalog.read_text()), args.locale)
    except (OSError, ValueError, TypeError, AttributeError, RecursionError) as exc:
        print(json.dumps({'error': str(exc)}), file=sys.stderr)
        return 2
    if args.json:
        print(json.dumps(result, indent=2, ensure_ascii=False))
    else:
        print(f"{result['entries']} entries, locales {' '.join(result['locales'])}, findings {result['counts'] or 'none'}")
        if result['no_plural_rule_for']:
            print('No plural table for:', ' '.join(result['no_plural_rule_for']))
        for f in result['findings']:
            print(f"{f['severity']}\t{f['locale']}\t{f['key']}\t{f['message']}")
    return 0


if __name__ == '__main__':
    sys.exit(main())
