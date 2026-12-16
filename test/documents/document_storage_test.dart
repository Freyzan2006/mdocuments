import 'dart:io';

import 'package:docx_creator/docx_creator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:reader_documents/core/storage/document_keys.dart';
import 'package:reader_documents/features/documents/application/document_conversion.dart';
import 'package:reader_documents/features/documents/application/documents_providers.dart';
import 'package:reader_documents/features/documents/data/conversion/cached_pdf_projection.dart';
import 'package:reader_documents/features/documents/data/conversion/docx_creator/docx_creator_pdf_converter.dart';
import 'package:reader_documents/features/documents/data/conversion/document_conversion_failure.dart';
import 'package:reader_documents/features/documents/data/conversion/file_converted_pdf_cache.dart';
import 'package:reader_documents/features/documents/data/models/document_file.dart';
import 'package:reader_documents/features/documents/data/models/tag_color.dart';
import 'package:reader_documents/features/documents/data/utf8_document_text.dart';
import 'package:reader_documents/features/documents/data/repositories/document_data_stores.dart';
import 'package:reader_documents/features/documents/data/repositories/documents_repository.dart';
import 'package:reader_documents/features/documents/data/repositories/highlights_repository.dart';
import 'package:reader_documents/features/documents/data/repositories/reading_progress_repository.dart';
import 'package:reader_documents/features/documents/data/repositories/tags_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Points the app's documents and cache folders into a temporary directory.
final class _Paths extends PathProviderPlatform {
  _Paths(this.root);

  final Directory root;

  @override
  Future<String?> getApplicationDocumentsPath() async =>
      p.join(root.path, 'app_flutter');

  @override
  Future<String?> getTemporaryPath() async => p.join(root.path, 'cache');
}

