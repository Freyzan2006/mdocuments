import 'package:flutter/material.dart';
import 'package:office_viewer/office_viewer.dart';
import 'package:reader_documents/core/ui_kit/ui_kit.dart';
import 'package:reader_documents/features/documents/data/models/document_outline_node.dart';
import 'package:reader_documents/l10n/app_localizations.dart';

import '../contract/document_viewer.dart';
import '../contract/document_viewer_controller.dart';

/// Native, on-device viewer for legacy PowerPoint and PowerPoint Open XML.
class PowerPointDocumentViewer extends DocumentViewer {
  const PowerPointDocumentViewer({
    required super.file,
    required super.initialPageNumber,
    required super.highlights,
    required super.onPageChanged,
    required super.onReady,
    required super.onBackgroundTap,
    required super.passwordProvider,
    required super.buildContextMenu,
    required super.buildMagnifier,
    required super.buildErrorBanner,
    required super.buildLoadingBanner,
    super.key,
  });

  @override
  State<PowerPointDocumentViewer> createState() =>
      _PowerPointDocumentViewerState();
}

class _PowerPointDocumentViewerState extends State<PowerPointDocumentViewer> {
  late final OfficeDocumentController _office;
  late final _PowerPointController _controller;

  @override
  void initState() {
    super.initState();
    _office = OfficeDocumentController(
      viewOptions: OfficeViewOptions(
        slidesScrollMode: OfficeScrollMode.continuousVertical,
        selectionEnabled: widget.file.type.supportsTextSelection,
      ),
    );
    _office.setZoom(ZoomLevel.fitWidth);
    _controller = _PowerPointController(_office);
    _office.partsListenable.addListener(_onPartsChanged);
    _office.currentPartListenable.addListener(_onPartChanged);
    _office.statusListenable.addListener(_onStatusChanged);
    _office.load(DocumentSource.file(widget.file.path));
  }

  void _onPartsChanged() {
    _controller.refresh();
    _notifyReady();
  }

  void _onPartChanged() {
    widget.onPageChanged(_office.currentPart + 1);
    _controller.refresh();
  }

  void _onStatusChanged() => _notifyReady();

  void _notifyReady() {
    if (_office.state == OfficeLoadState.ready &&
        _office.parts.isNotEmpty &&
        !_controller.readySent) {
      _controller.readySent = true;
      _office.goToPart(
        (widget.initialPageNumber - 1).clamp(0, _office.parts.length - 1),
      );
      widget.onReady(_controller);
      widget.onPageChanged(_office.currentPart + 1);
      _controller.loadOutline();
    }
  }

  @override
  void dispose() {
    _office.partsListenable.removeListener(_onPartsChanged);
    _office.currentPartListenable.removeListener(_onPartChanged);
    _office.statusListenable.removeListener(_onStatusChanged);
    _controller.dispose();
    _office.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return OfficeDocumentView(
      controller: _office,
      partDecoration: OfficePartDecoration(
        pageColor: Theme.of(context).colorScheme.surface,
        gap: 16,
        padding: 12,
      ),
      loadingBuilder: (_) => widget.buildLoadingBanner(context),
      errorBuilder: (context, error, retry) => widget.buildErrorBanner(
        context,
        isPasswordProtected: error is PasswordRequiredError,
        onBack: () => Navigator.of(context).pop(),
      ),
      onTap: widget.onBackgroundTap,
      onCopied: (_) => AppToast.show(
        context: context,
        icon: AppIcons.copy,
        title: Text(l10n.copiedToClipboard),
      ),
      strings: OfficeViewerStrings(
        copy: l10n.contextMenuCopy,
        selectAll: l10n.contextMenuSelectAll,
        copied: l10n.copiedToClipboard,
      ),
    );
  }
}

class _PowerPointController extends DocumentViewerController {
  _PowerPointController(this.office) {
    office.currentPartListenable.addListener(notifyListeners);
    office.partsListenable.addListener(notifyListeners);
    office.zoomListenable.addListener(notifyListeners);
    _searchSession = _PowerPointSearch(office.search);
  }

  final OfficeDocumentController office;
  late final _PowerPointSearch _searchSession;
  bool readySent = false;

  void refresh() => notifyListeners();

  @override
  bool get supportsPagination => true;
  @override
  bool get supportsZoom => true;
  @override
  int? get currentPage => office.parts.isEmpty ? null : office.currentPart + 1;
  @override
  int get pageCount => office.parts.length;
  @override
  double get zoom => office.zoom.percent;
  @override
  double get minZoom => 25;
  @override
  double get maxZoom => 500;
  @override
  DocumentSearchSession get search => _searchSession;
  @override
  List<DocumentOutlineNode> get outline => _outline;

  List<DocumentOutlineNode> _outline = const [];

  Future<void> loadOutline() async {
    try {
      final nodes = await office.loadOutline();
      _outline = nodes.map(_mapOutline).toList(growable: false);
      notifyListeners();
    } catch (_) {
      _outline = const [];
    }
  }

  static DocumentOutlineNode _mapOutline(OutlineNode node) =>
      DocumentOutlineNode(
        title: node.title,
        pageNumber: switch (node.target) {
          PartTarget(:final part) => part + 1,
          _ => null,
        },
        children: node.children.map(_mapOutline).toList(growable: false),
      );

  @override
  Future<void> goToPage(int pageNumber) async =>
      office.goToPart(pageNumber - 1);
  @override
  Widget buildPageThumbnail(
    BuildContext context,
    int pageNumber, {
    required bool isCurrent,
  }) => OfficeThumbnail(controller: office, part: pageNumber - 1, width: 220);
  @override
  Future<void> setZoom(double zoom) async =>
      office.setZoom(ZoomLevel.percent(zoom));
  @override
  Future<void> zoomIn() async => office.zoomIn();
  @override
  Future<void> zoomOut() async => office.zoomOut();
  @override
  void invalidate() => notifyListeners();

  @override
  void dispose() {
    office.currentPartListenable.removeListener(notifyListeners);
    office.partsListenable.removeListener(notifyListeners);
    office.zoomListenable.removeListener(notifyListeners);
    _searchSession.dispose();
    super.dispose();
  }
}

class _PowerPointSearch extends DocumentSearchSession {
  _PowerPointSearch(this.officeSearch) {
    officeSearch.addListener(notifyListeners);
  }

  final OfficeSearchController officeSearch;

  @override
  bool get isPreparing => officeSearch.isSearching;
  @override
  bool get hasMatches => officeSearch.hitCount > 0;
  @override
  int? get currentIndex =>
      officeSearch.currentIndex < 0 ? null : officeSearch.currentIndex;
  @override
  int get matchCount => officeSearch.hitCount;
  @override
  Future<void> prepare() async {}
  @override
  void startTextSearch(String text) => officeSearch.start(text);
  @override
  void resetTextSearch() => officeSearch.clear();
  @override
  void goToNextMatch() => officeSearch.next();
  @override
  void goToPrevMatch() => officeSearch.previous();

  @override
  void dispose() {
    officeSearch.removeListener(notifyListeners);
    super.dispose();
  }
}
