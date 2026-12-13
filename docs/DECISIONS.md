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

## 2026-12-12 (integration)

8. **How does VaultMate's `Task` use the port?** Each Markdown task line is parsed by the port
   (`TasksTask.fromLine`); VaultMate's fields are derived from it and the parse is kept on the
   task (`Task.tasksTask`). On write only the fields the user changed are applied, and the line
   is written by the port, so everything else (global filter and tag positions, list marker,
   indentation, block link, ids, unknown text) stays byte for byte. The UI code didn't need to
   change. `lib/src/core/tasks/tasks_bridge.dart`.

9. **Which Tasks behaviour does a save follow?** The task editor's save follows Tasks' Create or
   edit task modal (`EditableTask`): the global filter goes to the front, a status change there
   sets done/cancelled dates and creates the next occurrence, unresolved ⛔ ids are dropped.
   Swipe actions (schedule today/tomorrow, remove from today) change only that date, like
   Tasks' date context menu.

10. **Checkbox and status picker.** Tapping the checkbox is Tasks' toggle (status cycle,
    done date, next occurrence, 🏁). `TaskManager.setStatus` is Tasks' set-status. The done
    date moved out of `InboxTasksCubit` into `TaskManager` (it used to be set in the UI, so
    only taps from the inbox got one). TaskNotes keep their old path.

11. **Status mapping.** Tasks' status types map to VaultMate's four: ON_HOLD and EMPTY show
    as Todo, NON_TASK as Cancelled. Picking a status keeps the current symbol if its type
    already matches, else writes the first registered status of that type (built-ins first).
    Custom-status picking is #11.

12. **VaultMate's time extensions.** `(@HH:mm)`, Reminder's `(@YYYY-MM-DD HH:mm)` and a
    leading `HH:mm ` stay in the Tasks description (Tasks sees them as text); VaultMate reads
    the time from there for notifications and hides it from the shown description. Changing
    only the time edits the token in place. `⏳ 2026-01-01 10:00` is no longer read as a
    scheduled date-time: Tasks doesn't read it and VaultMate never wrote it. Dataview
    date-times (`[scheduled:: 2023-04-14T10:20:00]`) likewise stay text, as in Tasks.

13. **Tags typed in the editor.** Kept where they were typed; tags added as chips are
    appended. (VaultMate used to move every tag after the description.)

14. **Lines Tasks doesn't treat as tasks.** Tasks' toggle command and modal accept any line;
    VaultMate lists only lines that are tasks under the global filter, like Tasks' query
    results. Those parity cases are listed as divergences, not fixed.

15. **🏁 delete on a checkbox tap removes the line,** as clicking a checkbox in Tasks does
    (`replaceTaskWithTasks` with no tasks). Tasks' toggle command leaves an empty line instead.

16. **Impossible dates** (`📅 2026-02-30`, which Tasks reads as "Invalid date") show as no date
    in VaultMate. The line keeps the original text on write unless the user sets that date.

17. **Tasks settings come from the vault.** `loadTasks` reads
    `.obsidian/plugins/<id>/data.json`, preferring the enabled plugin, the owner's fork
    (`obsidian-tasks-jb`) before official Tasks. Used: task format, removeGlobalFilter, created/
    done/cancelled date settings, recurrence placement, removeScheduledDateOnRecurrence, the
    status registry. The global filter stays VaultMate's own setting (explicit, and the widget
    reads it). A settings change forces a full reload. Only the default `.obsidian` config
    folder is looked at.

18. **Emoji vs Dataview.** With Tasks settings in the vault, lines are read in Tasks' configured
    format only, exactly as Tasks reads them. Without them (Tasks not installed), VaultMate's
    old per-line detection stays: a line with no fields in emoji format is tried as Dataview,
    and written back in the format it was read in.

