// Shared harness for the parity suites in this folder. Goldens come from
// betztek/Tasks-parity (real Obsidian Tasks code); see README.md.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:obsi/src/core/tasks/obsidian_tasks/obsidian_tasks.dart';

const supportedSchemaVersions = {1};

/// A case's settings (CASE-FORMAT.md §2) as Tasks settings.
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

/// The parsed goldens file.
class Goldens {
  final int schemaVersion;
  final String tasksVersion;
  final String tasksCommit;
  final List<Map<String, dynamic>> cases;

  Goldens(this.schemaVersion, this.tasksVersion, this.tasksCommit, this.cases);

  factory Goldens.fromJson(Map<String, dynamic> json) {
    final v = json['schema_version'];
    if (v is! int || !supportedSchemaVersions.contains(v)) {
      throw FormatException(
          'parity-cases.json schema_version $v is not supported (supported: $supportedSchemaVersions)');
    }
    return Goldens(
        v,
        json['tasks_version'] as String,
        json['tasks_commit'] as String,
        (json['cases'] as List).cast<Map<String, dynamic>>());
  }

  static Goldens load([String path = 'test/parity/parity-cases.json']) =>
      Goldens.fromJson(
          jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>);
}

class Divergence {
  final String id;
  final String reason;
  final String issue;
  Divergence(this.id, this.reason, this.issue);
}

Map<String, Divergence> loadDivergences(String path) {
  final json =
      jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
  final out = <String, Divergence>{};
  for (final d in (json['divergences'] as List).cast<Map<String, dynamic>>()) {
    final id = d['id'] as String;
    if (out.containsKey(id)) throw FormatException('$path lists $id twice');
    for (final k in ['reason', 'issue']) {
      if (d[k] is! String || (d[k] as String).isEmpty) {
        throw FormatException('$path: $id needs a non-empty "$k"');
      }
    }
    out[id] = Divergence(id, d['reason'] as String, d['issue'] as String);
  }
  return out;
}

enum Outcome { pass, fail, knownDivergence, fixedDivergence }

/// Strict expected-failure rules (Tasks-parity CASE-FORMAT.md §5).
Outcome evaluate({required bool listed, required bool matches}) {
  if (!listed) return matches ? Outcome.pass : Outcome.fail;
  return matches ? Outcome.fixedDivergence : Outcome.knownDivergence;
}

/// Ids listed as divergences that are not in the goldens (stale or misspelled).
List<String> staleDivergenceIds(
    Goldens goldens, Map<String, Divergence> divergences) {
  final ids = goldens.cases.map((c) => c['id'] as String).toSet();
  return divergences.keys.where((id) => !ids.contains(id)).toList()..sort();
}

/// The difference between expected and actual, or null when they match.
typedef CaseRunner = Future<String?> Function(Map<String, dynamic> c);

/// Registers one test per case, named by case id, applying the strict rules.
void registerParityTests({
  required String suite,
  required Goldens goldens,
  required Map<String, Divergence> divergences,
  required CaseRunner run,
}) {
  group(suite, () {
    test('expected-divergences lists only case ids from the goldens', () {
      expect(staleDivergenceIds(goldens, divergences), isEmpty,
          reason: 'remove stale ids from the divergence list');
    });
    for (final c in goldens.cases) {
      final id = c['id'] as String;
      test(id, () async {
        final diff = await run(c);
        final d = divergences[id];
        switch (evaluate(listed: d != null, matches: diff == null)) {
          case Outcome.pass:
            break;
          case Outcome.fail:
            fail('$id: ${c['description']}\n$diff');
          case Outcome.knownDivergence:
            // ignore: avoid_print
            print('known divergence $id: ${d!.reason} (${d.issue})');
          case Outcome.fixedDivergence:
            fail('divergence fixed, remove $id from the divergence list');
        }
      });
    }
  });
}

/// A readable line-by-line comparison, or null if equal.
String? diffLines(List<String>? expected, List<String>? actual,
    {String label = 'lines'}) {
  if (expected == null && actual == null) return null;
  final e = expected ?? const [];
  final a = actual ?? const [];
  if (e.length == a.length) {
    var same = true;
    for (var i = 0; i < e.length; i++) {
      if (e[i] != a[i]) same = false;
    }
    if (same) return null;
  }
  final b = StringBuffer('$label differ:\n');
  b.writeln('  expected (${e.length}):');
  for (final l in e) {
    b.writeln('    ${jsonEncode(l)}');
  }
  b.writeln('  actual (${a.length}):');
  for (final l in a) {
    b.writeln('    ${jsonEncode(l)}');
  }
  return b.toString();
}

/// Compares two JSON-like values; returns the paths that differ.
List<String> diffJson(Object? expected, Object? actual, [String path = '']) {
  if (expected is Map && actual is Map) {
    final keys = {...expected.keys, ...actual.keys};
    return [
      for (final k in keys) ...diffJson(expected[k], actual[k], '$path.$k')
    ];
  }
  if (expected is List && actual is List) {
    if (expected.length != actual.length) {
      return [
        '$path: expected ${jsonEncode(expected)}, actual ${jsonEncode(actual)}'
      ];
    }
    return [
      for (var i = 0; i < expected.length; i++)
        ...diffJson(expected[i], actual[i], '$path[$i]')
    ];
  }
  if (expected == actual) return const [];
  return [
    '$path: expected ${jsonEncode(expected)}, actual ${jsonEncode(actual)}'
  ];
}
