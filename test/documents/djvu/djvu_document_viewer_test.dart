import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reader_documents/features/documents/data/djvu/djvu_workers.dart';
import 'package:reader_documents/features/documents/data/models/document_file.dart';
import 'package:reader_documents/features/documents/data/models/document_highlight.dart';
import 'package:reader_documents/features/documents/data/models/document_rect.dart';
import 'package:reader_documents/features/documents/presentation/viewer/contract/document_text_selection.dart';
import 'package:reader_documents/features/documents/presentation/viewer/contract/document_viewer.dart';
import 'package:reader_documents/features/documents/presentation/viewer/contract/document_viewer_controller.dart';
import 'package:reader_documents/features/documents/presentation/viewer/djvu/djvu_document_viewer.dart';
import 'package:reader_documents/features/documents/presentation/viewer/djvu/djvu_page_image.dart';

import '../../helpers/test_app.dart';

const _fixture = 'test/fixtures/djvu/sample.djvu';

DjvuDocumentViewer _viewer({
  required String path,
  required ValueChanged<DocumentViewerController> onReady,
  required List<int?> pages,
  int initialPage = 1,
  ValueListenable<List<DocumentHighlight>>? highlights,
  DocumentContextMenuBuilder? buildContextMenu,
  DocumentBackgroundTapHandler? onBackgroundTap,
  Key? key,
}) => DjvuDocumentViewer(
  key: key,
  file: DocumentFile(
    path: path,
    name: 'sample.djvu',
    type: DocumentType.djvu,
    sizeBytes: 0,
    modifiedAt: DateTime(2026),
  ),
  initialPageNumber: initialPage,
  highlights: highlights ?? ValueNotifier(const <DocumentHighlight>[]),
  onPageChanged: pages.add,
  onReady: onReady,
  onBackgroundTap: onBackgroundTap ?? () => true,
  passwordProvider: () async => null,
  buildContextMenu: buildContextMenu ?? (_, _, _) => null,
  buildMagnifier: (_, content, _) => content,
  buildErrorBanner: (_, {required isPasswordProtected, required onBack}) =>
      const Text('error'),
  buildLoadingBanner: (_) => const Text('loading'),
);

/// Lets the decoder isolate answer, then lays out what it sent back.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
  }
}

