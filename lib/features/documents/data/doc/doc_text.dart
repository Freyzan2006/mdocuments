// The DOC and DjVu bindings share the native asset built from rust/.
@DefaultAsset(
  'package:reader_documents/features/documents/data/djvu/djvu_bindings.dart',
)
library;

import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

import 'package:ffi/ffi.dart';

@Native<Pointer<Utf8> Function(Pointer<Utf8>, Size)>(symbol: 'rdoc_read_text')
external Pointer<Utf8> _readText(Pointer<Utf8> path, int limit);

@Native<Pointer<Utf8> Function(Pointer<Utf8>, Size)>(
  symbol: 'rdoc_read_markdown',
)
external Pointer<Utf8> _readMarkdown(Pointer<Utf8> path, int limit);

@Native<Void Function(Pointer<Utf8>)>(symbol: 'rdoc_text_free')
external void _freeText(Pointer<Utf8> text);

final class UnreadableDocDocument implements Exception {
  const UnreadableDocDocument();
}

Future<void> validateDocDocument(File file) async {
  await readDocText(file.path, maxBytes: 1);
}

Future<String> readDocText(String path, {int maxBytes = 0}) =>
    _readDoc(path, maxBytes, formatted: false);

Future<String> readDocMarkdown(String path, {int maxBytes = 0}) =>
    _readDoc(path, maxBytes, formatted: true);

Future<String> _readDoc(String path, int maxBytes, {required bool formatted}) =>
    Isolate.run(() {
      final nativePath = path.toNativeUtf8();
      try {
        final text = formatted
            ? _readMarkdown(nativePath, maxBytes)
            : _readText(nativePath, maxBytes);
        if (text == nullptr) throw const UnreadableDocDocument();
        try {
          return text.toDartString();
        } finally {
          _freeText(text);
        }
      } finally {
        malloc.free(nativePath);
      }
    }, debugName: 'doc-text');
