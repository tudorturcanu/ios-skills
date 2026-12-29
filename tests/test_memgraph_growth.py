import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'ios-memory-growth' / 'scripts'))
import memgraph_growth as growth


def heap(screens):
    return f'''Identifier:      Demo
Load Address:    0x100000000

   COUNT      BYTES       AVG   CLASS_NAME                  TYPE    BINARY
   =====      =====       ===   ==========                  ====    ======
     {screens}        {screens * 32}      32.0   Screen                      Swift   Demo
       1         32      32.0   Registry                    Swift   Demo
      40    2097152   52428.8   Swift._ContiguousArrayStorage<Swift.UInt8>   Swift   libswiftCore.dylib
'''


TREE = '''Tracing: <Screen 0x10> [32]

Found 2 roots referencing: <Screen 0x10> [32]

    2 <Screen 0x10> [32]
      1 <Token 0x20> [32]    +16: __strong owner 0x20
      + 1 <Registry 0x30> [32]    +24: __strong tokens 0x30
      +   1 Region Demo __DATA __common: 'static Registry.shared' 0x40
      1 <Cell 0x50> [32]    +16: __weak screen 0x50
        1 Region Demo __DATA __common: 'cell' 0x60
'''


class Parsing(unittest.TestCase):
    def test_heap_table(self):
        process, classes = growth.parse_heap(heap(2))
        self.assertEqual(process, 'Demo')
        self.assertEqual(classes['Screen'], (2, 64, 'Demo'))

    def test_app_is_the_executable_not_the_bundle_identifier(self):
        text = 'Path:            /x/Demo.app/Demo\n' + heap(2).replace('Identifier:      Demo', 'Identifier:      com.example.demo')
        self.assertEqual(growth.parse_heap(text)[0], 'Demo')

    def test_chain_prefers_strong_path_to_an_app_global(self):
        branch = growth.best_branch(growth.parse_tree(TREE), 'Demo')
        self.assertEqual(growth.chain_text(branch),
                         'static Registry.shared -> Registry.tokens -> Token.owner -> Screen')

    def test_long_chain_starts_at_the_first_app_object(self):
        def node(label, binary=''):
            return {'label': label, 'field': '', 'raw': f'<{label} 0x1> [32]  {binary}  '}
        branch = [node('Screen', 'Demo'), node('Center'), node('Manager', 'Demo')] + [node(f'S{i}') for i in range(8)]
        self.assertEqual(growth.chain_text(branch, 'Demo', {'Screen', 'Manager'}),
                         '(system objects) -> Manager -> Center -> Screen')

    def test_allocation_frames_keep_app_code_innermost_first(self):
        history = 'ALLOC 0x1-0x2 [size=32]:  0x1 (dyld) start | 0x2 (Demo) main | 0x3 (Demo) Screen.start() | 0x4 (libswiftCore.dylib) swift_allocObject'
        self.assertEqual(growth.allocation_frames(history, 'Demo'), [('0x3', 'Screen.start()'), ('0x2', 'main')])


class Comparison(unittest.TestCase):
    def runner(self, command):
        tool, arguments = command[0], command[1:]
        if tool == 'heap':
            if '-addresses=all' in arguments:
                return '0x10: Screen (32 bytes)\n0x11: Screen (32 bytes)\n'
            return heap(2 if arguments[0] == 'before' else 10)
        if tool == 'leaks':
            return TREE if arguments[0].startswith('--traceTree') else 'no leaks'
        raise RuntimeError('no stack logs')

    def test_report_names_holder_and_pace_and_leaves_steady_types_out(self):
        report = growth.analyse('before', 'after', cycles=[2, 10], runner=self.runner)
        text = growth.render(report)
        self.assertIn('## Screen: 2 -> 10 (+8)  1 per cycle', text)
        self.assertIn('held by: static Registry.shared -> Registry.tokens -> Token.owner -> Screen', text)
        self.assertIn('Did not grow, so not a per-cycle leak in this comparison: Registry', text)
        self.assertIn('No allocation stacks', text)

    def test_wrong_image_is_an_error_not_an_empty_result(self):
        with self.assertRaisesRegex(ValueError, 'Binaries seen'):
            growth.analyse('before', 'after', images=['Other'], runner=self.runner)


if __name__ == '__main__':
    unittest.main()
