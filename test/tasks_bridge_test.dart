// VaultMate <-> Obsidian Tasks bridge: settings from the vault, safe line
// replacement, and the VaultMate extensions kept on the line.
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:obsi/src/core/tasks/task.dart';
import 'package:obsi/src/core/tasks/task_manager.dart';
import 'package:obsi/src/core/tasks/tasks_settings_reader.dart';

import 'in_memory_tasks_file_storage.dart';

const dataJson = '''
{
  "globalFilter": "#ignored",
  "taskFormat": "dataview",
  "setCreatedDate": true,
  "setDoneDate": false,
  "recurrenceOnNextLine": true,
  "statusSettings": {
    "coreStatuses": [
      {"symbol": " ", "name": "Todo", "nextStatusSymbol": "x", "availableAsCommand": true, "type": "TODO"},
      {"symbol": "x", "name": "Done", "nextStatusSymbol": " ", "availableAsCommand": true, "type": "DONE"}
    ],
    "customStatuses": [
      {"symbol": "/", "name": "In Progress", "nextStatusSymbol": "x", "availableAsCommand": true, "type": "IN_PROGRESS"},
      {"symbol": "-", "name": "Cancelled", "nextStatusSymbol": " ", "availableAsCommand": true, "type": "CANCELLED"},
      {"symbol": ">", "name": "Forwarded", "nextStatusSymbol": "x", "availableAsCommand": false, "type": "ON_HOLD"}
    ]
  }
}
''';

Future<String> read(InMemoryTasksFileStorage s, String path) =>
    s.getFile(path).readAsString();

