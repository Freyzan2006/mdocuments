import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reader_documents/core/ui_kit/ui_kit.dart';
import 'package:reader_documents/features/documents/data/models/document_file.dart';
import 'package:reader_documents/features/documents/presentation/list/document_thumbnail.dart';
import 'package:reader_documents/features/documents/presentation/list/thumbnail/document_thumbnail_engine.dart';
import 'package:reader_documents/features/settings/application/settings_providers.dart';
import 'package:reader_documents/features/settings/data/app_settings.dart';

import '../helpers/fakes.dart';
import '../helpers/test_app.dart';

const _renderedKey = Key('rendered-page');

class _FakeEngine implements DocumentThumbnailEngine {
  int builds = 0;

  @override
  Widget build(BuildContext context, DocumentFile file, {bool preview = true}) {
    builds++;
    return const SizedBox(key: _renderedKey);
  }
}

class _Settings extends SettingsNotifier {
  _Settings(this.previews);

  final DocumentPreviews previews;

  @override
  Future<AppSettings> build() async =>
      AppSettings.defaults.copyWith(documentPreviews: previews);
}

void main() {
  group('DocumentPreviews.enabled', () {
    test('auto follows the graphics mode', () {
      expect(DocumentPreviews.auto.enabled(GraphicsMode.quality), isTrue);
      expect(DocumentPreviews.auto.enabled(GraphicsMode.performance), isFalse);
    });

    test('show and hide ignore the graphics mode', () {
      for (final mode in GraphicsMode.values) {
        expect(DocumentPreviews.show.enabled(mode), isTrue);
        expect(DocumentPreviews.hide.enabled(mode), isFalse);
      }
    });
  });

  for (final (previews, graphics, rendered) in const [
    (DocumentPreviews.auto, GraphicsMode.quality, true),
    (DocumentPreviews.auto, GraphicsMode.performance, false),
    (DocumentPreviews.show, GraphicsMode.performance, true),
    (DocumentPreviews.hide, GraphicsMode.quality, false),
  ]) {
    testWidgets('${previews.name} in ${graphics.name} '
        '${rendered ? 'renders' : 'skips'} the page', (tester) async {
      final engine = _FakeEngine();
      await pumpTestApp(
        tester,
        graphics: graphics,
        ProviderScope(
          overrides: [
            settingsProvider.overrideWith(() => _Settings(previews)),
            documentThumbnailEngineProvider.overrideWith((ref, type) => engine),
          ],
          child: Center(
            child: SizedBox(
              width: 60,
              height: 85,
              child: Consumer(
                builder: (context, ref, _) =>
                    ref.watch(settingsProvider).hasValue
                    ? AppPageThumbnail(
                        image: DocumentThumbnail.of(testDocuments.first),
                      )
                    : const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(_renderedKey),
        rendered ? findsOneWidget : findsNothing,
      );
      expect(engine.builds > 0, rendered);
    });
  }

  testWidgets('Markdown preview renders the beginning of the document', (
    tester,
  ) async {
    final directory = Directory.systemTemp.createTempSync('markdown_thumbnail');
    addTearDown(() => directory.deleteSync(recursive: true));
    final source = File('${directory.path}/notes.md')
      ..writeAsStringSync(
        '# Preview heading\n\n'
        '#### Small heading\n\n'
        '- [x] Done\n\n'
        '| Header |\n| --- |\n| Cell |\n\n'
        "${'A paragraph.\n\n' * 400}\n# End of file",
      );
    final file = testDocuments.first.copyWith(
      path: source.path,
      type: DocumentType.markdown,
    );

    final preview = ProviderScope(
      overrides: [
        settingsProvider.overrideWith(() => _Settings(DocumentPreviews.show)),
      ],
      child: Center(
        child: SizedBox(
          width: 104,
          child: AppPageThumbnail(image: DocumentThumbnail.of(file)),
        ),
      ),
    );
    await tester.runAsync(() async {
      await pumpTestApp(tester, preview);
      final builder = tester.widget<FutureBuilder<String>>(
        find.byType(FutureBuilder<String>),
      );
      await builder.future;
    });
    await tester.pumpAndSettle();

    expect(find.text('Preview heading', findRichText: true), findsOneWidget);
    final markdown = tester.widget<MarkdownBody>(find.byType(MarkdownBody));
    expect(markdown.data, isNot(contains('End of file')));

    for (final brightness in [Brightness.dark, Brightness.light]) {
      await pumpTestApp(tester, preview, brightness: brightness);
      await tester.pumpAndSettle();
      final palette = AppPalette.of(brightness);
      final style = tester
          .widget<MarkdownBody>(find.byType(MarkdownBody))
          .styleSheet!;
      expect(style.h4?.color, palette.ink);
      expect(style.tableHead?.color, palette.ink);
      expect(style.tableBody?.color, palette.ink);
      expect(style.code?.backgroundColor, palette.shade);
      expect(
        tester.widget<Icon>(find.byIcon(Icons.check_box)).color,
        palette.ink2,
      );
    }
  });

  for (final (name, type, content) in const [
    ('main.ts', DocumentType.sourceCode, 'const amount = 42;'),
    ('notes.txt', DocumentType.plainText, '# A text note'),
  ]) {
    testWidgets('$name preview shows file content without controls', (
      tester,
    ) async {
      final dir = Directory.systemTemp.createTempSync('text_preview');
      addTearDown(() => dir.deleteSync(recursive: true));
      final code = File('${dir.path}/$name')..writeAsStringSync(content);
      final file = testDocuments.first.copyWith(
        path: code.path,
        name: name,
        type: type,
      );
      await tester.runAsync(() async {
        await pumpTestApp(
          tester,
          ProviderScope(
            overrides: [
              settingsProvider.overrideWith(
                () => _Settings(DocumentPreviews.show),
              ),
            ],
            child: Center(
              child: SizedBox(
                width: 104,
                child: AppPageThumbnail(image: DocumentThumbnail.of(file)),
              ),
            ),
          ),
        );
        await tester
            .widget<FutureBuilder<String>>(find.byType(FutureBuilder<String>))
            .future;
      });
      await tester.pumpAndSettle();

      expect(find.text(content, findRichText: true), findsOneWidget);
      expect(find.widgetWithText(AppButton, 'Copy'), findsNothing);
    });
  }
}
