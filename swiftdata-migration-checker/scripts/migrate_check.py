#!/usr/bin/env python3
"""Run a SwiftData migration on a copy of an old store and report what data survived.

Compiles the app's new model files with a small launcher, opens a copy of the old
store with them, then compares every stored value and relationship before and
after. The original store is only read. Needs Xcode; runs on macOS.
"""
import argparse
import plistlib
import re
import shutil
import sqlite3
import subprocess
import sys
import tempfile
import uuid
import zlib
from collections import Counter
from pathlib import Path

COMPOSITE, BINARY = 'NSCompositeAttributeDescription', 1000


# ---- reading a store -------------------------------------------------------

def read_model(database):
    """Entities, attributes and relationships from the model Core Data caches in the store."""
    row = database.execute('select Z_CONTENT from Z_MODELCACHE').fetchone()
    if not row:
        raise ValueError('the store has no cached model (Z_MODELCACHE); is it a SwiftData store?')
    objects = plistlib.loads(zlib.decompress(row[0], -15))['$objects']

    def follow(value):
        return objects[value.data] if isinstance(value, plistlib.UID) else value

    def kind(value):
        return follow(value['$class'])['$classname'] if isinstance(value, dict) and '$class' in value else None

    def items(value):
        value = follow(value)
        if not isinstance(value, dict):
            return []
        return [follow(item) for item in value.get('NS.objects', [])]

    def attributes(node, prefix=''):
        found = {}
        for prop in node:
            name = follow(prop['NSPropertyName'])
            if kind(prop) == COMPOSITE:
                elements = items(prop['NSElements']) if 'NSElements' in prop else items(prop.get('NSCompositeElements'))
                nested = attributes(elements, prefix + name + '.')
                if list(nested) == [f'{prefix}{name}.{name}']:  # enums wrap one value of the same name
                    nested = {prefix + name: nested[f'{prefix}{name}.{name}']}
                found.update(nested)
            else:
                found[prefix + name] = {'column': 'Z' + name.upper(), 'type': prop.get('NSAttributeType')}
        return found

    entities = {}
    for node in objects:
        if kind(node) != 'NSEntityDescription':
            continue
        properties = items(node['NSProperties'])
        parent = follow(node.get('NSSuperentity'))
        entities[follow(node['NSEntityName'])] = {
            'parent': follow(parent['NSEntityName']) if isinstance(parent, dict) else None,
            'renamed_from': follow(node.get('NSRenamingIdentifier')),
            'attributes': attributes([p for p in properties if kind(p) != 'NSRelationshipDescription']),
            'relationships': {
                follow(p['NSPropertyName']): {
                    'destination': follow(p.get('_NSDestinationEntityName')),
                    'inverse': follow(p.get('_NSInverseRelationshipName')),
                    'many': follow(p.get('NSMaxCount')) != 1,
                }
                for p in properties if kind(p) == 'NSRelationshipDescription'
            },
        }
    for entity in entities.values():
        for relationship in entity['relationships'].values():
            if relationship['inverse'] == '$null':
                relationship['inverse'] = None
    return entities


def external(value, support):
    """Resolve Core Data's external-storage reference to the file's bytes."""
    if isinstance(value, bytes) and len(value) == 38 and value[:1] == b'\x02' and value[-1:] == b'\x00':
        target = support / '_EXTERNAL_DATA' / value[1:-1].decode('ascii', 'replace')
        if target.is_file():
            return target.read_bytes()
    if isinstance(value, bytes) and value[:1] == b'\x01':
        return value[1:]
    return value


