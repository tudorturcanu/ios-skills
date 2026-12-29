import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'ios-crash-triage' / 'scripts'))
import crash_triage

UUID = '11111111-2222-3333-4444-555555555555'
INDEX = {UUID: ('/symbols/Ledger', 'arm64')}


def report(frames, exception_frames=None, inline=False):
    body = {
        'procName': 'Ledger', 'faultingThread': 0,
        'bundleInfo': {'CFBundleShortVersionString': '1.4', 'CFBundleVersion': '41'},
        'exception': {'type': 'EXC_BREAKPOINT', 'signal': 'SIGTRAP'},
        'usedImages': [{'name': 'Ledger', 'uuid': UUID.lower(), 'arch': 'arm64', 'base': 0x1000,
                        'path': '/x/Ledger.app/Ledger'}],
        'threads': [{'triggered': True, 'frames': [{'imageIndex': 0, 'imageOffset': o} for o in frames]}],
    }
    if inline:
        body['threads'][0]['frames'].insert(0, {'imageIndex': 0, 'imageOffset': frames[0], 'inline': True})
    if exception_frames:
        body['lastExceptionBacktrace'] = [{'imageIndex': 0, 'imageOffset': o} for o in exception_frames]
    return json.dumps({'bug_type': '309'}) + '\n' + json.dumps(body)


class Triage(unittest.TestCase):
    def triage(self, texts, symbols=None):
        asked = []

        def resolver(binary, arch, base, addresses):
            asked.extend(a - base for a in addresses)
            return [[('Swift runtime failure: Index out of range', '/<compiler-generated>', 0),
                     ('Cart.price(at:)', 'Cart.swift', (a - base) // 100)] for a in addresses]

        with tempfile.TemporaryDirectory() as folder:
            for number, text in enumerate(texts):
                Path(folder, f'crash-{number}.ips').write_text(text)
            results, missing, failures = crash_triage.triage(
                [folder], [], resolver=resolver, index=INDEX if symbols is None else symbols, use_spotlight=False)
        return results, missing, failures, asked

    def test_return_addresses_step_back_but_the_crash_address_does_not(self):
        results, _, _, asked = self.triage([report([500, 900])])
        self.assertEqual(asked, [500, 899])
        self.assertEqual(results[0]['site'], ('Cart.price(at:)', 'Cart.swift', 5))

    def test_exception_backtrace_replaces_the_abort_stack(self):
        results, _, _, asked = self.triage([report([500], exception_frames=[700])])
        self.assertEqual(asked, [699])
        self.assertEqual(results[0]['stack'], 'Last Exception Backtrace')

    def test_inline_duplicate_is_skipped_and_trap_kind_is_recovered(self):
        results, _, _, asked = self.triage([report([500], inline=True)])
        self.assertEqual(asked, [500])
        self.assertEqual(results[0]['messages'], ['Swift runtime failure: Index out of range'])

    def test_missing_symbols_are_reported_not_guessed(self):
        results, missing, _, asked = self.triage([report([500])], symbols={})
        self.assertIsNone(results[0]['site'])
        self.assertIn(UUID, missing)
        self.assertEqual(asked, [])
        self.assertIn('MISSING dSYM', crash_triage.render(results, [], missing))

    def test_same_failure_path_groups_together(self):
        results, _, _, _ = self.triage([report([500, 900]), report([500, 900])])
        self.assertIn('2 reports, 1 distinct', crash_triage.render(results, [], {}))

    def test_text_crash_format(self):
        text = '''Process:             Ledger [99]
Version:             1.4 (41)
Exception Type:  EXC_BREAKPOINT (SIGTRAP)

Thread 0 Crashed:
0   Ledger                        	0x0000000000001200 0x1000 + 512
1   libsystem.dylib               	0x0000000000009000 start + 4

Binary Images:
       0x1000 -        0x1fff Ledger arm64  <11111111222233334444555555555555> /x/Ledger.app/Ledger
'''
        results, _, failures, asked = self.triage([text])
        self.assertEqual((failures, asked), ([], [512]))
        self.assertEqual(results[0]['version'], '1.4')

    def test_bad_file_is_listed_and_others_still_read(self):
        results, _, failures, _ = self.triage(['not a report', report([500])])
        self.assertEqual((len(results), len(failures)), (1, 1))


if __name__ == '__main__':
    unittest.main()
