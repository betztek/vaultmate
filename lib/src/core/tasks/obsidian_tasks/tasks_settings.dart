import 'status.dart';

/// The Obsidian Tasks settings that change what is read from or written to a
/// task line. Defaults are Tasks' defaults. Mirrors the settings in
/// betztek/Tasks-parity docs/CASE-FORMAT.md §2.
class TasksSettings {
  final String globalFilter;
  final bool removeGlobalFilter;

  /// `tasksPluginEmoji` or `dataview`.
  final String taskFormat;
  final bool recurrenceOnNextLine;
  final bool removeScheduledDateOnRecurrence;
  final bool setCreatedDate;
  final bool setDoneDate;
  final bool setCancelledDate;
  final StatusRegistry statusRegistry;

  TasksSettings({
    this.globalFilter = '',
    this.removeGlobalFilter = false,
    this.taskFormat = 'tasksPluginEmoji',
    this.recurrenceOnNextLine = false,
    this.removeScheduledDateOnRecurrence = false,
    this.setCreatedDate = false,
    this.setDoneDate = true,
    this.setCancelledDate = true,
    StatusRegistry? statusRegistry,
  }) : statusRegistry = statusRegistry ?? StatusRegistry();

  bool get isDataview => taskFormat == 'dataview';

  TasksSettings copyWith({
    String? globalFilter,
    bool? removeGlobalFilter,
    String? taskFormat,
    bool? recurrenceOnNextLine,
    bool? removeScheduledDateOnRecurrence,
    bool? setCreatedDate,
    bool? setDoneDate,
    bool? setCancelledDate,
    StatusRegistry? statusRegistry,
  }) =>
      TasksSettings(
        globalFilter: globalFilter ?? this.globalFilter,
        removeGlobalFilter: removeGlobalFilter ?? this.removeGlobalFilter,
        taskFormat: taskFormat ?? this.taskFormat,
        recurrenceOnNextLine: recurrenceOnNextLine ?? this.recurrenceOnNextLine,
        removeScheduledDateOnRecurrence: removeScheduledDateOnRecurrence ??
            this.removeScheduledDateOnRecurrence,
        setCreatedDate: setCreatedDate ?? this.setCreatedDate,
        setDoneDate: setDoneDate ?? this.setDoneDate,
        setCancelledDate: setCancelledDate ?? this.setCancelledDate,
        statusRegistry: statusRegistry ?? this.statusRegistry,
      );

  // GlobalFilter (src/Config/GlobalFilter.ts)

  bool globalFilterIncludedIn(String description) =>
      description.contains(globalFilter);

  bool globalFilterEquals(String tag) => globalFilter == tag;

  String prependGlobalFilterTo(String description) =>
      '$globalFilter $description';

  /// GlobalFilter.removeAsWordFrom.
  String removeGlobalFilterAsWordFrom(String description) {
    if (globalFilter.isEmpty) return description;
    final re =
        RegExp('(^|\\s)${escapeRegExp(globalFilter)}(\$|\\s)', unicode: true);
    if (re.hasMatch(description)) {
      description = description
          .replaceAllMapped(re, (m) => '${m.group(1)}${m.group(2)}')
          .replaceFirst('  ', ' ')
          .trim();
    }
    return description;
  }
}

/// RegExpTools.escapeRegExp from Tasks.
String escapeRegExp(String s) =>
    s.replaceAllMapped(RegExp(r'[.*+?^${}()|[\]\\]'), (m) => '\\${m.group(0)}');
