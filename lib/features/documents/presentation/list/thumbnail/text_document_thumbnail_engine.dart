import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:reader_documents/core/ui_kit/ui_kit.dart';
import 'package:reader_documents/features/documents/data/models/document_file.dart';

import '../../viewer/common/document_text_scrollbars.dart';
import 'document_thumbnail_engine.dart';

final class TextDocumentThumbnailEngine implements DocumentThumbnailEngine {
  const TextDocumentThumbnailEngine({
    required this.buildContent,
    this.readExcerpt = _readUtf8Excerpt,
  });

  final Widget Function(DocumentFile, String) buildContent;
  final Future<String> Function(String path, int maxBytes) readExcerpt;

  static Future<String> _readUtf8Excerpt(String path, int maxBytes) async {
    final file = await File(path).open();
    try {
      final bytes = await file.read(maxBytes);
      return const Utf8Decoder(allowMalformed: true).convert(bytes);
    } finally {
      await file.close();
    }
  }

  @override
  Widget build(
    BuildContext context,
    DocumentFile file, {
    bool preview = true,
  }) => _TextFirstPage(file: file, engine: this);
}

class _TextFirstPage extends StatefulWidget {
  const _TextFirstPage({required this.file, required this.engine});

  final DocumentFile file;
  final TextDocumentThumbnailEngine engine;

  @override
  State<_TextFirstPage> createState() => _TextFirstPageState();
}

class _TextFirstPageState extends State<_TextFirstPage> {
  static const _previewBytes = 4096;
  static const _pageWidth = 240.0;

  late final Future<String> _excerpt = _readExcerpt();

  Future<String> _readExcerpt() async => (await widget.engine.readExcerpt(
    widget.file.path,
    _previewBytes,
  )).trimRight();

  @override
  Widget build(BuildContext context) => FutureBuilder<String>(
    future: _excerpt,
    builder: (context, snapshot) {
      final excerpt = snapshot.data;
      if (excerpt == null || excerpt.trim().isEmpty) {
        return const SizedBox.shrink();
      }

      return DocumentTextScrollbars(
        child: ExcludeSemantics(
          child: IgnorePointer(
            child: FittedBox(
              fit: BoxFit.cover,
              alignment: Alignment.topLeft,
              clipBehavior: Clip.hardEdge,
              child: SizedBox(
                width: _pageWidth,
                height: _pageWidth / AppPageRatio.widthToHeight,
                child: ColoredBox(
                  color: context.tokens.palette.sheet,
                  child: SingleChildScrollView(
                    primary: false,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 32, 16, 16),
                    child: widget.engine.buildContent(widget.file, excerpt),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
