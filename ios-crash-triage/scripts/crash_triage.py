#!/usr/bin/env python3
"""Symbolicate and group iOS crash reports.

Reads .ips (JSON) and .crash (text) reports, finds each app image's dSYM by UUID,
resolves app frames with atos, and prints one section per group of reports that
share a failure signature. Read-only; needs Xcode's atos and dwarfdump.
"""
import argparse
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

ATOS_LINE = re.compile(r'^(?P<symbol>.*?) \(in (?P<image>[^)]*)\)(?: \((?P<file>[^()]*(?:\([^()]*\))?[^()]*):(?P<line>\d+)\))?(?: \+ \d+)?$')
TERMINATION_CODES = {
    0x8badf00d: 'watchdog: the app exceeded a system time limit (launch, resume, suspend, or a background task)',
    0xc00010ff: 'thermal: terminated because of a thermal event',
    0xdead10cc: 'held a file lock or SQLite lock on a shared container while being suspended',
    0xbaadca11: 'PushKit: a VoIP push did not report a call',
    0xbad22222: 'VoIP app resumed too often',
    0xdeadfa11: 'user force quit an unresponsive app',
}


def parse_ips(text):
    decoder = json.JSONDecoder()
    remaining = text.lstrip('\ufeff \t\r\n')
    documents = []
    while remaining:
        item, end = decoder.raw_decode(remaining)
        documents.append(item)
        remaining = remaining[end:].lstrip()
    if not documents or not all(isinstance(d, dict) for d in documents):
        raise ValueError('not an .ips report')
    report = documents[-1]
    meta = documents[0] if len(documents) > 1 else {}
    images = report.get('usedImages') or []

    def frames(raw):
        result = []
        for frame in raw or []:
            if frame.get('inline') is True:
                continue  # Same address as the next real frame; atos -i expands it again.
            index, offset = frame.get('imageIndex'), frame.get('imageOffset')
            image = images[index] if isinstance(index, int) and 0 <= index < len(images) else {}
            result.append({'image': image.get('name') or '?', 'path': image.get('path') or '',
                           'uuid': (image.get('uuid') or '').upper(), 'arch': image.get('arch'),
                           'base': image.get('base'), 'offset': offset, 'symbol': frame.get('symbol')})
        return result

    threads = report.get('threads') or []
    faulting = report.get('faultingThread')
    if not isinstance(faulting, int) or not 0 <= faulting < len(threads):
        triggered = [i for i, t in enumerate(threads) if t.get('triggered')]
        faulting = triggered[0] if len(triggered) == 1 else None
    messages = []
    for entries in (report.get('asi') or {}).values():
        messages += [str(e) for e in entries]
    reason = report.get('exceptionReason') or {}
    if reason.get('composed_message'):
        messages.insert(0, reason['composed_message'])
    bundle = report.get('bundleInfo') or {}
    return {
        'process': report.get('procName'),
        'version': bundle.get('CFBundleShortVersionString') or meta.get('app_version'),
        'build': bundle.get('CFBundleVersion') or meta.get('build_version'),
        'os': meta.get('os_version') or (report.get('osVersion') or {}).get('train'),
        'bug_type': str(meta.get('bug_type') or report.get('bug_type') or ''),
        'exception': report.get('exception') or {},
        'termination': report.get('termination') or {},
        'messages': messages,
        'faulting_thread': faulting,
        'frames': frames(threads[faulting].get('frames')) if faulting is not None else [],
        'exception_frames': frames(report.get('lastExceptionBacktrace')),
        'other_threads': [(i, frames(t.get('frames'))) for i, t in enumerate(threads) if i != faulting],
        'jetsam_processes': report.get('processes') if isinstance(report.get('processes'), list) else None,
        'page_size': (report.get('memoryStatus') or {}).get('pageSize'),
    }


