# CLAUDE.md

Personal fork of [Vankir/vaultmate](https://github.com/Vankir/vaultmate) (Flutter, GPLv3).
VaultMate reads and writes the owner's real Obsidian vault: a task-line bug corrupts files that
Obsidian Tasks also reads, and a careless upstream PR lands in someone else's project. Be conservative.

Conventions: betztek/dev-conventions `CONVENTIONS.md`. This file wins where they differ.
This file and `docs/STATUS.md` live on `jb` only. They must never appear in an upstream-bound branch.

## Session start

1. `git pull`. Read `docs/STATUS.md`.
2. `flutter --version` must report 3.44.7 (cloud environment `tasks-parity` installs it at
   `/opt/flutter`). If Flutter is missing, the session runs on the wrong environment: say so under
   "Needs you" before other work.
3. Upstream drift: `git fetch https://github.com/Vankir/vaultmate main` and
   `git rev-list --count origin/main..FETCH_HEAD`. If `main` is behind, report the count and propose
   syncing (see Branch model).
4. List open PRs: `gh api 'repos/betztek/vaultmate/pulls?state=open' --jq '.[]|[.number,.title,.base.ref,.draft]|@tsv'`.
   Report each before other work. Never merge one without the owner's ask.
5. Repo hygiene: `gh api repos/betztek/vaultmate --jq .delete_branch_on_merge` must be `true`.
   List branches with commits not on `jb` and no open PR (stranded work), ignoring `main`.
   Report either under "Needs you"; don't touch other sessions' branches.
6. Propose the next step from STATUS.

## Commands

```
flutter pub get
flutter test          # report the pass/skip/fail count
```

Cloud sessions only run tests. No APK/AAB/iOS builds here.

## Branch model

| Branch | Purpose | Rules |
|---|---|---|
| `jb` (default) | Personal integration branch. | Changes arrive by PR. Never the base of a `feat/*` branch. |
| `main` | Mirrors upstream `Vankir/vaultmate` `main`. | No commits of its own. Only fast-forwarded from upstream. |
| `feat/<name>` | One focused, upstream-bound change. | Cut from `main`. No CLAUDE.md, no personal tweaks, no unrelated cleanup. |
| `claude/<topic>` | Session work for `jb` (docs, parity tests, personal tweaks). | Cut from `jb`, PR into `jb`. |

- Syncing: the owner taps Sync fork on `main` in GitHub, or approves Claude fast-forwarding it
  (`git push origin FETCH_HEAD:main`, fast-forward only). Then `main` reaches `jb` through a PR that
  merges `main` into a session branch cut from `jb`. Never rebase `jb`: it is the default branch.
- Before starting a `feat/*` branch, sync `main` with upstream first.
- Before handing off a `feat/*` branch, check `git diff main...feat/<name>` contains nothing personal
  (CLAUDE.md, `docs/STATUS.md`, tweaks from `jb`).
- Upstream's own docs (constitution principle IV, RELEASE_PROCESS.md) describe a `develop` branch and
  `feature/*` / `bugfix/*` names, but upstream has no `develop` branch and merges PRs straight into
  `main`. Follow actual practice (PRs target `main`) and mention the branch naming if the maintainer asks.

## Git

Two flows, by where the work is going (owner, 2026-12-11):

- Into `jb` (session work): one branch per session, cut from `jb`. After the first pushed commit,
  open a draft PR: `gh api repos/betztek/vaultmate/pulls -f title=<intent> -f head=<branch> -f base=jb
  -f body=<done when + proof command> -F draft=true`. A one-commit change gets a normal PR instead.
  Done and checks pass: mark it ready (`gh api -X POST repos/betztek/vaultmate/pulls/<n>/ccr/ready_for_review`)
  and ask the owner to approve. Claude merges after approval with a merge commit
  (`gh api -X PUT repos/betztek/vaultmate/pulls/<n>/merge -f merge_method=merge`), never locally, then
  confirms GitHub deleted the head branch.
- Upstream to Vankir (`feat/*`): the owner opens those PRs in the GitHub UI. Claude pushes the branch
  and drafts the PR title and description (what changed, why, linked issue, how it was tested, any
  constitution deviation called out). Claude never opens a PR against `Vankir/vaultmate`.
- No CI on the fork yet (betztek/vaultmate#5), so the owner's approval is the only gate. Once a
  workflow defines a `ci-ok` job, merge only with `ci-ok` green on the PR's current head.
- Commit messages: `feat:` / `fix:` / `chore:` / `docs:` (constitution, RELEASE_PROCESS.md). Keep the
  `Claude-Session:` trailer on `jb`-bound commits; drop it from upstream-bound ones if the owner asks.

## Upstream etiquette

- Upstream uses spec-kit: `.specify/`, `specs/`, `.claude/skills/speckit-*`.
- Read `.specify/memory/constitution.md` before any upstream work and follow it.
- Features go through spec-kit (`/speckit-specify` → `/speckit-plan` → `/speckit-tasks` → `/speckit-implement`).
  Small fixes don't need a spec.
- Constitution points that commonly bite a contributor PR:
  - Bug fixes need a regression test that fails before the fix and passes after.
  - Features must work on both iOS and Android, or the PR must call out the platform gap and fallback.
  - Changes to task read/write logic must consider both home-screen widget code paths.
  - No new dependencies without a concrete, current justification; stay within `flutter_bloc`/`provider`.
  - No analytics/telemetry; anything sending vault content off-device must be opt-in.
  - Parser/serializer changes must stay compatible with Obsidian Tasks / NoteTask / Reminder formats.

## Testing discipline

- Red-green TDD for any logic change: write the test, run it and show the owner it fails for the
  expected reason (paste the failure), then implement until it passes.
- Never edit or delete an existing test to make it pass without telling the owner why first.
- Run the full `flutter test` before every push. Report the pass/skip/fail count against the baseline
  in `docs/STATUS.md`.
- Parity goldens (`test/parity/`, once added) come from betztek/Tasks-parity and are never hand-edited.

## Working agreements

- The owner works from a phone. Claude runs every command and does all git work. Replies open with a
  numbered "Needs you" list when the owner must act. Ask for approvals as short yes/no lists; letter sets
  of proposals (A, B, C).
- Before starting a task, state its "done when" and the command that proves it. Report the command and
  its output as evidence.
- Keep each change scoped to what was asked. Note other problems you find; don't fix them unasked.
- Plan first for anything non-trivial; get the owner's OK before implementing.
- Anything only the owner can do goes in `docs/STATUS.md` → Owner, with steps.
- Owner answers that matter later go into a file, marked `(owner, YYYY-MM-DD)`.
- When the owner corrects you, propose a CLAUDE.md update so the correction sticks.

## Status

`docs/STATUS.md` is the only task list. Any commit that finishes or advances an item updates it in the
same commit. No status in this file.

## Environment quirks

- `gh pr …` and other GraphQL `gh` commands are refused. Use `gh api repos/…` (REST).
- Cross-fork compare (`compare/main...Vankir:vaultmate:main`) is refused by the proxy, and
  `gh api repos/Vankir/vaultmate/…` is out of scope. Fetch upstream with git and compare locally.
- Sessions can't push tags or delete remote branches.
- `.gitignore` ignores dotdirs except `.specify/` and `.claude/`.
