import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:reader_documents/features/documents/presentation/list/document_thumbnail.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:reader_documents/core/ui_kit/ui_kit.dart';
import 'package:reader_documents/features/documents/application/controllers/document_bookmarks_controller.dart';
import 'package:reader_documents/features/documents/application/controllers/document_highlights_controller.dart';
import 'package:reader_documents/features/documents/application/documents_providers.dart';
import 'package:reader_documents/features/documents/application/controllers/reading_progress_controller.dart';
import 'package:reader_documents/features/documents/data/models/document_file.dart';
import 'package:reader_documents/features/settings/application/settings_providers.dart';
import 'package:reader_documents/features/settings/presentation/warm_filter_commands.dart';
import 'package:reader_documents/l10n/app_localizations.dart';

import '../actions/document_bookmark_prompt.dart';
import '../actions/document_notes_export.dart';
import '../actions/document_page_capture.dart';
import 'common/document_context_menu_content.dart';
import 'common/document_notes.dart';
import 'common/document_error_view.dart';
import 'common/document_loading_banner.dart';
import 'common/document_magnifier.dart';
import 'common/document_password_prompt.dart';
import 'common/document_reading_filter.dart';
import 'common/document_viewer_header_overlay.dart';
import 'common/document_viewer_search_bar.dart';
import 'common/document_viewer_toolbar.dart';
import 'common/document_viewer_bottom_bar.dart';
import 'contract/document_text_selection.dart';
import 'contract/document_viewer_controller.dart';
import 'document_password_controller.dart';
import '../format/document_format_registry.dart';
import 'header_visibility_controller.dart';

class DocumentViewerScreen extends ConsumerStatefulWidget {
  const DocumentViewerScreen({required this.file, super.key});

  final DocumentFile file;

  @override
  ConsumerState<DocumentViewerScreen> createState() =>
      _DocumentViewerScreenState();
}

class _DocumentViewerScreenState extends ConsumerState<DocumentViewerScreen> {
  final _headerVisibility = HeaderVisibilityController();
  ReadingProgressController<int>? _pageProgress;
  ReadingProgressController<double>? _scrollProgress;

  ReadingProgressController<num> get _readingProgress =>
      _scrollProgress ?? _pageProgress!;
  late final DocumentHighlightsController _highlights;
  late final DocumentBookmarksController _bookmarks;
  final _password = DocumentPasswordController();

  final _captureKey = GlobalKey();

  DocumentViewerController? _viewerController;
  // Early page events must not overwrite a legacy DOCX offset being migrated.
  bool _progressTrackingReady = true;
  bool _searchActive = false;
  int _quarterTurns = 0;
  final _searchController = TextEditingController();
  final _passwordController = TextEditingController();

  // Saves finish after the screen is gone, when `ref` is no longer usable; the
  // container outlives the screen.
  late final ProviderContainer _providers;

  @override
  void initState() {
    super.initState();
    _providers = ProviderScope.containerOf(context, listen: false);
    _progressTrackingReady = widget.file.type != DocumentType.docx;
    _highlights = DocumentHighlightsController(
      ref.read(highlightsRepositoryProvider),
      widget.file.path,
    );
    if (widget.file.type == DocumentType.markdown) {
      _scrollProgress = ReadingProgressController(
        repository: ref.read(readingOffsetRepositoryProvider),
        defaultPosition: 0.0,
        documentPath: widget.file.path,
        onSaved: _onReadingProgressSaved,
      );
    } else {
      _pageProgress = ReadingProgressController(
        repository: ref.read(readingProgressRepositoryProvider),
        defaultPosition: 1,
        documentPath: widget.file.path,
        onSaved: _onReadingProgressSaved,
      );
    }
    _bookmarks = DocumentBookmarksController(
      ref.read(bookmarksRepositoryProvider),
      widget.file.path,
    );
    _headerVisibility.addListener(_onControllerChanged);
    _readingProgress.addListener(_onControllerChanged);
    _bookmarks.addListener(_onControllerChanged);
    _password.addListener(_onControllerChanged);
    _headerVisibility.scheduleAutoHide();
    _readingProgress.load();
    _highlights.load();
    _bookmarks.load();
  }

