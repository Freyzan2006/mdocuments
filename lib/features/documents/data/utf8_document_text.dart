import 'dart:convert';
import 'dart:io';

final class InvalidUtf8DocumentText implements Exception {
  const InvalidUtf8DocumentText();
}

final _binaryCharacters = RegExp(r'[\x00-\x08\x0b\x0e-\x1f\x7f]');

/// Check that the whole file is UTF-8 text before adding it to Documents.
Future<void> validateUtf8DocumentText(File file) async {
  try {
    await for (final chunk in file.openRead().transform(utf8.decoder)) {
      if (_binaryCharacters.hasMatch(chunk)) {
        throw const InvalidUtf8DocumentText();
      }
    }
  } on FormatException {
    throw const InvalidUtf8DocumentText();
  }
}
