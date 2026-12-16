import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reader_documents/core/ui_kit/ui_kit.dart';
import 'package:reader_documents/features/documents/application/documents_providers.dart';
import 'package:reader_documents/features/documents/data/conversion/pdf_projection.dart';
import 'package:reader_documents/features/documents/data/models/document_file.dart';
import 'package:reader_documents/features/documents/data/repositories/reading_offset_repository.dart';
import 'package:reader_documents/features/documents/presentation/viewer/common/document_context_menu.dart';
import 'package:reader_documents/features/documents/presentation/viewer/common/document_viewer_bottom_bar.dart';
import 'package:reader_documents/features/documents/presentation/viewer/common/document_viewer_header_overlay.dart';
import 'package:reader_documents/features/documents/presentation/viewer/document_viewer_screen.dart';
import 'package:reader_documents/features/documents/presentation/viewer/source_code/source_code_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_app.dart';

final class _FailingProjection implements PdfProjection {
  @override
  Future<String> pdfPathFor(DocumentFile file) async =>
      throw StateError('no pdf');
}

Iterable<Color> _spanColors(InlineSpan span) sync* {
  if (span.style?.color case final color?) yield color;
  if (span is TextSpan) {
    for (final child in span.children ?? const <InlineSpan>[]) {
      yield* _spanColors(child);
    }
  }
}

