import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:docx_creator/docx_creator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reader_documents/features/documents/data/conversion/docx_creator/docx_creator_pdf_converter.dart';
import 'package:reader_documents/features/documents/data/conversion/fonts/asset_font_library.dart';
import 'package:reader_documents/features/documents/data/conversion/isolate_pdf_converter.dart';

// Verifies the adapter against its own library; nothing else in the app may
// import docx_creator.
String _textOf(DocxNode node) => switch (node) {
  DocxText(:final content) => content,
  DocxParagraph(:final children) => children.map(_textOf).join(),
  DocxList(:final items) =>
    items.expand((item) => item.children).map(_textOf).join(' '),
  DocxTable(:final rows) =>
    rows
        .expand((row) => row.cells)
        .expand((cell) => cell.children)
        .map(_textOf)
        .join(' '),
  _ => '',
};

Uint8List _docxWithEndnotes({required bool hasRealNote}) {
  final source = File('test/fixtures/docx/lists.docx').readAsBytesSync();
  final archive = ZipDecoder().decodeBytes(source);
  final notes =
      '''
<w:endnotes xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
  <w:endnote w:type="separator" w:id="-1"><w:p><w:r><w:separator/></w:r></w:p></w:endnote>
  <w:endnote w:type="continuationSeparator" w:id="0"><w:p><w:r><w:continuationSeparator/></w:r></w:p></w:endnote>
  ${hasRealNote ? '<w:endnote w:id="1"><w:p><w:r><w:t>Saved note</w:t></w:r></w:p></w:endnote>' : ''}
</w:endnotes>''';
  archive.addFile(ArchiveFile.bytes('word/endnotes.xml', utf8.encode(notes)));
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

void main() {
  Future<String> pdfText(String fixture) async {
    final source = File('test/fixtures/docx/$fixture.docx').readAsBytesSync();
    final pdf = await const DocxCreatorPdfConverter().toPdf(source);
    final document = await PdfReader.loadFromBytes(pdf);
    return document.elements.map(_textOf).join(' ');
  }

  test('text sharing a run with a break or tab is kept', () async {
    final text = await pdfText('mixed_runs');
    expect(text, contains('Item text'));
    expect(text, contains('Before tab'));
    expect(text, contains('after tab'));
  });

  test('a standalone hard page break starts a new PDF page', () async {
    final source = File('test/fixtures/docx/lists.docx').readAsBytesSync();
    final archive = ZipDecoder().decodeBytes(source);
    final document = utf8.decode(
      archive.findFile('word/document.xml')!.content,
    );
    final withBreak = document.replaceFirst(
      '<w:body>',
      '<w:body>'
          '<w:p><w:r><w:t>Cover title</w:t></w:r></w:p>'
          '<w:p><w:r><w:lastRenderedPageBreak/><w:br w:type="page"/></w:r></w:p>',
    );
    archive.addFile(
      ArchiveFile.bytes('word/document.xml', utf8.encode(withBreak)),
    );
    final input = Uint8List.fromList(ZipEncoder().encode(archive));
    final pdf = await const DocxCreatorPdfConverter().toPdf(input);
    final rendered = await PdfReader.loadFromBytes(pdf);
    final text = rendered.elements.map(_textOf).join(' ');
    expect(rendered.pageCount, 2);
    expect(text, contains('Cover title'));
    expect(text, contains('1. First'));
  });

  for (final centered in [true, false]) {
    test(
      'only a centered cover caption can reclaim empty spacing ($centered)',
      () async {
        final source = File('test/fixtures/docx/lists.docx').readAsBytesSync();
        final archive = ZipDecoder().decodeBytes(source);
        const namespace =
            'http://schemas.openxmlformats.org/wordprocessingml/2006/main';
        const spacer =
            '<w:p><w:pPr><w:spacing w:line="640" w:lineRule="exact" '
            'w:before="0" w:after="0"/></w:pPr></w:p>';
        final document =
            '''
<w:document xmlns:w="$namespace"><w:body>
  <w:p><w:r><w:t>Cover title</w:t></w:r></w:p>
  ${spacer * 3}
  <w:p><w:pPr><w:jc w:val="${centered ? 'center' : 'left'}"/></w:pPr>
  <w:r><w:t>Cover</w:t></w:r><w:r><w:t xml:space="preserve"> 20</w:t></w:r><w:r><w:t>23</w:t></w:r></w:p>
  $spacer
  <w:p><w:r><w:br w:type="page"/></w:r></w:p>
  <w:p><w:r><w:t>Main text</w:t></w:r></w:p>
  <w:sectPr><w:pgSz w:w="8000" w:h="3200"/>
  <w:pgMar w:top="400" w:bottom="400" w:left="400" w:right="400"/></w:sectPr>
</w:body></w:document>''';
        archive.addFile(
          ArchiveFile.bytes('word/document.xml', utf8.encode(document)),
        );
        final pdf = await const DocxCreatorPdfConverter().toPdf(
          Uint8List.fromList(ZipEncoder().encode(archive)),
        );
        final rendered = await PdfReader.loadFromBytes(pdf);
        expect(rendered.pageCount, centered ? 2 : 3);
        final caption = rendered
            .extractTextForPage(centered ? 0 : 1)
            .replaceAll(RegExp(r'\s'), '');
        expect(caption, contains('Cover2023'));
        expect(rendered.extractTextForPage(centered ? 1 : 2), contains('Main'));
      },
    );
  }

  for (final hasRealNote in [false, true]) {
    test(
      'endnote separators are skipped with hasRealNote=$hasRealNote',
      () async {
        final pdf = await const DocxCreatorPdfConverter().toPdf(
          _docxWithEndnotes(hasRealNote: hasRealNote),
        );
        final document = await PdfReader.loadFromBytes(pdf);
        final text = document.elements.map(_textOf).join(' ');
        expect(document.pageCount, hasRealNote ? 2 : 1);
        expect(
          text,
          hasRealNote ? contains('Endnotes') : isNot(contains('Endnotes')),
        );
        expect(
          text,
          hasRealNote
              ? contains('1. Saved note')
              : isNot(contains('Saved note')),
        );
        expect(text, isNot(contains('-1.')));
      },
    );
  }

  test(
    'legacy Symbol bullets render as dots alongside numbered lists',
    () async {
      final text = await pdfText('lists');
      expect(text, contains('•'));
      expect(text, contains('Symbol bullet item'));
      expect(text, contains('1. First'));
      expect(text, isNot(contains('\uf0b7')));
    },
  );

  for (final fixture in [
    'paragraph_metrics',
    'fonts',
    'tables',
    'lists',
    'mixed_runs',
  ]) {
    test('$fixture converts to a readable PDF', () async {
      final source = File('test/fixtures/docx/$fixture.docx').readAsBytesSync();
      final pdf = await const DocxCreatorPdfConverter().toPdf(source);
      final document = await PdfReader.loadFromBytes(pdf);

      expect(utf8.decode(pdf.sublist(0, 5)), '%PDF-');
      expect(document.pageCount, greaterThanOrEqualTo(1));
      expect(document.elements.map(_textOf).join(' ').trim(), isNotEmpty);
    });
  }

  test(
    'runs get substitute fonts with the right bold and italic face',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final fonts = await const AssetFontLibrary().load();
      final source = File('test/fixtures/docx/font_faces.docx')
          .readAsBytesSync();
      final pdf = latin1.decode(
        await DocxCreatorPdfConverter(fonts: fonts).toPdf(source),
      );

      for (final face in [
        'substitute-serif-regular',
        'substitute-serif-bold',
        'substitute-serif-italic',
        'substitute-carlito-regular',
        'substitute-sans-regular',
      ]) {
        expect(pdf, contains('/$face'), reason: face);
      }
      expect(pdf, isNot(contains('/substitute-serif-boldItalic')));
    },
  );

  test('runs inside a background isolate', () async {
    final source = File('test/fixtures/docx/tables.docx').readAsBytesSync();
    final pdf = await const IsolatePdfConverter(DocxCreatorPdfConverter())
        .toPdf(source);
    expect(utf8.decode(pdf.sublist(0, 5)), '%PDF-');
  });

  test('a Latin title inherits its paragraph font beside an East Asian font', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const namespace =
        'http://schemas.openxmlformats.org/wordprocessingml/2006/main';
    final source = File('test/fixtures/docx/lists.docx').readAsBytesSync();
    final archive = ZipDecoder().decodeBytes(source);
    archive.addFile(
      ArchiveFile.bytes(
        'word/styles.xml',
        utf8.encode(
          '<w:styles xmlns:w="$namespace"><w:style w:type="paragraph" '
          'w:styleId="a" w:default="1"><w:rPr><w:rFonts w:ascii="Times New Roman"/>'
          '</w:rPr></w:style></w:styles>',
        ),
      ),
    );
    archive.addFile(
      ArchiveFile.bytes(
        'word/document.xml',
        utf8.encode(
          '<w:document xmlns:w="$namespace"><w:body><w:p><w:r><w:rPr>'
          '<w:rFonts w:eastAsia="Calibri"/><w:b/></w:rPr><w:t>Cover title</w:t>'
          '</w:r></w:p></w:body></w:document>',
        ),
      ),
    );
    final fonts = await const AssetFontLibrary().load();
    final pdf = await DocxCreatorPdfConverter(fonts: fonts)
        .toPdf(Uint8List.fromList(ZipEncoder().encode(archive)));
    expect(latin1.decode(pdf), contains('/substitute-serif-bold'));
  });
}
