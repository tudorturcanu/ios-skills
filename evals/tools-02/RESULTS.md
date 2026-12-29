# Crash, memory and migration skills: with and without, 2026-12-29

Three more skills now run a bundled script: `ios-crash-triage`, `ios-memory-growth` and `swiftdata-migration-checker`. Each was compared with no skill on a new task built from real artifacts: crash reports and dSYMs from a simulator app, memory graphs from a second app, and SwiftData stores written by twelve old schemas.

**The skills did not make the answers more accurate.** Without them the models ran `atos`, `heap` and `leaks`, or wrote their own migration harness, and got the same results. The measured gain is that Haiku finished sooner and used fewer tokens.

## Results

One run per cell, Claude Sonnet and Claude Haiku through Claude Code subagents. Time and tokens are for the whole run.

| Task | Sonnet, no skill | Sonnet, skill | Haiku, no skill | Haiku, skill |
| --- | --- | --- | --- | --- |
| Crash reports: file and line, 34 | 34 | 34 | 34 | 34 |
| SwiftData upgrades: outcome and what is lost, 12 | 12 | 12 | 12 | 12 |
| Memory: growing classes and cause line, 10 | 10 | 10 | 9 | 9 |

| Time, tokens | Sonnet, no skill | Sonnet, skill | Haiku, no skill | Haiku, skill |
| --- | --- | --- | --- | --- |
| Crash reports | 45 s, 110k | 33 s, 91k | 167 s, 156k | 69 s, 87k |
| SwiftData upgrades | 103 s, 100k | 72 s, 107k | 227 s, 143k | 108 s, 106k |
| Memory | 41 s, 114k | 38 s, 95k | 129 s, 137k | 72 s, 102k |

Reproduce the first table with `python3 score.py`.

- **Crash grouping.** The key counts one shared helper with two callers as one defect. Three runs split it in two, which is defensible; only Haiku with the skill matched all 11 groups.
- **Memory.** Both Haiku runs left out the same class, an in-memory history that they judged intentional. The task author had marked it as arguable.

## The scripts on their own

| Task | Script alone |
| --- | --- |
| Crash reports | 34 of 34 files and lines |
| SwiftData upgrades | 12 of 12 (the key was also made by running each migration) |
| Memory | 10 of 10 growing classes, no extras, after the fix below |

## What the test found wrong in the scripts

- The memory script reported "0 app types grew" on the simulator app: it matched classes against the bundle identifier, not the executable name. It now uses the executable name, and stops with an error when no class matches. **This was fixed before the memory runs, using this task's graphs.**
- Its reference chains ran through dozens of UIKit internals. They now start at the first app object, timer or notification center. This was changed after the runs and not retested with a model.

## Method and limits

- Tasks and keys were written by separate agents told not to read the skills. The same model family wrote the tasks and did the work.
- The scripts were written against small programs made for that purpose, before the tasks existed. Runs used `tested-version/`.
- Runs were told to stay inside their own folder, but nothing enforced it. Several ran at once on one Mac, so times are rough.
- Crash reports and memory graphs come from the iOS 27.3 simulator. Migrations were run on macOS 27.3, not on iOS.
- These tasks have a shell, Xcode and complete inputs. They do not show how the skills do without those.
- The memory graphs are not kept here because they record local paths. `memory-capture/capture.sh` rebuilds them.
- Nearly every cell is at the maximum, so these tasks cannot separate the conditions on accuracy.