void main() {
  // Each test needs its own decoder isolate: replies are delivered in the
  // zone that spawned it, and every test runs in a fresh fake-async zone.
  tearDown(DjvuWorkers.reset);

  testWidgets('opens on the saved page and reports it ready', (tester) async {
    tester.view
      ..physicalSize = const Size(400, 600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    DocumentViewerController? controller;
    final pages = <int?>[];

    await pumpTestApp(
      tester,
      _viewer(
        path: _fixture,
        initialPage: 3,
        pages: pages,
        onReady: (ready) => controller = ready,
      ),
    );
    await _settle(tester);

    expect(controller, isNotNull);
    expect(controller!.pageNavigation!.pageCount, 3);
    expect(controller!.pageNavigation!.currentPage, 3);
    expect(pages.last, 3);
    expect(controller!.pageNavigation!.outline, hasLength(3));
    expect(find.byType(DjvuPageImage), findsWidgets);
  });

  testWidgets('navigates and zooms through the controller', (tester) async {
    tester.view
      ..physicalSize = const Size(400, 600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    DocumentViewerController? controller;
    final pages = <int?>[];

    await pumpTestApp(
      tester,
      _viewer(path: _fixture, pages: pages, onReady: (c) => controller = c),
    );
    await _settle(tester);
    expect(controller!.pageNavigation!.currentPage, 1);

    await controller!.pageNavigation!.goToPage(2);
    await tester.pump();
    expect(controller!.pageNavigation!.currentPage, 2);

    await controller!.zoomControls!.setZoom(1.25);
    await tester.pump();
    expect(controller!.zoomControls!.zoom, greaterThan(1));
    expect(controller!.pageNavigation!.currentPage, 2);

    await controller!.zoomControls!.setZoom(100);
    expect(controller!.zoomControls!.zoom, controller!.zoomControls!.maxZoom);
    await controller!.zoomControls!.setZoom(0);
    expect(controller!.zoomControls!.zoom, controller!.zoomControls!.minZoom);
  });

  testWidgets('searches the text layer and scrolls to each match', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(400, 600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    DocumentViewerController? controller;

    await pumpTestApp(
      tester,
      _viewer(path: _fixture, pages: [], onReady: (c) => controller = c),
    );
    await _settle(tester);
    final search = controller!.search!;

    await tester.runAsync(search.prepare);
    search.startTextSearch('hello');
    await tester.pump();

    expect(search.matchCount, 2);
    expect(search.currentIndex, 0);
    final highlights = find.byWidgetPredicate(
      (widget) =>
          widget is CustomPaint &&
          '${widget.painter.runtimeType}' == '_MarksPainter',
    );
    // Both pages with a match (1 and 3) are within the built range.
    expect(highlights, findsNWidgets(2));

    search.goToNextMatch();
    await tester.pump();
    expect(search.currentIndex, 1);
    expect(controller!.pageNavigation!.currentPage, 3);
  });

  testWidgets('draws sharp tiles over the page when zoomed in', (tester) async {
    // A narrow window, so the 200 px wide scan has more detail than the
    // page shows at zoom 1.
    tester.view
      ..physicalSize = const Size(100, 150)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    DocumentViewerController? controller;

    await pumpTestApp(
      tester,
      _viewer(path: _fixture, pages: [], onReady: (c) => controller = c),
    );
    await _settle(tester);
    final tiles = find.byWidgetPredicate(
      (widget) => widget is DjvuPageImage && widget.tile != null,
    );
    expect(tiles, findsNothing);

    await controller!.zoomControls!.setZoom(3);
    await _settle(tester);
    expect(tiles, findsWidgets);
    expect(
      tester.widgetList<DjvuPageImage>(tiles).map((t) => t.renderWidth).toSet(),
      {200},
    );

    await controller!.zoomControls!.setZoom(1);
    await _settle(tester);
    expect(tiles, findsNothing);
  });

  group('text selection', () {
    // In a 400×600 window page 1 (200×300 source px) is drawn 384 wide at
    // (8, 8): 1.92 screen px per source px. "Hello" spans source x 10..60,
    // y 10..30; "world" ends at x 180.
    Offset screen(double x, double y) => Offset(8 + x * 1.92, 8 + y * 1.92);

    Future<DocumentTextSelection? Function()> pumpSelectable(
      WidgetTester tester, {
      List<int>? taps,
      ValueListenable<List<DocumentHighlight>>? highlights,
    }) async {
      tester.view
        ..physicalSize = const Size(400, 600)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      DocumentTextSelection? latest;
      await pumpTestApp(
        tester,
        _viewer(
          path: _fixture,
          pages: [],
          onReady: (_) {},
          highlights: highlights,
          onBackgroundTap: () {
            taps?.add(1);
            return true;
          },
          buildContextMenu: (_, selection, _) {
            latest = selection;
            return const Text('menu');
          },
        ),
      );
      await _settle(tester);
      return () => latest;
    }

    testWidgets('a long press selects a word and opens the menu', (
      tester,
    ) async {
      final selection = await pumpSelectable(tester);

      await tester.longPressAt(screen(30, 20));
      await _settle(tester);

      expect(find.text('menu'), findsOneWidget);
      expect(await selection()!.getSelectedText(), 'Hello');
      final draft = selection()!.highlightDraft!;
      expect((draft.pageNumber, draft.startIndex, draft.endIndex), (1, 0, 5));
    });

    testWidgets('a handle drags the selection to another word', (tester) async {
      final selection = await pumpSelectable(tester);
      await tester.longPressAt(screen(30, 20));
      await _settle(tester);

      // The end handle hangs below the end of "Hello".
      final handle = screen(60, 30) + const Offset(0, 10);
      await tester.dragFrom(handle, Offset(screen(185, 0).dx - handle.dx, 0));
      await _settle(tester);

      expect(await selection()!.getSelectedText(), 'Hello DjVu world');
    });

    testWidgets('a tap clears the selection instead of toggling the bars', (
      tester,
    ) async {
      final taps = <int>[];
      await pumpSelectable(tester, taps: taps);
      await tester.longPressAt(screen(30, 20));
      await _settle(tester);

      await tester.tapAt(screen(100, 200));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('menu'), findsNothing);
      expect(taps, isEmpty);

      await tester.tapAt(screen(100, 200));
      await tester.pump(const Duration(milliseconds: 500));
      expect(taps, [1]);
    });

    testWidgets('paints saved highlights of the page', (tester) async {
      final highlights = ValueNotifier([
        DocumentHighlight(
          id: 'h',
          pageNumber: 1,
          startIndex: 0,
          endIndex: 5,
          rects: const [DocumentRect(10, 290, 60, 270)],
          color: DocumentHighlightColor.green,
          text: 'Hello',
          createdAt: DateTime(2026),
        ),
      ]);
      await pumpSelectable(tester, highlights: highlights);

      final marks = find.byWidgetPredicate(
        (widget) =>
            widget is CustomPaint &&
            '${widget.painter.runtimeType}' == '_MarksPainter',
      );
      expect(marks, findsOneWidget);

      highlights.value = const [];
      await tester.pump();
      expect(marks, findsNothing);
    });
  });

  testWidgets('shows the error banner for a file it cannot read', (
    tester,
  ) async {
    final missing =
        '${Directory.systemTemp.path}/missing-${DateTime.now().microsecondsSinceEpoch}.djvu';
    await pumpTestApp(
      tester,
      _viewer(path: missing, pages: [], onReady: (_) {}),
    );
    await _settle(tester);
    expect(find.text('error'), findsOneWidget);
  });
}
