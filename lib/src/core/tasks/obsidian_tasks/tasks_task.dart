// Port of Tasks' Task (src/Task/Task.ts, ListItem.ts), TaskRegularExpressions,
// the emoji and Dataview serializers (src/TaskSerializer), OnCompletion and the
// "Toggle task done" command (src/Commands/ToggleDone.ts). See NOTICE.md.
import 'package:clock/clock.dart';

import 'recurrence.dart';
import 'status.dart';
import 'task_date.dart';
import 'tasks_settings.dart';

enum Priority { highest, high, medium, none, low, lowest }

class OnCompletion {
  static const ignore = '';
  static const keep = 'keep';
  static const delete = 'delete';

  static String parse(String value) {
    final v = value.trim().toLowerCase();
    if (v == 'delete') return delete;
    if (v == 'keep') return keep;
    return ignore;
  }
}

class TaskRegularExpressions {
  static const indentation = r'^([\s\t>]*)';
  static const listMarker = r'([-*+]|[0-9]+[.)])';
  static const checkbox = r'\[(.)\]';
  static const afterCheckbox = r' *(.*)';

  static final taskRegex =
      RegExp('$indentation$listMarker +$checkbox$afterCheckbox', unicode: true);
  static final nonTaskRegex = RegExp(
      '$indentation$listMarker? *($checkbox)?$afterCheckbox',
      unicode: true);
  static final listItemRegex = RegExp(indentation + listMarker);
  static final indentationRegex = RegExp(indentation);
  static final blockLinkRegex = RegExp(r' \^[a-zA-Z0-9-]+$', unicode: true);
  static const hashTagsSource = r'(^|\s)#[^ !@#$%^&*(),.?":{}|<>]+';
  static final hashTags = RegExp(hashTagsSource);
  static final hashTagsFromEnd = RegExp('$hashTagsSource\$');
}

const _taskIdSource = r'[a-zA-Z0-9-_]+';
const _taskIdSequenceSource = '$_taskIdSource( *, *$_taskIdSource *)*';

class _Symbols {
  final Map<Priority, String> priority;
  final String start, created, scheduled, due, done, cancelled;
  final String recurrence, onCompletion, id, dependsOn;
  final RegExp priorityRegex,
      startRegex,
      createdRegex,
      scheduledRegex,
      dueRegex,
      doneRegex,
      cancelledRegex,
      recurrenceRegex,
      onCompletionRegex,
      idRegex,
      dependsOnRegex;

  const _Symbols({
    required this.priority,
    required this.start,
    required this.created,
    required this.scheduled,
    required this.due,
    required this.done,
    required this.cancelled,
    required this.recurrence,
    required this.onCompletion,
    required this.id,
    required this.dependsOn,
    required this.priorityRegex,
    required this.startRegex,
    required this.createdRegex,
    required this.scheduledRegex,
    required this.dueRegex,
    required this.doneRegex,
    required this.cancelledRegex,
    required this.recurrenceRegex,
    required this.onCompletionRegex,
    required this.idRegex,
    required this.dependsOnRegex,
  });
}

RegExp _emojiField(String symbols, String value) {
  var source = '$symbols️?';
  if (value != '') source += ' *$value';
  return RegExp('$source\$');
}

RegExp _emojiDate(String symbols) =>
    _emojiField(symbols, r'(\d{4}-\d{2}-\d{2})');

final _Symbols _emoji = _Symbols(
  priority: const {
    Priority.highest: '🔺',
    Priority.high: '⏫',
    Priority.medium: '🔼',
    Priority.low: '🔽',
    Priority.lowest: '⏬',
  },
  start: '🛫',
  created: '➕',
  scheduled: '⏳',
  due: '📅',
  done: '✅',
  cancelled: '❌',
  recurrence: '🔁',
  onCompletion: '🏁',
  id: '🆔',
  dependsOn: '⛔',
  priorityRegex: _emojiField('(🔺|⏫|🔼|🔽|⏬)', ''),
  startRegex: _emojiDate('🛫'),
  createdRegex: _emojiDate('➕'),
  scheduledRegex: _emojiDate('(?:⏳|⌛)'),
  dueRegex: _emojiDate('(?:📅|📆|🗓)'),
  doneRegex: _emojiDate('✅'),
  cancelledRegex: _emojiDate('❌'),
  recurrenceRegex: _emojiField('🔁', r'([a-zA-Z0-9, !]+)'),
  onCompletionRegex: _emojiField('🏁', r'([a-zA-Z]+)'),
  dependsOnRegex: _emojiField('⛔', '($_taskIdSequenceSource)'),
  idRegex: _emojiField('🆔', '($_taskIdSource)'),
);

