import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reader_documents/features/documents/data/doc/doc_text.dart';
import 'package:reader_documents/features/documents/data/document_import_validator.dart';
import 'package:reader_documents/features/documents/data/models/document_file.dart';
import 'package:reader_documents/features/documents/presentation/format/document_format_registry.dart';
import 'package:reader_documents/features/documents/presentation/viewer/doc/word_document_body.dart';
import 'package:reader_documents/features/documents/presentation/viewer/document_viewer_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_app.dart';

const _fixture = 'test/fixtures/doc/reading.doc';
const _firstParagraph = 'Привет из DOC';
const _secondParagraph = 'Second paragraph';

void main() {
  test(
    'reads legacy Word text and truncates excerpts at a UTF-8 boundary',
    () async {
      final file = File(_fixture);
      expect(DocumentType.fromPath('Reading.DOC'), DocumentType.doc);
      await DocumentImportValidator.validate(DocumentType.doc, file);
      final text = await readDocText(file.path);
      expect(text, contains(_firstParagraph));
      expect(text, contains(_secondParagraph));
      expect(await readDocText(file.path, maxBytes: 3), 'П');
      final formatted = await readDocMarkdown(file.path);
      expect(formatted, contains('$_firstParagraph\n\n$_secondParagraph'));
      final excerpt = await readDocMarkdown(file.path, maxBytes: 27);
      expect(excerpt.trim(), _firstParagraph);
    },
  );

  test('rejects a non-Word file at import', () async {
    final dir = await Directory.systemTemp.createTemp('invalid_word');
    addTearDown(() => dir.delete(recursive: true));
    final file = await File('${dir.path}/invalid.doc')
        .writeAsString('not a DOC');
    await expectLater(
      DocumentImportValidator.validate(DocumentType.doc, file),
      throwsA(isA<UnreadableDocDocument>()),
    );
  });

  testWidgets('a Word link labelled with its URL renders once and opens', (
    tester,
  ) async {
    const url = 'https://example.org/word/reference/';
    const content = '[**$url**]($url)';
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    final opened = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'launch');
      opened.add(call.arguments['url'] as String);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await pumpTestApp(tester, const WordDocumentBody(content: content));
    final link = find.text(url, findRichText: true);
    expect(link, findsOneWidget);
    await tester.tapAt(tester.getTopLeft(link) + const Offset(8, 8));
    await tester.pump();
    expect(opened, [url]);

    await pumpTestApp(
      tester,
      const WordDocumentBody(content: content, preview: true),
    );
    expect(link, findsOneWidget);
    await tester.tapAt(tester.getTopLeft(link) + const Offset(8, 8));
    await tester.pump();
    expect(opened, [url]);
  });

  testWidgets('Word body lays out headings, lists and multiline table cells', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(320, 680)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await pumpTestApp(
      tester,
      const WordDocumentBody(
        content: '''
# Heading

Main paragraph.

- Bulleted item

3. Numbered item

| First | Second | Third |
| --- | --- | --- |
| First line<br>Second line | Value | Last column |
''',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Heading', findRichText: true), findsOneWidget);
    expect(find.text('Bulleted item', findRichText: true), findsOneWidget);
    expect(find.text('3.', findRichText: true), findsOneWidget);
    expect(find.text('Numbered item', findRichText: true), findsOneWidget);
    expect(find.byType(Table), findsOneWidget);
    expect(
      find.text('First line\nSecond line', findRichText: true),
      findsOneWidget,
    );
    final scroll = tester.widget<SingleChildScrollView>(
      find.byType(SingleChildScrollView),
    );
    expect(scroll.scrollDirection, Axis.horizontal);
    expect(scroll.controller!.position.maxScrollExtent, greaterThan(0));
  });

  testWidgets('Word underline renders as styling instead of markup', (
    tester,
  ) async {
    await pumpTestApp(
      tester,
      const WordDocumentBody(content: '<u>**Article title**</u>'),
    );
    final title = find.byWidgetPredicate(
      (widget) =>
          widget is RichText && widget.text.toPlainText() == 'Article title',
    );
    expect(title, findsOneWidget);
    var underlined = false;
    tester.widget<RichText>(title).text.visitChildren((span) {
      underlined |= span.style?.decoration == TextDecoration.underline;
      return true;
    });
    expect(underlined, isTrue);
  });

  testWidgets('description table adapts its rows to screen width', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(320, 700)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    const intro =
        'This introductory text spans the complete table and describes the rows that follow below.';
    const details =
        'The long description takes the available width so the reader can follow it without horizontal scrolling.';
    await pumpTestApp(
      tester,
      const WordDocumentBody(
        content:
            '''
| $intro | |
| --- | --- |
| First topic | $details |
| Another topic | A second extended description pairs with the next label and also uses the available width. |
''',
      ),
    );
    await tester.pumpAndSettle();

    final start = find.text(intro, findRichText: true);
    final label = find.text('First topic', findRichText: true);
    final description = find.text(details, findRichText: true);
    expect(find.byType(Table), findsNothing);
    expect(tester.getSize(start).width, greaterThan(250));
    expect(tester.getTopLeft(description).dx, tester.getTopLeft(label).dx);
    expect(
      tester.getTopLeft(description).dy,
      greaterThan(tester.getBottomLeft(label).dy),
    );

    tester.view.physicalSize = const Size(720, 700);
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(description).dx,
      greaterThan(tester.getTopRight(label).dx),
    );
  });

  for (final preview in [true, false]) {
    testWidgets(
      'DOC ${preview ? 'preview' : 'reader'} displays extracted text',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final source = File(_fixture);
        final file = DocumentFile(
          path: source.path,
          name: 'reading.doc',
          type: DocumentType.doc,
          sizeBytes: source.lengthSync(),
          modifiedAt: source.lastModifiedSync(),
        );

        await tester.runAsync(() async {
          await pumpTestApp(
            tester,
            preview
                ? Center(
                    child: SizedBox(
                      width: 104,
                      height: 144,
                      child: Builder(
                        builder: (context) =>
                            DocumentFormatRegistry.forType(file.type).preview
                                .build(context, file),
                      ),
                    ),
                  )
                : DocumentViewerScreen(file: file),
            wrapApp: (app) => ProviderScope(child: app),
          );
          await tester.pump();
          await tester
              .widget<FutureBuilder<String>>(find.byType(FutureBuilder<String>))
              .future;
        });
        await tester.pumpAndSettle();

        expect(find.textContaining(_firstParagraph), findsOneWidget);
        expect(find.textContaining(_secondParagraph), findsOneWidget);
        if (!preview) {
          expect(find.text('DOC'), findsOneWidget);
          expect(find.byType(SelectionArea), findsOneWidget);
        }
      },
    );
  }
}