def read_store(path):
    """Model, records per entity (pk -> {property: value}) and relationship edges."""
    path = Path(path)
    support = path.parent / f'.{path.stem}_SUPPORT'
    database = sqlite3.connect(path)
    try:
        model = read_model(database)
        numbers = {name: number for number, name in database.execute('select Z_ENT, Z_NAME from Z_PRIMARYKEY')}
        tables = {}
        for (table,) in database.execute("select name from sqlite_master where type='table'"):
            columns = [c[1] for c in database.execute(f'pragma table_info("{table}")')]
            tables[table.upper()] = (table, columns)

        def root(name):
            while model[name]['parent']:
                name = model[name]['parent']
            return name

        def table_rows(name):
            found = tables.get('Z' + root(name).upper())
            if not found:
                return []
            table, columns = found
            cursor = database.execute(f'select * from "{table}" where Z_ENT = ?', (numbers.get(name),))
            return [dict(zip([c[0].upper() for c in cursor.description], row)) for row in cursor]

        def inherited(name, key):
            merged = {}
            while name:
                merged = {**model[name][key], **merged}
                name = model[name]['parent']
            return merged

        raw = {name: table_rows(name) for name in model}
        records, edges = {}, {}
        for name in model:
            records[name] = {}
            for row in raw[name]:
                values = {}
                for prop, info in inherited(name, 'attributes').items():
                    value = row.get(info['column'])
                    if value is None and '.' in prop:
                        value = row.get('Z' + prop.replace('.', '_').upper())
                    if info['type'] == BINARY or isinstance(value, bytes):
                        value = external(value, support)
                    values[prop] = value
                records[name][row['Z_PK']] = values

        def subtree(name):
            return [n for n in model if n == name or (model[n]['parent'] and name in ancestors(n))]

        def ancestors(name):
            while model[name]['parent']:
                name = model[name]['parent']
                yield name

        def raw_rows(name):
            return [row for n in subtree(name) for row in raw[n]]

        for name in model:
            for prop, info in inherited(name, 'relationships').items():
                destination, inverse = info['destination'], info['inverse']
                found = set()
                sources = {row['Z_PK']: row for row in raw[name]}
                if not info['many']:
                    for pk, row in sources.items():
                        if row.get('Z' + prop.upper()) is not None:
                            found.add((pk, row['Z' + prop.upper()]))
                    # One-to-one can store the key on the other side only.
                    if not found and inverse and destination in model:
                        for row in raw_rows(destination):
                            if row.get('Z' + inverse.upper()) in sources:
                                found.add((row['Z' + inverse.upper()], row['Z_PK']))
                else:
                    pattern = re.compile(rf'^Z_\d+{re.escape(prop.upper())}$')
                    join = [(t, c) for key, (t, c) in tables.items()
                            if key.startswith('Z_') and any(pattern.match(x.upper()) for x in c)]
                    back = inherited(destination, 'relationships').get(inverse) if inverse and destination in model else None
                    if back and not back['many']:
                        for row in raw_rows(destination):
                            if row.get('Z' + inverse.upper()) in sources:
                                found.add((row['Z' + inverse.upper()], row['Z_PK']))
                    elif join:
                        for table, columns in join:
                            target = next(c for c in columns if pattern.match(c.upper()))
                            others = [c for c in columns if c.upper().startswith('Z_') and c != target]
                            if not others:
                                continue
                            for a, b in database.execute(f'select "{others[0]}", "{target}" from "{table}"'):
                                if a in sources:
                                    found.add((a, b))
                    else:
                        column = re.compile(rf'^Z\d*_?{re.escape(prop.upper())}$')
                        for row in raw_rows(destination) if destination in model else []:
                            for key, value in row.items():
                                if column.match(key) and value in sources:
                                    found.add((value, row['Z_PK']))
                edges[(name, prop)] = {'destination': destination, 'pairs': found}
        return {'model': model, 'records': records, 'edges': edges}
    finally:
        database.close()


# ---- comparing -------------------------------------------------------------

def comparable(value):
    if isinstance(value, float) and value.is_integer():
        return int(value)
    return value


def show(value):
    if isinstance(value, bytes):
        if len(value) == 16:
            return str(uuid.UUID(bytes=value))
        return f'<{len(value)} bytes>'
    text = repr(value)
    return text if len(text) <= 40 else text[:37] + '...'


def meaningful(value):
    return value is not None


def signature(values):
    return Counter(comparable(v) for v in values.values() if meaningful(v) and v not in (0, 1, ''))


def map_entities(old, new):
    mapping = {}
    for name in old['model']:
        if name in new['model'] and (new['records'][name] or not old['records'][name]):
            mapping[name] = name
            continue
        renamed = [n for n, e in new['model'].items() if e['renamed_from'] == name and n != name]
        if renamed:
            mapping[name] = renamed[0]
            continue
        values = Counter()
        for record in old['records'][name].values():
            values += signature(record)
        best, score = None, 0
        for other in new['model']:
            if other in old['model']:
                continue
            found = Counter()
            for record in new['records'][other].values():
                found += signature(record)
            overlap = sum((values & found).values())
            if overlap > score:
                best, score = other, overlap
        mapping[name] = best or (name if name in new['model'] else None)
    return mapping