RegExp _inlineField(String inner) =>
    RegExp(r'(?:(?=[^\]]+\])\[|(?=[^)]+\))\() *' + inner + r' *[)\]](?: *,)?$');

final _Symbols _dataview = _Symbols(
  priority: const {
    Priority.highest: 'priority:: highest',
    Priority.high: 'priority:: high',
    Priority.medium: 'priority:: medium',
    Priority.low: 'priority:: low',
    Priority.lowest: 'priority:: lowest',
  },
  start: 'start::',
  created: 'created::',
  scheduled: 'scheduled::',
  due: 'due::',
  done: 'completion::',
  cancelled: 'cancelled::',
  recurrence: 'repeat::',
  onCompletion: 'onCompletion::',
  id: 'id::',
  dependsOn: 'dependsOn::',
  priorityRegex: _inlineField(r'priority:: *(highest|high|medium|low|lowest)'),
  startRegex: _inlineField(r'start:: *(\d{4}-\d{2}-\d{2})'),
  createdRegex: _inlineField(r'created:: *(\d{4}-\d{2}-\d{2})'),
  scheduledRegex: _inlineField(r'scheduled:: *(\d{4}-\d{2}-\d{2})'),
  dueRegex: _inlineField(r'due:: *(\d{4}-\d{2}-\d{2})'),
  doneRegex: _inlineField(r'completion:: *(\d{4}-\d{2}-\d{2})'),
  cancelledRegex: _inlineField(r'cancelled:: *(\d{4}-\d{2}-\d{2})'),
  recurrenceRegex: _inlineField(r'repeat:: *([a-zA-Z0-9, !]+)'),
  onCompletionRegex: _inlineField(r'onCompletion:: *([a-zA-Z]+)'),
  dependsOnRegex: _inlineField('dependsOn:: *($_taskIdSequenceSource)'),
  idRegex: _inlineField('id:: *($_taskIdSource)'),
);

Priority _priorityFromName(String name) {
  switch (name) {
    case 'highest':
      return Priority.highest;
    case 'high':
      return Priority.high;
    case 'medium':
      return Priority.medium;
    case 'low':
      return Priority.low;
    case 'lowest':
      return Priority.lowest;
    default:
      return Priority.none;
  }
}

/// A task line as Tasks models it. Immutable, like Tasks' Task.
class TasksTask {
  final String indentation;
  final String listMarker;
  final Status status;
  final String description;
  final Priority priority;
  final TaskDate? createdDate;
  final TaskDate? startDate;
  final TaskDate? scheduledDate;
  final TaskDate? dueDate;
  final TaskDate? doneDate;
  final TaskDate? cancelledDate;
  final Recurrence? recurrence;
  final String onCompletion;
  final String id;
  final List<String> dependsOn;
  final List<String> tags;
  final String blockLink;
  final String originalMarkdown;
  final bool scheduledDateIsInferred;

  /// Two or more trailing spaces of [originalMarkdown] (a Markdown hard break).
  final String markdownHardBreak;

  TasksTask({
    this.indentation = '',
    this.listMarker = '-',
    this.status = Status.TODO,
    this.description = '',
    this.priority = Priority.none,
    this.createdDate,
    this.startDate,
    this.scheduledDate,
    this.dueDate,
    this.doneDate,
    this.cancelledDate,
    this.recurrence,
    this.onCompletion = OnCompletion.ignore,
    this.id = '',
    this.dependsOn = const [],
    this.tags = const [],
    this.blockLink = '',
    this.originalMarkdown = '',
    this.scheduledDateIsInferred = false,
  }) : markdownHardBreak = _hardBreak(originalMarkdown);

  static String _hardBreak(String original) {
    if (!original.endsWith('  ')) return '';
    var hb = '  ';
    while (original.endsWith('$hb ')) {
      hb += ' ';
    }
    return hb;
  }

  static const _unset = Object();

