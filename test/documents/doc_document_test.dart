import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reader_documents/features/documents/data/doc/doc_text.dart';
import 'package:reader_documents/features/documents/data/document_import_validator.dart';
import 'package:reader_documents/features/documents/data/models/document_file.dart';
import 'package:reader_documents/features/documents/presentation/format/document_format_registry.dart';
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
