import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:reader_documents/core/ui_kit/ui_kit.dart';
import 'package:reader_documents/features/documents/data/models/document_file.dart';
import 'package:reader_documents/features/documents/data/models/document_outline_node.dart';
import 'package:url_launcher/url_launcher.dart';

import '../contract/document_viewer.dart';
import '../contract/document_viewer_controller.dart';

class MarkdownDocumentViewer extends StatefulWidget {
  const MarkdownDocumentViewer({
    required this.file,
    required this.initialReadingFraction,
    required this.onReadingFractionChanged,
    required this.onReady,
    required this.onBackgroundTap,
    required this.buildErrorBanner,
    required this.buildLoadingBanner,
    super.key,
  });

  final DocumentFile file;
  final double initialReadingFraction;
  final ValueChanged<double> onReadingFractionChanged;
  final ValueChanged<DocumentViewerController> onReady;
  final DocumentBackgroundTapHandler onBackgroundTap;
  final DocumentErrorBannerBuilder buildErrorBanner;
  final DocumentLoadingBannerBuilder buildLoadingBanner;

  @override
  State<MarkdownDocumentViewer> createState() => _MarkdownDocumentViewerState();
}

class _MarkdownDocumentViewerState extends State<MarkdownDocumentViewer> {
  final _scroll = ScrollController(keepScrollOffset: false);
  final _controller = _MarkdownViewerController();
  late final Future<String> _content = File(widget.file.path).readAsString();
  bool _restoreScheduled = false;

  void _scheduleRestore() {
    if (_restoreScheduled) return;
    _restoreScheduled = true;
    final initialFraction = widget.initialReadingFraction;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final extent = _scroll.position.maxScrollExtent;
      if (extent.isFinite && extent > 0 && initialFraction.isFinite) {
        _scroll.jumpTo(extent * initialFraction.clamp(0.0, 1.0));
        _controller.updateProgress(_scroll.offset / extent);
      }
      _scroll.addListener(_onScroll);
      widget.onReady(_controller);
    });
  }

  void _onScroll() {
    final extent = _scroll.position.maxScrollExtent;
    if (extent <= 0 || !extent.isFinite) return;
    final fraction = (_scroll.offset / extent).clamp(0.0, 1.0);
    if (fraction == _controller.readProgress) return;
    _controller.updateProgress(fraction);
    widget.onReadingFractionChanged(fraction);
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
      final style = MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
        p: AppTextStyles.body.copyWith(color: palette.ink),
        h1: AppTextStyles.display.copyWith(color: palette.ink),
        h2: AppTextStyles.title.copyWith(color: palette.ink),
        h3: AppTextStyles.subtitle.copyWith(color: palette.ink),
        a: TextStyle(color: palette.ink, decoration: TextDecoration.underline),
        code: AppTextStyles.meta.copyWith(
          color: palette.ink,
          backgroundColor: palette.shade,
        ),
        codeblockDecoration: BoxDecoration(color: palette.shade),
        blockquoteDecoration: BoxDecoration(
          border: Border(left: BorderSide(color: palette.ruleStrong, width: 3)),
        ),
        tableBorder: TableBorder.all(color: palette.rule),
      );

      return ColoredBox(
        color: palette.paper,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onBackgroundTap,
          child: Scrollbar(
            controller: _scroll,
            child: SingleChildScrollView(
              controller: _scroll,
              padding: EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppHeader.height + MediaQuery.paddingOf(context).top,
                AppSpacing.xl,
                AppSpacing.xl4 + MediaQuery.paddingOf(context).bottom,
              ),
              child: Center(
                child: SizedBox(
                  width: 720,
                  child: SelectionArea(
                    child: MarkdownBody(
                      data: content,
                      styleSheet: style,
                      onTapLink: _openLink,
                      imageBuilder: (uri, title, alt) => Text(
                        alt ?? title ?? '',
                        style: AppTextStyles.caption,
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
  double _progress = 0;

  void updateProgress(double fraction) {
    _progress = fraction;
    notifyListeners();
  }

  @override
  double get readProgress => _progress;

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
