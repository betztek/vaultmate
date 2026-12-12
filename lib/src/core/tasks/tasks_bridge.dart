// Bridges VaultMate's Task model and the Obsidian Tasks port
// (obsidian_tasks/). Reading: a task line is parsed by Tasks' rules and
// VaultMate's fields are derived from it. Writing: only the fields the user
// changed are applied to the Tasks task, and the line is written the way Tasks
// writes it, so everything else on the line is kept byte for byte.
import 'package:clock/clock.dart';
import 'package:intl/intl.dart';
import 'package:obsi/src/core/tasks/obsidian_tasks/obsidian_tasks.dart';
import 'package:obsi/src/core/tasks/task.dart';
import 'package:obsi/src/core/tasks/task_source.dart';

TaskDate _today() => TaskDate.fromDateTime(clock.now());

/// VaultMate's four statuses for a Tasks status type.
TaskStatus taskStatusFor(StatusType type) {
  switch (type) {
    case StatusType.DONE:
      return TaskStatus.done;
    case StatusType.IN_PROGRESS:
      return TaskStatus.inprogress;
    case StatusType.CANCELLED:
    case StatusType.NON_TASK:
      return TaskStatus.cancelled;
    default: // TODO, ON_HOLD, EMPTY
      return TaskStatus.todo;
  }
}

StatusType _statusTypeFor(TaskStatus s) {
  switch (s) {
    case TaskStatus.todo:
      return StatusType.TODO;
    case TaskStatus.done:
      return StatusType.DONE;
    case TaskStatus.inprogress:
      return StatusType.IN_PROGRESS;
    case TaskStatus.cancelled:
      return StatusType.CANCELLED;
  }
}

/// The Tasks status to write when VaultMate sets [status] on a task whose
/// current Tasks status is [current]: keep [current] if it already maps to
/// [status], else the first registered status of that type (built-ins first).
Status tasksStatusFor(TaskStatus status, Status current, TasksSettings s) {
  if (taskStatusFor(current.type) == status) return current;
  final type = _statusTypeFor(status);
  return s.statusRegistry.registeredStatuses.firstWhere((x) => x.type == type,
      orElse: () {
    switch (status) {
      case TaskStatus.todo:
        return Status.TODO;
      case TaskStatus.done:
        return Status.DONE;
      case TaskStatus.inprogress:
        return Status.IN_PROGRESS;
      case TaskStatus.cancelled:
        return Status.CANCELLED;
    }
  });
}

TaskPriority taskPriorityFor(Priority p) => p == Priority.none
    ? TaskPriority.normal
    : TaskPriority.values.byName(p.name);

Priority tasksPriorityFor(TaskPriority p) =>
    p == TaskPriority.normal ? Priority.none : Priority.values.byName(p.name);

DateTime? _dt(TaskDate? d) => d == null || !d.isValid ? null : d.toLocal();

TaskDate? _td(DateTime? d) => d == null ? null : TaskDate.fromDateTime(d);

String _day(DateTime? d) => d == null ? '' : DateFormat('yyyy-MM-dd').format(d);

// VaultMate's time extensions, kept in the Tasks description:
// `(@HH:mm)`, Reminder's `(@YYYY-MM-DD HH:mm)`, and a leading `HH:mm `.
final _reminderTime =
    RegExp(r'\(@(\d{4}-\d{2}-\d{2} )?([01]\d|2[0-3]):([0-5]\d)\)');
final _leadingTime = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)\s+');

/// What VaultMate shows and edits for a Tasks task.
class DerivedFields {
  final String description;
  final List<String> tags;
  final TaskStatus status;
  final TaskPriority priority;
  final DateTime? created, start, scheduled, due, done, cancelled;
  final bool scheduledTime;
  final String? recurrenceRule;

  DerivedFields(this.description, this.tags, this.status, this.priority,
      {this.created,
      this.start,
      this.scheduled,
      this.due,
      this.done,
      this.cancelled,
      required this.scheduledTime,
      this.recurrenceRule});
}

