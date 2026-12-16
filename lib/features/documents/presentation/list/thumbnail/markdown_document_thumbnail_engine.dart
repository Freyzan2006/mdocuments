import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:reader_documents/core/ui_kit/ui_kit.dart';
import 'package:reader_documents/features/documents/data/models/document_file.dart';

import '../../viewer/markdown/markdown_code_block.dart';
import '../../viewer/markdown/markdown_document_style.dart';
import 'document_thumbnail_engine.dart';

final class MarkdownDocumentThumbnailEngine implements DocumentThumbnailEngine {
  const MarkdownDocumentThumbnailEngine();

  @override
  Widget build(
    BuildContext context,
    DocumentFile file, {
    bool preview = true,
  }) => _MarkdownFirstPage(path: file.path);
}

class _MarkdownFirstPage extends StatefulWidget {
  const _MarkdownFirstPage({required this.path});

  final String path;

  @override
  State<_MarkdownFirstPage> createState() => _MarkdownFirstPageState();
}

class _MarkdownFirstPageState extends State<_MarkdownFirstPage> {
  static const _previewBytes = 4096;
  static const _pageWidth = 240.0;

  late final Future<String> _excerpt = _readExcerpt();

  Future<String> _readExcerpt() async {
    final file = await File(widget.path).open();
    try {
      final bytes = await file.read(_previewBytes);
      return const Utf8Decoder(allowMalformed: true).convert(bytes).trimRight();
    } finally {
      await file.close();
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<String>(
    future: _excerpt,
    builder: (context, snapshot) {
      final excerpt = snapshot.data;
      if (excerpt == null || excerpt.trim().isEmpty) {
        return const SizedBox.shrink();
      }

      return MarkdownScrollbars(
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
                    child: MarkdownBody(
                      data: excerpt,
                      builders: {
                        'pre': MarkdownCodeBlockBuilder(showCopyButton: false),
                      },
                      styleSheet: markdownDocumentStyle(context),
                      imageBuilder: markdownImageDescription,
                    ),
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
