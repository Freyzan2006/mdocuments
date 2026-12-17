import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

// The reader retains unrecognized run content as a DocxRawInline.
const pdfPageBreakMarker = '<w:mdocumentsPdfPageBreak/>';

/// Normalizes Word elements that the PDF converter cannot render directly.
Uint8List prepareDocxForPdf(Uint8List docx) {
  final archive = ZipDecoder().decodeBytes(docx);
  final stylesFile = archive.findFile('word/styles.xml');
  final styles = stylesFile == null
      ? const <XmlElement>[]
      : XmlDocument.parse(utf8.decode(stylesFile.content)).rootElement
            .findElements('w:style');
  final paragraphStyle = _defaultStyle(styles, 'paragraph');
  final tableStyle = _defaultStyle(styles, 'table');
  final defaultParagraphId = paragraphStyle?.getAttribute('w:styleId');
  final defaultTableMargins = tableStyle
      ?.getElement('w:tblPr')
      ?.getElement('w:tblCellMar');
  final defaultTableHasNoBorders =
      tableStyle?.getElement('w:basedOn') == null &&
      (tableStyle?.findAllElements('w:tblBorders').isEmpty ?? true) &&
      (tableStyle?.findAllElements('w:tcBorders').isEmpty ?? true);
  final output = Archive();
  var changed = false;
  for (final file in archive.files) {
    final xml = switch (file.name) {
      'word/numbering.xml' when file.isFile => _normalizeSymbolBullets(
        utf8.decode(file.content),
      ),
      final name when file.isFile && _storyPart.hasMatch(name) => _prepareStory(
        utf8.decode(file.content),
        noteTag: _noteTags[name],
        defaultParagraphId: defaultParagraphId,
        defaultTableMargins: defaultTableMargins,
        defaultTableHasNoBorders: defaultTableHasNoBorders,
        preservePageBreaks: name == 'word/document.xml',
      ),
      _ => null,
    };
    if (xml != null) {
      changed = true;
      output.addFile(ArchiveFile.bytes(file.name, utf8.encode(xml)));
    } else {
      output.addFile(file);
    }
  }
  if (!changed) return docx;
  return Uint8List.fromList(ZipEncoder().encode(output));
}

final _storyPart = RegExp(
  r'^word/(document|header\d*|footer\d*|footnotes|endnotes)\.xml$',
);

const _ignored = {'rPr', 'lastRenderedPageBreak'};
const _noteTags = {
  'word/footnotes.xml': 'w:footnote',
  'word/endnotes.xml': 'w:endnote',
};
const _noteSeparatorTypes = {
  'separator',
  'continuationSeparator',
  'continuationNotice',
};

XmlElement? _defaultStyle(Iterable<XmlElement> styles, String type) => styles
    .where(
      (style) =>
          style.getAttribute('w:type') == type &&
          const {'1', 'true', 'on'}.contains(style.getAttribute('w:default')),
    )
    .firstOrNull;

String? _normalizeSymbolBullets(String source) {
  final document = XmlDocument.parse(source);
  var changed = false;
  for (final level in document.findAllElements('w:lvl')) {
    if (level.getElement('w:numFmt')?.getAttribute('w:val') != 'bullet') {
      continue;
    }
    final marker = level.getElement('w:lvlText');
    if (marker?.getAttribute('w:val') != '\uf0b7') continue;
    final fonts = level.getElement('w:rPr')?.getElement('w:rFonts');
    final family =
        fonts?.getAttribute('w:ascii') ?? fonts?.getAttribute('w:hAnsi');
    if (family?.toLowerCase() != 'symbol') continue;

    // Word stores the Symbol font's bullet in the Unicode Private Use Area.
    // The PDF exporter draws list markers with its own font.
    marker!.setAttribute('w:val', '•');
    changed = true;
  }
  return changed ? document.toXmlString() : null;
}