def parse_text(text):
    """Apple's translated .crash format, as Xcode Organizer and Console export it."""
    def header(name):
        match = re.search(rf'^{name}:\s*(.+)$', text, re.M)
        return match.group(1).strip() if match else None

    images = {}
    for match in re.finditer(r'^\s*0x([0-9a-fA-F]+)\s*-\s*0x([0-9a-fA-F]+)\s+\+?(\S+)\s+(\S+)\s+<([0-9a-fA-F-]+)>\s+(.*)$', text, re.M):
        base, end, name, arch, uuid, path = match.groups()
        if len(uuid) == 32:
            uuid = f'{uuid[:8]}-{uuid[8:12]}-{uuid[12:16]}-{uuid[16:20]}-{uuid[20:]}'
        images[int(base, 16)] = {'end': int(end, 16), 'image': name, 'arch': arch, 'uuid': uuid.upper(), 'path': path}

    threads, current = {}, None
    for line in text.splitlines():
        heading = re.match(r'^(Last Exception Backtrace|Thread (\d+)(?: Crashed)?(?: name)?):', line)
        if heading:
            current = 'exception' if heading.group(2) is None else int(heading.group(2))
            threads.setdefault(current, [])
            continue
        frame = re.match(r'^(\d+)\s+(.+?)\s+0x([0-9a-fA-F]+)\s+(.*)$', line)
        if frame and current is not None:
            address = int(frame.group(3), 16)
            load = re.match(r'^0x([0-9a-fA-F]+) \+ (\d+)', frame.group(4))
            if load:
                base = int(load.group(1), 16)
            else:
                base = next((b for b, i in images.items() if b <= address <= i['end']), None)
            image = images.get(base, {})
            threads[current].append({'image': frame.group(2).strip(), 'path': image.get('path', ''),
                                     'uuid': image.get('uuid', ''), 'arch': image.get('arch'), 'base': base,
                                     'offset': address - base if base is not None else None,
                                     'symbol': None if load else frame.group(4)})
    crashed = re.search(r'^Thread (\d+) Crashed', text, re.M) or re.search(r'^Triggered by Thread:\s*(\d+)', text, re.M)
    faulting = int(crashed.group(1)) if crashed else None
    if not images and not threads:
        raise ValueError('not a crash report: no threads or binary images')
    version = header('Version')
    split = re.match(r'(\S+)(?: \((.+)\))?', version) if version else None
    message = re.findall(r'^(?:Termination Reason|Application Specific Information):\s*\n?(.+)$', text, re.M)
    code = re.search(r'Code[: ]+0x([0-9a-fA-F]+)', header('Termination Reason') or '')
    return {
        'process': (header('Process') or '').split(' [')[0] or None,
        'version': split.group(1) if split else None, 'build': split.group(2) if split else None,
        'os': header('OS Version'), 'bug_type': '',
        'exception': {'type': (header('Exception Type') or '').split(' (')[0], 'subtype': header('Exception Subtype')},
        'termination': {'indicator': header('Termination Reason'),
                        'code': int(code.group(1), 16) if code else None},
        'messages': message, 'faulting_thread': faulting,
        'frames': threads.get(faulting, []), 'exception_frames': threads.get('exception', []),
        'other_threads': [(i, f) for i, f in sorted(threads.items(), key=str) if i not in (faulting, 'exception')],
        'jetsam_processes': None, 'page_size': None,
    }


def parse(text):
    if text.lstrip('\ufeff \t\r\n').startswith('{'):
        return parse_ips(text)
    return parse_text(text)


def run(command):
    return subprocess.run(command, capture_output=True, text=True, timeout=300).stdout


def index_symbols(roots):
    """Map image UUID to (DWARF binary, arch) for every dSYM below the given folders."""
    index = {}
    for root in roots:
        root = Path(root)
        if not root.exists():
            raise ValueError(f'no such symbols folder: {root}')
        bundles = [root] if root.suffix == '.dSYM' else sorted(root.rglob('*.dSYM'))
        for bundle in bundles:
            for binary in sorted(bundle.glob('Contents/Resources/DWARF/*')):
                for uuid, arch in re.findall(r'UUID: ([0-9A-F-]{36}) \(([^)]+)\)', run(['xcrun', 'dwarfdump', '--uuid', str(binary)])):
                    index[uuid] = (str(binary), arch)
    return index


def spotlight(uuid):
    if not shutil.which('mdfind'):
        return None
    for bundle in run(['mdfind', f"com_apple_xcode_dsym_uuids == '{uuid}'"]).splitlines():
        found = index_symbols([bundle]) if bundle.endswith('.dSYM') else index_symbols([Path(bundle)])
        if uuid in found:
            return found[uuid]
    return None


def atos(binary, arch, base, addresses):
    """Return, per address, the inline chain as a list of (symbol, file, line), innermost first."""
    chains = []
    for address in addresses:
        output = run(['xcrun', 'atos', '-arch', arch, '-o', binary, '-l', hex(base), '-i', hex(address)])
        chain = []
        for line in output.splitlines():
            match = ATOS_LINE.match(line.strip())
            if match:
                chain.append((match['symbol'], match['file'], int(match['line']) if match['line'] else None))
        chains.append(chain)
    return chains


def is_app_frame(frame, index):
    if frame['uuid'] in index:
        return True
    path = frame['path']
    if '/CoreSimulator/Volumes/' in path or path.startswith(('/System/', '/usr/')) or '/RuntimeRoot/' in path:
        return False
    return '.app/' in path and not frame['image'].startswith('libswift')


