# Status

Updated: 2026-12-12

## Now

`jb` is the default branch (owner, 2026-12-11). `main` fast-forwarded to upstream 995a00a (1.9.0,
includes PR #64, the fix for upstream #63) on 2026-12-11 and merged into `jb` on 2026-12-12.
Fork CI: `.github/workflows/fork-ci.yml` (`ci-ok`) on PRs into `jb`. Parity work tracked in fork issues #2–#6.

Test baseline (`jb` with the Tasks port wired in, 2026-12-12, Flutter 3.44.7 / Dart 3.12.2): 773 passed, 3 skipped
(`test/src/screens/inbox_tasks/main_messages_test.dart`, marked `skip: true` upstream), 0 failed.

## Next

- [ ] Owner check on a device (see Owner).
- [ ] Custom statuses in the status picker (#11); On completion field in the editor (#12).
- [ ] Injectable clock (#2): done for `lib/src/core/tasks` and the done date; screens' "today" filters still use `DateTime.now()`.

### Features

- [ ] Date variables in the new-tasks file name (owner, 2026-12-22): the owner puts month and year in the
      name to keep files short, and must edit the setting every month.
  - Now: "File name for adding new tasks" (`tasksFile`) is used literally, at `app.dart:74` (widget add),
    `inbox_tasks.dart:540` (+ button) and `obsi_chat_bubble.dart:157` (AI assistant), so braces would end up
    in the name. A separate setting, "File Path Pattern", already expands `{vault}` and `{yyyy-MM}`-style
    dates (`_formatFilePathPattern`, `task_editor_cubit.dart:389`), but only after tapping "Change file" in
    the editor.
  - Proposal: move that formatter into a shared helper and use it for `tasksFile` at all three places, with
    the same `{yyyy-MM}` syntax. Resolve when the task is saved, using `clock.now()` (#2). Names without
    braces behave as today.
  - Check: a new month's file is created on the first save, but Android's `create()` doesn't make missing
    folders (`{yyyy}/{MM}.md`); an invalid pattern must not write to a wrong file; settings should preview
    the resolved name.
  - Done when: with `Tasks {yyyy-MM}.md` set, adding a task from each of the three places on either side of
    a month change writes to that month's file. Proof: new tests that pin the clock, then `flutter test`.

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

## Dead ends

- (none yet)

## Done (recent)

- 2026-12-12 Fork CI (#5): `fork-ci.yml` on `jb` only, parity suites then full suite, `ci-ok` aggregate.

- 2026-12-12 VaultMate reads and writes task lines through the Tasks port (parser, saver, checkbox, status, editor), with Tasks settings from the vault's `data.json`. Parity: 25/207 before, 199/214 after; the 15 left are listed (`test/parity/expected-divergences.json`). Goldens from Tasks-parity 817ee98 (Tasks 8.7.0).

- 2026-12-12 Dart port of Tasks 8.6.0 task-line logic (`lib/src/core/tasks/obsidian_tasks/`), matching all 207 Tasks-parity goldens (`test/parity/port_parity_test.dart`); golden sync tool (#4); `docs/DECISIONS.md`.

- 2026-12-12 Merged upstream 1.9.0 (`main` @ 995a00a) into `jb`; baseline 322/3/0. Cloud environment verified (Flutter 3.44.7 at /opt/flutter).
- 2026-12-11 CLAUDE.md aligned with dev-conventions (two PR flows, session start); this file added.