String? _prepareStory(
  String source, {
  required String? defaultParagraphId,
  required XmlElement? defaultTableMargins,
  required bool defaultTableHasNoBorders,
  required bool preservePageBreaks,
  String? noteTag,
}) {
  final document = XmlDocument.parse(source);
  var changed = false;
  if (noteTag != null) {
    // The PDF exporter treats each note record as content, even separators.
    for (final note in document.rootElement.findElements(noteTag).toList()) {
      if (_noteSeparatorTypes.contains(note.getAttribute('w:type'))) {
        note.remove();
        changed = true;
      }
    }
  }

  if (preservePageBreaks) {
    final body = document.rootElement.getElement('w:body');
    for (final paragraph in body?.findElements('w:p') ?? const <XmlElement>[]) {
      final properties = paragraph.getElement('w:pPr');
      if (properties?.getElement('w:numPr') != null ||
          properties?.getElement('w:sectPr') != null) {
        continue;
      }
      final run = paragraph.childElements
          .where((node) => node != properties)
          .singleOrNull;
      if (run?.name.qualified != 'w:r') continue;
      final content = run!.childElements
          .where((node) => !_ignored.contains(node.name.local))
          .singleOrNull;
      if (content?.name.qualified != 'w:br' ||
          content?.getAttribute('w:type') != 'page') {
        continue;
      }
      content!.replace(XmlDocumentFragment.parse(pdfPageBreakMarker));
      changed = true;
    }
  }

  if (defaultParagraphId != null && defaultParagraphId != 'Normal') {
    // The reader otherwise falls back to the literal style ID "Normal".
    for (final paragraph in document.findAllElements('w:p').toList()) {
      final properties = _ensureProperties(paragraph, 'w:pPr');
      if (properties.getElement('w:pStyle') != null) continue;
      properties.children.insert(
        0,
        _withWordValue('w:pStyle', defaultParagraphId),
      );
      changed = true;
    }
  }

  if (defaultTableHasNoBorders || defaultTableMargins != null) {
    for (final table in document.findAllElements('w:tbl').toList()) {
      final properties = _ensureProperties(table, 'w:tblPr');
      if (properties.getElement('w:tblStyle') != null) continue;
      if (defaultTableMargins != null &&
          properties.getElement('w:tblCellMar') == null) {
        properties.children.add(defaultTableMargins.copy());
        changed = true;
      }
      if (!defaultTableHasNoBorders ||
          properties.getElement('w:tblBorders') != null) {
        continue;
      }

      // PDF drawing falls back to a visible grid unless the cell sides are
      // explicitly borderless. Keep borders set on individual cells.
      for (final row in table.findElements('w:tr')) {
        for (final cell in row.findElements('w:tc')) {
          final borders = _ensureProperties(
            _ensureProperties(cell, 'w:tcPr'),
            'w:tcBorders',
          );
          for (final side in ['top', 'left', 'bottom', 'right']) {
            if (borders.getElement('w:$side') != null) continue;
            if (side == 'left' && borders.getElement('w:start') != null) {
              continue;
            }
            if (side == 'right' && borders.getElement('w:end') != null) {
              continue;
            }
            borders.children.add(_withWordValue('w:$side', 'nil'));
            changed = true;
          }
        }
      }
    }
  }

  // docx_creator maps one run to one inline, dropping text that shares a run
  // with a break, a tab or another w:t.
  final runs = document.descendants
      .whereType<XmlElement>()
      .where((e) => e.name.local == 'r' && e.name.prefix == 'w')
      .toList();
  for (final run in runs) {
    final properties = run.getElement('w:rPr');
    final content = [
      for (final child in run.childElements)
        if (!_ignored.contains(child.name.local)) _normalize(child),
    ];
    if (content.length < 2) continue;

    final pieces = [
      for (final element in content)
        XmlElement(
          XmlName.qualified(run.name.qualified),
          run.attributes.map((a) => a.copy()),
          [?properties?.copy(), element.copy()],
        ),
    ];
    run.replace(XmlDocumentFragment(pieces));
    changed = true;
  }
  return changed ? document.toXmlString() : null;
}

XmlElement _ensureProperties(XmlElement element, String name) {
  final current = element.getElement(name);
  if (current != null) return current;
  final properties = XmlElement(XmlName.qualified(name));
  element.children.insert(0, properties);
  return properties;
}

XmlElement _withWordValue(String name, String value) => XmlElement(
  XmlName.qualified(name),
  [XmlAttribute(XmlName.qualified('w:val'), value)],
);

/// Elements the parser would otherwise turn into unrendered raw XML.
XmlElement _normalize(XmlElement element) => switch (element.name.local) {
  'cr' => XmlElement(XmlName.qualified('w:br')),
  'noBreakHyphen' => XmlElement(XmlName.qualified('w:t'), [], [XmlText('‑')]),
  _ => element,
};
