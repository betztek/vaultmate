import 'package:clock/clock.dart';
import 'package:logger/logger.dart';
import 'package:obsi/src/core/tasks/obsidian_tasks/obsidian_tasks.dart';
import 'package:obsi/src/core/tasks/parsers/parser.dart';
import 'package:obsi/src/core/tasks/task.dart';
import 'package:obsi/src/core/tasks/task_source.dart';
import 'package:obsi/src/core/tasks/tasks_bridge.dart';

/// Reads task lines from a Markdown note with Obsidian Tasks' own rules
/// (Task.fromLine in the port): a line is a task if Tasks would treat it as
/// one under the global filter.
class MarkdownParser extends Parser {
  MarkdownParser();

  @override
  List<Task> internalParseTasks(String fileName, String content,
      {int fileNumber = 0,
      String taskFilter = "",
      TasksSettings? tasksSettings,
      bool autoDetectFormat = false}) {
    Logger().i("Parsing markdown: $fileName");
    final settings =
        (tasksSettings ?? TasksSettings()).copyWith(globalFilter: taskFilter);
    return _parseTasks(content, settings,
        fileNumber: fileNumber,
        fileName: fileName,
        autoDetectFormat: autoDetectFormat);
  }

  /// Counts the width of the whitespace between [start] and [end] (exclusive),
  /// treating a space as 1 column and a tab as 4 columns, so indentation
  /// that mixes tabs and spaces still compares consistently (see
  /// research.md Decision 3).
  int _indentWidth(String content, int start, int end) {
    int width = 0;
    for (int j = start; j < end; j++) {
      width += content[j] == '\t' ? 4 : 1;
    }
    return width;
  }

  static bool _hasNoFields(TasksTask t) =>
      t.priority == Priority.none &&
      t.createdDate == null &&
      t.startDate == null &&
      t.scheduledDate == null &&
      t.dueDate == null &&
      t.doneDate == null &&
      t.cancelledDate == null &&
      t.recurrence == null &&
      t.onCompletion.isEmpty &&
      t.id.isEmpty &&
      t.dependsOn.isEmpty;

  List<Task> _parseTasks(String content, TasksSettings settings,
      {int fileNumber = 0,
      String fileName = "",
      bool autoDetectFormat = false}) {
    final other = settings.copyWith(
        taskFormat: settings.isDataview ? 'tasksPluginEmoji' : 'dataview');
    final List<Task> tasks = [];
    // Tracks the nesting stack for this file only: a task's parent is the
    // nearest preceding task (in source order) with a strictly lower
    // indentWidth. See contracts/depth_computation_contract.md.
    // Entries: (indentWidth, depth, TaskSource.id) of every task line,
    // with or without the global filter.
    final List<(int, int, int)> depthStack = [];
    final today = TaskDate.fromDateTime(clock.now());

    var lineStart = 0;
    while (lineStart <= content.length) {
      var nextLine = content.indexOf('\n', lineStart);
      if (nextLine < 0) nextLine = content.length;
      // A CRLF file: the \r is not part of the task line.
      final lineEnd = nextLine > lineStart && content[nextLine - 1] == '\r'
          ? nextLine - 1
          : nextLine;
      final line = content.substring(lineStart, lineEnd);

      if (TaskRegularExpressions.taskRegex.hasMatch(line)) {
        var offset = lineStart;
        while (offset < lineEnd &&
            (content[offset] == ' ' || content[offset] == '\t')) {
          offset++;
        }
        final indentWidth = _indentWidth(content, lineStart, offset);
        final source =
            TaskSource(fileNumber, fileName, offset, lineEnd - offset);

        // Resolve depth/parent before the global-filter check, so a task
        // line without the filter still anchors the stack for its children.
        while (depthStack.isNotEmpty && depthStack.last.$1 >= indentWidth) {
          depthStack.removeLast();
        }
        final parent = depthStack.isNotEmpty ? depthStack.last : null;
        final depth = parent == null ? 0 : parent.$2 + 1;
        depthStack.add((indentWidth, depth, source.id));

        var tasksTask = TasksTask.fromLine(line, settings, today: today);
        var format = settings;
        if (autoDetectFormat && tasksTask != null && _hasNoFields(tasksTask)) {
          final alt = TasksTask.fromLine(line, other, today: today);
          if (alt != null && !_hasNoFields(alt)) {
            tasksTask = alt;
            format = other;
          }
        }
        if (tasksTask != null) {
          final task = taskFromTasks(tasksTask, format, taskSource: source);
          task.tasksFormat = format.taskFormat;
          task.depth = depth;
          task.parentTaskId = parent?.$3;
          tasks.add(task);
        }
      }
      if (nextLine == content.length) break;
      lineStart = nextLine + 1;
    }
    return tasks;
  }
}
