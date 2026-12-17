import 'package:path/path.dart' as p;

import 'source_code_language.dart';

/// The formats that can be imported and opened in the document reader.
enum DocumentType {
  pdf('PDF', ['pdf'], supportsTextSelection: true),
  docx('DOCX', ['docx'], supportsTextSelection: true),
  powerpoint('PowerPoint', ['ppt', 'pptx'], supportsTextSelection: true),
  doc('DOC', ['doc'], isContinuous: true, supportsTextSelection: true),
  djvu('DjVu', ['djvu'], supportsTextSelection: true),
  plainText('TXT', ['txt'], isContinuous: true, supportsTextSelection: true),
  markdown(
    'Markdown',
    ['md', 'markdown'],
    isContinuous: true,
    supportsTextSelection: true,
  ),
  sourceCode(
    'Code',
    [],
    isContinuous: true,
    supportsTextSelection: true,
  ),
  other('Other', []);

  const DocumentType(
    this.label,
    this._extensions, {
    this.isContinuous = false,
    this.supportsTextSelection = false,
  });

  final String label;
  final List<String> _extensions;
  List<String> get extensions =>
      this == sourceCode ? SourceCodeLanguage.extensions : _extensions;
  final bool isContinuous;

  bool get isSupported => extensions.isNotEmpty;

  static final supported = List<DocumentType>.unmodifiable(
    values.where((type) => type.isSupported),
  );

  /// Whether users can select text from documents of this type.
  final bool supportsTextSelection;

  static final _byExtension = {
    for (final type in supported)
      for (final extension in type.extensions) extension: type,
  };

  static final supportedExtensions = List<String>.unmodifiable(
    _byExtension.keys,
  );

  static DocumentType fromPath(String path) =>
      _byExtension[p.extension(path).toLowerCase().replaceFirst('.', '')] ??
      other;
}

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
