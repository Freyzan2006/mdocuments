import 'package:docx_creator/docx_creator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reader_documents/features/documents/data/conversion/docx_creator/table_layout.dart';

void main() {
  test('a row taller than a page keeps its text and column spans', () async {
    final lines = [for (var i = 0; i < 32; i++) 'Topic ${100 + i}'];
    final table = DocxTable(
      gridColumns: const [800, 1200, 1200],
      rows: [
        DocxTableRow(
          height: 50,
          cells: [
            DocxTableCell.text('ID'),
            DocxTableCell(
              colSpan: 2,
              children: [
                for (final line in lines)
                  DocxParagraph(children: [DocxText(line)]),
              ],
            ),
          ],
        ),
      ],
    );
    final document = DocxBuiltDocument(
      elements: [table],
      section: DocxSectionDef(
        pageSize: DocxPageSize.custom,
        customWidth: 6000,
        customHeight: 3600,
        marginTop: 360,
        marginBottom: 360,
        marginLeft: 360,
        marginRight: 360,
      ),
    );
    final exporter = PdfExporter();
    prepareTablesForPdf(document, exporter);

    final rows = (document.elements.single as DocxTable).rows;
    expect(rows.length, lines.length);
    expect(rows.every((row) => row.cells.last.colSpan == 2), isTrue);
    expect(rows.first.height, 50);
    expect(rows.last.cells.first.children, isEmpty);

    final pdf = await PdfReader.loadFromBytes(exporter.exportToBytes(document));
    expect(pdf.pageCount, greaterThan(1));
    final firstPage = pdf.extractTextForPage(0).replaceAll(RegExp(r'\s+'), ' ');
    final lastPage = pdf
        .extractTextForPage(pdf.pageCount - 1)
        .replaceAll(RegExp(r'\s+'), ' ');
    expect(firstPage, contains(lines.first));
    expect(firstPage, contains('ID'));
    expect(lastPage, contains(lines.last));
    expect(lastPage, isNot(contains('ID')));
  });

  test('bordered cells keep paragraph indents within their padding', () {
    final document = DocxBuiltDocument(
      elements: [
        const DocxTable(
          rows: [
            DocxTableRow(
              cells: [
                DocxTableCell(
                  marginLeft: 0,
                  marginRight: 0,
                  children: [
                    DocxParagraph(
                      indentLeft: -100,
                      indentRight: -100,
                      indentFirstLine: -120,
                      children: [DocxText('Inside the cell')],
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    );
    prepareTablesForPdf(document, PdfExporter());

    final cell =
        (document.elements.single as DocxTable).rows.single.cells.single;
    final paragraph = cell.children.single as DocxParagraph;
    expect(cell.marginLeft, greaterThan(0));
    expect(cell.marginRight, greaterThan(0));
    expect(paragraph.indentLeft, 0);
    expect(paragraph.indentRight, 0);
    expect(paragraph.indentFirstLine, 0);
  });
}
