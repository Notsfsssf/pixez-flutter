import 'dart:convert';
import 'dart:io';

import 'package:html/parser.dart' as html_parser;

void main(List<String> args) {
  final path = args.isNotEmpty ? args.first : 'comment_element.html';
  final file = File(path);
  if (!file.existsSync()) {
    stderr.writeln('File not found: ${file.path}');
    exit(1);
  }

  final document = html_parser.parse(file.readAsStringSync());
  final urlPattern = RegExp(r'https?://[^\s"\x27)]+');
  final result = <String, String>{};

  for (final tag in document.querySelectorAll('button, emoji-mart-emoji')) {
    final style = tag.querySelector('span')?.attributes['style'];
    final label = tag.attributes['aria-label'];
    if (style == null || label == null) continue;

    final match = urlPattern.firstMatch(style);
    if (match == null) continue;

    final url = match.group(0)!;
    final fileName = Uri.parse(url).pathSegments.last;
    stdout.writeln(label);
    stdout.writeln(fileName);
    result[label] = fileName;
  }

  stdout.writeln(jsonEncode(result));
}