DerivedFields deriveFields(TasksTask t, TasksSettings s) {
  var desc = s.removeGlobalFilterAsWordFrom(t.description);
  for (final tag in t.tags) {
    desc = desc.replaceAll(
        RegExp('(^|\\s)${RegExp.escape(tag)}(?=\\s|\$)', unicode: true), ' ');
  }
  var scheduled = _dt(t.scheduledDate);
  var scheduledTime = false;
  int? hour, minute;
  final r = _reminderTime.firstMatch(desc);
  if (r != null) {
    hour = int.parse(r.group(2)!);
    minute = int.parse(r.group(3)!);
    if (scheduled == null && r.group(1) != null) {
      scheduled = DateTime.parse(r.group(1)!.trim());
    }
    desc = desc.replaceFirst(_reminderTime, ' ');
  } else {
    final l = _leadingTime.firstMatch(desc.trim());
    if (l != null) {
      hour = int.parse(l.group(1)!);
      minute = int.parse(l.group(2)!);
      desc = desc.trim().replaceFirst(_leadingTime, '');
    }
  }
  if (scheduled != null && hour != null) {
    scheduled = DateTime(
        scheduled.year, scheduled.month, scheduled.day, hour, minute!, 1);
    scheduledTime = true;
  }
  return DerivedFields(
    desc.replaceAll(RegExp(r'[^\S\n]+'), ' ').trim(),
    t.tags.map((x) => x.substring(1)).toList(),
    taskStatusFor(t.status.type),
    taskPriorityFor(t.priority),
    created: _dt(t.createdDate),
    start: _dt(t.startDate),
    scheduled: scheduled,
    due: _dt(t.dueDate),
    done: _dt(t.doneDate),
    cancelled: _dt(t.cancelledDate),
    scheduledTime: scheduledTime,
    recurrenceRule: t.recurrence?.toText(),
  );
}

/// A VaultMate task for a parsed Tasks task.
Task taskFromTasks(TasksTask t, TasksSettings s, {TaskSource? taskSource}) {
  final f = deriveFields(t, s);
  return Task.fromParts(f.description, f.tags,
      status: f.status,
      priority: f.priority,
      created: f.created,
      start: f.start,
      scheduled: f.scheduled,
      scheduledTime: f.scheduledTime,
      due: f.due,
      done: f.done,
      cancelled: f.cancelled,
      recurrenceRule: f.recurrenceRule,
      taskSource: taskSource,
      tasksTask: t);
}

