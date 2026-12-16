import 'dart:typed_data';

import 'package:docx_creator/docx_creator.dart';

import '../docx/ooxml_pdf_compatibility.dart';
import '../fonts/substitute_fonts.dart';
import '../pdf_converter.dart';
import 'font_substitution.dart';
import 'table_layout.dart';

final class DocxCreatorPdfConverter implements PdfConverter {
  const DocxCreatorPdfConverter({this.fonts = const SubstituteFonts.none()});

  static const pipelineId = 'docx_creator-1.4.0-v8';

  final SubstituteFonts fonts;

  @override
  String get id => pipelineId;

  @override
  Future<Uint8List> toPdf(Uint8List source) async {
    final document = await DocxReader.loadFromBytes(prepareDocxForPdf(source));
    for (final (index, element) in document.elements.indexed) {
      if (element is! DocxParagraph) continue;
      final marker = element.children.singleOrNull;
      if (marker is DocxRawInline &&
          marker.content.contains(pdfPageBreakMarker)) {
        document.elements[index] = const DocxParagraph(
          children: [],
          pageBreakBefore: true,
          spacingBefore: 0,
          spacingAfter: 0,
          lineSpacing: 1,
          lineRule: 'exact',
        );
      }
    }
    final pdf = _render(document);
    return _fitCoverCaption(document, pdf);
  }

  Uint8List _render(DocxBuiltDocument document) {
    final exporter = PdfExporter();
    // The library's one-call DOCX→PDF helper skips embedded fonts.
    for (final font in document.fonts) {
      exporter.registerFont(font.familyName, font.bytes);
    }
    final prepared = substituteFonts(document, fonts, exporter);
    prepareTablesForPdf(prepared, exporter);
    return exporter.exportToBytes(prepared);
  }

  Future<Uint8List> _fitCoverCaption(
    DocxBuiltDocument document,
    Uint8List pdf,
  ) async {
    final nodes = document.elements;
    final breakIndex = nodes.indexWhere(
      (node) => node is DocxParagraph && node.pageBreakBefore,
    );
    var captionIndex = breakIndex - 1;
    while (captionIndex >= 0 && _isSpacer(nodes[captionIndex])) {
      captionIndex--;
    }
    if (captionIndex < 2 ||
        !_isSpacer(nodes[captionIndex - 1]) ||
        !_isSpacer(nodes[captionIndex - 2])) {
      return pdf;
    }
    final caption = nodes[captionIndex];
    if (caption is! DocxParagraph ||
        caption.align != DocxAlign.center ||
        !caption.children.every((child) => child is DocxText)) {
      return pdf;
    }
    final label = _normalizedText(
      caption.children.cast<DocxText>().map((run) => run.content).join(),
    );
    if (label.isEmpty) return pdf;

    final original = await PdfReader.loadFromBytes(pdf);
    final overflow = original.extractTextForPage(1).trim();
    if (original.pageCount < 3 ||
        overflow.contains('\n') ||
        _normalizedText(overflow) != label) {
      return pdf;
    }

    // Reclaim one spacer before the caption and the empty lines before the
    // authored break. Keep the break and all visible content.
    nodes.removeRange(captionIndex + 1, breakIndex);
    nodes.removeAt(captionIndex - 1);
    final tightened = _render(document);
    final result = await PdfReader.loadFromBytes(tightened);
    final pageOne = _normalizedText(result.extractTextForPage(0));
    return result.pageCount == original.pageCount - 1 && pageOne.contains(label)
        ? tightened
        : pdf;
  }
}

bool _isSpacer(DocxNode node) =>
    node is DocxParagraph &&
    node.children.isEmpty &&
    !node.pageBreakBefore &&
    node.borderTop == null &&
    node.borderBottomSide == null &&
    node.borderLeft == null &&
    node.borderRight == null &&
    node.shadingFill == null &&
    node.themeFill == null;

// The PDF reader may insert spaces between runs within the same word.
String _normalizedText(String text) => text.replaceAll(RegExp(r'\s+'), '');