def symbolicate(frames, index, return_addresses_from, resolver, missing):
    """Resolve app frames. Frames at or after return_addresses_from hold return addresses:
    step back one byte so the line is the call, not the statement that follows it."""
    resolved = []
    for position, frame in enumerate(frames):
        if not is_app_frame(frame, index) or frame['base'] is None or frame['offset'] is None:
            continue
        if frame['uuid'] not in index:
            missing[frame['uuid']] = (frame['image'], frame['arch'])
            resolved.append({'position': position, 'image': frame['image'], 'chain': [],
                             'offset': frame['offset']})
            continue
        binary, arch = index[frame['uuid']]
        address = frame['base'] + frame['offset']
        if position >= return_addresses_from:
            address -= 1
        chain = resolver(binary, frame['arch'] or arch, frame['base'], [address])[0]
        resolved.append({'position': position, 'image': frame['image'], 'chain': chain,
                         'offset': frame['offset']})
    return resolved


def source_entries(resolved):
    """(symbol, file, line) for every app frame that has real source, innermost first."""
    return [entry for frame in resolved for entry in frame['chain']
            if entry[1] and entry[2] and not entry[1].startswith('<compiler')]


def short(symbol):
    return re.sub(r'^(specialized |thunk for |partial apply for )+', '', symbol)


def jetsam_summary(report):
    page = report['page_size'] or 16384
    victims = [p for p in report['jetsam_processes'] if p.get('reason')]
    largest = max(report['jetsam_processes'], key=lambda p: p.get('rpages', 0), default=None)
    lines = []
    for process in victims:
        lines.append(f"killed: {process.get('name')} reason={process['reason']} "
                     f"footprint={process.get('rpages', 0) * page / 1048576:.0f} MB")
    if largest:
        lines.append(f"largest process: {largest.get('name')} {largest.get('rpages', 0) * page / 1048576:.0f} MB "
                     '(not necessarily the victim)')
    return lines


def analyse(name, report, index, resolver, missing):
    exception = report['exception']
    kind = ' '.join(filter(None, [exception.get('type'), f"({exception['signal']})" if exception.get('signal') else None]))
    result = {'report': name, 'process': report['process'], 'version': report['version'], 'build': report['build'],
              'kind': kind or ('jetsam' if report['jetsam_processes'] is not None else 'unknown'),
              'messages': [m for m in report['messages'] if m.strip()], 'site': None, 'path': [], 'notes': []}
    if exception.get('subtype'):
        result['notes'].append(f"subtype: {exception['subtype']}")
    termination = report['termination']
    code = termination.get('code')
    if code in TERMINATION_CODES:
        result['notes'].append(f'termination code 0x{code:x}: {TERMINATION_CODES[code]}')
    if termination.get('indicator'):
        result['notes'].append(f"termination: {termination.get('namespace', '')} {termination['indicator']}".replace('  ', ' '))
    for detail in termination.get('details') or []:
        result['notes'].append(f'termination detail: {detail}')
    if report['jetsam_processes'] is not None:
        result['notes'] += jetsam_summary(report)
        result['signature'] = ('jetsam', tuple(result['notes']))
        return result

    if report['exception_frames']:
        # An uncaught exception: the abort stack only shows how the process ended.
        resolved = symbolicate(report['exception_frames'], index, 0, resolver, missing)
        result['stack'] = 'Last Exception Backtrace'
    else:
        resolved = symbolicate(report['frames'], index, 1, resolver, missing)
        result['stack'] = f"thread {report['faulting_thread']}"
    # Optimised builds drop the runtime message from the report, but the dSYM keeps the
    # trap kind as an artificial inlined frame.
    traps = [symbol for frame in resolved[:1] for symbol, _, _ in frame['chain']
             if symbol.startswith('Swift runtime failure')]
    result['messages'] = traps + result['messages']
    entries = source_entries(resolved)
    if not entries and not report['exception_frames']:
        for number, frames in report['other_threads']:
            resolved = symbolicate(frames, index, 0 if number == 'exception' else 1, resolver, missing)
            if source_entries(resolved):
                result['notes'].append(f'no app source on the faulting thread; thread {number} has app frames')
                break
        entries = source_entries(resolved)
    result['path'] = entries
    if entries:
        result['site'] = entries[0]
        if len(entries) > 1 and entries[0] == entries[1]:
            result['notes'].append('recursion: the same frame repeats down the stack')
    elif resolved:
        result['notes'].append('app frames unresolved; image+offset: ' +
                               ', '.join(f"{f['image']}+{f['offset']}" for f in resolved[:4]))
    else:
        result['notes'].append('no app frames on the failing stack')
    functions = []
    for symbol, _, _ in entries:
        if not functions or functions[-1] != short(symbol):
            functions.append(short(symbol))
    message = re.sub(r'0x[0-9a-fA-F]+|\d+', 'N', result['messages'][0].split('\n')[0]) if result['messages'] else ''
    result['signature'] = (result['process'], exception.get('type'), message, tuple(functions[:6]))
    if not entries:
        result['signature'] += (name,)
    return result