void main() {
  group('tasksSettingsFromJson', () {
    test('reads the settings that change task lines; ignores the filter', () {
      final s = tasksSettingsFromJson({
        'taskFormat': 'dataview',
        'setCreatedDate': true,
        'globalFilter': '#x'
      });
      expect(s.taskFormat, 'dataview');
      expect(s.setCreatedDate, isTrue);
      expect(s.setDoneDate, isTrue, reason: 'missing keys keep Tasks defaults');
      expect(s.globalFilter, '');
    });
  });

  group('TaskManager with Tasks settings in the vault', () {
    late InMemoryTasksFileStorage storage;
    setUp(() async {
      storage = InMemoryTasksFileStorage();
      await storage
          .getFile('/v/.obsidian/plugins/obsidian-tasks-plugin/data.json')
          .writeAsString(dataJson);
    });

    test('uses them to read and write task lines', () async {
      await storage.getFile('/v/a.md').writeAsString(
          '- [ ] Daily [repeat:: every day] [due:: 2026-11-14]\n- [>] Waiting');
      final tm = TaskManager(storage);
      await tm.loadTasks('/v');
      expect(tm.tasks.length, 2);
      expect(tm.tasks[0].due, DateTime(2026, 11, 14));
      expect(tm.tasks[1].tasksTask!.status.name, 'Forwarded');

      await withClock(Clock.fixed(DateTime(2026, 11, 14, 12)), () async {
        await tm.toggleTask(tm.tasks[0]);
      });
      // Dataview format, no done date, created date set, next occurrence below.
      expect(
          await read(storage, '/v/a.md'),
          '- [x] Daily  [repeat:: every day]  [due:: 2026-11-14]\n'
          '- [ ] Daily  [repeat:: every day]  [created:: 2026-11-14]  [due:: 2026-11-15]\n'
          '- [>] Waiting');
    });

    test('prefers the enabled plugin when both have settings', () async {
      await storage
          .getFile('/v/.obsidian/plugins/obsidian-tasks-jb/data.json')
          .writeAsString('{"taskFormat": "tasksPluginEmoji"}');
      await storage
          .getFile('/v/.obsidian/community-plugins.json')
          .writeAsString('["obsidian-tasks-jb"]');
      final s = await readTasksSettings(storage, '/v');
      expect(s!.taskFormat, 'tasksPluginEmoji');
    });
  });

  group('writing a task line', () {
    late InMemoryTasksFileStorage storage;
    late TaskManager tm;
    setUp(() async {
      storage = InMemoryTasksFileStorage();
      tm = TaskManager(storage);
    });

    test('keeps the rest of the line when one field changes', () async {
      await storage.getFile('/v/a.md').writeAsString(
          '# Notes\n  * [ ] Call #task bob #home 📅 2026-11-20 ^blk');
      await tm.loadTasks('/v', taskFilter: '#task');
      final t = tm.tasks.single;
      expect(t.description, 'Call bob');
      expect(t.tags, ['home']);
      t.due = DateTime(2026, 11, 21);
      await tm.saveTask(t);
      expect(await read(storage, '/v/a.md'),
          '# Notes\n  * [ ] Call #task bob #home 📅 2026-11-21 ^blk');
      expect(t.due, DateTime(2026, 11, 21), reason: 'task updated in place');
    });

    test('keeps CRLF line endings', () async {
      await storage
          .getFile('/v/a.md')
          .writeAsString('- [ ] One\r\n- [ ] Two\r\n');
      await tm.loadTasks('/v');
      await withClock(Clock.fixed(DateTime(2026, 11, 14, 12)), () async {
        await tm.toggleTask(tm.tasks[1]);
      });
      expect(await read(storage, '/v/a.md'),
          '- [ ] One\r\n- [x] Two ✅ 2026-11-14\r\n');
    });

    test('refuses to write when the line changed on disk', () async {
      await storage.getFile('/v/a.md').writeAsString('- [ ] One');
      await tm.loadTasks('/v');
      await storage.getFile('/v/a.md').writeAsString('- [ ] One, edited');
      await expectLater(tm.toggleTask(tm.tasks.single), throwsStateError);
      expect(await read(storage, '/v/a.md'), '- [ ] One, edited');
    });

    test('finds the line if it moved', () async {
      await storage.getFile('/v/a.md').writeAsString('- [ ] One');
      await tm.loadTasks('/v');
      await storage
          .getFile('/v/a.md')
          .writeAsString('new first line\n- [ ] One');
      await withClock(Clock.fixed(DateTime(2026, 11, 14, 12)), () async {
        await tm.toggleTask(tm.tasks.single);
      });
      expect(await read(storage, '/v/a.md'),
          'new first line\n- [x] One ✅ 2026-11-14');
    });

    test('keeps a (@HH:mm) reminder time and edits it in place', () async {
      await storage
          .getFile('/v/a.md')
          .writeAsString('- [ ] Meeting (@10:30) #work ⏳ 2026-11-20');
      await tm.loadTasks('/v');
      final t = tm.tasks.single;
      expect(t.description, 'Meeting');
      expect(t.scheduledTime, isTrue);
      expect(t.scheduled, DateTime(2026, 11, 20, 10, 30, 1));
      t.scheduled = DateTime(2026, 11, 20, 11, 0, 1);
      await tm.saveTask(t);
      expect(await read(storage, '/v/a.md'),
          '- [ ] Meeting (@11:00) #work ⏳ 2026-11-20');
    });

    test('editor keeps typed tags where they were typed', () async {
      await storage.getFile('/v/a.md').writeAsString('- [ ] #task Old #x');
      await tm.loadTasks('/v', taskFilter: '#task');
      final t = tm.tasks.single;
      t.description = 'New #home text';
      await tm.saveTask(t, viaEditor: true);
      expect(await read(storage, '/v/a.md'), '- [ ] #task New #home text #x');
    });

    test('a new task gets Tasks fields in Tasks order', () async {
      await storage.getFile('/v/a.md').writeAsString('# Inbox');
      await tm.loadTasks('/v', taskFilter: '#task');
      final t = Task('Buy milk #errand',
          priority: TaskPriority.high, due: DateTime(2026, 11, 20));
      await tm.saveTask(t, filePath: '/v/a.md', viaEditor: true);
      expect(await read(storage, '/v/a.md'),
          '# Inbox\n- [ ] #task Buy milk #errand ⏫ 📅 2026-11-20');
    });
  });
}
