import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'swiftdata-migration-checker' / 'scripts'))
import migrate_check


def store(records, renamed=None, edges=None):
    model = {name: {'renamed_from': (renamed or {}).get(name, name)} for name in records}
    return {'model': model, 'records': records, 'edges': edges or {}}


NOTES = {1: {'title': 'alpha', 'rating': 3}, 2: {'title': 'beta', 'rating': 4}}


def outcome(new_records, **options):
    return migrate_check.compare(store({'Note': NOTES}), store(new_records, **options))


class Compare(unittest.TestCase):
    def test_unchanged_data_survives(self):
        result = outcome({'Note': NOTES})
        self.assertEqual((result['lost'], result['rows_lost']), ([], []))

    def test_rename_that_copies_values_is_not_a_loss(self):
        result = outcome({'Note': {k: {'heading': v['title'], 'rating': v['rating']} for k, v in NOTES.items()}})
        self.assertEqual(result['lost'], [])
        self.assertIn(('Note', 'title', 'kept, now Note.heading', False), result['properties'])

    def test_rename_that_drops_values_is_a_loss(self):
        result = outcome({'Note': {k: {'heading': '', 'rating': v['rating']} for k, v in NOTES.items()}})
        self.assertEqual(result['lost'], ['Note.title'])

    def test_type_conversion_keeps_the_value(self):
        result = outcome({'Note': {k: {'title': v['title'], 'rating': str(v['rating'])} for k, v in NOTES.items()}})
        self.assertEqual(result['lost'], [])

    def test_merged_records_are_reported(self):
        result = outcome({'Note': {1: NOTES[1]}})
        self.assertEqual(result['rows_lost'], ['Note'])
        self.assertIn('Note.title', result['lost'])

    def test_lost_links_are_reported(self):
        folders = {1: {'name': 'work'}}
        link = {('Note', 'folder'): {'destination': 'Folder', 'pairs': {(1, 1), (2, 1)}}}
        empty = {('Note', 'folder'): {'destination': 'Folder', 'pairs': set()}}
        records = {'Note': NOTES, 'Folder': folders}
        result = migrate_check.compare(store(records, edges=link), store(records, edges=empty))
        self.assertEqual(result['lost'], ['Note.folder'])


class Launcher(unittest.TestCase):
    def options(self, **values):
        base = dict(open=None, schema=None, plan=None, models=None, fetch=None)
        return type('Args', (), {**base, **values})()

    def test_versioned_schema_uses_the_plan(self):
        code = migrate_check.launcher(self.options(schema='SchemaV2', plan='Plan'), [])
        self.assertIn('Schema(versionedSchema: SchemaV2.self), migrationPlan: Plan.self', code)

    def test_needs_to_be_told_how_the_store_opens(self):
        with self.assertRaises(ValueError):
            migrate_check.launcher(self.options(), [])


if __name__ == '__main__':
    unittest.main()