void main() {
  late Directory root;
  late String library;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('storage_test');
    PathProviderPlatform.instance = _Paths(root);
    library = p.join(root.path, 'app_flutter', 'documents');
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() async {
    DocumentKeys.useRoot(null);
    await root.delete(recursive: true);
  });

  Future<File> write(String path, String content) async => File(path)
    ..createSync(recursive: true)
    ..writeAsStringSync(content);

  group('DocumentKeys', () {
    test('keys library documents by their relative path', () {
      DocumentKeys.useRoot('/data/user/0/app/documents');

      expect(
        DocumentKeys.keyOf('/data/user/0/app/documents/a b.pdf'),
        'a b.pdf',
      );
      expect(DocumentKeys.keyOf('/elsewhere/x.pdf'), '/elsewhere/x.pdf');
      expect(
        DocumentKeys.pathOf('a b.pdf'),
        '/data/user/0/app/documents/a b.pdf',
      );
      expect(DocumentKeys.pathOf('/elsewhere/x.pdf'), '/elsewhere/x.pdf');
    });

    test('moves absolute keys inside the library to relative ones', () async {
      SharedPreferences.setMockInitialValues({
        'highlights.$library/a.pdf': '[]',
        'reading_progress.page.$library/a.pdf': 7,
        'document_tags.a.pdf': '["kept"]',
        'document_tags.$library/a.pdf': '["dropped"]',
        'reading_progress.page./elsewhere/b.pdf': 3,
        'settings.theme': 'dark',
      });
      final prefs = await SharedPreferences.getInstance();
      DocumentKeys.useRoot(library);

      await DocumentKeys.migrate(prefs, [
        for (final store in documentDataStores) store.keyPrefix,
      ]);

      expect(prefs.getKeys(), {
        'highlights.a.pdf',
        'reading_progress.page.a.pdf',
        'document_tags.a.pdf',
        'reading_progress.page./elsewhere/b.pdf',
        'settings.theme',
      });
      expect(prefs.getInt('reading_progress.page.a.pdf'), 7);
      expect(prefs.getString('document_tags.a.pdf'), '["kept"]');
    });

    test('stores save relative keys and load absolute paths', () async {
      await prepareDocumentKeys();
      final path = p.join(library, 'book.djvu');

      await const ReadingProgressRepository().save(path, 12);
      await const TagsRepository().save(path, ['math']);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('reading_progress.page.book.djvu'), 12);
      expect(await const ReadingProgressRepository().load(path), 12);
      expect(await const TagsRepository().loadAll(), {
        path: ['math'],
      });
    });
  });

  test(
    'converts DOCX to a separate PDF without overwriting either file',
    () async {
      final projection = CachedPdfProjection(
        converter: const DocxCreatorPdfConverter(),
        cache: FileConvertedPdfCache(
          resolveDirectory: () =>
              Directory(p.join(root.path, 'pdf_cache')).create(),
        ),
      );
      final container = ProviderContainer(
        overrides: [docxPdfProjectionProvider.overrideWithValue(projection)],
      );
      addTearDown(container.dispose);

      const repository = DocumentsRepository();
      final document = await repository.import(
        'test/fixtures/docx/tables.docx',
      );
      final originalBytes = await File(document.path).readAsBytes();
      final existing = await write(
        p.join(library, 'tables.pdf'),
        'existing PDF',
      );

      final conversions = container.read(documentConversionProvider.notifier);
      const conversion = DocumentConversion.docxToPdf;
      final pending = conversions.convert(document, conversion);
      expect(container.read(documentConversionProvider), {
        (document.path, conversion),
      });
      expect(await conversions.convert(document, conversion), isNull);
      final result = (await pending)!;

      expect(result.name, 'tables (2).pdf');
      expect(result.type, DocumentType.pdf);
      expect(await File(result.path).openRead(0, 5).first, '%PDF-'.codeUnits);
      expect(await File(document.path).readAsBytes(), originalBytes);
      expect(await existing.readAsString(), 'existing PDF');
      expect(
        await File(await projection.pdfPathFor(document)).exists(),
        isTrue,
      );
      expect(container.read(documentConversionProvider), isEmpty);
      expect(
        container.read(documentsProvider).requireValue.map((file) => file.path),
        contains(result.path),
      );
    },
  );

  test('converts PDF text into editable DOCX with a separate file', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    const text = 'This paragraph can be edited.';
    final source = File(p.join(root.path, 'letter.pdf'));
    await source.writeAsBytes(
      PdfExporter().exportToBytes(docx().p(text).build()),
    );
    final file = await const DocumentsRepository().import(source.path);

    final result = (await container
        .read(documentConversionProvider.notifier)
        .convert(file, DocumentConversion.pdfToDocx))!;
    final doc = await DocxReader.loadFromBytes(
      await File(result.path).readAsBytes(),
    );

    expect(result.name, 'letter.docx');
    expect(result.type, DocumentType.docx);
    expect(File(file.path).existsSync(), isTrue);
    expect(
      doc.elements
          .whereType<DocxParagraph>()
          .expand((paragraph) => paragraph.children)
          .whereType<DocxText>()
          .map((run) => run.content)
          .join(),
      contains(text),
    );
  });

  test('a PDF without text reports that OCR is needed', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final source = File(p.join(root.path, 'blank.pdf'));
    await source.writeAsBytes(
      PdfExporter().exportToBytes(docx().p('').build()),
    );
    const repository = DocumentsRepository();
    final file = await repository.import(source.path);
    await expectLater(
      container
          .read(documentConversionProvider.notifier)
          .convert(file, DocumentConversion.pdfToDocx),
      throwsA(DocumentConversionFailure.noEditableText),
    );
    expect((await repository.list()).map((file) => file.name), ['blank.pdf']);
    expect(container.read(documentConversionProvider), isEmpty);
  });

  group('DocumentsRepository.import', () {
    const repository = DocumentsRepository();

    test(
      'imports source extensions and rejects binary files with the same suffix',
      () async {
        for (final name in ['script.TS', 'main.rs', 'index.js']) {
          final source = await write(
            p.join(root.path, 'in', name),
            'let value = 1;',
          );
          final imported = await repository.import(source.path);
          expect(imported.type, DocumentType.sourceCode);
        }
        final binary = File(p.join(root.path, 'in', 'video.ts'))
          ..writeAsBytesSync([0x47, 0, 0x1f, 0xff]);
        await expectLater(
          repository.import(binary.path),
          throwsA(isA<InvalidUtf8DocumentText>()),
        );
        expect(
          (await repository.list()).map((file) => file.name),
          unorderedEquals(['script.TS', 'main.rs', 'index.js']),
        );
      },
    );

    test(
      'runs format validation on the staged bytes before publishing',
      () async {
        final source = await write(
          p.join(root.path, 'in', 'test.pdf'),
          'sample',
        );
        final rejecting = DocumentsRepository(
          validateImport: (type, staged) async {
            expect(type, DocumentType.pdf);
            expect(staged.path, isNot(source.path));
            expect(await staged.readAsString(), 'sample');
            throw const FormatException('rejected');
          },
        );

        await expectLater(rejecting.import(source.path), throwsFormatException);
        expect(await source.readAsString(), 'sample');
        expect(await Directory(library).list().toList(), isEmpty);
      },
    );

    test(
      'lists TXT separately from code and rejects non-text TXT files',
      () async {
        final plain = await write(
          p.join(root.path, 'in', 'Notes.TXT'),
          'Обычный текст',
        );
        final code = await write(
          p.join(root.path, 'in', 'main.ts'),
          'let value = 1;',
        );

        expect(
          (await repository.import(plain.path)).type,
          DocumentType.plainText,
        );
        expect(
          (await repository.import(code.path)).type,
          DocumentType.sourceCode,
        );
        final files = await repository.list();
        expect(
          {for (final file in files) file.name: file.type},
          {
            'Notes.TXT': DocumentType.plainText,
            'main.ts': DocumentType.sourceCode,
          },
        );

        final binary = File(p.join(root.path, 'in', 'invalid.txt'))
          ..writeAsBytesSync([0, 0xff]);
        await expectLater(
          repository.import(binary.path),
          throwsA(isA<InvalidUtf8DocumentText>()),
        );
        expect(
          (await repository.list()).map((file) => file.name),
          isNot(contains('invalid.txt')),
        );
      },
    );

    test('lists imported .md and .markdown files as Markdown', () async {
      for (final name in ['Notes.MD', 'Guide.markdown']) {
        final source = await write(p.join(root.path, 'in', name), '# Heading');
        final file = await repository.import(source.path);

        expect(file.type, DocumentType.markdown);
        expect(await File(file.path).readAsString(), '# Heading');
      }

      final files = await repository.list();
      expect(
        files.map((file) => file.name),
        unorderedEquals(['Notes.MD', 'Guide.markdown']),
      );
      expect(
        files.map((file) => file.type),
        everyElement(DocumentType.markdown),
      );
    });

    test('returns the existing document for the same name and bytes', () async {
      final first = await repository.import(
        (await write(p.join(root.path, 'in', 'Report.pdf'), 'same')).path,
      );
      final again = await repository.import(
        (await write(p.join(root.path, 'other', 'Report.pdf'), 'same')).path,
      );

      expect(again.path, first.path);
      expect(Directory(library).listSync(), hasLength(1));
    });

    test('never overwrites a different file of the same name', () async {
      final first = await repository.import(
        (await write(p.join(root.path, 'in', 'Report.pdf'), 'old')).path,
      );
      final second = await repository.import(
        (await write(p.join(root.path, 'other', 'Report.pdf'), 'new!')).path,
      );

      expect(File(first.path).readAsStringSync(), 'old');
      expect(second.name, 'Report (2).pdf');
      expect(File(second.path).readAsStringSync(), 'new!');
    });

    test('deletes a consumed source only when it is a cache copy', () async {
      final cached = await write(
        p.join(root.path, 'cache', 'file_picker', '1', 'a.pdf'),
        'a',
      );
      final outside = await write(p.join(root.path, 'Download', 'b.pdf'), 'b');

      await repository.import(cached.path, consumeSource: true);
      await repository.import(outside.path, consumeSource: true);

      expect(cached.existsSync(), isFalse);
      expect(cached.parent.existsSync(), isFalse);
      expect(Directory(p.join(root.path, 'cache')).existsSync(), isTrue);
      expect(outside.existsSync(), isTrue);
      expect(
        Directory(library).listSync().map((f) => p.basename(f.path)).toSet(),
        {'a.pdf', 'b.pdf'},
      );
    });
  });

  test('every per-document store is registered for cleanup', () {
    final declared = <String>{
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File && file.path.endsWith('.dart'))
          for (final match in RegExp(
            r'class (\w+) extends (?:Json|Primitive)DocumentStore',
          ).allMatches(file.readAsStringSync()))
            match.group(1)!,
    };
    final registered = {
      for (final store in documentDataStores) '${store.runtimeType}',
    };
    expect(declared, isNotEmpty);
    expect(registered, declared);
  });

  test('deleting a document forgets everything kept about it', () async {
    await prepareDocumentKeys();
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final documents = container.read(documentsProvider.notifier);
    await container.read(documentsProvider.future);
    final file = await documents.import(
      (await write(p.join(root.path, 'in', 'Book.pdf'), 'x')).path,
    );
    await const HighlightsRepository().save(file.path, const []);
    await container.read(favoritesProvider.notifier).toggle(file.path);
    await container
        .read(tagsProvider.notifier)
        .addTag(file.path, 'math', TagColor.values.first);

    await documents.delete(file.path);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys().where((key) => key.contains('Book.pdf')), isEmpty);
    expect(await container.read(favoritesProvider.future), isEmpty);
    expect(await container.read(tagsProvider.future), isEmpty);
    expect(File(file.path).existsSync(), isFalse);
  });
}
