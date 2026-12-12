// Reads the Obsidian Tasks plugin settings from the vault, so VaultMate reads
// and writes task lines with the same settings Tasks uses.
import 'dart:convert';

import 'package:logger/logger.dart';
import 'package:obsi/src/core/storage/storage_interfaces.dart';
import 'package:obsi/src/core/tasks/obsidian_tasks/obsidian_tasks.dart';

/// Plugin ids whose settings are read, in order of preference when both are
/// enabled: the owner's Tasks fork, then official Tasks.
const tasksPluginIds = ['obsidian-tasks-jb', 'obsidian-tasks-plugin'];

/// The Tasks settings stored in [vaultPath]'s `.obsidian` folder, or null if
/// no enabled Tasks plugin's `data.json` can be read. The global filter is
/// left empty: VaultMate's own global-filter setting is used instead.
Future<TasksSettings?> readTasksSettings(
    TasksFileStorage storage, String vaultPath) async {
  final config = '$vaultPath/.obsidian';
  Future<String?> read(String path) async {
    try {
      final f = storage.getFile(path);
      if (!await f.exists()) return null;
      return await f.readAsString();
    } catch (_) {
      return null;
    }
  }

  var enabled = <String>[];
  final community = await read('$config/community-plugins.json');
  if (community != null) {
    try {
      enabled = (jsonDecode(community) as List).cast<String>();
    } catch (_) {}
  }
  final candidates = [
    ...tasksPluginIds.where(enabled.contains),
    ...tasksPluginIds.where((id) => !enabled.contains(id)),
  ];
  for (final id in candidates) {
    final data = await read('$config/plugins/$id/data.json');
    if (data == null) continue;
    try {
      return tasksSettingsFromJson(jsonDecode(data) as Map<String, dynamic>);
    } catch (e) {
      Logger().e('Could not read Tasks settings of $id', error: e);
    }
  }
  return null;
}

/// Tasks' Settings object (data.json) as [TasksSettings]. Missing keys get
/// Tasks' defaults.
TasksSettings tasksSettingsFromJson(Map<String, dynamic> json) {
  final d = TasksSettings();
  bool b(String key, bool fallback) =>
      json[key] is bool ? json[key] as bool : fallback;

  StatusRegistry? registry;
  final ss = json['statusSettings'];
  if (ss is Map) {
    Status status(Map s) => Status(
          s['symbol'] as String,
          s['name'] as String,
          s['nextStatusSymbol'] as String,
          s['availableAsCommand'] as bool? ?? false,
          statusTypeFromName(s['type'] as String),
        );
    final core = (ss['coreStatuses'] as List? ?? const []).cast<Map>();
    final custom = (ss['customStatuses'] as List? ?? const []).cast<Map>();
    registry = StatusRegistry.fromStatuses([
      ...core.map(status),
      ...custom.map(status),
    ]);
  }

  return TasksSettings(
    removeGlobalFilter: b('removeGlobalFilter', d.removeGlobalFilter),
    taskFormat:
        json['taskFormat'] == 'dataview' ? 'dataview' : 'tasksPluginEmoji',
    recurrenceOnNextLine: b('recurrenceOnNextLine', d.recurrenceOnNextLine),
    removeScheduledDateOnRecurrence:
        b('removeScheduledDateOnRecurrence', d.removeScheduledDateOnRecurrence),
    setCreatedDate: b('setCreatedDate', d.setCreatedDate),
    setDoneDate: b('setDoneDate', d.setDoneDate),
    setCancelledDate: b('setCancelledDate', d.setCancelledDate),
    statusRegistry: registry,
  );
}
