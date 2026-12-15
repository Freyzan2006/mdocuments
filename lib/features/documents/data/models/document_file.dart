enum DocumentType {
  pdf,
  docx,
  djvu,
  markdown,
  other;

  String get label => switch (this) {
    DocumentType.pdf => 'PDF',
    DocumentType.docx => 'DOCX',
    DocumentType.djvu => 'DjVu',
    DocumentType.markdown => 'Markdown',
    DocumentType.other => 'Other',
  };
}

const _documentTypesByExtension = {
  'pdf': DocumentType.pdf,
  'docx': DocumentType.docx,
  'djvu': DocumentType.djvu,
  'md': DocumentType.markdown,
  'markdown': DocumentType.markdown,
};

final supportedDocumentExtensions = List<String>.unmodifiable(
  _documentTypesByExtension.keys,
);

DocumentType documentTypeFromExtension(String extension) =>
    _documentTypesByExtension[extension.toLowerCase()] ?? DocumentType.other;

class DocumentFile {
  const DocumentFile({
    required this.path,
    required this.name,
    required this.type,
    required this.sizeBytes,
    required this.modifiedAt,
  });

  final String path;
  final String name;
  final DocumentType type;
  final int sizeBytes;
  final DateTime modifiedAt;

  DocumentFile copyWith({
    String? path,
    String? name,
    DocumentType? type,
    int? sizeBytes,
    DateTime? modifiedAt,
  }) => DocumentFile(
    path: path ?? this.path,
    name: name ?? this.name,
    type: type ?? this.type,
    sizeBytes: sizeBytes ?? this.sizeBytes,
    modifiedAt: modifiedAt ?? this.modifiedAt,
  );

  String get formattedSize => formatBytes(sizeBytes);

  static String formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
