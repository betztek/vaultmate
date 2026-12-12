// Port of Tasks' "Create or edit task" modal logic: taskFromLine
// (src/Commands/CreateOrEditTaskParser.ts) and EditableTask (src/ui/EditableTask.ts).
// See NOTICE.md.
import 'package:clock/clock.dart';

import 'recurrence.dart';
import 'status.dart';
import 'task_date.dart';
import 'tasks_settings.dart';
import 'tasks_task.dart';

TaskDate _today() => TaskDate.fromDateTime(clock.now());

/// taskFromLine: read any line as a task for the modal (global filter not required).
TasksTask taskFromLine(String line, TasksSettings settings, {TaskDate? today}) {
  final t = today ?? _today();
  final task = TasksTask.parseTaskSignifiers(line, settings, today: t);
  final createdDate = settings.setCreatedDate ? t : null;
  if (task != null) {
    if (_shouldUpdateCreatedDate(task, settings)) {
      return task.copyWith(createdDate: createdDate);
    }
    return task;
  }
  final m = TaskRegularExpressions.nonTaskRegex.firstMatch(line);
  if (m == null) {
    return TasksTask(createdDate: createdDate);
  }
  final indentation = m.group(1)!;
  final listMarker = m.group(2) ?? '-';
  final status = settings.statusRegistry.bySymbolOrCreate(m.group(4) ?? ' ');
  var description = m.group(5)!;
  final bl = TaskRegularExpressions.blockLinkRegex.firstMatch(line);
  final blockLink = bl?.group(0) ?? '';
  if (blockLink != '') {
    description =
        description.replaceFirst(TaskRegularExpressions.blockLinkRegex, '');
  }
  return TasksTask(
    status: status,
    description: description,
    indentation: indentation,
    listMarker: listMarker,
    blockLink: blockLink,
    createdDate: createdDate,
  );
}

bool _shouldUpdateCreatedDate(TasksTask task, TasksSettings settings) {
  if (!settings.setCreatedDate) return false;
  if (task.createdDate != null) return false;
  final descriptionIsEmpty = task.description == '';
  final needsFilter = settings.globalFilter.isNotEmpty &&
      !settings.globalFilterIncludedIn(task.description);
  return descriptionIsEmpty || needsFilter;
}

/// The editable fields of the modal. Construct with [EditableTask.fromTask],
/// change fields, then call [applyEdits].
class EditableTask {
  final bool addGlobalFilterOnSave;

  /// Without the global filter, as the modal shows it.
  String description;
  Status status;
  Priority priority;

  /// Rule text as typed; '' for none.
  String recurrenceRule;
  String onCompletion;
  TaskDate? createdDate;
  TaskDate? startDate;
  TaskDate? scheduledDate;
  TaskDate? dueDate;
  TaskDate? doneDate;
  TaskDate? cancelledDate;

  EditableTask._({
    required this.addGlobalFilterOnSave,
    required this.description,
    required this.status,
    required this.priority,
    required this.recurrenceRule,
    required this.onCompletion,
    required this.createdDate,
    required this.startDate,
    required this.scheduledDate,
    required this.dueDate,
    required this.doneDate,
    required this.cancelledDate,
  });

  factory EditableTask.fromTask(TasksTask task, TasksSettings settings) {
    final description = settings.removeGlobalFilterAsWordFrom(task.description);
    final addGlobalFilterOnSave = description != task.description ||
        !settings.globalFilterIncludedIn(task.description);
    return EditableTask._(
      addGlobalFilterOnSave: addGlobalFilterOnSave,
      description: description,
      status: task.status,
      priority: task.priority,
      recurrenceRule: task.recurrence?.toText() ?? '',
      onCompletion: task.onCompletion,
      createdDate: task.createdDate,
      startDate: task.startDate,
      scheduledDate: task.scheduledDate,
      dueDate: task.dueDate,
      doneDate: task.doneDate,
      cancelledDate: task.cancelledDate,
    );
  }

  /// The resulting task lines' tasks, in file order. [allTasks] is used to
  /// resolve ⛔ dependencies, as Tasks does against the vault: ids not found
  /// among them are dropped.
  List<TasksTask> applyEdits(TasksTask task, TasksSettings settings,
      {List<TasksTask> allTasks = const [], TaskDate? today}) {
    final t = today ?? _today();
    var desc = description.trim();
    if (addGlobalFilterOnSave) desc = settings.prependGlobalFilterTo(desc);

    Recurrence? recurrence;
    if (recurrenceRule.isNotEmpty) {
      recurrence = Recurrence.fromText(
        recurrenceRuleText: recurrenceRule,
        occurrence: Occurrence(
            startDate: startDate,
            scheduledDate: scheduledDate,
            dueDate: dueDate),
        today: t,
        removeScheduledDateOnRecurrence:
            settings.removeScheduledDateOnRecurrence,
      );
    }

    final dependsOn = <String>[];
    for (final depId in task.dependsOn) {
      if (allTasks.any((x) => x.id == depId)) dependsOn.add(depId);
    }

    final updated = task.copyWith(
      description: desc,
      priority: priority,
      onCompletion: onCompletion,
      recurrence: recurrence,
      startDate: startDate,
      scheduledDate: scheduledDate,
      dueDate: dueDate,
      doneDate: doneDate,
      createdDate: createdDate,
      cancelledDate: cancelledDate,
      dependsOn: dependsOn,
    );

    var inferredToday = t;
    if (status.type == StatusType.DONE && doneDate != null) {
      inferredToday = doneDate!;
    } else if (status.type == StatusType.CANCELLED && cancelledDate != null) {
      inferredToday = cancelledDate!;
    }
    return updated.handleNewStatusWithRecurrenceInUsersOrder(status, settings,
        today: inferredToday, createdToday: t);
  }
}
