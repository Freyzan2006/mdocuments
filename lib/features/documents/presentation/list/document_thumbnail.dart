import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:reader_documents/core/ui_kit/ui_kit.dart';
import 'package:reader_documents/features/documents/data/models/document_file.dart';
import 'package:reader_documents/features/settings/application/settings_providers.dart';
import 'package:reader_documents/features/settings/data/app_settings.dart';

import '../format/document_format_registry.dart';
import 'thumbnail/document_thumbnail_engine.dart';

final documentThumbnailEngineProvider =
    Provider.family<DocumentThumbnailEngine, DocumentType>(
      (ref, type) => DocumentFormatRegistry.forType(type).preview,
    );

@immutable
final class DocumentPageHeroTag {
  DocumentPageHeroTag.of(DocumentFile file) : path = file.path;

  final String path;

  @override
  bool operator ==(Object other) =>
      other is DocumentPageHeroTag && other.path == path;

  @override
  int get hashCode => Object.hash(DocumentPageHeroTag, path);
}

class DocumentThumbnail extends ConsumerWidget {
  const DocumentThumbnail._({
    required this.file,
    required this.preview,
    super.key,
  });

  static Widget of(DocumentFile file, {bool preview = true}) {
    if (!file.type.isSupported) return const SizedBox.shrink();
    return DocumentThumbnail._(
      key: ValueKey((file.path, file.modifiedAt, file.sizeBytes, preview)),
      file: file,
      preview: preview,
    );
  }

  final DocumentFile file;
  final bool preview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final previews = ref.watch(
      settingsProvider.select(
        (settings) =>
            settings.value?.documentPreviews ??
            AppSettings.defaults.documentPreviews,
      ),
    );
    if (!previews.enabled(context.tokens.graphics)) {
      return const SizedBox.shrink();
    }
    final engine = ref.watch(documentThumbnailEngineProvider(file.type));
    return engine.build(context, file, preview: preview);
  }
}
