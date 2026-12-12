// VaultMate's own task code path against the Tasks-parity goldens: the
// parser, TaskManager and TaskSaver, on an in-memory vault, driven the way the
// UI drives them. Output is compared by file content (primary); parse cases
// compare the fields VaultMate models (see [vaultMateFields]).
//
// Operation mapping (what the user does in VaultMate):
//   parse               -> load the vault (Parser via TaskManager.loadTasks)
//   serialize-roundtrip -> save each task unchanged (TaskManager.saveTask)
//   toggle              -> tap the task's checkbox (see [tapCheckbox])
//   set-status          -> pick a status (TaskManager.setStatus); VaultMate offers
//                          Todo, Done, In progress, Cancelled
//   edit                -> change fields in the task editor and save (see [editAndSave])
//
// Set PARITY_REPORT=<path> to also write every case's outcome as JSON.
import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:obsi/src/core/tasks/task.dart';
import 'package:obsi/src/core/tasks/task_manager.dart';

import '../in_memory_tasks_file_storage.dart';
import 'parity_harness.dart';

const vaultDir = '/parity';
const casePath = '/parity/case.md';

String _d(DateTime? d) => d == null
    ? ''
    : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime? _date(String? s) => s == null || s.isEmpty ? null : DateTime.parse(s);

/// How a Tasks status type shows up in VaultMate's four-value status.
TaskStatus vaultMateStatusFor(String tasksType) {
  switch (tasksType) {
    case 'DONE':
      return TaskStatus.done;
    case 'IN_PROGRESS':
      return TaskStatus.inprogress;
    case 'CANCELLED':
    case 'NON_TASK':
      return TaskStatus.cancelled;
    default: // TODO, ON_HOLD, EMPTY
      return TaskStatus.todo;
  }
}

String _statusTypeOfSymbol(Map<String, dynamic> settings, String symbol) {
  const builtIn = {
    ' ': 'TODO',
    'x': 'DONE',
    '/': 'IN_PROGRESS',
    '-': 'CANCELLED'
  };
  for (final s in (settings['customStatuses'] as List? ?? const [])) {
    final e = (s as List).cast<String>();
    if (e[0] == symbol) return e[3];
  }
  return builtIn[symbol] ?? 'TODO';
}

/// The fields VaultMate models, from a golden task. The description is what
/// VaultMate shows: Tasks' description without the global filter and tags.
Map<String, dynamic>? expectedVaultMateFields(
    Map<String, dynamic>? t, String globalFilter) {
  if (t == null) return null;
  var desc = t['description'] as String;
  if (globalFilter.isNotEmpty) {
    desc = desc.replaceAll(
        RegExp('(^|\\s)${RegExp.escape(globalFilter)}(?=\\s|\$)'), ' ');
  }
  for (final tag in (t['tags'] as List).cast<String>()) {
    desc =
        desc.replaceAll(RegExp('(^|\\s)${RegExp.escape(tag)}(?=\\s|\$)'), ' ');
  }
  final dates = t['dates'] as Map<String, dynamic>;
  return {
    'status': vaultMateStatusFor((t['status'] as Map)['type'] as String).name,
    'description': desc.replaceAll(RegExp(r'\s+'), ' ').trim(),
    'priority': t['priority'] == 'none' ? 'normal' : t['priority'],
    'created': dates['created'] ?? '',
    'start': dates['start'] ?? '',
    'scheduled': dates['scheduled'] ?? '',
    'due': dates['due'] ?? '',
    'done': dates['done'] ?? '',
    'cancelled': dates['cancelled'] ?? '',
    'recurrence': t['recurrence'] ?? '',
    'tags':
        (t['tags'] as List).cast<String>().map((x) => x.substring(1)).toList(),
  };
}

Map<String, dynamic>? vaultMateFields(Task? t) {
  if (t == null) return null;
  final rule = t.recurrenceRule;
  return {
    'status': t.status.name,
    'description': t.description ?? '',
    'priority': t.priority.name,
    'created': _d(t.created),
    'start': _d(t.start),
    'scheduled': _d(t.scheduled),
    'due': _d(t.due),
    'done': _d(t.done),
    'cancelled': _d(t.cancelled),
    'recurrence': rule ?? '',
    'tags': t.tags,
  };
}

/// What tapping a task's checkbox does (InboxTasksCubit.toggleTaskStatus).
Future<void> tapCheckbox(TaskManager tm, Task task) => tm.toggleTask(task);

