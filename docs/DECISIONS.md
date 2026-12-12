# Decisions

Judgment calls made without the owner, for later review (owner, 2026-12-12: autonomous mode,
"decide, log question/reasoning/decision, rollback is cheap"). Newest last. Each entry:
question, decision, reasoning. Reverse any of them by saying which number.

## 2026-12-12

1. **Fix VaultMate by patching its parser, or port Tasks' task-line logic to Dart?**
   Port. `lib/src/core/tasks/obsidian_tasks/` is a faithful port of Tasks 8.6.0's `Task`,
   `TaskRegularExpressions`, emoji and Dataview serializers, `Status`/`StatusRegistry`,
   `Recurrence`/`Occurrence`, `EditableTask` and the toggle command, plus the parts of rrule.js
   2.8.1 that Tasks uses (`parseText`, `toText`, `after`). VaultMate's parser differs from Tasks
   in field order, status symbols, global-filter and tag placement, recurrence and dates
   (fork issue #3 lists them); patching each would chase Tasks forever. A port can be checked
   case by case against the goldens, and a Tasks upgrade becomes a diff of known files.
   Attribution: `NOTICE.md` (Tasks MIT, rrule BSD; both GPLv3-compatible).

2. **Where does this work land: upstream-bound `feat/*` or `jb`?**
   `jb` (PRs from `claude/*`). It changes VaultMate's behaviour substantially; whether and how
   to offer it to Vankir is the owner's call. Splitting into upstream-sized PRs later is
   possible because the port is self-contained.

3. **Injectable clock (#2): wait for the upstream proposal?**
   No. `clock` is added as a direct dependency on `jb` now; the port reads `clock.now()` for
   "today". Parity tests pin it with `withClock(Clock.fixed(today 12:00))`.

4. **Sync tool: shell script (as #4 says) or Dart?** Dart (`tool/sync_parity_goldens.dart`).
   It needs JSON parsing (schema check, id diff); a shell version would need `jq`, which
   isn't guaranteed on the owner's machines or the cloud image, and Dart is always present
   with Flutter.

5. **Goldens ref: wait for a `goldens-v1` tag?** No. Sessions can't push tags; `SOURCE`
   records the Tasks-parity commit SHA, which is exact. Sync from `main` or a SHA.

6. **Two test files (port vs VaultMate path) or one?** Two. `port_parity_test.dart` checks the
   port field by field against every golden (its divergence list should stay empty).
   `vaultmate_parity_test.dart` checks what VaultMate actually writes through its own parser,
   saver and `TaskManager`, by output lines. A failure in the first is a porting bug; in the
   second, an integration gap.

7. **Until-date recurrence (`every day until 2026-12-01`) timezone.** Upstream rrule parses
   the until date in the JS engine's local zone, so results depend on the machine's TZ (the
   goldens run in UTC). The port uses UTC dates throughout, which matches the goldens and
   avoids device-dependent output.
