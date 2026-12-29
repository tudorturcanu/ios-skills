# Tool-backed skills: with and without, 2026-12-29

The [earlier comparison](../heldout/RESULTS.md) found no measured advantage: its tasks were a few small source files with one seeded defect, which a model finds unaided. This round uses larger artifacts and compares three rewritten skills that each run a bundled checker.

## Results

Defects found (universal links: URLs answered correctly). Claude Sonnet and Claude Haiku through Claude Code subagents, one run per cell.

| Task | Sonnet, no skill | Sonnet, skill | Haiku, no skill | Haiku, skill |
| --- | --- | --- | --- | --- |
| String Catalogs, 34 defects | 32 | 33 | 26 | 30 |
| Compiled app, 12 problems | 12 | 12 | 10 | **8** |
| Universal links, 50 URLs | 50 | 50 | 47 | 50 |
| Second compiled app, 12 problems (after the fix) | 12 | 12 | 5 | 7 |

Reproduce the table with `python3 score.py`.

"Not in key" findings: the Haiku catalog runs reported 4 (no skill) and 3 (skill) translations that look like real word errors the key did not plant; they were not reviewed by a fluent speaker. The Haiku no-skill run on the second app reported one extra ATS host.

## What it shows

- **Stronger model: close to no difference.** Sonnet was at or near the maximum without any skill. One extra catalog defect in one run is within noise.
- **Cheaper model: usually better, not reliably.** Haiku gained on catalogs, links and the second app, and lost on the first app.
- **A checker can narrow attention.** On the first app, Haiku with the skill reported only what the script printed and missed four problems it found without the skill. The skill now says the script is a floor, and the script gained those four checks. That app no longer tests either change; the second app does.
- **The checker alone is incomplete.** Before the models add anything, it found 21 of 34 catalog defects (first version) and 3 of 12 problems in the second app.
- **No saving in tokens.** Skill runs used about as many tokens as runs without, sometimes more (between 59k and 185k per run). Wall-clock time was mixed.

## One rule both got wrong

A query item absent from a URL counts as an empty string ([WWDC19 session 717](https://developer.apple.com/videos/play/wwdc2019/717/)), so `"?": {"preview": "*"}` with `"exclude": true` turns off every universal link. In a development task with that rule, Sonnet without a skill answered that 19 URLs open the app; none do. The first draft of that task's answer key made the same mistake. The link skill now states the rule and the matcher warns about it. This was a development task, so it is an observation, not a held-out result.

## Method and limits

- Tasks and answer keys were written by separate agents told not to read the skills or tools. The same model family wrote the tasks and did the reviews.
- The catalog, link and first app runs used the skills in `tested-version/` (the app skill: `tested-version/app-store-audit`). The second app used `tested-version/app-store-audit-round2`.
- After the first round the checkers gained more rules (runtime tokens, Markdown links, changed numbers, shadowed link rules, extension settings). On the same catalogs the catalog checker alone now finds 28 of 34. Those rules were written after seeing these tasks, so that figure is not held-out, and the current catalog and link skills have not been rerun on a fresh task.
- Runs were told to stay inside their own folder, away from the answer keys, but nothing enforced it.
- One run per cell. No statistical claim. Scoring matches on file, key, locale, or on bundle and item; wording of the findings was not graded.
- Only three of the thirteen skills were reworked.
