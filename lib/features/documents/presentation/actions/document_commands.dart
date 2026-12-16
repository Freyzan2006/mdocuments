import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:reader_documents/core/navigation/app_nav_tab.dart';
import 'package:reader_documents/core/navigation/navigation_providers.dart';
import 'package:reader_documents/core/ui_kit/ui_kit.dart';
import 'package:reader_documents/l10n/app_localizations.dart';

import '../../application/documents_providers.dart';
import '../../data/doc/doc_text.dart';
import '../../data/models/document_file.dart';
import '../../data/utf8_document_text.dart';
import '../favorites/favorites_screen.dart';
import '../viewer/document_viewer_screen.dart';

abstract final class DocumentCommands {
  static Future<void> openFavorites(BuildContext context) =>
      Navigator.of(context)
          .push(AppPageRoute<void>(builder: (_) => const FavoritesScreen()));

  /// Shared favorite toggle — used by document cards and the viewer toolbar,
  /// so both confirm the change with the same toast.
  static Future<void> toggleFavorite(
    BuildContext context,
    WidgetRef ref,
    DocumentFile file,
  ) async {
    final favorites = ref.read(favoritesProvider.notifier);
    final favorite = await favorites.toggle(file.path);
    if (!context.mounted) return;

    final l10n = AppLocalizations.of(context)!;
    AppToast.show(
      context: context,
      icon: AppIcons.star,
      title: Text(favorite ? l10n.addedToFavorites : l10n.removedFromFavorites),
      action: AppToastAction(
        label: l10n.undo,
        onPressed: () => favorites.toggle(file.path),
      ),
    );
  }

  static Future<void> importDocument(BuildContext context, WidgetRef ref) =>
      _pickAndImport(context, ref);

  /// Imports a picked document and immediately opens it, unlike the regular
  /// import used by the FAB and side menu, which only adds it to Documents.
  static Future<void> importAndOpen(BuildContext context, WidgetRef ref) async {
    final file = await _pickAndImport(context, ref);
    if (file == null || !context.mounted) return;
    await open(context, file);
  }

  static Future<DocumentFile?> _pickAndImport(
    BuildContext context,
    WidgetRef ref,
  ) async {
    // Android filters by MIME type. A provider can report Markdown as generic
    // text or binary data, so validate the file extension after selection.
    final isAndroid = defaultTargetPlatform == TargetPlatform.android;
    final file = await FilePicker.pickFile(
      type: isAndroid ? FileType.any : FileType.custom,
      allowedExtensions: isAndroid ? null : DocumentType.supportedExtensions,
    );
    final path = file?.path;
    if (path == null || !context.mounted) return null;
    return importSelectedFile(context, ref, path);
  }

  static Future<DocumentFile?> importSelectedFile(
    BuildContext context,
    WidgetRef ref,
    String path,
  ) async {
    if (!DocumentType.fromPath(path).isSupported) {
      AppToast.show(
        context: context,
        title: Text(AppLocalizations.of(context)!.unsupportedDocumentFormat),
      );
      return null;
    }
    try {
      return await ref
          .read(documentsProvider.notifier)
          .import(path, consumeSource: true);
    } on Exception catch (error) {
      final errorMessage = switch (error) {
        InvalidUtf8DocumentText() => (
          AppLocalizations l10n,
        ) => l10n.invalidUtf8DocumentText,
        UnreadableDocDocument() => (
          AppLocalizations l10n,
        ) => l10n.unreadableDocDocument,
        _ => null,
      };
      if (errorMessage == null) rethrow;
      if (context.mounted) {
        AppToast.show(
          context: context,
          title: Text(errorMessage(AppLocalizations.of(context)!)),
          variant: AppToastVariant.destructive,
        );
      }
      return null;
    }
  }

  /// Sets the library filter to just [tag] and switches to the Documents
  /// tab — Home's "browse by tag" chips land here instead of duplicating
  /// filter/navigation logic in a widget.
  static void browseByTag(WidgetRef ref, String tag) {
    ref.read(documentFilterProvider.notifier).state = ref
        .read(documentFilterProvider)
        .withTag(tag);
    ref.read(currentNavDestinationProvider.notifier).state =
        AppNavDestination.documents;
  }

