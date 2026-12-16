import 'dart:isolate';
import 'dart:typed_data';

import 'package:docx_creator/docx_creator.dart';

import '../document_conversion_failure.dart';

abstract final class PdfDocxConverter {
  static Future<Uint8List> toDocx(String path) =>
      Isolate.run(() => _convert(path), debugName: 'docx-conversion');

  static Future<Uint8List> _convert(String path) async {
    final pdf = await PdfReader.load(path);
    if (pdf.isEncrypted) throw DocumentConversionFailure.protectedPdf;
    if (pdf.pageCount == 0 ||
        pdf.warnings.any((warning) => warning.startsWith('Parse error:'))) {
      throw const FormatException('Could not read PDF pages');
    }
    if (pdf.text.trim().isEmpty) {
      throw DocumentConversionFailure.noEditableText;
    }
    return DocxExporter().exportToBytes(pdf.toDocx());
  }
}
