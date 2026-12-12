// The Dart port of Tasks' task-line logic (lib/src/core/tasks/obsidian_tasks)
// against every golden, field by field. This is the port's own test; the
// VaultMate code path is tested in vaultmate_parity_test.dart.
import 'package:clock/clock.dart';
import 'package:obsi/src/core/tasks/obsidian_tasks/obsidian_tasks.dart';

import 'parity_harness.dart';

TasksSettings settingsFor(Map<String, dynamic> s) {
  final custom = (s['customStatuses'] as List? ?? const [])
      .map((e) => (e as List).cast<String>())
      .map((e) => Status(e[0], e[1], e[2], false, statusTypeFromName(e[3])))
      .toList();
  return TasksSettings(
    globalFilter: s['globalFilter'] as String,
    removeGlobalFilter: s['removeGlobalFilter'] as bool,
    taskFormat: s['taskFormat'] as String,
    recurrenceOnNextLine: s['recurrenceOnNextLine'] as bool,
    removeScheduledDateOnRecurrence:
        s['removeScheduledDateOnRecurrence'] as bool,
    setCreatedDate: s['setCreatedDate'] as bool,
    setDoneDate: s['setDoneDate'] as bool,
    setCancelledDate: s['setCancelledDate'] as bool,
    statusRegistry: StatusRegistry(custom: custom),
  );
}

/// Same shape as Tasks-parity generator/taskFields.ts.
Map<String, dynamic>? fieldsOf(TasksTask? t) {
  if (t == null) return null;
  String? d(TaskDate? x) => x?.format();
  return {
    'indentation': t.indentation,
    'listMarker': t.listMarker,
    'status': {
      'symbol': t.status.symbol,
      'name': t.status.name,
      'type': t.status.type.name,
      'nextStatusSymbol': t.status.nextStatusSymbol,
    },
    'description': t.description,
    'priority': t.priority.name,
    'dates': {
      'created': d(t.createdDate),
      'start': d(t.startDate),
      'scheduled': d(t.scheduledDate),
      'due': d(t.dueDate),
      'done': d(t.doneDate),
      'cancelled': d(t.cancelledDate),
    },
    'scheduledDateIsInferred': t.scheduledDateIsInferred,
    'recurrence': t.recurrence?.toText(),
    'onCompletion': t.onCompletion,
    'id': t.id,
    'dependsOn': t.dependsOn,
    'tags': t.tags,
    'blockLink': t.blockLink,
  };
}

TaskDate? _date(String? s) => s == null || s.isEmpty ? null : TaskDate.parse(s);

Priority _priority(String name) =>
    Priority.values.firstWhere((p) => p.name == name);

/// Runs one case through the port: (lines, tasks) like the generator emits.
({List<String>? lines, List<Map<String, dynamic>?> tasks}) runPort(
    Map<String, dynamic> c) {
  final settings = settingsFor(c['settings'] as Map<String, dynamic>);
  final today = TaskDate.parse(c['today'] as String);
  final input = c['input'] as Map<String, dynamic>;
  final lines = (input['lines'] as List).cast<String>();
  TasksTask? parse(String l) => TasksTask.fromLine(l, settings, today: today);

  switch (c['operation']) {
    case 'parse':
      return (
        lines: null,
        tasks: lines.map((l) => fieldsOf(parse(l))).toList()
      );
    case 'serialize-roundtrip':
      final tasks = lines.map(parse).toList();
      return (
        lines: [
          for (var i = 0; i < lines.length; i++)
            tasks[i]?.toFileLineString(settings) ?? lines[i]
        ],
        tasks: tasks.map(fieldsOf).toList(),
      );
    case 'toggle':
      final out = toggleLine(lines[0], settings, today: today).split('\n');
      return (lines: out, tasks: out.map((l) => fieldsOf(parse(l))).toList());
    case 'set-status':
      final task = parse(lines[0]);
      if (task == null) return (lines: lines, tasks: [null]);
      final status = settings.statusRegistry
          .bySymbolOrCreate(input['newStatusSymbol'] as String);
      final result = task.handleNewStatusWithRecurrenceInUsersOrder(
          status, settings,
          today: today, createdToday: today);
      return (
        lines: result.map((t) => t.toFileLineString(settings)).toList(),
        tasks: result.map(fieldsOf).toList(),
      );
    case 'edit':
      final edits = (input['edits'] as Map).cast<String, String>();
      final task = taskFromLine(lines[0], settings, today: today);
      final e = EditableTask.fromTask(task, settings);
      if (edits.containsKey('description')) {
        e.description = edits['description']!;
      }
      if (edits.containsKey('priority')) {
        e.priority = _priority(edits['priority']!);
      }
      if (edits.containsKey('recurrenceRule')) {
        e.recurrenceRule = edits['recurrenceRule']!;
      }
      if (edits.containsKey('onCompletion')) {
        e.onCompletion = edits['onCompletion']!;
      }
      if (edits.containsKey('createdDate')) {
        e.createdDate = _date(edits['createdDate']);
      }
      if (edits.containsKey('startDate')) {
        e.startDate = _date(edits['startDate']);
      }
      if (edits.containsKey('scheduledDate')) {
        e.scheduledDate = _date(edits['scheduledDate']);
      }
      if (edits.containsKey('dueDate')) e.dueDate = _date(edits['dueDate']);
      if (edits.containsKey('doneDate')) e.doneDate = _date(edits['doneDate']);
      if (edits.containsKey('cancelledDate')) {
        e.cancelledDate = _date(edits['cancelledDate']);
      }
      if (edits.containsKey('status')) {
        e.status = settings.statusRegistry.bySymbolOrCreate(edits['status']!);
      }
      final out = e
          .applyEdits(task, settings, today: today)
          .map((t) => t.toFileLineString(settings))
          .toList();
      return (lines: out, tasks: out.map((l) => fieldsOf(parse(l))).toList());
  }
  throw ArgumentError('unknown operation ${c['operation']}');
}

void main() {
  final goldens = Goldens.load();
  registerParityTests(
    suite: 'Tasks port (Tasks ${goldens.tasksVersion})',
    goldens: goldens,
    divergences: loadDivergences('test/parity/port-divergences.json'),
    run: (c) async {
      final t = DateTime.parse('${c['today']}T12:00:00');
      final result = withClock(Clock.fixed(t), () => runPort(c));
      final expected = c['expected'] as Map<String, dynamic>;
      final problems = <String>[];
      final lineDiff =
          diffLines((expected['lines'] as List?)?.cast<String>(), result.lines);
      if (lineDiff != null) problems.add(lineDiff);
      problems.addAll(diffJson(expected['tasks'], result.tasks, 'tasks'));
      return problems.isEmpty ? null : problems.join('\n');
    },
  );
}