  static Future<void> open(BuildContext context, DocumentFile file) async {
    final providers = ProviderScope.containerOf(context, listen: false);
    await providers.read(recentlyOpenedProvider.notifier).markOpened(file.path);
    if (!context.mounted) return;

    if (!file.type.isSupported) {
      AppToast.show(
        context: context,
        title: Text(AppLocalizations.of(context)!.viewerComingSoon),
        description: Text(file.name),
      );
      return;
    }

    Navigator.of(context).push(
      AppPageRoute(builder: (context) => DocumentViewerScreen(file: file)),
    );
  }

  static Future<bool> confirmDelete(
    BuildContext context,
    DocumentFile file,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final bodyParts = l10n.deleteDocumentBody(file.name).split(file.name);
    final confirmed = await AppDialog.show<bool>(
      context: context,
      title: Text(l10n.deleteDocumentTitle),
      body: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: bodyParts[0],
              style: AppText.styleOf(context, AppTextVariant.body),
            ),
            TextSpan(
              text: file.name,
              style: AppText.styleOf(context, AppTextVariant.annotation),
            ),
            if (bodyParts.length > 1)
              TextSpan(
                text: bodyParts[1],
                style: AppText.styleOf(context, AppTextVariant.body),
              ),
          ],
        ),
      ),
      actions: [
        AppButton(
          variant: AppButtonVariant.outline,
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        AppButton(
          variant: AppButtonVariant.danger,
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.delete),
        ),
      ],
    );
    return confirmed ?? false;
  }

  static Future<void> toggleFavoriteMany(
    BuildContext context,
    WidgetRef ref,
    Iterable<String> paths,
  ) async {
    final list = paths.toList();
    if (list.isEmpty) return;

    final favorites = ref.read(favoritesProvider).value ?? const <String>{};
    final notifier = ref.read(favoritesProvider.notifier);
    final before = {...list.where(favorites.contains)};
    final favorite = before.length != list.length;
    await notifier.setMany(list, favorite);
    if (!context.mounted) return;

    final l10n = AppLocalizations.of(context)!;
    AppToast.show(
      context: context,
      icon: AppIcons.star,
      title: Text(
        favorite
            ? l10n.favoritesAddedCount(list.length)
            : l10n.favoritesRemovedCount(list.length),
      ),
      action: AppToastAction(
        label: l10n.undo,
        onPressed: () async {
          await notifier.setMany(before, true);
          await notifier.setMany(
            list.where((path) => !before.contains(path)),
            false,
          );
        },
      ),
    );
  }

  static Future<void> resetProgress(
    BuildContext context,
    WidgetRef ref,
    DocumentFile file,
  ) => resetProgressMany(context, ref, [file.path]);

  static Future<void> resetProgressMany(
    BuildContext context,
    WidgetRef ref,
    Iterable<String> paths,
  ) async {
    final list = paths.toSet().toList();
    if (list.isEmpty) return;

    final pages = ref.read(readingProgressRepositoryProvider);
    final offsets = ref.read(readingOffsetRepositoryProvider);
    for (final path in list) {
      await pages.clear(path);
      await offsets.clear(path);
      ref
        ..invalidate(lastReadingProgressPageProvider(path))
        ..invalidate(lastReadingOffsetProvider(path))
        ..invalidate(readingFractionProvider(path));
    }
    if (!context.mounted) return;

    final l10n = AppLocalizations.of(context)!;
    AppToast.show(
      context: context,
      icon: AppIcons.rotateCw,
      title: Text(
        list.length == 1
            ? l10n.readingProgressReset
            : l10n.readingProgressResetCount(list.length),
      ),
    );
  }

  static Future<bool> confirmDeleteMany(BuildContext context, int count) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await AppDialog.show<bool>(
      context: context,
      title: Text(l10n.deleteSelectedTitle(count)),
      body: Text(l10n.deleteSelectedBody),
      actions: [
        AppButton(
          variant: AppButtonVariant.outline,
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        AppButton(
          variant: AppButtonVariant.danger,
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.delete),
        ),
      ],
    );
    return confirmed ?? false;
  }

  static Future<void> deleteSelection(
    BuildContext context,
    WidgetRef ref,
    Iterable<DocumentFile> files, {
    required VoidCallback onDone,
  }) async {
    final list = files.toList();
    if (list.isEmpty) return;
    if (!await confirmDeleteMany(context, list.length)) return;

    await ref
        .read(documentsProvider.notifier)
        .deleteMany(list.map((file) => file.path));
    onDone();
  }
}
