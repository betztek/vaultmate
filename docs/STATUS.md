# Status

Updated: 2026-12-11

## Now

`jb` is the default branch (owner, 2026-12-11). `main` is at a38724f, 12 commits behind upstream
`Vankir/vaultmate` (1.9.0 released 2026-12-11; includes PR #64, the fix for upstream #63).
No CI on the fork. Parity work tracked in fork issues #2–#6.

Test baseline (`main` @ a38724f, 2026-11-09, Flutter 3.44.7 / Dart 3.12.2): 311 passed, 3 skipped
(`test/src/screens/inbox_tasks/main_messages_test.dart`, marked `skip: true` upstream), 0 failed.

## Next session

1. Check the cloud environment: `flutter --version` must report 3.44.7. On 2026-12-11 a session ran on
   the wrong environment without Flutter. If missing, tell the owner which environment to select.
2. Sync `main` with upstream (owner: Sync fork, or approve a fast-forward), then merge `main` into `jb`
   through a PR. Re-run `flutter test` and update the baseline above.

## Next

- [ ] P2 parity consumer test (#3): start with `parse` and `serialize-roundtrip` cases, which don't need the clock.
- [ ] Fork CI (#5): `flutter test` on PRs into `jb`, aggregate `ci-ok` job.
- [ ] Injectable clock (#2): link the upstream proposal issue once posted.

## Blocked

- Date-dependent parity cases — waiting on #2.

## Owner

- [ ] Sync `main`: GitHub → betztek/vaultmate → branch `main` → Sync fork → Update branch. Or tell Claude "fast-forward main".

## Dead ends

- (none yet)

## Done (recent)

- 2026-12-11 CLAUDE.md aligned with dev-conventions (two PR flows, session start); this file added.
