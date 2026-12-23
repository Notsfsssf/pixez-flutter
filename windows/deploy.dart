import 'dart:io';

import 'package:msix/msix.dart';

String _resolveArchitecture(List<String> arguments) {
  for (var i = 0; i < arguments.length; i++) {
    final arg = arguments[i];
    if (arg.startsWith('--architecture=')) {
      return arg.substring('--architecture='.length).toLowerCase();
    }
    if ((arg == '--architecture' || arg == '-h') && i + 1 < arguments.length) {
      return arguments[i + 1].toLowerCase();
    }
  }
  final hostArch =
      Platform.environment['PROCESSOR_ARCHITECTURE']?.toUpperCase();
  return hostArch == 'ARM64' ? 'arm64' : 'x64';
}

bool _hasArchitectureArg(List<String> arguments) {
  return arguments.any(
    (arg) =>
        arg == '--architecture' ||
        arg == '-h' ||
        arg.startsWith('--architecture='),
  );
}

Future<void> main(List<String> arguments) async {
  final release = arguments.contains('--release');
  final architecture = _resolveArchitecture(arguments);
  final buildMode = release ? 'Release' : 'Debug';
  final manifest =
      'build\\windows\\$architecture\\runner\\$buildMode\\AppxManifest.xml';

  await Msix([
    if (!release) '--debug',
    if (!_hasArchitectureArg(arguments)) '--architecture=$architecture',
    '--sign-msix=false',
    ...arguments,
  ]).build();

  print('\r\npackage deploying...');
  final result = await Process.run(
    'powershell.exe',
    [
      '-NoLogo',
      '-NoProfile',
      '-NonInteractive',
      '-Command',
      '{Add-AppxPackage -Path ${manifest} -Register}',
    ],
  );

  if (result.exitCode == 0)
    print('deploy finished.');
  else
    print(result.stderr);
}
