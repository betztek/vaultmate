# Status

Updated: 2026-12-11

## Now

`jb` is the default branch (owner, 2026-12-11). `main` fast-forwarded to upstream 995a00a (1.9.0,
includes PR #64, the fix for upstream #63) on 2026-12-11. `jb` doesn't have those 12 commits yet.
No CI on the fork. Parity work tracked in fork issues #2–#6.

Test baseline (`main` @ a38724f, 2026-11-09, Flutter 3.44.7 / Dart 3.12.2): 311 passed, 3 skipped
(`test/src/screens/inbox_tasks/main_messages_test.dart`, marked `skip: true` upstream), 0 failed.

## Next session

1. Check the cloud environment: `flutter --version` must report 3.44.7. On 2026-12-11 a session ran on
   the wrong environment without Flutter. If missing, tell the owner which environment to select.
2. Merge `main` (995a00a) into `jb` through a PR (session branch cut from `jb`, `git merge origin/main`).
   Needs Flutter: run `flutter test` and update the baseline above.

## Next

- [ ] P2 parity consumer test (#3): start with `parse` and `serialize-roundtrip` cases, which don't need the clock.
- [ ] Fork CI (#5): `flutter test` on PRs into `jb`, aggregate `ci-ok` job.
- [ ] Injectable clock (#2): link the upstream proposal issue once posted.

## Blocked

- Date-dependent parity cases — waiting on #2.

## Owner

- (none)

## Dead ends

- (none yet)

## Done (recent)

- 2026-12-11 CLAUDE.md aligned with dev-conventions (two PR flows, session start); this file added.
