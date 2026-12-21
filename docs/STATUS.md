# Status

Updated: 2026-12-21

## Now

`jb` is the default branch (owner, 2026-12-11). `main` fast-forwarded to upstream 995a00a (1.9.0,
includes PR #64, the fix for upstream #63) on 2026-12-11 and merged into `jb` on 2026-12-12.
Fork CI: `.github/workflows/fork-ci.yml` (`ci-ok`) on PRs into `jb`. Parity work tracked in fork issues #2–#6.

Upstream drift (checked 2026-12-21): upstream `main` is at a47dd80 (1.9.3+121), 24 commits ahead of
our `main` (995a00a); our `main` has no commits of its own, so a fast-forward works. Upstream's 24
commits: perf timing (`PerfTiming`, #79/#80), widget reload loop fix (#81), tasks loading loop fix
(#72), subscription entitlement/price (#77/#84), release signing CI (#76). None touch date logic.
A trial merge of a47dd80 into `jb` (discarded) conflicts in 2 files, both from upstream's perf timing
meeting the Tasks port:
- `lib/src/core/tasks/task_manager.dart`: imports (keep `changed_files_storage.dart` and
  `perf/perf_timing.dart`), and `loadTasks` (keep jb's `readTasksSettingsFromVault` block, then
  upstream's `PerfTiming.log` call).
- `lib/src/core/tasks/task_worker.dart`: upstream splits `Parser.readTasks` into `readAsString` +
  `Parser.parseTasks`; keep the split but pass jb's `tasksSettings:` and `autoDetectFormat:` to
  `parseTasks` (it already takes both).
Estimate 30–60 min including the full suite.

Test baseline (`jb` with the Tasks port wired in, 2026-12-12, Flutter 3.44.7 / Dart 3.12.2): 773 passed, 3 skipped
(`test/src/screens/inbox_tasks/main_messages_test.dart`, marked `skip: true` upstream), 0 failed.

## Next

- [ ] Owner check on a device (see Owner).
- [ ] Sync `main` to upstream a47dd80 (owner approval), then merge it into `jb` via a `claude/` branch and
      PR, resolving the 2 conflicts in Now. Done when: `jb` contains a47dd80 and `flutter test` passes
      (baseline 773/3/0 plus upstream's new tests).
- [ ] PR #15 (signed JB releases): `apk` check fails on head c3b6dbe while `ci-ok` is green. Find why
      `apk` fails, and check whether `ci-ok` should depend on `apk`.
- [ ] Custom statuses in the status picker (#11); On completion field in the editor (#12).
- [ ] Injectable clock (#2): done for `lib/src/core/tasks` and the done date. Still `DateTime.now()` (2026-12-21):
      `lib/src/core/tasks/obsidian_tasks/rrule/rrule.dart:114` (default dtstart, inside the port),
      `inbox_tasks_cubit.dart:189,322,374` (today filter, leave-Today guard, notification scheduling),
      `lib/main.dart:26`, `notification_manager.dart`, `vault_monitor_service.dart`. The 3 left in
      `task_manager.dart` are wall-clock timing/ids and stay.
- [ ] Possible bug, unconfirmed: `lib/main.dart:26` sets `forDateOnly: DateTime.now()` once at startup, so
      "today" may go stale if the app stays alive past midnight. Present in upstream 1.9.3 too; a
      candidate `fix/*` upstream PR if reproduced.
- [ ] Open question for owner: upstream-bound branch prefix. CLAUDE.md says `feat/<name>`; upstream
      itself uses `fix/*` for fixes (#72–#84). Proposal: `fix/<name>` for fixes, `feat/<name>` for features.

## Blocked

- (none)

## Owner

- Test the Tasks-compliant build on your vault before relying on it (it changes what VaultMate
  writes). Get the APK: open the PR (or a `jb` commit) on GitHub → Checks → Fork CI → Summary →
  Artifacts → `vaultmate-jb-<sha>` (a zip; open it in Files and tap `app-debug.apk`; allow
  "install unknown apps" for your browser/Files once). It installs as **VaultMate JB** next to
  the store app. In VaultMate JB: grant storage, pick the vault, set the same global filter.
  Turn off background monitoring and don't use the store app's widget while testing (both apps
  write the same files). Back up the vault or note a test file first. Then: tick a recurring
  task, untick it, tick an in-progress `[/]` task, edit a task with tags, change a due date with
  a swipe, add a task; after each, compare the line in Obsidian with what Tasks would write.
  Rollback: uninstall VaultMate JB; revert PR #13 on `jb` if the code is wrong. What changed:
  `docs/parity/GAP-REPORT.md`, `docs/DECISIONS.md` #8–25.
- Delete the leftover remote branch `ccr-8dab500d-8acgm0` (fully merged into `jb`; sessions can't delete
  remote branches): GitHub → betztek/vaultmate → Branches → trash icon next to it.

## Dead ends

- (none yet)

## Done (recent)

- 2026-12-21 Checked fork vs upstream 1.9.3: `jb` 773/3/0; upstream #63 closed by PR #64 (in 1.9.0, on `jb`).

- 2026-12-12 Fork CI (#5): `fork-ci.yml` on `jb` only, parity suites then full suite, `ci-ok` aggregate.

- 2026-12-12 VaultMate reads and writes task lines through the Tasks port (parser, saver, checkbox, status, editor), with Tasks settings from the vault's `data.json`. Parity: 25/207 before, 199/214 after; the 15 left are listed (`test/parity/expected-divergences.json`). Goldens from Tasks-parity 817ee98 (Tasks 8.7.0).

- 2026-12-12 Dart port of Tasks 8.6.0 task-line logic (`lib/src/core/tasks/obsidian_tasks/`), matching all 207 Tasks-parity goldens (`test/parity/port_parity_test.dart`); golden sync tool (#4); `docs/DECISIONS.md`.

- 2026-12-12 Merged upstream 1.9.0 (`main` @ 995a00a) into `jb`; baseline 322/3/0. Cloud environment verified (Flutter 3.44.7 at /opt/flutter).
- 2026-12-11 CLAUDE.md aligned with dev-conventions (two PR flows, session start); this file added.
