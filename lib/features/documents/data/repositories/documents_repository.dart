import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:reader_documents/core/storage/directory_file_store.dart';

import '../models/document_file.dart';
import '../document_import_validator.dart';

class DocumentsRepository extends DirectoryFileStore {
  const DocumentsRepository({
    this.validateImport = DocumentImportValidator.validate,
  });

  final ValidateDocumentImport validateImport;

  static Future<void> _imports = Future<void>.value();

  @override
  String get directoryName => 'documents';

  Future<List<DocumentFile>> list() async {
    final dir = await resolveDirectory();
    final entries = await dir.list().toList();
    final files = <DocumentFile>[];

    for (final entry in entries) {
      if (entry is! File) continue;

      final type = DocumentType.fromPath(entry.path);
      if (!type.isSupported) continue;

      files.add(await _describe(entry, type));
    }

    files.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    return files;
  }

  /// Copies [sourcePath] into the library and returns the document.
  ///
  /// A file of the same name is never overwritten: if it holds the same
  /// bytes the existing document is returned as is, keeping its highlights
  /// and progress; otherwise the copy becomes `name (2).ext`.
  ///
  /// [fileName] supplies the destination name for a generated file.
  ///
  /// With [consumeSource] the source is deleted afterwards when it is a
  /// temporary copy in the app's cache, as the file picker and the share
  /// sheet make; a file anywhere else is never touched.
  Future<DocumentFile> import(
    String sourcePath, {
    bool consumeSource = false,
    String? fileName,
  }) {
    final pending = _imports.then(
      (_) => _import(sourcePath, consumeSource, fileName),
    );
    _imports = pending.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return pending;
  }

  Future<DocumentFile> _import(
    String sourcePath,
    bool consumeSource,
    String? fileName,
  ) async {
    final dir = await resolveDirectory();
    final source = File(sourcePath);
    final name = p.basename(fileName ?? sourcePath);
    final existing = File(p.join(dir.path, name));
    final File document;
    if (p.equals(source.path, existing.path) ||
        await _sameContent(source, existing)) {
      document = existing;
    } else {
      final staging = await dir.createTemp('.import-');
      try {
        final copy = await source.copy(p.join(staging.path, name));
        await validateImport(DocumentType.fromPath(name), copy);
        document = await copy.rename(await _freePath(dir, name));
      } finally {
        await staging.delete(recursive: true);
      }
    }
    if (consumeSource && !p.equals(source.path, document.path)) {
      await _deleteIfTemporary(source);
    }
    return _describe(document, DocumentType.fromPath(document.path));
  }

  Future<void> delete(String path) => File(path).delete();

  static Future<DocumentFile> _describe(File file, DocumentType type) async {
    final stat = await file.stat();
    return DocumentFile(
      path: file.path,
      name: p.basename(file.path),
      type: type,
      sizeBytes: stat.size,
      modifiedAt: stat.modified,
    );
  }

  static Future<bool> _sameContent(File a, File b) async {
    if (!await b.exists() || await a.length() != await b.length()) {
      return false;
    }
    const chunk = 1 << 20;
    final left = await a.open();
    final right = await b.open();
    try {
      while (true) {
        final x = await left.read(chunk);
        final y = await right.read(chunk);
        if (x.isEmpty) return y.isEmpty;
        if (x.length != y.length) return false;
        for (var i = 0; i < x.length; i++) {
          if (x[i] != y[i]) return false;
        }
      }
    } finally {
      await left.close();
      await right.close();
    }
  }

  static Future<void> _deleteIfTemporary(File source) async {
    final cache = await getTemporaryDirectory();
    if (!p.isWithin(cache.path, source.path)) return;
    try {
      await source.delete();
      // The file picker puts each copy in a folder of its own.
      final folder = source.parent;
      if (p.isWithin(cache.path, folder.path) && await folder.list().isEmpty) {
        await folder.delete();
      }
    } on FileSystemException {
      // A leftover copy only costs space until the cache is cleared.
    }
  }

  static Future<String> _freePath(Directory dir, String name) async {
    final base = p.basenameWithoutExtension(name);
    final extension = p.extension(name);
    var candidate = p.join(dir.path, name);
    for (var n = 2; await File(candidate).exists(); n++) {
      candidate = p.join(dir.path, '$base ($n)$extension');
    }
    return candidate;
  }
}
