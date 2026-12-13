# Status

Updated: 2026-12-13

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

## Blocked

- (none)

## Owner

- One-time, signed releases: add the repo secret `VAULTMATE_JB_SIGNING` (GitHub → betztek/vaultmate
  → Settings → Secrets and variables → Actions → New repository secret; value = the whole text of
  `vaultmate-jb-signing/github-secret-VAULTMATE_JB_SIGNING.txt` in the project files). Save
  `vaultmate-jb-signing/` (key, password, fingerprints) in your password manager and offline; losing it
  means no more updates. Then uninstall the old debug VaultMate JB once (different key), and install
  from https://github.com/betztek/vaultmate/releases/latest/download/vaultmate-jb.apk (allow "install
  unknown apps" for the browser once). Later builds install as updates from the same link.
- Test the Tasks-compliant build on your vault before relying on it (it changes what VaultMate
  writes). Get the APK from the link above (a PR's build: PR → Checks → Fork CI → Summary →
  Artifacts → `vaultmate-jb-<version>`, a zip with `vaultmate-jb.apk`). It installs as **VaultMate JB** next to
  the store app. In VaultMate JB: grant storage, pick the vault, set the same global filter.
  Turn off background monitoring and don't use the store app's widget while testing (both apps
  write the same files). Back up the vault or note a test file first. Then: tick a recurring
  task, untick it, tick an in-progress `[/]` task, edit a task with tags, change a due date with
  a swipe, add a task; after each, compare the line in Obsidian with what Tasks would write.
  Rollback: uninstall VaultMate JB, or install an older release from the Releases page (Android
  refuses a lower version over a newer one, so uninstall first); revert PR #13 on `jb` if the code
  is wrong. What changed: `docs/parity/GAP-REPORT.md`, `docs/DECISIONS.md` #8–25.

## Dead ends

- (none yet)

## Done (recent)

- 2026-12-13 Signed releases: every push to `jb` publishes `vaultmate-jb.apk` (release-signed, versionCode = commit count) as a GitHub Release; PR builds signed with the same key. `docs/DECISIONS.md` #27–32.

- 2026-12-12 Fork CI (#5): `fork-ci.yml` on `jb` only, parity suites then full suite, `ci-ok` aggregate.

- 2026-12-12 VaultMate reads and writes task lines through the Tasks port (parser, saver, checkbox, status, editor), with Tasks settings from the vault's `data.json`. Parity: 25/207 before, 199/214 after; the 15 left are listed (`test/parity/expected-divergences.json`). Goldens from Tasks-parity 817ee98 (Tasks 8.7.0).

- 2026-12-12 Dart port of Tasks 8.6.0 task-line logic (`lib/src/core/tasks/obsidian_tasks/`), matching all 207 Tasks-parity goldens (`test/parity/port_parity_test.dart`); golden sync tool (#4); `docs/DECISIONS.md`.

- 2026-12-12 Merged upstream 1.9.0 (`main` @ 995a00a) into `jb`; baseline 322/3/0. Cloud environment verified (Flutter 3.44.7 at /opt/flutter).
- 2026-12-11 CLAUDE.md aligned with dev-conventions (two PR flows, session start); this file added.
