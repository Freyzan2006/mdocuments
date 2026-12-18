import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:reader_documents/core/ui_kit/ui_kit.dart';
import 'package:reader_documents/features/documents/application/documents_providers.dart';
import 'package:reader_documents/features/documents/data/doc/doc_text.dart';
import 'package:reader_documents/features/documents/data/models/document_file.dart';
import 'package:reader_documents/features/documents/data/conversion/pdf_projection.dart';
import 'package:reader_documents/features/documents/data/models/source_code_language.dart';

import '../list/thumbnail/converted_pdf_thumbnail_engine.dart';
import '../list/thumbnail/djvu_document_thumbnail_engine.dart';
import '../list/thumbnail/text_document_thumbnail_engine.dart';
import '../viewer/common/text_document_viewer.dart';
import '../list/thumbnail/pdf_document_thumbnail_engine.dart';
import '../list/thumbnail/powerpoint_document_thumbnail_engine.dart';
import '../viewer/converted/converted_pdf_document_viewer.dart';
import '../viewer/djvu/djvu_document_viewer.dart';
import '../viewer/doc/word_document_body.dart';
import '../viewer/markdown/markdown_document_body.dart';
import '../viewer/pdf/pdf_document_viewer.dart';
import '../viewer/powerpoint/powerpoint_document_viewer.dart';
import '../viewer/source_code/source_code_view.dart';
import 'document_format.dart';

abstract final class DocumentFormatRegistry {
  static DocumentFormat forType(DocumentType type) => switch (type) {
    DocumentType.pdf => const DocumentFormat(
      buildViewer: _pdfViewer,
      preview: PdfDocumentThumbnailEngine(),
    ),
    DocumentType.docx => const DocumentFormat(
      buildViewer: _docxViewer,
      preview: ConvertedPdfThumbnailEngine(
        projection: _docxProjection,
        pdf: PdfDocumentThumbnailEngine(),
      ),
    ),
    DocumentType.powerpoint => const DocumentFormat(
      buildViewer: _powerpointViewer,
      preview: PowerPointDocumentThumbnailEngine(),
    ),
    DocumentType.doc => const DocumentFormat(
      buildViewer: _docViewer,
      preview: TextDocumentThumbnailEngine(
        buildContent: _docPreview,
        readExcerpt: _docExcerpt,
      ),
    ),
    DocumentType.djvu => const DocumentFormat(
      buildViewer: _djvuViewer,
      preview: DjvuDocumentThumbnailEngine(),
    ),
    DocumentType.plainText => const DocumentFormat(
      buildViewer: _plainTextViewer,
      preview: TextDocumentThumbnailEngine(buildContent: _plainTextPreview),
    ),
    DocumentType.markdown => const DocumentFormat(
      buildViewer: _markdownViewer,
      preview: TextDocumentThumbnailEngine(buildContent: _markdownPreview),
    ),
    DocumentType.sourceCode => const DocumentFormat(
      buildViewer: _sourceCodeViewer,
      preview: TextDocumentThumbnailEngine(buildContent: _sourceCodePreview),
    ),
    DocumentType.other => throw UnsupportedError('Unsupported document type'),
  };

  static Widget _pdfViewer(
    BuildContext context,
    DocumentViewerOptions options,
  ) => PdfDocumentViewer(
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

  static PdfProjection _docxProjection(BuildContext context) =>
      ProviderScope.containerOf(
        context,
        listen: false,
      ).read(docxPdfProjectionProvider);

  static Widget _docxViewer(
    BuildContext context,
    DocumentViewerOptions options,
  ) => ConvertedPdfDocumentViewer(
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
    projection: _docxProjection(context),
  );

  static Widget _djvuViewer(
    BuildContext context,
    DocumentViewerOptions options,
  ) => DjvuDocumentViewer(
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

  static Widget _powerpointViewer(
    BuildContext context,
    DocumentViewerOptions options,
  ) => PowerPointDocumentViewer(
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

  static Widget _plainTextBody(BuildContext context, String content) => Text(
    content,
    style: AppTextStyles.body.copyWith(color: context.tokens.palette.ink),
  );

  static Widget _plainTextPreview(DocumentFile file, String content) =>
      Builder(builder: (context) => _plainTextBody(context, content));

  static Widget _plainTextViewer(
    BuildContext context,
    DocumentViewerOptions options,
  ) => _textViewer(options, buildContent: _plainTextBody);

  static Future<String> _docExcerpt(String path, int maxBytes) =>
      readDocMarkdown(path, maxBytes: maxBytes);

  static Widget _docPreview(DocumentFile file, String content) =>
      WordDocumentBody(content: content, preview: true);

  static Widget _docViewer(
    BuildContext context,
    DocumentViewerOptions options,
  ) => _textViewer(
    options,
    buildContent: (_, content) => WordDocumentBody(content: content),
    readContent: readDocMarkdown,
  );

  static Widget _markdownPreview(DocumentFile file, String content) =>
      MarkdownDocumentBody(content: content, preview: true);

  static Widget _sourceCodePreview(DocumentFile file, String content) =>
      SourceCodeView(
        source: content,
        language: SourceCodeLanguage.fromPath(file.name)?.syntaxId,
        preview: true,
      );

  static Widget _markdownViewer(
    BuildContext context,
    DocumentViewerOptions options,
  ) => _textViewer(
    options,
    buildContent: (_, content) => MarkdownDocumentBody(content: content),
  );

  static Widget _sourceCodeViewer(
    BuildContext context,
    DocumentViewerOptions options,
  ) => _textViewer(
    options,
    contentWidth: double.infinity,
    buildContent: (_, content) => SourceCodeView(
      source: content,
      language: SourceCodeLanguage.fromPath(options.file.name)?.syntaxId,
    ),
  );

  static Widget _textViewer(
    DocumentViewerOptions options, {
    required Widget Function(BuildContext, String) buildContent,
    Future<String> Function(String path)? readContent,
    double contentWidth = 720,
  }) => TextDocumentViewer(
    file: options.file,
    contentWidth: contentWidth,
    buildContent: buildContent,
    readContent: readContent,
    initialReadingFraction: options.initialReadingFraction,
    onReadingFractionChanged: options.onReadingFractionChanged,
    onReady: options.onReady,
    onBackgroundTap: options.onBackgroundTap,
    buildContextMenu: options.buildContextMenu,
    buildErrorBanner: options.buildErrorBanner,
    buildLoadingBanner: options.buildLoadingBanner,
  );
}
