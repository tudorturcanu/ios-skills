import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'ios-deeplink-doctor' / 'scripts'))
from aasa_match import evaluate, lint

APP = 'ABCDE12345.com.example.app'


def opens(components, path, **extra):
    aasa = {'applinks': {'details': [{'appIDs': [APP], 'components': components}], **extra}}
    return evaluate(aasa, 'https://example.com' + path, set())['opens'] == APP


class AasaMatchTests(unittest.TestCase):
    def test_first_match_wins(self):
        rules = [{'/': '/help/web/*', 'exclude': True}, {'/': '/help/*'}]
        self.assertTrue(opens(rules, '/help/a'))
        self.assertFalse(opens(rules, '/help/web/a'))

    def test_absent_query_item_is_empty(self):
        rules = [{'?': {'preview': '*'}, 'exclude': True}, {'/': '*'}]
        self.assertFalse(opens(rules, '/a'))
        warnings = lint({'applinks': {'details': [{'appIDs': [APP], 'components': rules}]}})
        self.assertTrue(any('EXCLUDES EVERY URL' in w for w in warnings))

    def test_required_query_value_and_repeats(self):
        rules = [{'/': '/o', '?': {'t': '?*'}}]
        self.assertTrue(opens(rules, '/o?t=a&t=b'))
        self.assertFalse(opens(rules, '/o'))
        self.assertFalse(opens(rules, '/o?t=a&t='))

    def test_variables_and_case(self):
        rules = [{'/': '/$(lang)-$(region)/$(food)'}]
        extra = {'substitutionVariables': {'food': ['taco']}}
        self.assertTrue(opens(rules, '/en-US/taco', **extra))
        self.assertFalse(opens(rules, '/xx-US/taco', **extra))
        self.assertFalse(opens(rules, '/en-US/Taco', **extra))
        self.assertTrue(opens(rules, '/en-US/Taco', defaults={'caseSensitive': False}, **extra))

    def test_legacy_paths(self):
        aasa = {'applinks': {'details': [{'appID': APP, 'paths': ['NOT /a/b', '/a/*']}]}}
        self.assertEqual(evaluate(aasa, 'https://example.com/a/c', set())['opens'], APP)
        self.assertIsNone(evaluate(aasa, 'https://example.com/a/b', set())['opens'])


if __name__ == '__main__':
    unittest.main()
