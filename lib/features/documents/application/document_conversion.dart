import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../data/conversion/docx_creator/pdf_docx_converter.dart';
import '../data/repositories/documents_repository.dart';

import '../data/models/document_file.dart';
import 'documents_providers.dart';

enum DocumentConversion {
  docxToPdf(DocumentType.docx, DocumentType.pdf),
  pdfToDocx(DocumentType.pdf, DocumentType.docx);

  const DocumentConversion(this.source, this.target);

  final DocumentType source;
  final DocumentType target;

  static Iterable<DocumentConversion> forType(DocumentType type) =>
      values.where((conversion) => conversion.source == type);

  String outputName(DocumentFile file) =>
      '${p.basenameWithoutExtension(file.name)}.${target.extensions.first}';
}

final documentConversionProvider =
    NotifierProvider<DocumentConversions, Set<(String, DocumentConversion)>>(
      DocumentConversions.new,
    );

class DocumentConversions extends Notifier<Set<(String, DocumentConversion)>> {
  @override
  Set<(String, DocumentConversion)> build() => const {};

  Future<DocumentFile?> convert(
    DocumentFile file,
    DocumentConversion conversion,
  ) async {
    if (file.type != conversion.source) {
      throw ArgumentError.value(file.type, 'file.type');
    }
    final job = (file.path, conversion);
    if (state.contains(job)) return null;
    state = {...state, job};
    try {
      final repository = ref.read(documentsRepositoryProvider);
      final name = conversion.outputName(file);
      final result = await switch (conversion) {
        DocumentConversion.docxToPdf => repository.import(
          await ref.read(docxPdfProjectionProvider).pdfPathFor(file),
          fileName: name,
        ),
        DocumentConversion.pdfToDocx => _exportDocx(file, name, repository),
      };
      if (ref.mounted) await ref.read(documentsProvider.notifier).refresh();
      return result;
    } finally {
      if (ref.mounted) state = state.difference({job});
    }
  }

  Future<DocumentFile> _exportDocx(
    DocumentFile file,
    String name,
    DocumentsRepository repository,
  ) async {
    final bytes = await PdfDocxConverter.toDocx(file.path);
    final cache = await (await getTemporaryDirectory()).create(recursive: true);
    final temp = await cache.createTemp('docx-export-');
    try {
      final generated = await File(p.join(temp.path, name)).writeAsBytes(bytes);
      return await repository.import(generated.path);
    } finally {
      await temp.delete(recursive: true);
    }
  }
}
