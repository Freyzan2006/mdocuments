import 'dart:math' as math;

import 'package:docx_creator/docx_creator.dart';

/// Gives the PDF exporter's row-based pagination boundaries inside tall rows.
void prepareTablesForPdf(DocxBuiltDocument document, PdfExporter exporter) {
  var section = document.section;
  for (var index = document.elements.length - 1; index >= 0; index--) {
    final node = document.elements[index];
    if (node is DocxSectionBreakBlock) {
      section = node.section;
    } else if (node is DocxTable) {
      final width = section == null
          ? exporter.pageWidth - exporter.marginLeft - exporter.marginRight
          : (section.effectiveWidth -
                    section.marginLeft -
                    section.marginRight) /
                20;
      final height = section == null
          ? exporter.pageHeight - exporter.marginTop - exporter.marginBottom
          : (section.effectiveHeight -
                    section.marginTop -
                    section.marginBottom) /
                20;
      document.elements[index] = _prepareTable(node, exporter, width, height);
    }
  }
}

DocxTable _prepareTable(
  DocxTable table,
  PdfExporter exporter,
  double width,
  double pageHeight,
) {
  if (table.rows.isEmpty || width <= 0 || pageHeight <= 0) return table;
  final columns = _columnWidths(table, width);
  if (columns.isEmpty) return table;

  // Track the end row of each vertical merge to find each cell's grid columns.
  final spanEnds = List.filled(columns.length, 0);
  final rowWidths = <List<double>>[];
  final canSplit = <bool>[];
  final rows = <DocxTableRow>[];
  for (final (index, row) in table.rows.indexed) {
    canSplit.add(
      !spanEnds.any((end) => end > index) &&
          row.cells.every((cell) => cell.rowSpan <= 1),
    );
    var column = 0;
    final widths = <double>[];
    final cells = <DocxTableCell>[];
    for (final cell in row.cells) {
      while (column < columns.length && spanEnds[column] > index) {
        column++;
      }
      var cellWidth = 0.0;
      final endColumn = math.min(column + cell.colSpan, columns.length);
      while (column < endColumn) {
        spanEnds[column] = index + cell.rowSpan;
        cellWidth += columns[column++];
      }
      widths.add(cellWidth);
      cells.add(_fitCell(table, cell, cellWidth, pageHeight, exporter));
    }
    rowWidths.add(widths);
    rows.add(row.copyWith(cells: cells));
  }

  final prepared = table.copyWith(rows: rows);
  final heights = exporter.measureTableRowHeights(prepared, columns);
  var headers = 0;
  while (headers < rows.length &&
      (rows[headers].isHeader || (headers == 0 && table.hasHeader))) {
    headers++;
  }
  if (headers == rows.length) headers = 0;
  // The exporter reserves ten points after each fragment of a table.
  final available =
      pageHeight - 10 - heights.take(headers).fold(0.0, (a, b) => a + b);
  final paginatedRows = <DocxTableRow>[];
  for (final (index, row) in rows.indexed) {
    if (index >= headers &&
        canSplit[index] &&
        available > 0 &&
        heights[index] > available) {
      paginatedRows.addAll(
        _splitRow(row, prepared.style, rowWidths[index], available, exporter),
      );
    } else {
      paginatedRows.add(row);
    }
  }
  return prepared.copyWith(
    rows: paginatedRows,
    hasHeader:
        table.hasHeader && (headers > 0 || paginatedRows.length == rows.length),
  );
}

List<double> _columnWidths(DocxTable table, double available) {
  final grid = table.resolvedGridColumns;
  if (grid.isEmpty) return const [];
  final total = grid.fold(0, (a, b) => a + b);
  if (total <= 0) return List.filled(grid.length, available / grid.length);
  final width = table.width ?? 0;
  final target = switch (table.widthType) {
    DocxWidthType.pct when width > 0 => available * width / 5000,
    DocxWidthType.dxa when width > 0 => width / 20,
    _ => total / 20,
  };
  return [
    for (final column in grid) column / total * math.min(target, available),
  ];
}

DocxTableCell _fitCell(
  DocxTable table,
  DocxTableCell cell,
  double width,
  double pageHeight,
  PdfExporter exporter,
) {
  if (width <= 0) return cell;
  final style = table.style;
  final leftBorder =
      (cell.borderLeft?.style ?? style.border) != DocxBorder.none;
  final rightBorder =
      (cell.borderRight?.style ?? style.border) != DocxBorder.none;
  // A small inset keeps glyph overhang away from visible rules when Word
  // supplies zero cell padding.
  const inset = 30;
  final left = math.max(
    cell.marginLeft ?? style.cellPadding ?? 115,
    leftBorder ? inset : 0,
  );
  final right = math.max(
    cell.marginRight ?? style.cellPadding ?? 115,
    rightBorder ? inset : 0,
  );
  final contentWidth = math.max(1.0, width - (left + right) / 20);
  return cell.copyWith(
    marginLeft: left,
    marginRight: right,
    children: [
      for (final child in cell.children)
        switch (child) {
          DocxParagraph paragraph => _fitParagraph(
            paragraph,
            contentWidth,
            exporter,
            minLeft: leftBorder ? inset - left : null,
            minRight: rightBorder ? inset - right : null,
          ),
          DocxTable nested => _prepareTable(
            nested,
            exporter,
            contentWidth,
            pageHeight,
          ),
          _ => child,
        },
    ],
  );
}

