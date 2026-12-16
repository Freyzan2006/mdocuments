import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:reader_documents/features/documents/data/djvu/djvu_document.dart';
import 'package:reader_documents/features/documents/data/models/document_outline_node.dart';
import 'package:reader_documents/features/documents/data/models/document_rect.dart';

import '../common/text_search_session.dart';
import '../contract/document_viewer_controller.dart';
import 'djvu_page_image.dart';
import 'djvu_page_layout.dart';

/// Scroll position and zoom of a [DjvuDocument] shown as a vertical strip of
/// pages inside an `InteractiveViewer` driven by [transform].
///
/// The transform maps document coordinates (see [DjvuPageLayout]) to the
/// viewport: `viewport = document * zoom + translation`.
class DjvuDocumentViewerController extends DocumentViewerController
    implements DocumentPageNavigation, DocumentZoomControls {
  DjvuDocumentViewerController({
    required this.document,
    required this.onPageChanged,
  }) {
    transform.addListener(_onTransformChanged);
    search.addListener(notifyListeners);
  }

  static const _thumbnailWidth = 160;

  /// Share of the viewport height, from the top, whose page counts as the
  /// page being read.
  static const _readingLine = 0.3;

  final DjvuDocument document;
  final ValueChanged<int?> onPageChanged;
  final transform = TransformationController();

  DjvuPageLayout? _layout;
  Size _viewport = Size.zero;
  int? _currentPage;

  DjvuPageLayout? get layout => _layout;

  @override
  DocumentPageNavigation get pageNavigation => this;

  @override
  DocumentZoomControls get zoomControls => this;

  @override
  int? get currentPage => _currentPage;

  @override
  int get pageCount => document.pageCount;

  @override
  double get zoom => transform.value.getMaxScaleOnAxis();

  @override
  double get minZoom => 1;

  @override
  double get maxZoom => 5;

  @override
  late final TextSearchSession search = TextSearchSession(
    source: document,
    currentPage: () => _currentPage,
    reveal: revealRect,
  );

  @override
  List<DocumentOutlineNode> get outline => document.outline;

  /// The document span visible in the viewport, in document coordinates.
  Rect get visibleRect {
    final scale = zoom;
    final translation = transform.value.getTranslation();
    return Rect.fromLTWH(
      -translation.x / scale,
      -translation.y / scale,
      _viewport.width / scale,
      _viewport.height / scale,
    );
  }

  /// Adopts a new viewport. When its width changes (rotation, window
  /// resize) the page being read stays at the top of the screen.
  void updateGeometry(DjvuPageLayout layout, Size viewport) {
    final previous = _layout;
    final anchor = previous == null || _viewport.isEmpty
        ? null
        : _readingAnchor(previous);
    _layout = layout;
    _viewport = viewport;
    if (anchor != null) {
      final (index, fraction) = anchor;
      final page = layout.pages[index];
      _setTranslation(
        transform.value.getTranslation().x,
        -(page.top + page.height * fraction) * zoom,
        zoom,
      );
    }
    _onTransformChanged();
  }

  @override
  Future<void> goToPage(int pageNumber) async {
    final layout = _layout;
    if (layout == null || layout.pageCount == 0) return;
    final index = (pageNumber - 1).clamp(0, layout.pageCount - 1);
    final margin = layout.pages.first.top;
    _setTranslation(
      transform.value.getTranslation().x,
      -(layout.pages[index].top - margin) * zoom,
      zoom,
    );
  }

  /// Where [viewportPoint] (relative to the viewer) lies in the document.
  Offset toDocument(Offset viewportPoint) {
    final translation = transform.value.getTranslation();
    return (viewportPoint - Offset(translation.x, translation.y)) / zoom;
  }

  /// Where [rect], in document coordinates, lies relative to the viewer.
  Rect toViewport(Rect rect) {
    final translation = transform.value.getTranslation();
    final offset = Offset(translation.x, translation.y);
    return Rect.fromPoints(
      rect.topLeft * zoom + offset,
      rect.bottomRight * zoom + offset,
    );
  }

  /// The page (1-based) under [documentPoint], if any.
  int? pageAt(Offset documentPoint) {
    final layout = _layout;
    if (layout == null || layout.pageCount == 0) return null;
    final index = layout.pageAt(documentPoint.dy);
    final page = layout.pages[index];
    return page.inflate(page.width * 0.02).contains(documentPoint)
        ? index + 1
        : null;
  }

  /// [documentPoint] in page [pageNumber]'s own units ([DocumentRect]
  /// convention: source pixels, origin at the bottom left).
  (double, double) toPage(int pageNumber, Offset documentPoint) {
    final (page, scale, sourceHeight) = _pageGeometry(pageNumber);
    return (
      (documentPoint.dx - page.left) / scale,
      sourceHeight - (documentPoint.dy - page.top) / scale,
    );
  }

  /// [rect], in page [pageNumber]'s own units, in document coordinates.
  Rect fromPage(int pageNumber, DocumentRect rect) {
    final (page, scale, sourceHeight) = _pageGeometry(pageNumber);
    return Rect.fromLTRB(
      page.left + rect.left * scale,
      page.top + (sourceHeight - rect.top) * scale,
      page.left + rect.right * scale,
      page.top + (sourceHeight - rect.bottom) * scale,
    );
  }

  (Rect, double, int) _pageGeometry(int pageNumber) {
    final page = _layout!.pages[pageNumber - 1];
    final (sourceWidth, sourceHeight) = document.pageSizes[pageNumber - 1];
    return (page, page.width / sourceWidth, sourceHeight);
  }

  /// Scrolls so [rect] on page [pageNumber] (in the page's own units) is on
  /// screen, unless it already is.
  void revealRect(int pageNumber, DocumentRect rect) {
    final layout = _layout;
    if (layout == null || pageNumber < 1 || pageNumber > layout.pageCount) {
      return;
    }
    final target = fromPage(pageNumber, rect);
    final visible = visibleRect;
    if (visible.contains(target.topLeft) &&
        visible.contains(target.bottomRight)) {
      return;
    }
    final x = target.left >= visible.left && target.right <= visible.right
        ? visible.left
        : target.center.dx - visible.width / 2;
    final y = target.top - visible.height * _readingLine;
    _setTranslation(-x * zoom, -y * zoom, zoom);
  }

  @override
  Future<void> setZoom(double zoom) async {
    final target = zoom.clamp(minZoom, maxZoom).toDouble();
    final scale = this.zoom;
    final translation = transform.value.getTranslation();
    final centre = _viewport.center(Offset.zero);
    // The document point under the viewport centre stays there.
    final focus = (centre - Offset(translation.x, translation.y)) / scale;
    final moved = centre - focus * target;
    _setTranslation(moved.dx, moved.dy, target);
  }

  @override
  Widget buildPageThumbnail(
    BuildContext context,
    int pageNumber, {
    required bool isCurrent,
  }) {
    final (width, height) = document.pageSizes[pageNumber - 1];
    return AspectRatio(
      aspectRatio: width / height,
      child: DjvuPageImage(
        document: document,
        pageIndex: pageNumber - 1,
        renderWidth: _thumbnailWidth,
      ),
    );
  }

  /// The page under the reading line and how far down it the line is.
  (int, double) _readingAnchor(DjvuPageLayout layout) {
    final visible = visibleRect;
    final y = visible.top + visible.height * _readingLine;
    final index = layout.pageAt(y);
    final page = layout.pages[index];
    final fraction = ((visible.top - page.top) / page.height).clamp(0.0, 1.0);
    return (index, fraction);
  }

  void _setTranslation(double x, double y, double scale) {
    final size = _layout?.size ?? Size.zero;
    final minX = math.min(0.0, _viewport.width - size.width * scale);
    final minY = math.min(0.0, _viewport.height - size.height * scale);
    transform.value = Matrix4.identity()
      ..translateByDouble(x.clamp(minX, 0.0), y.clamp(minY, 0.0), 0, 1)
      ..scaleByDouble(scale, scale, 1, 1);
  }

  void _onTransformChanged() {
    final layout = _layout;
    if (layout != null && layout.pageCount > 0 && !_viewport.isEmpty) {
      final visible = visibleRect;
      final page =
          layout.pageAt(visible.top + visible.height * _readingLine) + 1;
      if (page != _currentPage) {
        _currentPage = page;
        onPageChanged(page);
      }
    }
    notifyListeners();
  }

  @override
  void dispose() {
    transform
      ..removeListener(_onTransformChanged)
      ..dispose();
    search
      ..removeListener(notifyListeners)
      ..dispose();
    super.dispose();
  }
}