/// What the task editor does: TaskEditorCubit setters, then saveTask.
Future<void> editAndSave(TaskManager tm, Task task, Map<String, String> edits,
    Map<String, dynamic> settings,
    {String? newTaskPath}) async {
  var description = task.description;
  for (final e in edits.entries) {
    switch (e.key) {
      case 'description':
        description = e.value;
      case 'status':
        task.status =
            vaultMateStatusFor(_statusTypeOfSymbol(settings, e.value));
      case 'priority':
        task.priority = e.value == 'none'
            ? TaskPriority.normal
            : TaskPriority.values.byName(e.value);
      case 'recurrenceRule':
        task.recurrenceRule = e.value.isEmpty ? null : e.value;
      case 'createdDate':
        task.created = _date(e.value);
      case 'startDate':
        task.start = _date(e.value);
      case 'scheduledDate':
        task.scheduled = _date(e.value);
      case 'dueDate':
        task.due = _date(e.value);
      case 'doneDate':
        task.done = _date(e.value);
      case 'cancelledDate':
        task.cancelled = _date(e.value);
      case 'onCompletion':
        throw UnsupportedError(
            'the VaultMate editor has no on-completion field');
    }
  }
  task.description = description;
  await tm.saveTask(task,
      filePath: newTaskPath,
      dataViewDefaultMarkdownFormat: settings['taskFormat'] == 'dataview',
      viaEditor: true);
}

/// Runs one case through VaultMate. Returns a difference, or null on a match.
Future<String?> runVaultMate(Map<String, dynamic> c) async {
  final settings = c['settings'] as Map<String, dynamic>;
  final gf = settings['globalFilter'] as String;
  final input = c['input'] as Map<String, dynamic>;
  final expected = c['expected'] as Map<String, dynamic>;
  final lines = (input['lines'] as List).cast<String>();
  final today = DateTime.parse(c['today'] as String);

  return withClock(
      Clock.fixed(DateTime(today.year, today.month, today.day, 12)), () async {
    final storage = InMemoryTasksFileStorage();
    final file = storage.getFile(casePath);
    await file.writeAsString(lines.join('\n'));
    final tm = TaskManager(storage)
      ..tasksSettings = settingsFor(settings)
      ..autoDetectTaskFormat = false;
    await tm.loadTasks(vaultDir, taskFilter: gf);
    if (tm.lastError != null) return 'load failed: ${tm.lastError}';

    // Map each loaded task to its input line.
    final starts = <int>[0];
    for (final l in lines) {
      starts.add(starts.last + l.length + 1);
    }
    Task? taskOnLine(int i) {
      for (final t in tm.tasks) {
        final o = t.taskSource!.offset;
        if (o >= starts[i] && o < starts[i + 1]) return t;
      }
      return null;
    }

    final op = c['operation'] as String;
    if (op == 'parse') {
      final want = (expected['tasks'] as List)
          .map((t) => expectedVaultMateFields(t as Map<String, dynamic>?, gf))
          .toList();
      final got = [
        for (var i = 0; i < lines.length; i++) vaultMateFields(taskOnLine(i))
      ];
      final diffs = diffJson(want, got);
      return diffs.isEmpty ? null : 'fields differ:\n  ${diffs.join('\n  ')}';
    }

    final task = taskOnLine(0);
    try {
      switch (op) {
        case 'serialize-roundtrip':
          for (var i = lines.length - 1; i >= 0; i--) {
            final t = taskOnLine(i);
            if (t != null) await tm.saveTask(t);
          }
        case 'toggle':
          if (task == null)
            return 'VaultMate shows no task for this line, so it cannot be toggled';
          await tapCheckbox(tm, task);
        case 'set-status':
          if (task != null) {
            final sym = input['newStatusSymbol'] as String;
            await tm.setStatus(
                task, vaultMateStatusFor(_statusTypeOfSymbol(settings, sym)));
          }
        case 'edit':
          final edits = (input['edits'] as Map).cast<String, String>();
          if (lines.length == 1 && lines[0].isEmpty) {
            await editAndSave(tm, Task(''), edits, settings,
                newTaskPath: casePath);
          } else {
            if (task == null)
              return 'VaultMate shows no task for this line, so it cannot be edited';
            await editAndSave(tm, task, edits, settings);
          }
      }
    } on UnsupportedError catch (e) {
      return 'not possible in VaultMate: ${e.message}';
    }
    var content = await file.readAsString();
    if (op == 'edit' && lines.length == 1 && lines[0].isEmpty) {
      // New task appended to an empty file; ignore the blank separator line.
      content = content.split('\n').where((l) => l.isNotEmpty).join('\n');
    }
    final want = (expected['lines'] as List).cast<String>();
    return diffLines(want, content.isEmpty ? <String>[] : content.split('\n'),
        label: 'file lines');
  });
}

void main() {
  final goldens = Goldens.load();
  final divergences = loadDivergences('test/parity/expected-divergences.json');
  final reportPath = Platform.environment['PARITY_REPORT'];
  final report = <Map<String, dynamic>>[];

  registerParityTests(
    suite: 'VaultMate vs Tasks ${goldens.tasksVersion}',
    goldens: goldens,
    divergences: divergences,
    run: (c) async {
      String? diff;
      try {
        diff = await runVaultMate(c);
      } catch (e) {
        diff = 'threw: $e';
      }
      report.add({'id': c['id'], 'operation': c['operation'], 'diff': diff});
      return diff;
    },
  );

  if (reportPath != null) {
    tearDownAll(() {
      File(reportPath).writeAsStringSync(
          const JsonEncoder.withIndent('  ').convert(report));
    });
  }
}
