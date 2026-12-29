#!/usr/bin/env python3
"""Compare two memory graphs and show what keeps the growing objects alive.

Takes two .memgraph files (or two live process IDs) captured at the same idle
point after fewer and more repetitions of one interaction. Lists the app's types
whose instance count grew and, for each, the chain of references that holds an
instance. Read-only; needs Apple's heap, leaks and malloc_history tools.
"""
import argparse
import re
import subprocess
import sys

HEAP_ROW = re.compile(r'^\s*(\d+)\s+(\d+)\s+[\d.]+[KMG]?\s+(.+?)\s*$')
HEAP_KIND = re.compile(r'^(?P<name>.*?)\s+(?P<kind>ObjC|Swift|C\+\+|C|CFType)\s+(?P<binary>\S+)$')
ADDRESS_ROW = re.compile(r'^(0x[0-9a-f]+): (.+?) \(([\d.]+[KMG]?)(?: bytes)?\)')
TREE_ROW = re.compile(r'^(?P<indent>[\s+!:|]*)(?P<paths>\d+) (?P<node>(?:<|0x|Region|__).*)$')


def run(command):
    result = subprocess.run(command, capture_output=True, text=True, timeout=600, errors='replace')
    if result.returncode > 1:  # leaks exits 1 when it finds leaks
        raise RuntimeError(f"{' '.join(command[:2])} failed: {result.stderr.strip()[:300]}")
    return result.stdout


def parse_heap(text):
    """Class name to (count, bytes, binary) from heap's summary table."""
    classes, process, executable, inside = {}, None, None, False
    for line in text.splitlines():
        # A simulator app's identifier is its bundle ID; the BINARY column uses the executable name.
        if line.startswith('Path:'):
            executable = line.split(':', 1)[1].strip().rsplit('/', 1)[-1]
        if line.startswith('Identifier:') or (line.startswith('Process:') and process is None):
            process = line.split()[1]
        if re.match(r'^\s*COUNT\s+BYTES', line):
            inside = True
            continue
        if inside:
            row = HEAP_ROW.match(line)
            if not row:
                continue
            rest = row.group(3)
            kind = HEAP_KIND.match(rest)
            name, binary = (kind['name'], kind['binary']) if kind else (rest, '')
            count, size = int(row.group(1)), int(row.group(2))
            previous = classes.get(name, (0, 0, binary))
            classes[name] = (previous[0] + count, previous[1] + size, binary or previous[2])
    if not classes:
        raise ValueError('heap output has no class table; is this a memory graph?')
    return executable or process, classes


def parse_addresses(text):
    found = {}
    for line in text.splitlines():
        row = ADDRESS_ROW.match(line)
        if row:
            found.setdefault(row.group(2), []).append(row.group(1))
    return found


def parse_node(text):
    """Turn one tree line into (label, field) where field is what points at the line above."""
    field = ''
    offset = re.search(r'\s\+(\d+):\s*(.*?)\s*0x[0-9a-f]+(?: -->.*)?\s*$', text)
    if offset:
        field = offset.group(2)
        text = text[:offset.start()]
    if text.startswith('Region'):
        symbol = re.search(r"'([^']*)'", text)
        label = symbol.group(1) if symbol else re.sub(r'\s+0x[0-9a-f]+.*$', '', text[len('Region '):])
    elif text.startswith('<'):
        inner = re.match(r'^<(.*) 0x[0-9a-f]+>', text)
        label = inner.group(1) if inner else text.split()[0].strip('<>')
        if 'Block' in label:
            code = re.search(r'\]\s+\S+\s+(.*?)\s*(?:\.\.\."|0x[0-9a-f]+)?\s*$', text)
            symbol = code.group(1).strip() if code else ''
            label = f'block ({symbol[:90]})' if symbol and not symbol.startswith('thunk for') else 'block'
    else:
        label = 'untyped buffer'
    return label, field


