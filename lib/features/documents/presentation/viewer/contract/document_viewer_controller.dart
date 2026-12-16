import 'package:flutter/widgets.dart';
import 'package:reader_documents/features/documents/data/models/document_outline_node.dart';

abstract class DocumentSearchSession extends ChangeNotifier {
  bool get isPreparing;

  /// True once preparing found no text at all, as in a scan without OCR:
  /// there is nothing to search, which differs from finding no match.
  bool get hasNoText => false;

  bool get hasMatches;
  int? get currentIndex;
  int get matchCount;
  Future<void> prepare();
  void startTextSearch(String text);
  void resetTextSearch();
  void goToNextMatch();
  void goToPrevMatch();
}

abstract interface class DocumentPageNavigation implements Listenable {
  int? get currentPage;
  int get pageCount;
  List<DocumentOutlineNode> get outline;

  Future<void> goToPage(int pageNumber);
  Widget buildPageThumbnail(
    BuildContext context,
    int pageNumber, {
    required bool isCurrent,
  });
}

abstract interface class DocumentScrollNavigation {
  /// Scroll position as a fraction in 0..1.
  double get readProgress;

  /// A document that fits the viewport has nothing to scroll.
  bool get canSeekReadingProgress;

  void seekToReadingProgress(double fraction);
}

abstract interface class DocumentZoomControls {
  double get zoom;
  double get minZoom;
  double get maxZoom;
  Future<void> setZoom(double zoom);
}

/// Notifies the reader when any of its available capabilities change.
abstract class DocumentViewerController extends ChangeNotifier {
  DocumentPageNavigation? get pageNavigation => null;
  DocumentScrollNavigation? get scrollNavigation => null;
  DocumentZoomControls? get zoomControls => null;
  DocumentSearchSession? get search => null;
}
