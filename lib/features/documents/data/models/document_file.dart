import 'package:path/path.dart' as p;

/// The formats that can be imported and opened in the document reader.
enum DocumentType {
  pdf('PDF', ['pdf']),
  docx('DOCX', ['docx']),
  djvu('DjVu', ['djvu']),
  markdown('Markdown', ['md', 'markdown'], isContinuous: true),
  sourceCode('Code', [
    'ts',
    'tsx',
    'js',
    'jsx',
    'mjs',
    'cjs',
    'rs',
    'dart',
    'py',
    'pyw',
    'kt',
    'kts',
    'java',
    'go',
    'c',
    'h',
    'cpp',
    'cc',
    'cxx',
    'hpp',
    'cs',
    'swift',
    'rb',
    'php',
    'lua',
    'r',
    'sh',
    'bash',
    'zsh',
    'fish',
    'ps1',
    'sql',
    'html',
    'htm',
    'css',
    'scss',
    'json',
    'jsonc',
    'yaml',
    'yml',
    'toml',
    'xml',
    'svg',
    'ini',
    'conf',
    'gradle',
    'vue',
    'svelte',
    'txt',
    'log',
  ], isContinuous: true),
  other('Other', []);

  const DocumentType(this.label, this.extensions, {this.isContinuous = false});

  final String label;
  final List<String> extensions;
  final bool isContinuous;

  bool get isSupported => extensions.isNotEmpty;

  static final supported = List<DocumentType>.unmodifiable(
    values.where((type) => type.isSupported),
  );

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
