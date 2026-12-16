import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

/// Normalizes Word elements that the PDF converter cannot render directly.
Uint8List prepareDocxForPdf(Uint8List docx) {
  final archive = ZipDecoder().decodeBytes(docx);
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

String? _prepareStory(String source, {String? noteTag}) {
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

/// Elements the parser would otherwise turn into unrendered raw XML.
XmlElement _normalize(XmlElement element) => switch (element.name.local) {
  'cr' => XmlElement(XmlName.qualified('w:br')),
  'noBreakHyphen' => XmlElement(XmlName.qualified('w:t'), [], [XmlText('‑')]),
  _ => element,
};
