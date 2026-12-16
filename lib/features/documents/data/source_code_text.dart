import 'dart:convert';
import 'dart:io';

final class InvalidSourceCodeText implements Exception {
  const InvalidSourceCodeText();
}

final _binaryCharacters = RegExp(r'[\x00-\x08\x0b\x0e-\x1f\x7f]');

/// File extensions alone cannot distinguish TypeScript from MPEG transport
/// streams. Validate the complete stream before adding it to Documents.
Future<void> validateSourceCodeText(File file) async {
  try {
    await for (final chunk in file.openRead().transform(utf8.decoder)) {
      if (_binaryCharacters.hasMatch(chunk)) {
        throw const InvalidSourceCodeText();
      }
    }
  } on FormatException {
    throw const InvalidSourceCodeText();
  }
}
