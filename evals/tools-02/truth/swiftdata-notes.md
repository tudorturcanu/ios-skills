# How truth.json was observed

Environment: macOS 27.3 (26C62), Xcode 27.3 (27C47), Swift 6.4.4, swiftc default language mode, arm64.

## Method

1. `gen/build.sh` compiles `old/Models.swift` + `gen/sNN/seed.swift`, writes `old.store`, checkpoints it into a single file (journal_mode=DELETE). It compiles `new/Models.swift` + `new/Store.swift` + `gen/sNN/check.swift`, which calls `makeContainer`, fetches the models and prints them. Rerunning it replaces the stores with new ones (row ids differ).
2. `gen/run.sh 8` migrates 8 fresh copies of each shipped `old.store`. All 8 printed results were identical for every scenario. Store dumps were identical too, except s07, where the new Author rows get their ids in a different order (same links).
3. A second build of each checker with another module name and `-O` gave the same printed result for all 12.
4. `gen/verify.py` compares `old.store` with the migrated copy in SQLite, record by record (matched on Z_PK), for every attribute and relationship declared in `old/Models.swift` (it asserts that none is missed). It writes `truth.json`. For opens=false, it relies on the runtime result.
5. Each `old.store` was also reopened with its old schema and all entities fetched.
6. Controls (`work/controls/`): one change to the new code, to confirm the cause.

## Scoring conventions used

- A record that disappears takes its values with it: every property of a removed or merged record that had a value counts as lost.
- A lost link is listed from both sides (`A.b` and `B.a`).
- Moved, renamed or converted values that are still attached to the record are not lost (Int to Double, String into a related entity).
- nil replaced by a default ("" in s02 and s11) is not a loss.

## Results

| id | outcome | observed | control |
|----|---------|----------|---------|
| s01 | loss | `journal` is nil on all 6 workouts (4 had notes). BodyMeasurement table gone (5 rows); Store.swift lists only Workout.self. Log: "Persistent History (1) has to be truncated due to the following entities being removed". | c1: `originalName: "comment"` keeps all 4 notes. c2: adding BodyMeasurement.self keeps all 5 rows. |
| s02 | preserved | Albums, captions, stars (now Double), places and all album links present in the new locations. | |
| s03 | loss | `amountMinorUnits` = 0 on all 10 expenses. The ids saved in willMigrate never match in didMigrate. An earlier experiment printed the same x-coredata URI on both sides with a lookup that still missed. | c3: keying the dictionary by `spentAt` keeps the amounts. |
| s04 | does not open | Code 134110, "Validation error missing attribute values on mandatory destination attribute" (countryCode). | c6: `var countryCode: String?` opens. |
| s05 | preserved | 12 enrolments, instructor links, 3 nil badge numbers and both "Ada Roth" rows present. | |
| s06 | loss | 6 notes have no labels; 0 Label rows; ZTAG dropped. `sizeInBytes` = 0 on 3 attachments. An orphaned Z_2TAGS join table stays in the file but points at no rows, so it is not counted as data. | |
| s07 | preserved | Every non-nil authorName is the linked Author.name (4 authors, 7 books); 2 nil stay without author; shelves intact. | |
| s08 | does not open | `SwiftDataError.unknownDataStoreSchema`, Code 134504 "Cannot use staged migration with an unknown model version". V1 lacks `retiredAt`. | c4: adding `retiredAt` to V1 opens. |
| s09 | loss | 8 members become 6 (two pairs merge on lookupKey). 14 visits keep their member; the merged pairs had no visits. | c8: a lookupKey that differs per row keeps 8. |
| s10 | does not open | Process aborts (exit 134), uncaught NSInternalInconsistencyException "Unsupported relationship migration: A to-one's inverse to-many source must be a to-many". makeContainer never returns or throws. | c7: keeping the old models opens. |
| s11 | preserved | Tag links, locations, image bytes (count and byte sum), dates present. nil summary becomes "". | |
| s12 | loss | All 11 playlist/track links gone (new join table is empty). Artist links intact. | c5: also putting `originalName: "tracks"` on Playlist.entries keeps the links. |

Mix: 4 preserved (s02, s05, s07, s11), 5 silent loss (s01, s03, s06, s09, s12), 3 fail to open (s04, s08, s10).

## Points a grader could dispute

- s01, s06, s09: under a narrower convention ("lost" only for surviving records), drop `BodyMeasurement.*` (s01), `Tag.name`, `Tag.colorHex`, `Tag.notes` (s06), and all of `Member.*` (s09). `rows_lost` is unaffected. `Note.tags` in s06 stays lost.
- s06, s12: listing only one side of a lost link is arguably the same finding.
- s07: `Book.authorName` no longer exists as a column, but each value is kept as the book's `author.name`, so it is not counted.
- s09: `Member.email` counts as lost although the two dropped addresses differ from the survivors only in letter case or a trailing space.
- s01, s03, s11, s12 depend on framework behavior that the source does not show (rename identifiers, identifier equality across migration contexts, which side of a many-to-many names the join table). They were observed on this OS only and could differ on another release.
