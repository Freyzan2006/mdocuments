import 'dart:io';

import 'doc/doc_text.dart';
import 'models/document_file.dart';
import 'utf8_document_text.dart';

typedef ValidateDocumentImport = Future<void> Function(
  DocumentType type,
  File stagedCopy,
);

/// Defines the optional content check for each format. The repository gives
/// it a staged copy so it checks the same bytes that will enter the library.
abstract final class DocumentImportValidator {
  static Future<void> validate(DocumentType type, File stagedCopy) async {
    final validator = switch (type) {
      DocumentType.sourceCode ||
      DocumentType.plainText => validateUtf8DocumentText,
      DocumentType.doc => validateDocDocument,
      DocumentType.pdf ||
      DocumentType.docx ||
      DocumentType.powerpoint ||
      DocumentType.djvu ||
      DocumentType.markdown ||
      DocumentType.other => null,
    };
    await validator?.call(stagedCopy);
  }
}