  // The home screen keeps a cached copy of the saved position, and closing a
  // document here is the only moment anything learns the position changed. The
  // write has already landed by the time this fires, so re-reading yields the
  // new value instead of the one it replaced.
  void _onReadingProgressSaved() {
    _providers
      ..invalidate(lastReadingProgressPageProvider(widget.file.path))
      ..invalidate(lastReadingOffsetProvider(widget.file.path));
  }

  void _onControllerChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _headerVisibility
      ..removeListener(_onControllerChanged)
      ..dispose();
    _readingProgress
      ..removeListener(_onControllerChanged)
      ..dispose();
    _bookmarks
      ..removeListener(_onControllerChanged)
      ..dispose();
    _viewerController?.removeListener(_onControllerChanged);
    _highlights.dispose();
    _password
      ..removeListener(_onControllerChanged)
      ..dispose();
    _searchController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _handleViewerReady(DocumentViewerController controller) {
    _viewerController?.removeListener(_onControllerChanged);
    controller.addListener(_onControllerChanged);
    setState(() => _viewerController = controller);
    if (controller.supportsPagination && controller.pageCount > 0) {
      _rememberPageCount(controller.pageCount);
      if (widget.file.type == DocumentType.docx) {
        unawaited(_migrateLegacyDocxOffset(controller.pageCount));
      }
    }
  }

  Future<void> _migrateLegacyDocxOffset(int pageCount) async {
    try {
      final offsets = _providers.read(readingOffsetRepositoryProvider);
      final fraction = await offsets.load(widget.file.path);
      if (fraction == null) return;

      final pages = _providers.read(readingProgressRepositoryProvider);
      if (await pages.load(widget.file.path) == null) {
        final page = (fraction.clamp(0.0, 1.0) * pageCount).ceil().clamp(
          1,
          pageCount,
        );
        await pages.save(widget.file.path, page);
        if (mounted) await _pageProgress?.load();
      }
      await offsets.clear(widget.file.path);
      _providers
        ..invalidate(lastReadingOffsetProvider(widget.file.path))
        ..invalidate(lastReadingProgressPageProvider(widget.file.path))
        ..invalidate(readingFractionProvider(widget.file.path));
    } finally {
      if (mounted) setState(() => _progressTrackingReady = true);
    }
  }

  void _handlePageChanged(int? page) {
    if (_progressTrackingReady) _pageProgress?.onPositionChanged(page);
  }

  Future<void> _rememberPageCount(int count) async {
    await _providers
        .read(pageCountRepositoryProvider)
        .save(widget.file.path, count);
    _providers.invalidate(pageCountProvider(widget.file.path));
  }

  Future<void> _openSearch() async {
    _headerVisibility.cancelAutoHide();
    setState(() => _searchActive = true);
    await _viewerController?.search?.prepare();
  }

  void _closeSearch() {
    setState(() => _searchActive = false);
    _searchController.clear();
    _viewerController?.search?.resetTextSearch();
    _headerVisibility.scheduleAutoHide();
  }

  void _rotate() => setState(() => _quarterTurns = _quarterTurns == 0 ? 1 : 0);

  void _toggleWarmFilter() => WarmFilterCommands.toggle(context, ref);

  Future<void> _captureScreenshot() =>
      DocumentPageCapture.capture(context, _captureKey, widget.file.name);

  Future<void> _toggleBookmark() async {
    final page = _viewerController?.currentPage;
    if (page == null) return;
    final existing = _bookmarks.forPage(page);
    if (existing != null) {
      await _bookmarks.remove(existing.id);
    } else {
      await DocumentBookmarkPrompt.add(
        context: context,
        controller: _bookmarks,
        pageNumber: page,
      );
    }
  }

  void _showNotes() {
    final controller = _viewerController;
    if (controller == null) return;
    DocumentNotesSheet.show(
      context: context,
      controller: controller,
      bookmarks: _bookmarks,
      highlights: _highlights,
    );
  }

  Future<void> _exportNotes(String documentTitle) => DocumentNotesExport.export(
    l10n: AppLocalizations.of(context)!,
    documentTitle: documentTitle,
    bookmarks: _bookmarks.value,
    highlights: _highlights.value,
  );

  bool _handleBackgroundTap() {
    if (_searchActive) return false;
    _headerVisibility.toggle();
    return true;
  }