  /// `new Task({...this, ...changes})`.
  TasksTask copyWith({
    String? indentation,
    String? listMarker,
    Status? status,
    String? description,
    Priority? priority,
    Object? createdDate = _unset,
    Object? startDate = _unset,
    Object? scheduledDate = _unset,
    Object? dueDate = _unset,
    Object? doneDate = _unset,
    Object? cancelledDate = _unset,
    Object? recurrence = _unset,
    String? onCompletion,
    String? id,
    List<String>? dependsOn,
    List<String>? tags,
    String? blockLink,
    String? originalMarkdown,
  }) =>
      TasksTask(
        indentation: indentation ?? this.indentation,
        listMarker: listMarker ?? this.listMarker,
        status: status ?? this.status,
        description: description ?? this.description,
        priority: priority ?? this.priority,
        createdDate: identical(createdDate, _unset)
            ? this.createdDate
            : createdDate as TaskDate?,
        startDate: identical(startDate, _unset)
            ? this.startDate
            : startDate as TaskDate?,
        scheduledDate: identical(scheduledDate, _unset)
            ? this.scheduledDate
            : scheduledDate as TaskDate?,
        dueDate:
            identical(dueDate, _unset) ? this.dueDate : dueDate as TaskDate?,
        doneDate:
            identical(doneDate, _unset) ? this.doneDate : doneDate as TaskDate?,
        cancelledDate: identical(cancelledDate, _unset)
            ? this.cancelledDate
            : cancelledDate as TaskDate?,
        recurrence: identical(recurrence, _unset)
            ? this.recurrence
            : recurrence as Recurrence?,
        onCompletion: onCompletion ?? this.onCompletion,
        id: id ?? this.id,
        dependsOn: dependsOn ?? this.dependsOn,
        tags: tags ?? this.tags,
        blockLink: blockLink ?? this.blockLink,
        originalMarkdown: originalMarkdown ?? this.originalMarkdown,
        scheduledDateIsInferred: scheduledDateIsInferred,
      );

  bool get isDone =>
      status.type == StatusType.DONE ||
      status.type == StatusType.CANCELLED ||
      status.type == StatusType.NON_TASK;

  /// Task.extractHashtags.
  static List<String> extractHashtags(String description) =>
      TaskRegularExpressions.hashTags
          .allMatches(description)
          .map((m) => m.group(0)!.trim())
          .toList();

  /// Task.fromLine: null if [line] is not a task or lacks the global filter.
  static TasksTask? fromLine(String line, TasksSettings settings,
      {TaskDate? today}) {
    final c = _extractComponents(line, settings);
    if (c == null) return null;
    if (!settings.globalFilterIncludedIn(c.body)) return null;
    return parseTaskSignifiers(line, settings, today: today);
  }

  /// Task.parseTaskSignifiers: reads the task even without the global filter.
  static TasksTask? parseTaskSignifiers(String line, TasksSettings settings,
      {TaskDate? today}) {
    final c = _extractComponents(line, settings);
    if (c == null) return null;
    final d = _deserialize(c.body, settings, today ?? _today());
    final tags = d.tags
        .map((t) => t.trim())
        .where((t) => !settings.globalFilterEquals(t))
        .toList();
    return TasksTask(
      indentation: c.indentation,
      listMarker: c.listMarker,
      status: c.status,
      blockLink: c.blockLink,
      description: d.description,
      priority: d.priority,
      createdDate: d.createdDate,
      startDate: d.startDate,
      scheduledDate: d.scheduledDate,
      dueDate: d.dueDate,
      doneDate: d.doneDate,
      cancelledDate: d.cancelledDate,
      recurrence: d.recurrence,
      onCompletion: d.onCompletion,
      id: d.id,
      dependsOn: d.dependsOn,
      tags: tags,
      originalMarkdown: line,
    );
  }

  static _Components? _extractComponents(String line, TasksSettings settings) {
    final m = TaskRegularExpressions.taskRegex.firstMatch(line);
    if (m == null) return null;
    var body = m.group(4)!.trim();
    final bl = TaskRegularExpressions.blockLinkRegex.firstMatch(body);
    final blockLink = bl?.group(0) ?? '';
    if (blockLink != '') {
      body =
          body.replaceFirst(TaskRegularExpressions.blockLinkRegex, '').trim();
    }
    return _Components(m.group(1)!, m.group(2)!,
        settings.statusRegistry.bySymbolOrCreate(m.group(3)!), body, blockLink);
  }

