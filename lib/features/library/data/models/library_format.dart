import 'dart:typed_data';

import 'package:reader_documents/features/documents/data/models/document_file.dart';

/// File formats the library can download — only ones the document list
/// accepts, so a downloaded book lands next to imported files.
enum LibraryFormat {
  pdf(DocumentType.pdf, [0x25, 0x50, 0x44, 0x46]), // %PDF
  djvu(DocumentType.djvu, [
    0x41,
    0x54,
    0x26,
    0x54,
    0x46,
    0x4F,
    0x52,
    0x4D,
  ]), // AT&TFORM
  docx(DocumentType.docx, [0x50, 0x4B, 0x03, 0x04]); // ZIP container

  const LibraryFormat(this._documentType, this._magic);

  final DocumentType _documentType;
  final List<int> _magic;

  String get extension => _documentType.extensions.first;

  String get label => _documentType.label;

  /// Bytes needed by [matchesHeader].
  static const headerLength = 8;

  /// Whether [header] (the first bytes of a file) looks like this format.
  /// Guards against saving an HTML error page under a `.pdf` name.
  bool matchesHeader(Uint8List header) {
    if (header.length < _magic.length) return false;
    for (var i = 0; i < _magic.length; i++) {
      if (header[i] != _magic[i]) return false;
    }
    return true;
  }
}
