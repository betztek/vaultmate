// Copies Tasks-parity goldens into test/parity/ and records their source.
//
// Usage (from the repo root):
//   dart run tool/sync_parity_goldens.dart <ref>            # fetches betztek/Tasks-parity
//   dart run tool/sync_parity_goldens.dart --local <path>   # a local Tasks-parity checkout
//
// <ref> is a branch, tag or commit SHA. The script never runs during `flutter test`.
// See test/parity/README.md.
import 'dart:convert';
import 'dart:io';

const repoUrl = 'https://github.com/betztek/Tasks-parity';
const supportedSchemaVersions = {1};
const goldensPath = 'test/parity/parity-cases.json';
const sourcePath = 'test/parity/SOURCE';
const divergenceFiles = [
  'test/parity/expected-divergences.json',
  'test/parity/port-divergences.json',
];

Future<String> _git(List<String> args, {String? cwd}) async {
  final r = await Process.run('git', args, workingDirectory: cwd);
  if (r.exitCode != 0) {
    stderr.writeln('git ${args.join(' ')} failed:\n${r.stderr}');
    exit(1);
  }
  return (r.stdout as String).trim();
}

Future<void> main(List<String> argv) async {
  if (argv.isEmpty || (argv.first == '--local' && argv.length != 2)) {
    stderr.writeln('usage: sync_parity_goldens.dart <ref> | --local <path>');
    exit(64);
  }
  late final String ref;
  late final String sha;
  late final String content;
  if (argv.first == '--local') {
    final dir = argv[1];
    ref = await _git(['rev-parse', '--abbrev-ref', 'HEAD'], cwd: dir);
    sha = await _git(['rev-parse', 'HEAD'], cwd: dir);
    final dirty = await _git(['status', '--porcelain', 'out/parity-cases.json'],
        cwd: dir);
    if (dirty.isNotEmpty) {
      stderr.writeln(
          '$dir has uncommitted changes to out/parity-cases.json; commit first.');
      exit(1);
    }
    content =
        '${await _git(['show', 'HEAD:out/parity-cases.json'], cwd: dir)}\n';
  } else {
    ref = argv.first;
    final tmp = await Directory.systemTemp.createTemp('tasks-parity-');
    try {
      await _git(['init', '-q'], cwd: tmp.path);
      await _git(['fetch', '-q', '--depth', '1', '$repoUrl.git', ref],
          cwd: tmp.path);
      sha = await _git(['rev-parse', 'FETCH_HEAD'], cwd: tmp.path);
      content = '${await _git([
            'show',
            'FETCH_HEAD:out/parity-cases.json'
          ], cwd: tmp.path)}\n';
    } finally {
      await tmp.delete(recursive: true);
    }
  }

  final fresh = jsonDecode(content) as Map<String, dynamic>;
  final schema = fresh['schema_version'];
  if (!supportedSchemaVersions.contains(schema)) {
    stderr.writeln('schema_version $schema is not supported by test/parity '
        '(supported: $supportedSchemaVersions). Update the harness first.');
    exit(1);
  }

  final old = File(goldensPath).existsSync()
      ? jsonDecode(File(goldensPath).readAsStringSync()) as Map<String, dynamic>
      : <String, dynamic>{'cases': []};
  Map<String, String> byId(Map<String, dynamic> g) => {
        for (final c in (g['cases'] as List).cast<Map<String, dynamic>>())
          c['id'] as String: jsonEncode(c),
      };
  final before = byId(old);
  final after = byId(fresh);
  final report = <String>[
    if (old['tasks_version'] != fresh['tasks_version'])
      'tasks_version: ${old['tasks_version']} -> ${fresh['tasks_version']}',
    for (final id in after.keys.where((k) => !before.containsKey(k)))
      'added: $id',
    for (final id in before.keys.where((k) => !after.containsKey(k)))
      'removed: $id',
    for (final id in after.keys
        .where((k) => before.containsKey(k) && before[k] != after[k]))
      'changed: $id',
  ];

  File(goldensPath).writeAsStringSync(content);
  File(sourcePath).writeAsStringSync([
    'repo: $repoUrl',
    'ref: $ref',
    'commit: $sha',
    'tasks_version: ${fresh['tasks_version']}',
    'tasks_commit: ${fresh['tasks_commit']}',
    'schema_version: $schema',
    '',
  ].join('\n'));

  stdout.writeln(
      'Synced $goldensPath from $ref ($sha), Tasks ${fresh['tasks_version']}.');
  stdout.writeln(report.isEmpty ? 'No case changes.' : report.join('\n'));

  var stale = false;
  for (final path in divergenceFiles) {
    final f = File(path);
    if (!f.existsSync()) continue;
    final listed =
        ((jsonDecode(f.readAsStringSync()) as Map)['divergences'] as List)
            .map((d) => (d as Map)['id'] as String);
    for (final id in listed.where((id) => !after.containsKey(id))) {
      stderr.writeln(
          'WARNING: $path lists $id, which is no longer in the goldens.');
      stale = true;
    }
  }
  if (stale) exitCode = 2;
}