  static _Details _deserialize(
      String line, TasksSettings settings, TaskDate today) {
    final sym = settings.isDataview ? _dataview : _emoji;
    var state = line;
    var matched = false;
    final d = _Details();
    var recurrenceRule = '';
    var trailingTags = '';

    bool extract(RegExp re, void Function(RegExpMatch m) setter) {
      final m = re.firstMatch(state);
      if (m == null) return false;
      setter(m);
      state = state.replaceFirst(re, '').trim();
      matched = true;
      return true;
    }

    var runs = 0;
    do {
      matched = false;
      extract(sym.priorityRegex, (m) {
        final p = m.group(1)!;
        d.priority = settings.isDataview
            ? _priorityFromName(p)
            : sym.priority.entries
                .firstWhere((e) => e.value == p,
                    orElse: () => const MapEntry(Priority.none, ''))
                .key;
      });
      extract(sym.doneRegex, (m) => d.doneDate = TaskDate.parse(m.group(1)!));
      extract(sym.cancelledRegex,
          (m) => d.cancelledDate = TaskDate.parse(m.group(1)!));
      extract(sym.dueRegex, (m) => d.dueDate = TaskDate.parse(m.group(1)!));
      extract(sym.scheduledRegex,
          (m) => d.scheduledDate = TaskDate.parse(m.group(1)!));
      extract(sym.startRegex, (m) => d.startDate = TaskDate.parse(m.group(1)!));
      extract(
          sym.createdRegex, (m) => d.createdDate = TaskDate.parse(m.group(1)!));
      extract(sym.recurrenceRegex, (m) => recurrenceRule = m.group(1)!.trim());
      extract(sym.onCompletionRegex,
          (m) => d.onCompletion = OnCompletion.parse(m.group(1)!));
      extract(TaskRegularExpressions.hashTagsFromEnd, (m) {
        final tag = m.group(0)!.trim();
        trailingTags = trailingTags.isNotEmpty ? '$tag $trailingTags' : tag;
      });
      extract(sym.idRegex, (m) => d.id = m.group(1)!.trim());
      extract(sym.dependsOnRegex, (m) {
        d.dependsOn = m
            .group(1)!
            .replaceAll(' ', '')
            .split(',')
            .where((s) => s != '')
            .toList();
      });
      runs++;
    } while (matched && runs <= 20);

    if (recurrenceRule.isNotEmpty) {
      d.recurrence = Recurrence.fromText(
        recurrenceRuleText: recurrenceRule,
        occurrence: Occurrence(
            startDate: d.startDate,
            scheduledDate: d.scheduledDate,
            dueDate: d.dueDate),
        today: today,
        removeScheduledDateOnRecurrence:
            settings.removeScheduledDateOnRecurrence,
      );
    }
    if (trailingTags.isNotEmpty) {
      state += (state.isNotEmpty ? ' ' : '') + trailingTags;
    }
    d.description = state;
    d.tags = extractHashtags(state);
    return d;
  }

  /// Task.toString(): everything after the checkbox.
  String serialize(TasksSettings settings) {
    final sym = settings.isDataview ? _dataview : _emoji;
    String wrap(String s) =>
        settings.isDataview && s != '' ? '  [${s.trim()}]' : s;
    String date(String symbol, TaskDate? d) =>
        d == null ? '' : ' $symbol ${d.format()}';
    String str(String symbol, String value) =>
        value == '' ? '' : ' $symbol $value';

    final b = StringBuffer(description);
    b.write(wrap(str(sym.id, id)));
    b.write(
        wrap(dependsOn.isEmpty ? '' : str(sym.dependsOn, dependsOn.join(','))));
    b.write(
        wrap(priority == Priority.none ? '' : ' ${sym.priority[priority]}'));
    b.write(wrap(
        recurrence == null ? '' : str(sym.recurrence, recurrence!.toText())));
    b.write(wrap(onCompletion == OnCompletion.ignore
        ? ''
        : str(sym.onCompletion, onCompletion)));
    b.write(wrap(date(sym.created, createdDate)));
    b.write(wrap(date(sym.start, startDate)));
    b.write(wrap(
        scheduledDateIsInferred ? '' : date(sym.scheduled, scheduledDate)));
    b.write(wrap(date(sym.due, dueDate)));
    b.write(wrap(date(sym.cancelled, cancelledDate)));
    b.write(wrap(date(sym.done, doneDate)));
    b.write(blockLink);
    return b.toString();
  }

  /// Task.toFileLineString().
  String toFileLineString(TasksSettings settings) =>
      '$indentation$listMarker [${status.symbol}] ${serialize(settings)}$markdownHardBreak';

  // ---- status changes (Task.handleNewStatus and friends) ----

  /// Task.toggle(): the next status in the registry.
  List<TasksTask> toggle(TasksSettings settings, {TaskDate? today}) {
    final newStatus = settings.statusRegistry.getNextStatusOrCreate(status);
    return handleNewStatus(newStatus, settings, today: today);
  }

  List<TasksTask> toggleWithRecurrenceInUsersOrder(TasksSettings settings,
          {TaskDate? today}) =>
      _putRecurrenceInUsersOrder(toggle(settings, today: today), settings);

  List<TasksTask> handleNewStatusWithRecurrenceInUsersOrder(
          Status newStatus, TasksSettings settings,
          {TaskDate? today, TaskDate? createdToday}) =>
      _putRecurrenceInUsersOrder(
          handleNewStatus(newStatus, settings,
              today: today, createdToday: createdToday),
          settings);