def map_rows(old_rows, new_rows):
    """Pair old and new records by shared values, preferring the same primary key."""
    index = {}
    for pk, values in new_rows.items():
        for value in signature(values):
            index.setdefault(value, set()).add(pk)
    candidates = []
    for pk, values in old_rows.items():
        wanted = signature(values)
        possible = set()
        for value in wanted:
            possible |= index.get(value, set())
        if pk in new_rows:
            possible.add(pk)
        for other in possible:
            same = sum((wanted & signature(new_rows[other])).values())
            named = sum(1 for k, v in values.items()
                        if meaningful(v) and comparable(new_rows[other].get(k)) == comparable(v))
            if same or named or other == pk:
                candidates.append((same + named, other == pk, -pk, pk, other))
    mapping, used = {}, set()
    for _, _, _, pk, other in sorted(candidates, reverse=True):
        if pk not in mapping and other not in used:
            mapping[pk] = other
            used.add(other)
    return mapping


def compare(old, new):
    entities = map_entities(old, new)
    rows = {name: map_rows(old['records'][name], new['records'].get(entities[name], {}))
            if entities[name] else {} for name in old['model']}
    result = {'rows': [], 'properties': [], 'relationships': [], 'added': [], 'lost': [], 'rows_lost': []}
    for name in old['model']:
        target = entities[name]
        before = len(old['records'][name])
        after = len(new['records'].get(target, {})) if target else 0
        result['rows'].append((name, target, before, after))
        if len(rows[name]) < before:
            result['rows_lost'].append(name)

    def elsewhere(values, taken):
        """A new column, not present before, that holds all of these values."""
        wanted = Counter(comparable(v) for v in values)
        if len(wanted) < 2:
            return None
        for entity, records in new['records'].items():
            props = next(iter(records.values()), {})
            for prop in props:
                if (entity, prop) in taken:
                    continue
                found = Counter(comparable(r.get(prop)) for r in records.values())
                if all(found[v] for v in wanted):
                    return f'{entity}.{prop}'
        return None

    old_columns = {(entities[e], p) for e in old['model'] if entities[e]
                   for p in next(iter(old['records'][e].values()), {})}
    for name in old['model']:
        target = entities[name]
        props = next(iter(old['records'][name].values()), {})
        for prop in props:
            values = {pk: r[prop] for pk, r in old['records'][name].items() if meaningful(r[prop])}
            if not values:
                result['properties'].append((name, prop, 'no stored values to check', False))
                continue
            paired = {pk: new['records'][target][rows[name][pk]] for pk in values if pk in rows[name]}

            def matches(column):
                return sum(1 for pk, r in paired.items() if comparable(r.get(column)) == comparable(values[pk]))

            columns = list(next(iter(paired.values()), {}))
            same = prop if prop in columns else None
            if same and matches(same) == len(values):
                result['properties'].append((name, prop, 'kept', False))
                continue
            other = next((c for c in columns if c != prop and c not in props and matches(c) == len(values)), None)
            if other:
                result['properties'].append((name, prop, f'kept, now {target}.{other}', False))
                continue
            converted = [c for c in ([same] if same else columns)
                         if paired and all(str(comparable(r.get(c))) == str(comparable(values[pk])) for pk, r in paired.items())]
            if converted and len(paired) == len(values):
                result['properties'].append((name, prop, f'kept, type converted in {target}.{converted[0]}', False))
                continue
            moved = elsewhere(values.values(), old_columns)
            if moved:
                result['properties'].append((name, prop, f'values now in {moved} (check they stay with the right record)', False))
                continue
            gone = len(values) - (matches(same) if same else 0)
            sample = []
            for pk, value in values.items():
                now = paired.get(pk, {}).get(same) if same else None
                if pk not in paired:
                    sample.append(f'{show(value)} -> record gone')
                elif not same or comparable(now) != comparable(value):
                    sample.append(f'{show(value)} -> {show(now) if same else "property gone"}')
                if len(sample) == 3:
                    break
            result['properties'].append((name, prop, f'LOST {gone} of {len(values)} values: {"; ".join(sample)}', True))
            result['lost'].append(f'{name}.{prop}')

    for (name, prop), edge in old['edges'].items():
        if not edge['pairs']:
            continue
        destination = edge['destination']
        left, right = rows.get(name, {}), rows.get(destination, {})
        new_name, new_destination = entities.get(name), entities.get(destination)
        wanted = [(left.get(a), right.get(b)) for a, b in edge['pairs']]
        available = {}
        for (source, relation), other in new['edges'].items():
            if source == new_name and other['destination'] == new_destination:
                available[relation] = other['pairs']
            elif source == new_destination and other['destination'] == new_name:
                available[f'{source}.{relation}'] = {(a, b) for b, a in other['pairs']}
        best, kept = None, 0
        for relation, pairs in sorted(available.items(), key=lambda item: item[0] != prop):
            count = sum(1 for pair in wanted if pair in pairs)
            if count > kept:
                best, kept = relation, count
        if kept == len(wanted):
            label = 'kept' if best == prop else f'kept as {best}'
            result['relationships'].append((name, prop, f'{label} ({kept} links)', False))
        else:
            result['relationships'].append((name, prop, f'LOST {len(wanted) - kept} of {len(wanted)} links', True))
            result['lost'].append(f'{name}.{prop}')

    known = {(entities[e], p) for e in old['model'] if entities[e] for p in next(iter(old['records'][e].values()), {})}
    renamed = {line[2].split()[-1] for line in result['properties'] if line[2].startswith('kept, now')}
    for entity, records in new['records'].items():
        for prop in next(iter(records.values()), {}):
            if (entity, prop) in known or f'{entity}.{prop}' in renamed:
                continue
            found = Counter(comparable(r.get(prop)) for r in records.values())
            top = ', '.join(f'{show(v)} x{n}' for v, n in found.most_common(3))
            result['added'].append(f'{entity}.{prop}: {len(found)} distinct value(s) over {len(records)} rows ({top})')
    return result


