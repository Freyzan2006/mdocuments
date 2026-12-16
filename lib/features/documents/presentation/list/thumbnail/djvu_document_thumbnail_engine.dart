import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:reader_documents/core/ui_kit/ui_kit.dart';
import 'package:reader_documents/features/documents/data/djvu/djvu_document.dart';
import 'package:reader_documents/features/documents/data/djvu/djvu_workers.dart';
import 'package:reader_documents/features/documents/data/models/document_file.dart';
import 'package:reader_documents/features/documents/presentation/viewer/djvu/djvu_page_image.dart';

import 'document_thumbnail_engine.dart';

/// Thumbnails a DjVu file with its first page, decoded natively on the
/// thumbnail isolate.
final class DjvuDocumentThumbnailEngine implements DocumentThumbnailEngine {
  const DjvuDocumentThumbnailEngine();

  static const _qualityWidth = 320;
  static const _performanceWidth = 160;

  @override
  Widget build(BuildContext context, DocumentFile file, {bool preview = true}) {
    final width = context.tokens.graphics == GraphicsMode.quality
        ? _qualityWidth
        : _performanceWidth;
    return _DjvuFirstPage(path: file.path, renderWidth: width);
  }
}

class _DjvuFirstPage extends StatefulWidget {
  const _DjvuFirstPage({required this.path, required this.renderWidth});

  final String path;
  final int renderWidth;

  @override
  State<_DjvuFirstPage> createState() => _DjvuFirstPageState();
}

class _DjvuFirstPageState extends State<_DjvuFirstPage> {
  DjvuDocument? _document;

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  Future<void> _open() async {
    try {
      final document = await DjvuDocument.open(
        await DjvuWorkers.thumbnails,
        widget.path,
      );
      if (!mounted) return document.close();
      setState(() => _document = document);
    } catch (_) {
      // An unreadable file keeps the card's placeholder.
    }
  }

  @override
  void dispose() {
    _document?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final document = _document;
    return AppReveal(
      visible: document != null,
      child: document == null
          ? const SizedBox.expand()
          : DjvuPageImage(
              document: document,
              pageIndex: 0,
              renderWidth: widget.renderWidth,
              fit: BoxFit.cover,
            ),
    );
  }
}
