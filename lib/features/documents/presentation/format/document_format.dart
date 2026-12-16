import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:reader_documents/features/documents/data/conversion/pdf_projection.dart';
import 'package:reader_documents/features/documents/data/models/document_file.dart';
import 'package:reader_documents/features/documents/data/models/document_highlight.dart';

import '../list/thumbnail/document_thumbnail_engine.dart';
import '../viewer/contract/document_viewer.dart';
import '../viewer/contract/document_viewer_controller.dart';

typedef DocumentViewerOptions = ({
  DocumentFile file,
  int initialPageNumber,
  double initialReadingFraction,
  ValueChanged<double> onReadingFractionChanged,
  ValueListenable<List<DocumentHighlight>> highlights,
  ValueChanged<int?> onPageChanged,
  ValueChanged<DocumentViewerController> onReady,
  DocumentBackgroundTapHandler onBackgroundTap,
  DocumentPasswordProvider passwordProvider,
  DocumentContextMenuBuilder buildContextMenu,
  DocumentMagnifierBuilder buildMagnifier,
  DocumentErrorBannerBuilder buildErrorBanner,
  DocumentLoadingBannerBuilder buildLoadingBanner,
  PdfProjection docxPdfProjection,
});

/// The capabilities every readable document format must provide.
final class DocumentFormat {
  const DocumentFormat({required this.buildViewer, required this.preview});

  final Widget Function(DocumentViewerOptions options) buildViewer;
  final DocumentThumbnailEngine preview;
}
