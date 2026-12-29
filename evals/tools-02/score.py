#!/usr/bin/env python3
"""Score the retained outputs against the answer keys."""
import itertools
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent
RUNS = ['sonnet-base', 'sonnet-skill', 'haiku-base', 'haiku-skill']


def load(path):
    return json.loads((ROOT / path).read_text())


truth, groups = load('truth/crash.json'), load('truth/crash-groups.json')
group_of = {report: number for number, group in enumerate(groups) for report in group}
for run in RUNS:
    answer = load(f'outputs/crash-{run}.json')
    lines = sum(Path(answer[k]['file']).name == v['file'] and answer[k]['line'] == v['line']
                for k, v in truth.items() if k in answer)
    wrong = sum((answer[a]['group'] == answer[b]['group']) != (group_of[a] == group_of[b])
                for a, b in itertools.combinations(sorted(truth), 2))
    print(f'crash     {run:14}lines {lines}/{len(truth)}  '
          f"groups {len({v['group'] for v in answer.values()})} (key {len(groups)}), pairs differing {wrong}")

truth = load('truth/swiftdata.json')
for run in RUNS:
    answer = load(f'outputs/swiftdata-{run}.json')
    right = sum(answer[k]['opens'] == v['opens'] and set(answer[k]['lost']) == set(v['lost'])
                and set(answer[k]['rows_lost']) == set(v['rows_lost']) for k, v in truth.items() if k in answer)
    print(f'swiftdata {run:14}{right}/{len(truth)}')

truth = load('truth/memory.json')
accepted = {}
for row in truth + load('truth/memory-alternates.json'):
    accepted.setdefault(row['type'], set()).add((row['file'], row['line']))
wanted = {row['type'] for row in truth}
for run in RUNS:
    got = {row['type']: (row['file'].split('input/source/')[-1], row['line'])
           for row in load(f'outputs/memory-{run}.json')}
    lines = sum(got[name] in accepted[name] for name in wanted & set(got))
    print(f'memory    {run:14}classes {len(wanted & set(got))}/{len(wanted)}  '
          f'extra {len(set(got) - wanted)}  cause lines {lines}/{len(wanted)}')
