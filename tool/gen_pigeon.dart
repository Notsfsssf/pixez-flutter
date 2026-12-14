import 'dart:convert';
import 'dart:io';

Future<void> main() async {
  final pluginsDir = Directory('plugins');
  if (!pluginsDir.existsSync()) return;

  final dirs = pluginsDir
      .listSync()
      .whereType<Directory>()
      .where((d) => d.uri.pathSegments.where((s) => s.isNotEmpty).last.startsWith('pixez_'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  for (final dir in dirs) {
    final pigeonFile = File('${dir.path}${Platform.pathSeparator}pigeons${Platform.pathSeparator}messages.dart');
    if (!pigeonFile.existsSync()) continue;

    final name = dir.uri.pathSegments.where((s) => s.isNotEmpty).last;
    final packageConfig = File(
      '${dir.path}${Platform.pathSeparator}.dart_tool${Platform.pathSeparator}package_config.json',
    );
    if (!packageConfig.existsSync()) {
      stdout.writeln('==> Fetching dependencies for $name');
      final pubGet = await Process.run(
        'flutter',
        ['pub', 'get'],
        workingDirectory: dir.path,
        runInShell: true,
        stdoutEncoding: utf8,
        stderrEncoding: utf8,
      );
      stdout.write(pubGet.stdout);
      stderr.write(pubGet.stderr);
      if (pubGet.exitCode != 0) {
        exit(pubGet.exitCode);
      }
    }

    stdout.writeln('==> Generating pigeon for $name');
    final result = await Process.run(
      'dart',
      ['run', 'pigeon', '--input', 'pigeons/messages.dart'],
      workingDirectory: dir.path,
      runInShell: true,
      stdoutEncoding: utf8,
      stderrEncoding: utf8,
    );
    stdout.write(result.stdout);
    stderr.write(result.stderr);
    if (result.exitCode != 0) {
      exit(result.exitCode);
    }
  }
}