  Widget? _buildContextMenu(
    BuildContext context,
    DocumentTextSelection selection,
    VoidCallback dismiss,
  ) {
    if (!DocumentContextMenuContent.hasEntries(selection)) return null;
    return DocumentContextMenuContent(
      selection: selection,
      highlights: _highlights,
      dismiss: dismiss,
      documentTitle:
          ref.read(documentTitleProvider(widget.file.path)) ?? widget.file.name,
    );
  }

  void _resolvePassword(String? password) {
    _passwordController.clear();
    _password.resolve(password);
  }

  Widget _buildContent(BuildContext context, DocumentFile file) {
    if (!_readingProgress.isReady) {
      return DocumentLoadingBanner(
        type: file.type,
        heroTag: DocumentPageHeroTag.of(file),
      );
    }
    return DocumentFormatRegistry.forType(file.type).buildViewer((
      file: file,
      initialPageNumber:
          _viewerController?.currentPage ?? _pageProgress?.initialPosition ?? 1,
      initialReadingFraction:
          _viewerController?.readProgress ??
          _scrollProgress?.initialPosition ??
          0,
      onReadingFractionChanged: (fraction) =>
          _scrollProgress?.onPositionChanged(fraction),
      highlights: _highlights,
      onPageChanged: _handlePageChanged,
      onReady: _handleViewerReady,
      onBackgroundTap: _handleBackgroundTap,
      passwordProvider: _password.provide,
      buildContextMenu: _buildContextMenu,
      buildMagnifier: (context, content, contentSize) =>
          DocumentMagnifier(content: content, contentSize: contentSize),
      buildErrorBanner:
          (context, {required isPasswordProtected, required onBack}) =>
              DocumentErrorView(
                isPasswordProtected: isPasswordProtected,
                onBack: onBack,
              ),
      buildLoadingBanner: (context) => DocumentLoadingBanner(
        type: file.type,
        heroTag: DocumentPageHeroTag.of(file),
      ),
      docxPdfProjection: ref.read(docxPdfProjectionProvider),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final file = widget.file;
    final title = ref.watch(documentTitleProvider(file.path)) ?? file.name;
    final viewerController = _viewerController;
    final warmReadingFilter =
        ref.watch(settingsProvider).value?.warmReadingFilter ?? false;

    return Stack(
      children: [
        Positioned.fill(
          child: AppRotation(
            quarterTurns: _quarterTurns,
            child: RotatedBox(
              quarterTurns: _quarterTurns,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: RepaintBoundary(
                      key: _captureKey,
                      child: DocumentReadingFilter(
                        enabled: warmReadingFilter,
                        child: KeyedSubtree(
                          key: ValueKey(_quarterTurns),
                          child: _buildContent(context, file),
                        ),
                      ),
                    ),
                  ),
                  DocumentViewerHeaderOverlay(
                    visible: _headerVisibility.visible,
                    topSafeArea: _quarterTurns == 0,
                    child: _searchActive
                        ? DocumentViewerSearchBar(
                            controller: _searchController,
                            session: viewerController?.search,
                            onClose: _closeSearch,
                          )
                        : DocumentViewerToolbar(
                            file: file,
                            title: title,
                            viewerController: viewerController,
                            onSearch: _openSearch,
                            onRotate: _rotate,
                            onScreenshot: _captureScreenshot,
                            onShowNotes: _showNotes,
                            onExportNotes:
                                DocumentNotesExport.hasContent(
                                  _bookmarks.value,
                                  _highlights.value,
                                )
                                ? () => _exportNotes(title)
                                : null,
                          ),
                  ),
                  if (!_password.isPrompting && !_searchActive)
                    DocumentViewerHeaderOverlay(
                      visible: _headerVisibility.visible,
                      topSafeArea: _quarterTurns == 0,
                      edge: DocumentViewerBarEdge.bottom,
                      child: DocumentViewerBottomBar(
                        controller: viewerController,
                        isBookmarked: viewerController?.currentPage != null
                            ? _bookmarks.isBookmarked(
                                viewerController!.currentPage!,
                              )
                            : false,
                        onToggleBookmark: _toggleBookmark,
                        warmFilterEnabled: warmReadingFilter,
                        onToggleWarmFilter: _toggleWarmFilter,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        if (_password.isPrompting)
          Positioned.fill(
            child: DocumentPasswordPrompt(
              incorrect: _password.incorrect,
              controller: _passwordController,
              onCancel: () => _resolvePassword(null),
              onUnlock: () => _resolvePassword(_passwordController.text),
            ),
          ),
      ],
    );
  }
}
