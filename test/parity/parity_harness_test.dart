// Tests for the parity harness itself: the strict expected-divergence rules
// (Tasks-parity CASE-FORMAT.md §5) and schema checks.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'parity_harness.dart';

void main() {
  group('evaluate', () {
    test('unlisted and matching passes', () {
      expect(evaluate(listed: false, matches: true), Outcome.pass);
    });
    test('unlisted and differing fails', () {
      expect(evaluate(listed: false, matches: false), Outcome.fail);
    });
    test('listed and differing is a known divergence', () {
      expect(evaluate(listed: true, matches: false), Outcome.knownDivergence);
    });
    test('listed and matching fails as fixed (remove from list)', () {
      expect(evaluate(listed: true, matches: true), Outcome.fixedDivergence);
    });
  });

  group('Goldens', () {
    test('refuses an unknown schema_version', () {
      expect(
          () => Goldens.fromJson({
                'schema_version': 2,
                'tasks_version': 'x',
                'tasks_commit': 'y',
                'cases': [],
              }),
          throwsFormatException);
    });
    test('loads the vendored goldens, matching SOURCE', () {
      final g = Goldens.load();
      final source = File('test/parity/SOURCE').readAsStringSync();
      expect(source, contains('tasks_version: ${g.tasksVersion}\n'));
      expect(source, contains('tasks_commit: ${g.tasksCommit}\n'));
      expect(g.cases, isNotEmpty);
      final ids = g.cases.map((c) => c['id']).toList();
      expect(ids.toSet().length, ids.length, reason: 'case ids are unique');
    });
  });

  group('divergence lists', () {
    late Directory tmp;
    setUp(() => tmp = Directory.systemTemp.createTempSync('parity-'));
    tearDown(() => tmp.deleteSync(recursive: true));

    String write(String body) {
      final f = File('${tmp.path}/d.json')..writeAsStringSync(body);
      return f.path;
    }

    test('reports ids that are not in the goldens', () {
      final g = Goldens(1, 'v', 'c', [
        {'id': 'a'}
      ]);
      final d = loadDivergences(write(
          '{"divergences":[{"id":"a","reason":"r","issue":"#1"},{"id":"gone","reason":"r","issue":"#1"}]}'));
      expect(staleDivergenceIds(g, d), ['gone']);
    });
    test('refuses duplicate ids', () {
      expect(
          () => loadDivergences(write(
              '{"divergences":[{"id":"a","reason":"r","issue":"#1"},{"id":"a","reason":"r","issue":"#1"}]}')),
          throwsFormatException);
    });
    test('requires a reason and an issue', () {
      expect(
          () => loadDivergences(
              write('{"divergences":[{"id":"a","reason":"","issue":"#1"}]}')),
          throwsFormatException);
      expect(
          () => loadDivergences(
              write('{"divergences":[{"id":"a","reason":"r"}]}')),
          throwsFormatException);
    });
  });

  test('diffLines is null for equal lists and explains differences', () {
    expect(diffLines(['a'], ['a']), isNull);
    expect(diffLines(['a'], ['b']), contains('"b"'));
    expect(diffLines(['a'], ['a', 'b']), contains('actual (2)'));
  });
}