19. **Existing tests changed to Tasks behaviour** (each has a comment naming the oracle case):
    `markdown_parser_test.dart`: `[X]` is Todo; Dataview date-time stays text; id/dependsOn/
    onCompletion are fields; comma separator dropped; first repeated value wins; an invalid
    last field stops parsing; emoji-then-Dataview line (renamed, plus a strict-settings
    variant). `task_manager_unit_test.dart`: a new recurring task saved as done gets its next
    occurrence; the next occurrence gets no ➕ with "Set created date" off; the global filter
    is prepended. The 7 parser lines were added to Tasks-parity as oracle cases first
    (Tasks-parity PR #4); results matched the port.

20. **TDD deviation.** The port was written against the goldens (red: the whole suite, green:
    208/208), but the integration code was written before its own tests
    (`test/tasks_bridge_test.dart`, `vaultmate_parity_test.dart`). Logged rather than redone.

21. **Writing when the file changed.** A write first checks the task's line still reads as it
    did; if it moved, the same line is looked up elsewhere in the file; if it's gone, the write
    is refused with an error instead of overwriting (Tasks does the same check).

22. **New tasks** are still appended (or inserted at the save marker) with a blank separator
    line, as before; only the line itself now comes from the port.

23. **Home-screen widget (Kotlin)** still completes tasks with its own logic (#6, deferred:
    the owner doesn't use the widget). It now diverges from the app more than before.

24. **Formatting.** New files are `dart format`ted; existing upstream files keep their
    formatting and only carry the actual change, so upstream merges into `jb` stay clean.

25. **Fork CI placement (#5).** On `jb`, not fork `main` as #5 suggested: `main` is now a pure
    upstream mirror (no commits of its own), and `feat/*` branches are cut from `main`, so a
    workflow on `jb` never reaches an upstream PR. Triggers: PRs into `jb`, pushes to `jb`.

26. **Test builds.** Fork CI also builds a debug APK (arm64) per PR/push. The debug build type
    gets `applicationIdSuffix ".jb"` and the label "VaultMate JB", so it installs next to the
    store app instead of replacing it (a debug-signed APK can't update a store install anyway).
    Debug, not release: there's no signing key on CI, and debug unlocks premium via
    `kDebugMode`, which is what upstream's own test build does on purpose.

## 2026-12-13 (signed releases)

27. **Signed releases from `jb`.** Each push to `jb` publishes a GitHub Release with a
    release-signed APK (`release` job in `fork-ci.yml`, after `test` and `apk` pass). Asset name
    is always `vaultmate-jb.apk`, so `releases/latest/download/vaultmate-jb.apk` is a stable
    "newest build" link (also what Obtainium needs). Tag and versionName: `<pubspec name>-jb.<code>`,
    e.g. `1.9.0-jb.161`; no `v` prefix, so upstream's `v*` tag workflows never match.

28. **versionCode = `git rev-list --count HEAD`**, not the run number. `jb` is never rebased, so it
    only grows; it's reproducible from the commit and survives workflow renames. A merge commit
    always counts more than the PR head it merges, so a PR build can be replaced by the release.
    Edge: a long PR branch can count higher than the next `jb` release; that release then can't
    install over it until the PR merges. Already above upstream's 118.

29. **PR builds are release-signed too** (the `apk` job replaced the debug APK). A debug-signed
    PR build can't update a release-signed install, so testing a PR would mean uninstalling and
    losing the app's settings each time. Premium is unlocked on the runner by setting
    `_debugUnlockPremium = true` (what upstream's `build-test-apk.yml` does), so the release build
    behaves like the debug build the owner tested; the source on `jb` stays upstream's.

30. **Key.** One RSA 4096 upload key (PKCS12, alias `upload`, valid to 2054), usable later as the
    Play App Signing upload key. Generic subject (`CN=VaultMate JB`), no personal data, since the
    certificate ships in every APK. CI checks the certificate SHA-256 against a pinned value and
    the package/version with `aapt2`, so a build signed with anything else never ships.

31. **One secret, set by the owner.** Sessions can't reach the Actions secrets API (the proxy
    refuses `actions/secrets`), so the owner sets it in the GitHub UI. To make that one paste on a
    phone, the secret `VAULTMATE_JB_SIGNING` is base64 of a .tar.gz holding `upload.jks` and
    `password.txt`, instead of the usual 3–4 separate secrets. The key is never committed, also
    not encrypted: the repo is public and history is permanent.

32. **arm64 only**, as the debug build was: every current phone, a third of the size of a
    universal APK. Revisit if a 32-bit device needs it.