# ---- running the migration --------------------------------------------------

def swift_files(paths):
    files = []
    for path in map(Path, paths):
        files += sorted(path.rglob('*.swift')) if path.is_dir() else [path]
    if not files:
        raise ValueError('no Swift files given')
    return [str(f.resolve()) for f in files]


def launcher(args, sources):
    text = '\n'.join(Path(f).read_text(errors='replace') for f in sources)
    touch = []
    if args.open:
        expression = args.open
    elif args.schema:
        plan = f'migrationPlan: {args.plan}.self, ' if args.plan else ''
        expression = (f'try ModelContainer(for: Schema(versionedSchema: {args.schema}.self), {plan}'
                      'configurations: ModelConfiguration(url: url))')
        touch.append(f'for model in {args.schema}.models {{ try touch(model, context) }}')
    elif args.models:
        types = ', '.join(f'{m.strip()}.self' for m in args.models.split(','))
        plan = f'migrationPlan: {args.plan}.self, ' if args.plan else ''
        expression = f'try ModelContainer(for: Schema([{types}]), {plan}configurations: ModelConfiguration(url: url))'
        touch += [f'try touch({m.strip()}.self, context)' for m in args.models.split(',')]
    elif re.search(r'func\s+makeContainer\s*\(\s*url', text):
        expression = 'try makeContainer(url: url)'
    else:
        raise ValueError('say how the app opens its store: --schema, --models or --open')
    touch += [f'try touch({m.strip()}.self, context)' for m in (args.fetch or '').split(',') if m.strip()]
    return f'''import Foundation
import SwiftData

@main struct MigrationCheckLauncher {{
    static func touch<T: PersistentModel>(_ type: T.Type, _ context: ModelContext) throws {{
        _ = try context.fetch(FetchDescriptor<T>())
    }}
    static func main() {{
        let url = URL(fileURLWithPath: CommandLine.arguments[1])
        do {{
            let container = {expression}
            let context = ModelContext(container)
            _ = context
            {chr(10).join("            " + line for line in touch).strip()}
            print("MIGRATION_CHECK_OPENED")
        }} catch {{
            print("MIGRATION_CHECK_FAILED \\(error)")
            exit(3)
        }}
    }}
}}
'''


def copy_store(store, folder):
    folder.mkdir(parents=True)
    target = folder / store.name
    for suffix in ('', '-wal', '-shm'):
        source = store.with_name(store.name + suffix)
        if source.is_file():
            shutil.copy2(source, str(target) + suffix)
    support = store.parent / f'.{store.stem}_SUPPORT'
    if support.is_dir():
        shutil.copytree(support, folder / support.name)
    return target


def failure_lines(output):
    """The parts of Core Data's long error dump that say why."""
    found = []
    for pattern in (r'MIGRATION_CHECK_FAILED (.{0,200})', r'NSLocalizedDescription=([^,}\n]{0,200})',
                    r'NSLocalizedFailureReason=([^,}\n]{0,200})', r'reason=([^,}\n]{0,200})',
                    r'NSCocoaErrorDomain Code=(\d+ "[^"]*")', r'(Fatal error:.{0,200})',
                    r'(missing attribute values on mandatory[^,}\n]{0,100})', r'entity=(\w+), attribute=(\w+)'):
        for match in re.findall(pattern, output):
            text = ' '.join(match) if isinstance(match, tuple) else match
            if text.strip() and text.strip() not in found:
                found.append(text.strip())
    return found[:8]


