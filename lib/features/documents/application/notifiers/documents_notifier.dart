import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:reader_documents/features/documents/data/models/document_file.dart';

import '../providers/documents_providers.dart';
import 'document_titles_notifier.dart';
import 'favorites_notifier.dart';
import 'recently_opened_notifier.dart';
import 'tags_notifier.dart';

class DocumentsNotifier extends AsyncNotifier<List<DocumentFile>> {
  int _refreshRevision = 0;

  @override
  Future<List<DocumentFile>> build() =>
      ref.read(documentsRepositoryProvider).list();

  Future<void> refresh() async {
    final revision = ++_refreshRevision;
    final result = await AsyncValue.guard(
      () => ref.read(documentsRepositoryProvider).list(),
    );
    if (ref.mounted && revision == _refreshRevision) state = result;
  }

  /// See [DocumentsRepository.import].
  Future<DocumentFile> import(
    String sourcePath, {
    bool consumeSource = false,
  }) async {
    final file = await ref
        .read(documentsRepositoryProvider)
        .import(sourcePath, consumeSource: consumeSource);
    await refresh();
    return file;
  }

  Future<void> delete(String path) => deleteMany([path]);

  /// Deletes the files and everything kept about them, so a later document
  /// of the same name starts clean.
  Future<void> deleteMany(Iterable<String> paths) async {
    final repo = ref.read(documentsRepositoryProvider);
    final stores = ref.read(documentDataStoresProvider);
    for (final path in paths) {
      await repo.delete(path);
      for (final store in stores) {
        await store.clear(path);
      }
      ref
        ..invalidate(lastReadingProgressPageProvider(path))
        ..invalidate(lastReadingOffsetProvider(path))
        ..invalidate(pageCountProvider(path));
    }
    ref
      ..invalidate(favoritesProvider)
      ..invalidate(tagsProvider)
      ..invalidate(recentlyOpenedProvider)
      ..invalidate(documentTitlesProvider);
    await refresh();
  }
}

final documentsProvider =
    AsyncNotifierProvider<DocumentsNotifier, List<DocumentFile>>(
      DocumentsNotifier.new,
    );