def source_line(sources, version, file, line):
    roots = [path for key, path in sources if key in (None, version)]
    for root in roots:
        for candidate in sorted(Path(root).rglob(Path(file).name)):
            text = candidate.read_text(errors='replace').splitlines()
            if 0 < line <= len(text):
                return text[line - 1].strip()
    return None


def render(results, sources, missing):
    groups = {}
    for result in results:
        groups.setdefault(result['signature'], []).append(result)
    out = [f'{len(results)} reports, {len(groups)} distinct failure signatures', '']
    ordered = sorted(groups.values(), key=lambda g: (-len(g), g[0]['report']))
    for number, group in enumerate(ordered, 1):
        first = group[0]
        out.append(f"== {chr(64 + number) if number <= 26 else number}: {first['kind']} "
                   f"({len(group)} report{'s' if len(group) > 1 else ''})")
        for message in first['messages'][:3]:
            out.append(f'   message: {message.strip()[:400]}')
        for note in first['notes']:
            out.append(f'   {note}')
        for result in group:
            where = 'unresolved'
            if result['site']:
                symbol, file, line = result['site']
                where = f'{file}:{line}  {short(symbol)}'
            label = f"{result['version']} ({result['build']})" if result['version'] else 'version unknown'
            out.append(f"   {result['report']}  {label}  {where}")
        shown = set()
        for result in group:
            if not result['path'] or result['version'] in shown:
                continue
            shown.add(result['version'])
            out.append(f"   app frames of {result['report']} [{result.get('stack')}], innermost first:")
            previous = None
            for symbol, file, line in result['path'][:8]:
                if (symbol, file, line) == previous:
                    continue
                previous = (symbol, file, line)
                code = source_line(sources, result['version'], file, line)
                out.append(f'      {file}:{line}  {short(symbol)}' + (f'\n         > {code[:200]}' if code else ''))
        out.append('')
    for uuid, (image, arch) in sorted(missing.items()):
        out.append(f'MISSING dSYM: {image} {arch} UUID {uuid}. Frames from it are unresolved; '
                   'get the dSYM from the archive of that exact build.')
    out += ['Signatures group reports by exception, message and app call path. Two groups can share one defect',
            '(same helper, different callers) and one group can hide two (same line, different bad input):',
            'read the code before naming root causes.']
    return '\n'.join(out)


def collect(paths):
    files = []
    for path in map(Path, paths):
        if path.is_dir():
            files += sorted(p for p in path.rglob('*') if p.suffix in ('.ips', '.crash'))
        else:
            files.append(path)
    if not files:
        raise ValueError('no .ips or .crash reports found')
    return files


def triage(paths, symbols, sources=(), resolver=atos, index=None, use_spotlight=True):
    index = dict(index) if index is not None else index_symbols(symbols)
    results, missing, failures, loaded = [], {}, [], []
    for path in collect(paths):
        try:
            loaded.append((path, parse(path.read_text(errors='replace'))))
        except (OSError, ValueError) as error:
            failures.append(f'{path.name}: {error}')
    if use_spotlight:
        wanted = {f['uuid'] for _, r in loaded for f in r['frames'] + r['exception_frames']
                  if f['uuid'] and f['uuid'] not in index and is_app_frame(f, index)}
        for uuid in wanted:
            found = spotlight(uuid)
            if found:
                index[uuid] = found
    for path, report in loaded:
        results.append(analyse(path.name, report, index, resolver, missing))
    return results, missing, failures


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('reports', nargs='+', help='report files or folders')
    parser.add_argument('--symbols', action='append', default=[],
                        help='folder searched for dSYMs (an .xcarchive works); repeatable')
    parser.add_argument('--source', action='append', default=[], metavar='[VERSION=]DIR',
                        help='show source lines; give one per shipped version, for example 1.4=path')
    parser.add_argument('--json', action='store_true', help='one JSON object per report')
    args = parser.parse_args()
    sources = []
    for value in args.source:
        version, separator, folder = value.partition('=')
        sources.append((version, folder) if separator else (None, value))
    try:
        results, missing, failures = triage(args.reports, args.symbols, sources)
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        print(f'error: {error}', file=sys.stderr)
        return 2
    if args.json:
        for result in results:
            result.pop('signature')
            print(json.dumps(result))
    else:
        print(render(results, sources, missing))
    for failure in failures:
        print(f'could not read {failure}', file=sys.stderr)
    return 1 if failures else 0


if __name__ == '__main__':
    sys.exit(main())
