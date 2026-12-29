import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'ios-localization-audit' / 'scripts'))
from catalog_check import check


def unit(value, state='translated'):
    return {'stringUnit': {'state': state, 'value': value}}


def plural(*categories, value='%lld x'):
    return {'variations': {'plural': {c: unit(value) for c in categories}}}


def findings(source, translation, locale='de'):
    entry = {'localizations': {'en': source, locale: translation}}
    result = check({'sourceLanguage': 'en', 'strings': {'k': entry}}, [locale])
    return [(f['severity'], f['kind']) for f in result['findings']]


class CatalogCheckTests(unittest.TestCase):
    def test_reordering_with_positions_is_valid(self):
        self.assertEqual(findings(unit('%1$@ has %2$lld'), unit('%2$lld: %1$@')), [])

    def test_reordering_without_positions_crashes(self):
        self.assertIn(('crash', 'arguments'), findings(unit('%@ %lld'), unit('%lld %@')))

    def test_extra_argument_crashes(self):
        self.assertIn(('crash', 'arguments'), findings(unit('Hi %@'), unit('Hallo %@ %@')))

    def test_percent_after_number_must_be_escaped(self):
        self.assertIn(('wrong-output', 'format'), findings(unit('%lld%% done'), unit('%lld% fertig')))

    def test_percent_in_plain_text_is_fine(self):
        self.assertEqual(findings(unit('100% sure'), unit('100% sicher')), [])

    def test_russian_needs_few_and_many(self):
        self.assertIn(('wrong-output', 'plural-categories'),
                      findings(plural('one', 'other'), plural('one', 'other'), 'ru'))

    def test_korean_needs_only_other(self):
        self.assertEqual(findings(plural('one', 'other'), plural('other'), 'ko'), [])

    def test_french_many_is_optional(self):
        self.assertEqual(findings(plural('one', 'other'), plural('one', 'other'), 'fr'), [])

    def test_substitution_needs_categories(self):
        source = {**unit('%#@f@'), 'substitutions': {'f': {'argNum': 1, 'formatSpecifier': 'lld', **plural('one', 'other', value='%arg files')}}}
        target = {**unit('%#@f@'), 'substitutions': {'f': {'argNum': 1, 'formatSpecifier': 'lld', **plural('one', 'other', value='%arg x')}}}
        self.assertEqual([k for _, k in findings(source, target, 'pl')], ['plural-categories'])

    def test_missing_locale_and_draft_state(self):
        data = {'sourceLanguage': 'en', 'strings': {
            'a': {'localizations': {'en': unit('Save')}},
            'b': {'localizations': {'en': unit('Open'), 'de': unit('Öffnen', 'needs_review')}},
            'c': {'shouldTranslate': False}}}
        found = {(f['key'], f['kind']) for f in check(data, ['de'])['findings']}
        self.assertEqual(found, {('a', 'missing'), ('b', 'state')})

    def test_spanish_todo_is_not_a_placeholder(self):
        self.assertEqual(findings(unit('Show All'), unit('Mostrar todo'), 'es'), [])
        self.assertIn(('incomplete', 'placeholder'), findings(unit('Footer'), unit('TODO translate'), 'es'))

    def test_runtime_token_and_markdown_link(self):
        self.assertIn(('wrong-output', 'token'), findings(unit('Meet {plant}'), unit('Das ist {Pflanze}')))
        self.assertIn(('wrong-output', 'markdown'),
                      findings(unit('[Policy](https://x.example)'), unit('[Regeln] (https://x.example)')))

    def test_russian_one_keeps_the_number(self):
        source = plural('one', 'other', value='%lld plants')
        target = plural('one', 'few', 'many', 'other', value='%lld x')
        target['variations']['plural']['one'] = unit('one plant')
        self.assertIn(('wrong-output', 'arguments'), findings(source, target, 'ru'))


if __name__ == '__main__':
    unittest.main()