def check(args):
    store = Path(args.store).resolve()
    if not store.is_file():
        raise ValueError(f'no such store: {store}')
    sources = swift_files(args.sources)
    work = Path(tempfile.mkdtemp(prefix='migrate-check-'))
    (work / 'MigrationCheckLauncher.swift').write_text(launcher(args, sources))
    binary = work / 'migrate'
    build = subprocess.run(['xcrun', 'swiftc', '-parse-as-library', str(work / 'MigrationCheckLauncher.swift'),
                            *sources, '-o', str(binary)], capture_output=True, text=True, timeout=900)
    if build.returncode:
        errors = [line for line in build.stderr.splitlines() if 'error:' in line][:15]
        raise ValueError('the model files did not compile on their own:\n' + '\n'.join(errors or [build.stderr[-1500:]]))
    original = copy_store(store, work / 'before')
    migrated = copy_store(store, work / 'after')
    try:
        run = subprocess.run([str(binary), str(migrated)], capture_output=True, text=True, timeout=600)
        output, code = run.stdout + run.stderr, run.returncode
    except subprocess.TimeoutExpired:
        output, code = 'the migration did not finish within 10 minutes', 1
    old = read_store(original)
    opened = code == 0 and 'MIGRATION_CHECK_OPENED' in output
    report = {'opened': opened, 'work': work, 'code': code, 'output': output,
              'counts': {name: len(rows) for name, rows in old['records'].items()}}
    if opened:
        report.update(compare(old, read_store(migrated)))
    return report


def render(report):
    out = []
    if not report['opened']:
        how = f"crashed (signal {-report['code']})" if report['code'] < 0 else 'threw an error'
        out.append(f'VERDICT: FAILS TO OPEN. Opening the old store with the new models {how}.')
        out += [f'   {line}' for line in failure_lines(report['output'])] or [report['output'][-800:]]
        out.append('Users with this store cannot launch past container creation. The original file was not changed.')
        out.append('Records at risk: ' + ', '.join(f'{k} {v}' for k, v in report['counts'].items()))
    else:
        lost = report['lost'] or report['rows_lost']
        out.append(f"VERDICT: {'OPENS BUT LOSES DATA' if lost else 'all stored data survived'}")
        if report['lost']:
            out.append('   lost: ' + ', '.join(report['lost']))
        if report['rows_lost']:
            out.append('   records missing: ' + ', '.join(report['rows_lost']))
        out += ['', 'Records (old -> new):']
        for name, target, before, after in report['rows']:
            renamed = f' -> {target}' if target and target != name else ''
            out.append(f'   {name}{renamed}: {before} -> {after}')
        out += ['', 'Stored properties:']
        out += [f'   {e}.{p}: {text}' for e, p, text, _ in report['properties']]
        if report['relationships']:
            out += ['', 'Relationships:'] + [f'   {e}.{p}: {text}' for e, p, text, _ in report['relationships']]
        if report['added']:
            out += ['', 'New properties (check that any backfill actually filled them):'] + [f'   {a}' for a in report['added']]
    out += ['', 'This is one store on macOS: it cannot show failures that need data your store lacks (duplicates,',
            'nils, large rows) or CloudKit behaviour. Repeat with a store from every shipped version.',
            f"Copies for inspection: {report['work']}/before and {report['work']}/after"]
    return '\n'.join(out)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--store', required=True, help='a store written by the old app version')
    parser.add_argument('sources', nargs='+', help='the NEW model files (and migration plan), or folders of them')
    parser.add_argument('--schema', help='newest VersionedSchema type, for example SchemaV3')
    parser.add_argument('--plan', help='SchemaMigrationPlan type')
    parser.add_argument('--models', help='comma-separated model types, for apps without VersionedSchema')
    parser.add_argument('--open', help="Swift expression returning the container; 'url' is the store copy")
    parser.add_argument('--fetch', help='model types to fetch after opening')
    args = parser.parse_args()
    try:
        report = check(args)
    except (OSError, ValueError, sqlite3.Error, zlib.error, subprocess.SubprocessError) as error:
        print(f'error: {error}', file=sys.stderr)
        return 2
    print(render(report))
    if not report['opened']:
        return 3
    return 1 if report['lost'] or report['rows_lost'] else 0


if __name__ == '__main__':
    sys.exit(main())