bool _sameTags(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

String _hhmm(DateTime d) => DateFormat('HH:mm').format(d);

/// The new Tasks description for [task]'s current description, tags and
/// time, or null if none of them changed from [origin]. [base] is the
/// description to edit when only the time changed. A rebuilt description
/// has no global filter; the caller adds it.
({String text, bool rebuilt})? _changedDescription(
    Task task, DerivedFields was, String base) {
  final textChanged = (task.description ?? '') != was.description ||
      !_sameTags(task.tags, was.tags);
  final timeChanged = task.scheduledTime != was.scheduledTime ||
      (task.scheduledTime &&
          task.scheduled != null &&
          was.scheduled != null &&
          _hhmm(task.scheduled!) != _hhmm(was.scheduled!));
  if (!textChanged && !timeChanged) return null;

  final time = task.scheduledTime && task.scheduled != null
      ? '(@${_hhmm(task.scheduled!)})'
      : '';
  if (!textChanged) {
    // Only the time changed: edit the time token in place.
    var raw = base;
    if (_reminderTime.hasMatch(raw)) {
      raw = raw.replaceFirst(_reminderTime, time);
    } else if (_leadingTime.hasMatch(raw)) {
      raw = raw.replaceFirst(_leadingTime, time.isEmpty ? '' : '$time ');
    } else if (time.isNotEmpty) {
      raw = '$raw $time';
    }
    return (
      text: raw.replaceAll(RegExp(r'[^\S\n]+'), ' ').trim(),
      rebuilt: false
    );
  }
  // Keep tags where they were typed, if the typed text's tags are all still
  // set; append the other tags.
  var text = task.description ?? '';
  var tags = task.tags;
  final typed = task.typedDescription?.trim();
  if (typed != null) {
    final typedTags =
        TasksTask.extractHashtags(typed).map((t) => t.substring(1)).toSet();
    final vaultMateTyped = Task(typed);
    if (vaultMateTyped.description == task.description &&
        typedTags.every(task.tags.contains)) {
      text = typed;
      tags = task.tags.where((t) => !typedTags.contains(t)).toList();
    }
  }
  return (
    text: [text, ...tags.map((t) => '#$t'), time]
        .where((x) => x.isNotEmpty)
        .join(' '),
    rebuilt: true
  );
}

Recurrence? _recurrence(String? rule, TaskDate? start, TaskDate? scheduled,
        TaskDate? due, TasksSettings s) =>
    rule == null || rule.isEmpty
        ? null
        : Recurrence.fromText(
            recurrenceRuleText: rule,
            occurrence: Occurrence(
                startDate: start, scheduledDate: scheduled, dueDate: due),
            today: _today(),
            removeScheduledDateOnRecurrence: s.removeScheduledDateOnRecurrence);

/// A blank Tasks task, as the Create task modal starts from.
TasksTask blankTasksTask(TasksSettings s) => taskFromLine('', s);

/// The lines that replace [origin]'s line after [task]'s fields were changed.
///
/// [viaEditor]: the change comes from the task editor, so it is written the
/// way Tasks' Create or edit task modal writes it (EditableTask: the global
/// filter is moved to the front, status changes create the next occurrence,
/// unresolved ⛔ ids are dropped). Otherwise only the changed fields are set
/// and the rest of the line is kept.
///
/// [baseline] is what [task]'s fields are compared with to find the changes
/// (default [origin]); a new task passes an empty task, so fields the user
/// didn't set keep the defaults of [origin] (such as its ➕ created date).
List<String> linesForChangedTask(Task task, TasksTask origin, TasksSettings s,
    {bool viaEditor = false,
    List<TasksTask> allTasks = const [],
    TasksTask? baseline}) {
  final was = deriveFields(baseline ?? origin, s);
  bool changed(DateTime? now, DateTime? before) => _day(now) != _day(before);

  if (viaEditor) {
    final e = EditableTask.fromTask(origin, s);
    final d = _changedDescription(task, was, e.description);
    if (d != null) e.description = d.text;
    if (task.status != was.status) {
      e.status = tasksStatusFor(task.status, origin.status, s);
    }
    if (task.priority != was.priority) {
      e.priority = tasksPriorityFor(task.priority);
    }
    if ((task.recurrenceRule ?? '') != (was.recurrenceRule ?? '')) {
      e.recurrenceRule = task.recurrenceRule ?? '';
    }
    if (changed(task.created, was.created)) e.createdDate = _td(task.created);
    if (changed(task.start, was.start)) e.startDate = _td(task.start);
    if (changed(task.scheduled, was.scheduled)) {
      e.scheduledDate = _td(task.scheduled);
    }
    if (changed(task.due, was.due)) e.dueDate = _td(task.due);
    if (changed(task.done, was.done)) e.doneDate = _td(task.done);
    if (changed(task.cancelled, was.cancelled)) {
      e.cancelledDate = _td(task.cancelled);
    }
    return e
        .applyEdits(origin, s, allTasks: allTasks)
        .map((t) => t.toFileLineString(s))
        .toList();
  }

  var t = origin;
  final d = _changedDescription(task, was, origin.description);
  if (d != null) {
    t = t.copyWith(
        description: d.rebuilt && s.globalFilter.isNotEmpty
            ? s.prependGlobalFilterTo(d.text)
            : d.text);
  }
  if (task.priority != was.priority) {
    t = t.copyWith(priority: tasksPriorityFor(task.priority));
  }
  if (changed(task.created, was.created)) {
    t = t.copyWith(createdDate: _td(task.created));
  }
  if (changed(task.start, was.start)) {
    t = t.copyWith(startDate: _td(task.start));
  }
  if (changed(task.scheduled, was.scheduled)) {
    t = t.copyWith(scheduledDate: _td(task.scheduled));
  }
  if (changed(task.due, was.due)) t = t.copyWith(dueDate: _td(task.due));
  if (changed(task.done, was.done)) t = t.copyWith(doneDate: _td(task.done));
  if (changed(task.cancelled, was.cancelled)) {
    t = t.copyWith(cancelledDate: _td(task.cancelled));
  }
  final ruleChanged = (task.recurrenceRule ?? '') != (was.recurrenceRule ?? '');
  final datesChanged = t.startDate != origin.startDate ||
      t.scheduledDate != origin.scheduledDate ||
      t.dueDate != origin.dueDate;
  if (ruleChanged || (datesChanged && t.recurrence != null)) {
    t = t.copyWith(
        recurrence: _recurrence(
            ruleChanged ? task.recurrenceRule : t.recurrence!.toText(),
            t.startDate,
            t.scheduledDate,
            t.dueDate,
            s));
  }
  if (task.status != was.status) {
    return t
        .handleNewStatusWithRecurrenceInUsersOrder(
            tasksStatusFor(task.status, origin.status, s), s)
        .map((x) => x.toFileLineString(s))
        .toList();
  }
  return [t.toFileLineString(s)];
}