DocxParagraph _fitParagraph(
  DocxParagraph paragraph,
  double width,
  PdfExporter exporter, {
  required int? minLeft,
  required int? minRight,
}) {
  final left = paragraph.indentLeft ?? 0;
  final right = paragraph.indentRight ?? 0;
  final first = paragraph.indentFirstLine ?? 0;
  final safeLeft = math.max(left, minLeft ?? left);
  final safeRight = math.max(right, minRight ?? right);
  final safeFirst = minLeft == null
      ? first
      : math.max(first, minLeft - safeLeft);
  final fitted = safeLeft == left && safeRight == right && safeFirst == first
      ? paragraph
      : paragraph.copyWith(
          indentLeft: safeLeft,
          indentRight: safeRight,
          indentFirstLine: safeFirst,
        );
  if (fitted.align != DocxAlign.center ||
      fitted.children.firstOrNull is! DocxText) {
    return fitted;
  }

  // Leading spaces in a centered line should not force an otherwise fitting
  // registration label or heading onto a second line.
  final children = fitted.children.toList();
  while (children.firstOrNull is DocxText) {
    final text = children.first as DocxText;
    final content = text.content.replaceFirst(RegExp(r'^ +'), '');
    if (content == text.content) break;
    if (content.isNotEmpty) {
      children[0] = text.copyWith(content: content);
      break;
    }
    children.removeAt(0);
  }
  if (children.isEmpty || identical(children.first, fitted.children.first)) {
    return fitted;
  }
  final trimmed = fitted.copyWith(children: children);
  return exporter.measureParagraph(trimmed, width) <
          exporter.measureParagraph(fitted, width)
      ? trimmed
      : fitted;
}

List<DocxTableRow> _splitRow(
  DocxTableRow row,
  DocxTableStyle style,
  List<double> widths,
  double height,
  PdfExporter exporter,
) {
  final parts = [
    for (final (index, cell) in row.cells.indexed)
      _cellParts(cell, style, widths[index], height, exporter),
  ];
  final count = parts.fold(0, (n, cell) => math.max(n, cell.length));
  if (count < 2) return [row];
  const none = DocxBorderSide.none();
  return [
    for (var index = 0; index < count; index++)
      row.copyWith(
        height: index == 0 ? row.height : 0,
        cells: [
          for (final (column, cell) in row.cells.indexed)
            cell.copyWith(
              children: index < parts[column].length
                  ? [parts[column][index]]
                  : const [],
              borderTop: index > 0 ? none : null,
              borderBottom: index < count - 1 ? none : null,
              marginTop: index > 0 ? 0 : null,
              marginBottom: index < count - 1 ? 0 : null,
            ),
        ],
      ),
  ];
}

List<DocxBlock> _cellParts(
  DocxTableCell cell,
  DocxTableStyle style,
  double width,
  double height,
  PdfExporter exporter,
) {
  final padding = style.cellPadding;
  final usableWidth = math.max(
    1.0,
    width -
        ((cell.marginLeft ?? padding ?? 115) +
                (cell.marginRight ?? padding ?? 115)) /
            20,
  );
  final usableHeight =
      height -
      ((cell.marginTop ?? padding ?? 60) +
              (cell.marginBottom ?? padding ?? 60)) /
          20;
  final parts = <DocxBlock>[];
  for (final child in cell.children) {
    var remaining = child;
    while (remaining is DocxParagraph || remaining is DocxList) {
      final (fitted, rest, split) = switch (remaining) {
        DocxParagraph p
            when exporter.measureParagraph(p, usableWidth) > usableHeight =>
          _splitParagraph(p, usableWidth, usableHeight, exporter),
        DocxList list
            when exporter.measureList(list, usableWidth) > usableHeight =>
          _splitList(list, usableWidth, usableHeight, exporter),
        _ => (remaining, remaining, false),
      };
      if (!split) break;
      parts.add(fitted);
      remaining = rest;
    }
    parts.add(remaining);
  }
  return parts;
}

(DocxParagraph, DocxParagraph, bool) _splitParagraph(
  DocxParagraph paragraph,
  double width,
  double height,
  PdfExporter exporter,
) {
  final parts = exporter.splitParagraph(paragraph, width, height);
  return (
    parts.first,
    parts.last,
    parts.first.children.isNotEmpty && parts.last.children.isNotEmpty,
  );
}

(DocxList, DocxList, bool) _splitList(
  DocxList list,
  double width,
  double height,
  PdfExporter exporter,
) {
  final parts = exporter.splitList(list, width, height);
  return (
    parts.first,
    parts.last,
    parts.first.items.isNotEmpty && parts.last.items.isNotEmpty,
  );
}