def parse_tree(text):
    """Return branches, each a list of nodes from the traced object up to a root."""
    stack, branches, started, last = [], [], False, -1
    for line in text.splitlines():
        if line.startswith('Tracing:'):
            started = True
            continue
        row = TREE_ROW.match(line) if started else None
        if not row:
            continue
        depth = len(row['indent'])
        if stack and depth <= stack[-1][0]:
            branches.append([node for _, node in stack])
            while stack and stack[-1][0] >= depth:
                stack.pop()
        label, field = parse_node(row['node'])
        address = re.search(r'0x[0-9a-f]+', row['node'])
        stack.append((depth, {'label': label, 'field': field, 'raw': row['node'],
                              'address': address.group(0) if address else None}))
    if stack:
        branches.append([node for _, node in stack])
    return branches


def compiler_cache(raw):
    """Swift runtime caches sit in the app's data segment but are not app globals."""
    return raw.startswith('Region') and bool(re.search(r'lazy protocol witness|type metadata|metadata cache|cache variable', raw, re.I))


def best_branch(branches, app):
    """Prefer strong references that end at app globals, then other globals, then anything."""
    def score(branch):
        root = branch[-1]['raw']
        weak = any(re.search(r'__weak|__unowned', node['field']) for node in branch[1:])
        kind = 3
        if compiler_cache(root):
            kind = 2
        elif root.startswith('Region') and app and root.startswith(f'Region {app} '):
            kind = 0
        elif root.startswith('Region') and 'Stack' not in root and len(branch) > 1:
            kind = 1
        elif root.startswith('Region'):
            kind = 2
        app_nodes = sum(1 for node in branch[1:] if f'  {app}  ' in node['raw'])
        return (weak, kind, -app_nodes, len(branch))
    return min(branches, key=score) if branches else []


def trim(branch, app, types=()):
    """Start a long chain at the first thing that explains it: an app object or global,
    or the timer, display link or notification center that holds it."""
    ordered = list(reversed(branch))
    if not app or len(ordered) <= 7:
        return branch, False

    def explains(node):
        if compiler_cache(node['raw']):
            return False
        return (node['label'] in types or node['raw'].startswith(f'Region {app} ')
                or node['label'].startswith(('NSTimer', 'NSNotificationCenter', 'CFNotificationCenter',
                                             'CA::Display::DisplayLink')))

    anchors = [i for i, node in enumerate(ordered[:-1]) if explains(node)]
    start = anchors[0] if anchors else len(ordered) - 6
    return list(reversed(ordered[start:])), start > 0


def chain_text(branch, app=None, types=()):
    """root -> ... -> object, naming the property that holds each step."""
    branch, trimmed = trim(branch, app, types)
    parts = []
    for node in reversed(branch):
        label = node['label']
        label = re.sub(r'^Swift\._ContiguousArrayStorage<.*>$', '[array]', label)
        label = re.sub(r'^Swift\._DictionaryStorage<.*>$', '[dictionary]', label)
        label = re.sub(r'^Swift\._SetStorage<.*>$', '[set]', label)
        field = re.sub(r'^__(strong|weak|unowned)\s+', lambda m: '' if m[1] == 'strong' else f'{m[1]} ', node['field'])
        field = '' if field.startswith(('countAndCapacity', '[capture]')) else field.split(' + ')[0]
        parts.append(f'{label}.{field}' if field and node is not branch[0] else label)
    text = ' -> '.join(parts)
    # Collapse system plumbing that says no more than its owner's name.
    text = re.sub(r'^.*?CFRunLoop\b.*?-> NSTimer\b', 'run loop -> NSTimer', text)
    text = re.sub(r'(NS|CF)NotificationCenter(\._impl)?( -> CF\w+| -> malloc in \w+| -> CFXNotificationRegistrar)+',
                  'NotificationCenter registration', text)
    text = re.sub(r' -> (malloc|calloc) in [^>]*?(?= ->)', '', text)
    text = re.sub(r' -> untyped buffer(\._block)?(?= ->)', '', text)
    return '(system objects) -> ' + text if trimmed else text


