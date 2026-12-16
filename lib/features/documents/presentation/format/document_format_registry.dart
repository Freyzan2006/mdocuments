import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:reader_documents/features/documents/application/documents_providers.dart';
import 'package:reader_documents/features/documents/data/models/document_file.dart';

import '../list/thumbnail/converted_pdf_thumbnail_engine.dart';
import '../list/thumbnail/djvu_document_thumbnail_engine.dart';
import '../list/thumbnail/markdown_document_thumbnail_engine.dart';
import '../list/thumbnail/pdf_document_thumbnail_engine.dart';
import '../viewer/converted/converted_pdf_document_viewer.dart';
import '../viewer/djvu/djvu_document_viewer.dart';
import '../viewer/markdown/markdown_document_viewer.dart';
import '../viewer/pdf/pdf_document_viewer.dart';
import 'document_format.dart';

abstract final class DocumentFormatRegistry {
  static DocumentFormat forType(DocumentType type) => switch (type) {
    DocumentType.pdf => const DocumentFormat(
      buildViewer: _pdfViewer,
      preview: PdfDocumentThumbnailEngine(),
    ),
    DocumentType.docx => DocumentFormat(
      buildViewer: _docxViewer,
      preview: ConvertedPdfThumbnailEngine(
        projection: (context) => ProviderScope.containerOf(
          context,
          listen: false,
        ).read(docxPdfProjectionProvider),
        pdf: const PdfDocumentThumbnailEngine(),
      ),
    ),
    DocumentType.djvu => const DocumentFormat(
      buildViewer: _djvuViewer,
      preview: DjvuDocumentThumbnailEngine(),
    ),
    DocumentType.markdown => const DocumentFormat(
      buildViewer: _markdownViewer,
      preview: MarkdownDocumentThumbnailEngine(),
    ),
    DocumentType.other => throw UnsupportedError('Unsupported document type'),
  };

  static Widget _pdfViewer(DocumentViewerOptions options) => PdfDocumentViewer(
    file: options.file,
    initialPageNumber: options.initialPageNumber,
    highlights: options.highlights,
    onPageChanged: options.onPageChanged,
    onReady: options.onReady,
    onBackgroundTap: options.onBackgroundTap,
    passwordProvider: options.passwordProvider,
    buildContextMenu: options.buildContextMenu,
    buildMagnifier: options.buildMagnifier,
    buildErrorBanner: options.buildErrorBanner,
    buildLoadingBanner: options.buildLoadingBanner,
  );

  static Widget _docxViewer(DocumentViewerOptions options) =>
      ConvertedPdfDocumentViewer(
        file: options.file,
        initialPageNumber: options.initialPageNumber,
        highlights: options.highlights,
        onPageChanged: options.onPageChanged,
        onReady: options.onReady,
        onBackgroundTap: options.onBackgroundTap,
        passwordProvider: options.passwordProvider,
        buildContextMenu: options.buildContextMenu,
        buildMagnifier: options.buildMagnifier,
        buildErrorBanner: options.buildErrorBanner,
        buildLoadingBanner: options.buildLoadingBanner,
        projection: options.docxPdfProjection,
      );

  static Widget _djvuViewer(DocumentViewerOptions options) =>
      DjvuDocumentViewer(
        file: options.file,
        initialPageNumber: options.initialPageNumber,
        highlights: options.highlights,
        onPageChanged: options.onPageChanged,
        onReady: options.onReady,
        onBackgroundTap: options.onBackgroundTap,
        passwordProvider: options.passwordProvider,
        buildContextMenu: options.buildContextMenu,
        buildMagnifier: options.buildMagnifier,
        buildErrorBanner: options.buildErrorBanner,
        buildLoadingBanner: options.buildLoadingBanner,
      );

  static Widget _markdownViewer(DocumentViewerOptions options) =>
      MarkdownDocumentViewer(
        file: options.file,
        initialReadingFraction: options.initialReadingFraction,
        onReadingFractionChanged: options.onReadingFractionChanged,
        onReady: options.onReady,
        onBackgroundTap: options.onBackgroundTap,
        buildContextMenu: options.buildContextMenu,
        buildErrorBanner: options.buildErrorBanner,
        buildLoadingBanner: options.buildLoadingBanner,
      );
}