void main() {
  testWidgets('closing the viewer while its progress is watched', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final file = DocumentFile(
      path: '/documents/report.docx',
      name: 'report.docx',
      type: DocumentType.docx,
      sizeBytes: 1,
      modifiedAt: DateTime(2026),
    );
    final open = ValueNotifier(true);

    // Stands in for the home screen, which watches the saved page.
    await pumpTestApp(
      tester,
      Consumer(
        builder: (context, ref, _) {
          ref.watch(lastReadingProgressPageProvider(file.path));
          return ValueListenableBuilder(
            valueListenable: open,
            builder: (_, isOpen, _) =>
                isOpen ? DocumentViewerScreen(file: file) : const SizedBox(),
          );
        },
      ),
      wrapApp: (app) => ProviderScope(
        overrides: [
          docxPdfProjectionProvider.overrideWithValue(_FailingProjection()),
        ],
        child: app,
      ),
    );
    await tester.pumpAndSettle();

    open.value = false;
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('Markdown renders and restores scroll progress after reopening', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final dir = Directory.systemTemp.createTempSync('markdown_viewer_test');
    addTearDown(() => dir.deleteSync(recursive: true));
    const example = "void main() {\n  print('Hello');\n}";
    final markdown = File('${dir.path}/notes.md')
      ..writeAsStringSync(
        [
          '# Markdown heading',
          '',
          ...List.generate(100, (index) => 'Paragraph ${index + 1}\n'),
          '```dart\n$example\n```',
        ].join('\n'),
      );
    final file = DocumentFile(
      path: markdown.path,
      name: 'notes.md',
      type: DocumentType.markdown,
      sizeBytes: markdown.lengthSync(),
      modifiedAt: DateTime(2026),
    );
    final open = ValueNotifier(true);
    addTearDown(open.dispose);

    Future<void> loadMarkdown() async {
      await tester.runAsync(() async {
        final builder = find.byType(FutureBuilder<String>);
        await tester.pump();
        await tester.pump();
        await tester.widget<FutureBuilder<String>>(builder).future;
      });
      await tester.pumpAndSettle();
    }

    await tester.runAsync(
      () => pumpTestApp(
        tester,
        ValueListenableBuilder(
          valueListenable: open,
          builder: (_, isOpen, _) =>
              isOpen ? DocumentViewerScreen(file: file) : const SizedBox(),
        ),
        wrapApp: (app) => ProviderScope(child: app),
      ),
    );
    await loadMarkdown();

    final body = find.byType(MarkdownBody);
    expect(find.text('Markdown heading', findRichText: true), findsOneWidget);
    expect(find.byType(SelectionArea), findsOneWidget);
    expect(find.byType(DocumentPageScrubber), findsNothing);

    final bars = find.byType(DocumentViewerHeaderOverlay);
    final selection = tester.getRect(find.byType(SelectionArea));
    final paragraph = find.text('Paragraph 1', findRichText: true);
    final blank = Offset(selection.right - 4, tester.getCenter(paragraph).dy);

    await tester.tapAt(Offset(selection.left / 2, blank.dy));
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<DocumentViewerHeaderOverlay>(bars)
          .map((bar) => bar.visible),
      [false, false],
    );
    await tester.tapAt(blank);
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<DocumentViewerHeaderOverlay>(bars)
          .map((bar) => bar.visible),
      [true, true],
    );

    String? copied;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await tester.longPressAt(
      tester.getTopLeft(paragraph) + const Offset(20, 8),
    );
    await tester.pumpAndSettle();
    expect(find.byType(DocumentContextMenu), findsOneWidget);
    expect(find.text('Highlight'), findsNothing);

    await tester.tap(find.bySemanticsLabel('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select All'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(DocumentContextMenuButton, 'Copy'));
    await tester.pumpAndSettle();
    expect(copied, contains('Markdown heading'));
    expect(copied, contains('Paragraph 100'));
    expect(find.byType(DocumentContextMenu), findsNothing);

    final scrollable = find.ancestor(
      of: body,
      matching: find.byType(Scrollable),
    );
    await tester.drag(scrollable, const Offset(0, -340));
    await tester.pumpAndSettle();
    final position = tester.state<ScrollableState>(scrollable).position;
    final slider = find.byType(AppSlider);
    expect(
      tester.widget<AppSlider>(slider).value,
      closeTo(position.pixels / position.maxScrollExtent, 0.001),
    );

    final track = tester.getRect(slider);
    await tester.tapAt(Offset(track.right - 1, track.center.dy));
    await tester.pumpAndSettle();
    expect(position.pixels, closeTo(position.maxScrollExtent, 0.001));

    final code = find.text(example, findRichText: true);
    final syntax = tester.widget<RichText>(code).text;
    final bodyColor = tester.element(code).tokens.palette.ink;
    expect(_spanColors(syntax).any((color) => color != bodyColor), isTrue);
    await tester.tap(find.widgetWithText(AppButton, 'Copy'));
    await tester.pumpAndSettle();
    expect(copied, '$example\n');
    final confirmed = find.widgetWithText(AppButton, 'Copied');
    expect(confirmed, findsOneWidget);
    expect(
      find.descendant(of: confirmed, matching: find.byIcon(AppIcons.check)),
      findsOneWidget,
    );

    await tester.tapAt(track.center);
    await tester.pumpAndSettle();
    final fraction = position.pixels / position.maxScrollExtent;
    expect(fraction, closeTo(0.5, 0.001));
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.widgetWithText(AppButton, 'Copy'), findsOneWidget);

    open.value = false;
    await tester.pumpAndSettle();
    expect(
      await const ReadingOffsetRepository().load(file.path),
      closeTo(fraction, 0.001),
    );

    open.value = true;
    await tester.runAsync(tester.pump);
    await loadMarkdown();
    final restored = tester.state<ScrollableState>(scrollable).position;
    expect(
      restored.pixels / restored.maxScrollExtent,
      closeTo(fraction, 0.001),
    );
    expect(tester.widget<AppSlider>(slider).value, closeTo(fraction, 0.001));
  });

  testWidgets('source reader shows line numbers and copies the original code', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final dir = Directory.systemTemp.createTempSync('source_code_viewer_test');
    addTearDown(() => dir.deleteSync(recursive: true));
    const source = 'fn main() {\r\n    let value = 42;\r\n}';
    final code = File('${dir.path}/main.rs')..writeAsStringSync(source);
    final file = DocumentFile(
      path: code.path,
      name: 'main.rs',
      type: DocumentType.sourceCode,
      sizeBytes: code.lengthSync(),
      modifiedAt: DateTime(2026),
    );
    await tester.runAsync(() async {
      await pumpTestApp(
        tester,
        DocumentViewerScreen(file: file),
        wrapApp: (app) => ProviderScope(child: app),
      );
      await tester.pump();
      await tester.pump();
      await tester
          .widget<FutureBuilder<String>>(find.byType(FutureBuilder<String>))
          .future;
    });
    await tester.pumpAndSettle();

    expect(find.text('Code · Rust'), findsOneWidget);
    expect(find.byType(SourceCodeView), findsOneWidget);
    expect(find.text('1\n2\n3'), findsOneWidget);
    expect(find.byType(MarkdownBody), findsNothing);
    final body = find.text(source.replaceAll('\r\n', '\n'), findRichText: true);
    final span = tester.widget<RichText>(body).text;
    final ink = tester.element(body).tokens.palette.ink;
    expect(_spanColors(span).any((color) => color != ink), isTrue);

    final bars = find.byType(DocumentViewerHeaderOverlay);
    final reader = tester.getRect(find.byType(SourceCodeView));
    final codeRect = tester.getRect(body);
    final blank = Offset(
      (codeRect.right + reader.right) / 2,
      codeRect.center.dy,
    );
    final pageMargin = Offset(reader.left / 2, blank.dy);
    await tester.tapAt(pageMargin);
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<DocumentViewerHeaderOverlay>(bars)
          .map((bar) => bar.visible),
      [false, false],
    );
    await tester.tapAt(blank);
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<DocumentViewerHeaderOverlay>(bars)
          .map((bar) => bar.visible),
      [true, true],
    );

    String? copied;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.tap(find.widgetWithText(AppButton, 'Copy'));
    await tester.pumpAndSettle();
    expect(copied, source);
    final confirmed = find.widgetWithText(AppButton, 'Copied');
    expect(confirmed, findsOneWidget);
    expect(
      find.descendant(of: confirmed, matching: find.byIcon(AppIcons.check)),
      findsOneWidget,
    );

    // A second copy restarts the confirmation timer.
    await tester.pump(const Duration(milliseconds: 800));
    await tester.tap(confirmed);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    expect(confirmed, findsOneWidget);

    await tester.pump(const Duration(milliseconds: 800));
    final idle = find.widgetWithText(AppButton, 'Copy');
    expect(idle, findsOneWidget);
    expect(
      find.descendant(of: idle, matching: find.byIcon(AppIcons.copy)),
      findsOneWidget,
    );
  });

  testWidgets('long source lines still scroll horizontally', (tester) async {
    await pumpTestApp(
      tester,
      Center(
        child: SizedBox(
          width: 220,
          child: SourceCodeView(
            source: 'long_identifier' * 50,
            language: 'rust',
          ),
        ),
      ),
    );
    final scrollable = find.byType(Scrollable);
    final position = tester.state<ScrollableState>(scrollable).position;
    expect(position.maxScrollExtent, greaterThan(0));

    await tester.drag(scrollable, const Offset(-120, 0));
    await tester.pumpAndSettle();
    expect(position.pixels, greaterThan(0));
  });

  testWidgets('TXT opens as selectable text and wraps long lines', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view
      ..physicalSize = const Size(320, 600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final dir = Directory.systemTemp.createTempSync('plain_text_viewer');
    addTearDown(() => dir.deleteSync(recursive: true));
    final content = '# Текст ${'длинная строка ' * 20}';
    final source = File('${dir.path}/notes.txt')..writeAsStringSync(content);
    final file = DocumentFile(
      path: source.path,
      name: 'notes.txt',
      type: DocumentType.plainText,
      sizeBytes: source.lengthSync(),
      modifiedAt: DateTime(2026),
    );
    await tester.runAsync(() async {
      await pumpTestApp(
        tester,
        DocumentViewerScreen(file: file),
        wrapApp: (app) => ProviderScope(child: app),
      );
      await tester.pump();
      await tester.pump();
      await tester
          .widget<FutureBuilder<String>>(find.byType(FutureBuilder<String>))
          .future;
    });
    await tester.pumpAndSettle();

    expect(find.text('TXT'), findsOneWidget);
    expect(find.byType(SelectionArea), findsOneWidget);
    expect(find.byType(SourceCodeView), findsNothing);
    expect(find.byType(MarkdownBody), findsNothing);
    final paragraph = tester.renderObject<RenderParagraph>(
      find.descendant(of: find.text(content), matching: find.byType(RichText)),
    );
    expect(
      paragraph
          .getBoxesForSelection(
            TextSelection(baseOffset: 0, extentOffset: content.length),
          )
          .length,
      greaterThan(1),
    );
  });
}