def leaked_addresses(text):
    return set(re.findall(r'<[^<>]*(?:<.*>)?[^<>]* (0x[0-9a-f]+)>', text.partition('leaked bytes')[2]))


def allocation_frames(history, app):
    """App frames of one allocation, innermost first, from malloc_history output."""
    frames = []
    for part in history.split('|'):
        match = re.search(r'(0x[0-9a-f]+) \(([^)]+)\) (.*?)\s*$', part)
        if match and match[2] == app and not match[3].startswith('thunk for'):
            frames.append((match[1], match[3].strip()))
    return frames[::-1]


def resolve_lines(frames, binary, load, resolver=run):
    """Add file:line with atos when the app binary or dSYM was given."""
    if not (binary and load and frames):
        return [name for _, name in frames][:3]
    result = []
    for address, name in frames:
        output = resolver(['xcrun', 'atos', '-o', binary, '-l', load, hex(int(address, 16) - 1)]).strip()
        source = re.search(r'\(([^()]+:\d+)\)$', output)
        symbol = output.split(' (in ')[0] if ' (in ' in output else name
        if source and source[1].endswith(':0'):
            continue  # compiler-generated
        result.append(f'{symbol} ({source[1]})' if source else symbol)
    return result[:3]


def growth(before, after):
    rows = []
    for name, (count, size, binary) in after.items():
        old_count, old_size, _ = before.get(name, (0, 0, binary))
        rows.append({'name': name, 'before': old_count, 'after': count, 'delta': count - old_count,
                     'bytes': size - old_size, 'binary': binary})
    return rows


def pace(row, cycles):
    if not cycles:
        return ''
    steps = cycles[1] - cycles[0]
    per = row['delta'] / steps
    if per >= 1:
        return f'{per:g} per cycle'
    return 'less than 1 per cycle: a bounded cache, warm-up, or an intermittent leak'


def history(runner, graph, address):
    try:
        return runner(['malloc_history', graph, address])
    except RuntimeError:
        return ''  # captured without MallocStackLogging


def analyse(before_path, after_path, images=(), cycles=None, binary=None, limit=40, runner=run):
    _, before = parse_heap(runner(['heap', before_path]))
    after_text = runner(['heap', after_path])
    process, after = parse_heap(after_text)
    app_images = set(images) or {process}
    app = next(iter(images), process)
    load = re.search(r'^Load Address:\s*(0x[0-9a-f]+)', after_text, re.M)
    load = load.group(1) if load else None
    rows = growth(before, after)
    mine = [r for r in rows if r['binary'] in app_images]
    if not mine:
        found = sorted({r['binary'] for r in rows if r['binary']})
        raise ValueError(f"no classes belong to {', '.join(sorted(app_images))}, so nothing can be compared; "
                         f"pass --image with the app's binary. Binaries seen: {', '.join(found[:40])}")
    grown = sorted((r for r in mine if r['delta'] > 0), key=lambda r: (-r['delta'], r['name']))
    steady = sorted(r['name'] for r in mine if r['delta'] <= 0)
    other = sorted((r for r in rows if r['binary'] not in app_images and r['bytes'] > 1_000_000),
                   key=lambda r: -r['bytes'])[:8]

    addresses = parse_addresses(runner(['heap', after_path, '-addresses=all'])) if grown else {}
    leaked = leaked_addresses(runner(['leaks', after_path])) if grown else set()
    for row in grown[:limit]:
        instances = addresses.get(row['name'], [])
        row['unreachable'] = sum(1 for a in instances if a in leaked)
        chains = {}
        # Sample both ends: the first instance can be a legitimately current one.
        for address in dict.fromkeys(instances[:2] + instances[-2:]):
            branches = parse_tree(runner(['leaks', f'--traceTree={address}', after_path]))
            branch = best_branch(branches, app)
            text = chain_text(branch, app, {r['name'] for r in mine}) if len(branch) > 1 else ''
            # Strip instance-specific addresses so identical paths collapse.
            key = re.sub(r'0x[0-9a-f]+', '0x…', text)
            if key in chains:
                chains[key]['seen'] += 1
                continue
            created = []
            for node in branch[:6]:
                if node['address'] and (node is branch[0] or node['label'].startswith(('block', 'NSTimer', 'CADisplayLink'))):
                    frames = allocation_frames(history(runner, after_path, node['address']), app)
                    lines = resolve_lines(frames[:6], binary, load, runner)
                    if lines and lines not in [c[1] for c in created]:
                        what = node['label'] if node is not branch[0] else 'instance'
                        created.append((what, lines))
            chains[key] = {'text': text, 'created': created, 'seen': 1}
        row['chains'] = list(chains.values())
    return {'process': process, 'grown': grown, 'steady': steady, 'other': other, 'cycles': cycles,
            'history': any(c['created'] for r in grown[:limit] for c in r.get('chains', []))}


