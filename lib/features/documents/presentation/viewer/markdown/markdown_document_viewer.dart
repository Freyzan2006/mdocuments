import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:reader_documents/core/ui_kit/ui_kit.dart';
import 'package:reader_documents/features/documents/data/models/document_file.dart';
import 'package:reader_documents/features/documents/data/models/document_outline_node.dart';
import 'package:url_launcher/url_launcher.dart';

import '../common/document_selection_area.dart';
import '../contract/document_viewer.dart';
import '../contract/document_viewer_controller.dart';
import 'markdown_code_block.dart';
import 'markdown_document_style.dart';

class MarkdownDocumentViewer extends StatefulWidget {
  const MarkdownDocumentViewer({
    required this.file,
    required this.initialReadingFraction,
    required this.onReadingFractionChanged,
    required this.onReady,
    required this.onBackgroundTap,
    required this.buildContextMenu,
    required this.buildErrorBanner,
    required this.buildLoadingBanner,
    super.key,
  });

  final DocumentFile file;
  final double initialReadingFraction;
  final ValueChanged<double> onReadingFractionChanged;
  final ValueChanged<DocumentViewerController> onReady;
  final DocumentBackgroundTapHandler onBackgroundTap;
  final DocumentContextMenuBuilder buildContextMenu;
  final DocumentErrorBannerBuilder buildErrorBanner;
  final DocumentLoadingBannerBuilder buildLoadingBanner;

  @override
  State<MarkdownDocumentViewer> createState() => _MarkdownDocumentViewerState();
}

class _MarkdownDocumentViewerState extends State<MarkdownDocumentViewer> {
  final _scroll = ScrollController(keepScrollOffset: false);
  late final _controller = _MarkdownViewerController(_scroll);
  late final Future<String> _content = File(widget.file.path).readAsString();
  bool _restoreScheduled = false;

  void _scheduleRestore() {
    if (_restoreScheduled) return;
    _restoreScheduled = true;
    final initialFraction = widget.initialReadingFraction;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _controller.seekToReadingProgress(initialFraction);
      _controller.updatePosition();
      _scroll.addListener(_onScroll);
      widget.onReady(_controller);
    });
  }

  void _onScroll() {
    final previous = _controller.readProgress;
    _controller.updatePosition();
    if (_controller.canSeekReadingProgress &&
        _controller.readProgress != previous) {
      widget.onReadingFractionChanged(_controller.readProgress);
    }
  }

  Future<void> _openLink(String text, String? href, String title) async {
    final uri = href == null ? null : Uri.tryParse(href);
    if (uri == null ||
        uri.host.isEmpty ||
        (uri.scheme != 'https' && uri.scheme != 'http')) {
      return;
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  void dispose() {
    _scroll.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<String>(
    future: _content,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return widget.buildErrorBanner(
          context,
          isPasswordProtected: false,
          onBack: () => Navigator.of(context).maybePop(),
        );
      }
      final content = snapshot.data;
      if (content == null) return widget.buildLoadingBanner(context);

      _scheduleRestore();
      final palette = context.tokens.palette;

      return MarkdownScrollbars(
        child: ColoredBox(
          color: palette.paper,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onBackgroundTap,
            child: NotificationListener<ScrollMetricsNotification>(
              onNotification: (notification) {
                if (_restoreScheduled && notification.depth == 0) {
                  _controller.updatePosition();
                }
                return false;
              },
              child: Scrollbar(
                controller: _scroll,
                child: SingleChildScrollView(
                  controller: _scroll,
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.xl,
                    AppHeader.height + MediaQuery.paddingOf(context).top,
                    AppSpacing.xl,
                    AppSpacing.xl4 +
                        AppSpacing.xl2 +
                        MediaQuery.paddingOf(context).bottom,
                  ),
                  child: Center(
                    child: SizedBox(
                      width: 720,
                      child: DocumentSelectionArea(
                        buildContextMenu: widget.buildContextMenu,
                        onBackgroundTap: widget.onBackgroundTap,
                        child: MarkdownBody(
                          data: content,
                          builders: {'pre': MarkdownCodeBlockBuilder()},
                          styleSheet: markdownDocumentStyle(context),
                          onTapLink: _openLink,
                          imageBuilder: markdownImageDescription,
                        ),
                      ),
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

class _MarkdownViewerController extends DocumentViewerController {
  _MarkdownViewerController(this._scroll);

  final ScrollController _scroll;
  double _progress = 0;
  bool _canSeek = false;

  double get _scrollExtent {
    if (!_scroll.hasClients || !_scroll.position.hasContentDimensions) {
      return 0;
    }
    final extent = _scroll.position.maxScrollExtent;
    return extent.isFinite && extent > 0 ? extent : 0;
  }

  void updatePosition() {
    final extent = _scrollExtent;
    final canSeek = extent > 0;
    final progress = canSeek ? (_scroll.offset / extent).clamp(0.0, 1.0) : 0.0;
    if (_progress == progress && _canSeek == canSeek) return;
    _progress = progress;
    _canSeek = canSeek;
    notifyListeners();
  }

  @override
  double get readProgress => _progress;

  @override
  bool get canSeekReadingProgress => _canSeek;

  @override
  void seekToReadingProgress(double fraction) {
    final extent = _scrollExtent;
    if (extent <= 0 || !fraction.isFinite) return;
    _scroll.jumpTo(extent * fraction.clamp(0.0, 1.0));
  }

  @override
  bool get supportsPagination => false;

  @override
  int? get currentPage => null;

  @override
  int get pageCount => 0;

  @override
  Future<void> goToPage(int pageNumber) async {}

  @override
  Widget buildPageThumbnail(
    BuildContext context,
    int pageNumber, {
    required bool isCurrent,
  }) => const SizedBox.shrink();

  @override
  bool get supportsZoom => false;

  @override
  double get zoom => 1;

  @override
  double get minZoom => 1;

  @override
  double get maxZoom => 1;

  @override
  Future<void> setZoom(double zoom) async {}

  @override
  Future<void> zoomIn() async {}

  @override
  Future<void> zoomOut() async {}

  @override
  void invalidate() {}

  @override
  DocumentSearchSession? get search => null;

  @override
  List<DocumentOutlineNode> get outline => const [];
}
