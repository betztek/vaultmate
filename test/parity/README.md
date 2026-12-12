# Parity tests

Goldens in `parity-cases.json` come from [betztek/Tasks-parity](https://github.com/betztek/Tasks-parity),
which runs real Obsidian Tasks code on case inputs. `SOURCE` records which commit and Tasks version
they came from. **Never hand-edit `parity-cases.json`.** If a golden looks wrong, fix the case in
Tasks-parity, regenerate there, and re-sync.

| File | What |
|---|---|
| `parity_harness.dart` | Golden loader (refuses unknown `schema_version`), strict divergence rules, diffs |
| `parity_harness_test.dart` | Tests for the harness itself |
| `port_parity_test.dart` | The Dart port of Tasks (`lib/src/core/tasks/obsidian_tasks/`) against every golden, field by field |
| `port-divergences.json` | Known divergences of the port (should stay empty) |
| `vaultmate_parity_test.dart` | VaultMate's own code path (parser, `TaskManager`, saver, checkbox, editor) against every golden, by file content |
| `expected-divergences.json` | Known divergences of the VaultMate path, each with a reason and an issue or decision |

## Divergence lists

`{ "divergences": [ { "id": "<case id>", "reason": "...", "issue": "#n" } ] }`. Strict rules
(Tasks-parity `docs/CASE-FORMAT.md` §5):

- not listed, output differs: the test fails;
- listed, output differs: the test passes and prints the reason;
- listed, output matches: the test fails ("divergence fixed, remove it");
- listed id not in the goldens: the test fails.

So the lists can only shrink, and nothing is hidden.

## Syncing goldens

Run from the repo root, never during `flutter test` (no network in tests):

```
dart run tool/sync_parity_goldens.dart main            # or a tag / commit SHA
dart run tool/sync_parity_goldens.dart --local ../Tasks-parity
```

It copies `out/parity-cases.json` byte for byte, rewrites `SOURCE`, refuses an unsupported
`schema_version`, prints added/removed/changed case ids, and warns (exit code 2) when a divergence
list names an id that no longer exists. Running it twice with the same ref changes nothing.

Then run `flutter test test/parity`, fix or list new divergences, and commit goldens, `SOURCE` and
divergence-list changes together: `chore: sync parity goldens <ref> (Tasks <version>)`.

Before/after results: `docs/parity/GAP-REPORT.md` (regenerate with `PARITY_REPORT=docs/parity/after.json flutter test test/parity/vaultmate_parity_test.dart`).
