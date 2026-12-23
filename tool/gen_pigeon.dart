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

  const maxConcurrency = 4;
  var nextIndex = 0;
  var hasFailure = false;

  Future<void> worker() async {
    while (true) {
      if (hasFailure) return;
      final index = nextIndex++;
      if (index >= dirs.length) return;

      final dir = dirs[index];
      final pigeonFile = File(
        '${dir.path}${Platform.pathSeparator}pigeons${Platform.pathSeparator}messages.dart',
      );
      if (!pigeonFile.existsSync()) continue;

      final name = dir.uri.pathSegments.where((s) => s.isNotEmpty).last;
      final log = StringBuffer();
      final packageConfig = File(
        '${dir.path}${Platform.pathSeparator}.dart_tool${Platform.pathSeparator}package_config.json',
      );
      if (!packageConfig.existsSync()) {
        log.writeln('==> Fetching dependencies for $name');
        final pubGet = await Process.run(
          'flutter',
          ['pub', 'get'],
          workingDirectory: dir.path,
          runInShell: true,
          stdoutEncoding: utf8,
          stderrEncoding: utf8,
        );
        log.write(pubGet.stdout);
        log.write(pubGet.stderr);
        if (pubGet.exitCode != 0) {
          stdout.write(log.toString());
          hasFailure = true;
          exitCode = pubGet.exitCode;
          return;
        }
      }

      log.writeln('==> Generating pigeon for $name');
      final result = await Process.run(
        'dart',
        ['run', 'pigeon', '--input', 'pigeons/messages.dart'],
        workingDirectory: dir.path,
        runInShell: true,
        stdoutEncoding: utf8,
        stderrEncoding: utf8,
      );
      log.write(result.stdout);
      log.write(result.stderr);
      stdout.write(log.toString());
      if (result.exitCode != 0) {
        hasFailure = true;
        exitCode = result.exitCode;
        return;
      }
    }
  }

  await Future.wait(List.generate(maxConcurrency, (_) => worker()));
}