def render(report):
    out = [f"{report['process']}: {len(report['grown'])} app types grew, {len(report['steady'])} did not", '']
    for row in report['grown']:
        note = pace(row, report['cycles'])
        out.append(f"## {row['name']}: {row['before']} -> {row['after']} (+{row['delta']}){'  ' + note if note else ''}")
        if 'chains' not in row:
            out.append('   not traced (raise --limit)')
            continue
        if row['unreachable']:
            out.append(f"   {row['unreachable']} instances are unreachable from any root (a true leak or retain cycle)")
        for chain in row['chains']:
            if chain['text']:
                out.append(f"   held by: {chain['text']}")
            else:
                out.append('   held by: nothing else found; look for a reference to itself, such as a stored '
                           'closure, timer or task that captures self')
            for what, frames in chain['created']:
                out.append(f"      {what} allocated in: {' <- '.join(frames)}")
        out.append('')
    if report['other']:
        out.append('Large growth outside app types (images, buffers, framework objects):')
        out += [f"   {r['name']}: +{r['bytes'] / 1_048_576:.1f} MB, {r['before']} -> {r['after']}" for r in report['other']]
        out.append('')
    if report['steady']:
        out.append('Did not grow, so not a per-cycle leak in this comparison: ' + ', '.join(report['steady']))
        out.append('')
    if not report['history']:
        out.append('No allocation stacks in this graph. Recapture with MallocStackLogging=1 to see where each '
                   'holder was created.')
    out += ['A chain shows one path per sampled instance, not every owner. A type can grow only because another',
            'leaked object owns it: fix the highest link that should have been released. Objects held by the same',
            'owner share one cause. Confirm each chain in the source before changing code.']
    return '\n'.join(out)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('before', help='memory graph (or PID) after fewer cycles')
    parser.add_argument('after', help='memory graph (or PID) after more cycles')
    parser.add_argument('--cycles', nargs=2, type=int, metavar=('BEFORE', 'AFTER'),
                        help='repetitions completed at each capture')
    parser.add_argument('--image', action='append', default=[],
                        help='binary whose types count as app types (default: the process name); repeatable')
    parser.add_argument('--binary', help='app executable or dSYM DWARF file, to add source lines')
    parser.add_argument('--limit', type=int, default=40, help='most growing types to trace')
    args = parser.parse_args()
    if args.cycles and args.cycles[1] <= args.cycles[0]:
        parser.error('--cycles needs the smaller count first')
    try:
        report = analyse(args.before, args.after, args.image, args.cycles, args.binary, args.limit)
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
        print(f'error: {error}', file=sys.stderr)
        return 2
    print(render(report))
    return 0


if __name__ == '__main__':
    sys.exit(main())
