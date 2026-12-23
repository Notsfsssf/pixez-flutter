import 'dart:io';

import 'package:msix/msix.dart';

String requiredEnvironment(String name) {
  final value = Platform.environment[name];
  if (value == null || value.isEmpty) {
    throw StateError('Missing environment variable: $name');
  }
  return value;
}

String resolveArchitecture() {
  final configured = Platform.environment['MSIX_ARCHITECTURE']?.toLowerCase();
  if (configured != null && configured.isNotEmpty) {
    if (configured == 'x64' || configured == 'arm64') {
      return configured;
    }
    throw StateError(
      'Unsupported MSIX_ARCHITECTURE: $configured (expected x64 or arm64)',
    );
  }
  final hostArch =
      Platform.environment['PROCESSOR_ARCHITECTURE']?.toUpperCase();
  return hostArch == 'ARM64' ? 'arm64' : 'x64';
}

Future<void> main() async {
  final architecture = resolveArchitecture();
  final defaultOutputName = architecture == 'arm64'
      ? 'windows-arm64-release'
      : 'windows-x86_64-release';
  final configuredOutputName = Platform.environment['MSIX_OUTPUT_NAME'];
  final outputName =
      configuredOutputName != null && configuredOutputName.isNotEmpty
      ? configuredOutputName
      : defaultOutputName;

  // Keep passwords out of dart.bat/cmd.exe argument parsing on Windows.
  await Msix([
    '--certificate-path=${requiredEnvironment('CERTIFICATE_PATH')}',
    '--certificate-password=${requiredEnvironment('CERTIFICATE_PASSWORD')}',
    '--publisher=${requiredEnvironment('CERTIFICATE_SUBJECT')}',
    '--version=${requiredEnvironment('MSIX_VERSION')}',
    '--architecture=$architecture',
    '--build-windows=false',
    '--output-name=$outputName',
  ]).create();
}
