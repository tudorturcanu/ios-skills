#!/usr/bin/env python3
"""Score the retained outputs against the answer keys."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent
RUNS = ['sonnet-base', 'sonnet-skill', 'haiku-base', 'haiku-skill']


def load(path):
    return json.loads((ROOT / path).read_text())


def bundle(name):
    name = name.rstrip('/')
    return name.split('.app/', 1)[1] if '.app/' in name else name


def keys(task, rows):
    if task == 'loc':
        return {(r['file'].split('/h-loc-')[-1], r['key'], r['locale']) for r in rows}
    return {(bundle(r['bundle']), r['item'].split('NSPrivacyAccessedAPICategory')[-1]) for r in rows}


for task in ('loc', 'store', 'link'):
    truth = load(f'truth/{task}.json')
    for run in RUNS:
        output = load(f'outputs/{task}-{run}.json')
        if task == 'link':
            right = sum(output.get(url) == app for url, app in truth.items())
            print(f'{task:6}{run:14}{right}/{len(truth)}')
        else:
            want, got = keys(task, truth), keys(task, output)
            print(f'{task:6}{run:14}{len(want & got)}/{len(want)}  not in key: {len(got - want)}')

# Second app task, run after the checker and skill were updated. Items are unique, so match on
# the item name alone (one run reported bundle identifiers instead of paths).
ALIASES = {'CFBundleURLSchemes': 'CFBundleURLTypes'}


def item(row):
    name = row['item'].split('NSPrivacyAccessedAPICategory')[-1].split('.')[-1]
    return ALIASES.get(name, name)


want = {item(r) for r in load('truth/store2.json')}
for run in RUNS:
    got = {item(r) for r in load(f'outputs/store2-{run}.json')}
    print(f'store2 {run:14}{len(want & got)}/{len(want)}  not in key: {len(got - want)}')