  /// [today] is the completion date (done date, "when done" base). The created
  /// date of a new occurrence uses [createdToday] (Tasks reads the real clock).
  List<TasksTask> handleNewStatus(Status newStatus, TasksSettings settings,
      {TaskDate? today, TaskDate? createdToday}) {
    if (newStatus.identicalTo(status)) return [this];
    final t = today ?? _today();
    final newDone =
        _newDate(newStatus, StatusType.DONE, doneDate, settings.setDoneDate, t);
    final newCancelled = _newDate(newStatus, StatusType.CANCELLED,
        cancelledDate, settings.setCancelledDate, t);
    final toggled = copyWith(
        status: newStatus, doneDate: newDone, cancelledDate: newCancelled);

    if (!newStatus.isCompleted() ||
        status.isCompleted() ||
        recurrence == null) {
      return [toggled];
    }
    final next = recurrence!.next(t,
        removeScheduledDateOnRecurrence:
            settings.removeScheduledDateOnRecurrence);
    if (next == null) return [toggled];
    final nextTask = copyWith(
      startDate: next.startDate,
      scheduledDate: next.scheduledDate,
      dueDate: next.dueDate,
      status:
          settings.statusRegistry.getNextRecurrenceStatusOrCreate(newStatus),
      blockLink: '',
      id: '',
      dependsOn: const [],
      createdDate: settings.setCreatedDate ? (createdToday ?? _today()) : null,
      cancelledDate: null,
      doneDate: null,
    );
    return [nextTask, toggled];
  }

  TaskDate? _newDate(Status newStatus, StatusType type, TaskDate? oldDate,
      bool enabled, TaskDate today) {
    if (newStatus.type == type) {
      if (status.type != type) return enabled ? today : null;
      return oldDate;
    }
    return null;
  }

  List<TasksTask> _putRecurrenceInUsersOrder(
      List<TasksTask> newTasks, TasksSettings settings) {
    final pruned = _handleOnCompletion(newTasks);
    return settings.recurrenceOnNextLine ? pruned.reversed.toList() : pruned;
  }

  List<TasksTask> _handleOnCompletion(List<TasksTask> newTasks) {
    if (onCompletion == OnCompletion.ignore ||
        onCompletion == OnCompletion.keep ||
        newTasks.isEmpty) {
      return newTasks;
    }
    final changed = newTasks.last;
    final keepAll = changed.status.type != StatusType.DONE ||
        changed.status.type == status.type;
    if (keepAll) return newTasks;
    if (onCompletion == OnCompletion.delete) {
      return newTasks.where((t) => !identical(t, changed)).toList();
    }
    return newTasks;
  }
}

/// Today's date, read from package:clock so tests can pin it with withClock.
TaskDate _today() => TaskDate.fromDateTime(clock.now());

class _Components {
  final String indentation;
  final String listMarker;
  final Status status;
  final String body;
  final String blockLink;
  _Components(this.indentation, this.listMarker, this.status, this.body,
      this.blockLink);
}

class _Details {
  String description = '';
  Priority priority = Priority.none;
  TaskDate? startDate,
      createdDate,
      scheduledDate,
      dueDate,
      doneDate,
      cancelledDate;
  Recurrence? recurrence;
  String onCompletion = OnCompletion.ignore;
  String id = '';
  List<String> dependsOn = const [];
  List<String> tags = const [];
}

/// The "Tasks: Toggle task done" command on one line: the new text (may hold
/// two lines joined by \n, or be empty when 🏁 delete removes the task).
String toggleLine(String line, TasksSettings settings, {TaskDate? today}) {
  final task = TasksTask.fromLine(line, settings, today: today);
  if (task != null) {
    return task
        .toggleWithRecurrenceInUsersOrder(settings, today: today)
        .map((t) => t.toFileLineString(settings))
        .join('\n');
  }
  final m = TaskRegularExpressions.taskRegex.firstMatch(line);
  if (m != null) {
    final newStatus = m.group(3) == ' ' ? 'x' : ' ';
    return line.replaceFirstMapped(TaskRegularExpressions.taskRegex,
        (x) => '${x.group(1)}${x.group(2)} [$newStatus] ${x.group(4)}');
  }
  if (TaskRegularExpressions.listItemRegex.hasMatch(line)) {
    return line.replaceFirstMapped(TaskRegularExpressions.listItemRegex,
        (x) => '${x.group(1)}${x.group(2)} [ ]');
  }
  return line.replaceFirstMapped(
      TaskRegularExpressions.indentationRegex, (x) => '${x.group(1)}- [ ] ');
}
