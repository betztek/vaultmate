# Parity gap report

How closely VaultMate's own code path (parser, `TaskManager`, saver, checkbox, editor) matches
Obsidian Tasks on the Tasks-parity goldens. Produced by `test/parity/vaultmate_parity_test.dart`
with `PARITY_REPORT=<file>`; raw results in this folder.

| Operation | Before (`jb` 50edee2, 207 cases) | After (214 cases) |
|---|---|---|
| parse | 20/44 | 49/51 |
| serialize-roundtrip | 2/23 | 23/23 |
| toggle | 1/84 | 78/84 |
| set-status | 1/24 | 22/24 |
| edit | 1/32 | 27/32 |
| **all** | **25/207** | **199/214** |

Before = VaultMate 1.9.0 as merged into `jb`. After = the Tasks port wired in (this PR).
The 7 extra cases came from VaultMate's own parser tests (Tasks-parity PR #4).

## What the before run confirmed (fork issue #3's hypotheses)

- Global filter and tags moved behind the description on every save (`#task Foo` → `Foo #task`).
- Fields written in VaultMate's order (➕ ✅ ❌ 📅 🛫 ⏳ 🔁), not Tasks' (🔁 ➕ 🛫 ⏳ 📅 ❌ ✅).
- Status symbols collapsed: any non-space checkbox read as done; `[/]`, `[-]`, custom symbols
  written back as `[x]`.
- `TaskManager.setStatus` wrote no ✅/❌; the done date was only set by the inbox cubit.
- Recurrence only with ⏳, from ⏳ only, dropping 📅/🛫; most rule texts (`every 2 weeks`,
  `on the last Friday`, `when done`) unsupported; `every month` from Jan 31 overflowed.
- No 🆔/⛔/🏁/block link handling; list markers and indentation not kept.

## Remaining divergences (after)

All listed in `test/parity/expected-divergences.json`; the test fails if one starts matching.

| Case | Why |
|---|---|
| `edit-create-from-checkbox-without-filter` | DECISIONS.md #14 |
| `edit-create-from-checkbox-without-filter-created` | DECISIONS.md #14 |
| `edit-create-from-list-item` | DECISIONS.md #14 |
| `edit-create-from-plain-text` | DECISIONS.md #14 |
| `edit-on-completion` | #12 |
| `parse-invalid-date` | DECISIONS.md #16 |
| `parse-reminder-time-in-description` | DECISIONS.md #12 |
| `set-status-done-keeps-existing-done-date` | #11 |
| `set-status-unknown-symbol` | #11 |
| `toggle-global-filter-missing` | DECISIONS.md #14 |
| `toggle-global-filter-missing-undone` | DECISIONS.md #14 |
| `toggle-global-filter-missing-unknown-status` | DECISIONS.md #14 |
| `toggle-list-item-becomes-checkbox` | DECISIONS.md #14 |
| `toggle-on-completion-delete-non-recurring` | DECISIONS.md #15 |
| `toggle-plain-line-becomes-checkbox` | DECISIONS.md #14 |

`DECISIONS.md #n` = intentional, explained in `docs/DECISIONS.md`. `#11`, `#12` = fork issues
(feature gaps in VaultMate's UI).
