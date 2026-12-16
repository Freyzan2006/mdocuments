import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reader_documents/features/documents/application/document_conversion.dart';
import 'package:reader_documents/features/documents/data/models/document_file.dart';
import 'package:reader_documents/features/documents/presentation/list/document_card_menu.dart';
import 'package:reader_documents/features/documents/presentation/viewer/document_viewer_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_app.dart';

class _Conversion extends DocumentConversions {
  final completion = Completer<DocumentFile?>();

  @override
  Future<DocumentFile?> convert(DocumentFile file, DocumentConversion route) {
    expect(route, DocumentConversion.docxToPdf);
    return completion.future;
  }
}

void main() {
  testWidgets(
    'the document menu starts conversion and offers to open the PDF',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final conversion = _Conversion();
      final file = DocumentFile(
        path: '/documents/report.docx',
        name: 'report.docx',
        type: DocumentType.docx,
        sizeBytes: 1,
        modifiedAt: DateTime(2026),
      );
      await pumpTestApp(
        tester,
        Consumer(
          builder: (context, ref, _) => Center(
            child: GestureDetector(
              onTap: () => DocumentCardMenu.show(
                context: context,
                ref: ref,
                file: file,
                confirmDelete: () async => false,
                onDelete: () {},
              ),
              child: const Text('Document menu'),
            ),
          ),
        ),
        wrapApp: (app) => ProviderScope(
          overrides: [
            documentConversionProvider.overrideWith(() => conversion),
          ],
          child: app,
        ),
      );
      await tester.tap(find.text('Document menu'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Convert'));
      await tester.tap(find.text('Convert'));
      await tester.pumpAndSettle();
      expect(find.text('report.docx'), findsOneWidget);
      expect(find.text('report.pdf'), findsOneWidget);

      await tester.tap(find.text('Create PDF'));
      await tester.pumpAndSettle();
      expect(find.text('Converting document…'), findsOneWidget);

      conversion.completion.complete(
        file.copyWith(
          path: '/documents/report.pdf',
          name: 'report.pdf',
          type: DocumentType.pdf,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Converted document saved'), findsOneWidget);
      await tester.tap(find.text('OPEN'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(DocumentViewerScreen), findsOneWidget);
    },
  );
}
