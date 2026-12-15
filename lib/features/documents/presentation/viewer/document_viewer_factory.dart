import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:reader_documents/features/documents/data/models/document_file.dart';
import 'package:reader_documents/features/documents/data/models/document_highlight.dart';
import 'package:reader_documents/features/documents/data/conversion/pdf_projection.dart';

import 'contract/document_viewer.dart';
import 'contract/document_viewer_controller.dart';
import 'converted/converted_pdf_document_viewer.dart';
import 'djvu/djvu_document_viewer.dart';
import 'markdown/markdown_document_viewer.dart';
import 'pdf/pdf_document_viewer.dart';

abstract final class DocumentViewerFactory {
  static bool supports(DocumentType type) => switch (type) {
    DocumentType.pdf ||
    DocumentType.docx ||
    DocumentType.djvu ||
    DocumentType.markdown => true,
    DocumentType.other => false,
  };

  static Widget build({
    required DocumentFile file,
    required int initialPageNumber,
    required double initialReadingFraction,
    required ValueChanged<double> onReadingFractionChanged,
    required ValueListenable<List<DocumentHighlight>> highlights,
    required ValueChanged<int?> onPageChanged,
    required ValueChanged<DocumentViewerController> onReady,
    required DocumentBackgroundTapHandler onBackgroundTap,
    required DocumentPasswordProvider passwordProvider,
    required DocumentContextMenuBuilder buildContextMenu,
    required DocumentMagnifierBuilder buildMagnifier,
    required DocumentErrorBannerBuilder buildErrorBanner,
    required DocumentLoadingBannerBuilder buildLoadingBanner,
    required PdfProjection docxPdfProjection,
  }) => switch (file.type) {
    DocumentType.pdf => PdfDocumentViewer(
      file: file,
      initialPageNumber: initialPageNumber,
      highlights: highlights,
      onPageChanged: onPageChanged,
      onReady: onReady,
      onBackgroundTap: onBackgroundTap,
      passwordProvider: passwordProvider,
      buildContextMenu: buildContextMenu,
      buildMagnifier: buildMagnifier,
      buildErrorBanner: buildErrorBanner,
      buildLoadingBanner: buildLoadingBanner,
    ),
    DocumentType.docx => ConvertedPdfDocumentViewer(
      file: file,
      initialPageNumber: initialPageNumber,
      highlights: highlights,
      onPageChanged: onPageChanged,
      onReady: onReady,
      onBackgroundTap: onBackgroundTap,
      passwordProvider: passwordProvider,
      buildContextMenu: buildContextMenu,
      buildMagnifier: buildMagnifier,
      buildErrorBanner: buildErrorBanner,
      buildLoadingBanner: buildLoadingBanner,
      projection: docxPdfProjection,
    ),
    DocumentType.djvu => DjvuDocumentViewer(
      file: file,
      initialPageNumber: initialPageNumber,
      highlights: highlights,
      onPageChanged: onPageChanged,
      onReady: onReady,
      onBackgroundTap: onBackgroundTap,
      passwordProvider: passwordProvider,
      buildContextMenu: buildContextMenu,
      buildMagnifier: buildMagnifier,
      buildErrorBanner: buildErrorBanner,
      buildLoadingBanner: buildLoadingBanner,
    ),
    DocumentType.markdown => MarkdownDocumentViewer(
      file: file,
      initialReadingFraction: initialReadingFraction,
      onReadingFractionChanged: onReadingFractionChanged,
      onReady: onReady,
      onBackgroundTap: onBackgroundTap,
      buildErrorBanner: buildErrorBanner,
      buildLoadingBanner: buildLoadingBanner,
    ),
    DocumentType.other => throw UnsupportedError(
      'No viewer registered for ${file.type}',
    ),
  };
}
