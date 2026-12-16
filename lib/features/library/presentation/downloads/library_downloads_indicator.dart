import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:reader_documents/core/ui_kit/ui_kit.dart';
import 'package:reader_documents/features/documents/presentation/actions/document_commands.dart';
import 'package:reader_documents/l10n/app_localizations.dart';

import '../../application/library_downloads_notifier.dart';
import '../library_errors.dart';
import 'library_downloads_sheet.dart';

/// Header button shown on every tab while there are downloads: a progress
/// ring with the running count, opening [LibraryDownloadsSheet].
class LibraryDownloadsButton extends ConsumerWidget {
  const LibraryDownloadsButton({super.key});

  static const _size = 40.0;
  static const _ringSize = 30.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasAny = ref.watch(
      libraryDownloadsProvider.select((downloads) => downloads.isNotEmpty),
    );
    if (!hasAny) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context)!;
    final active = ref.watch(activeLibraryDownloadsProvider);
    final progress = ref.watch(libraryDownloadsProgressProvider);
    final palette = context.tokens.palette;

    if (active == 0) {
      return AppIconButton(
        icon: AppIcons.download,
        semanticsLabel: l10n.libraryDownloadsTitle,
        onPressed: () => LibraryDownloadsSheet.show(context),
      );
    }

    return AppTappable(
      onPressed: () => LibraryDownloadsSheet.show(context),
      semanticsLabel: l10n.libraryDownloadsActive(active),
      excludeChildSemantics: true,
      child: SizedBox.square(
        dimension: _size,
        child: Center(
          child: AppProgressRing(
            value: progress,
            size: _ringSize,
            child: active > 1
                ? AppText(
                    '$active',
                    variant: AppTextVariant.label,
                    color: palette.ink,
                  )
                : Icon(AppIcons.download, size: 14, color: palette.ink),
          ),
        ),
      ),
    );
  }
}

/// Announces download milestones with toasts wherever the user is: started,
/// added to Documents (with Open) and failed (with Retry). Wrap the app
/// shell with it once.
class LibraryDownloadsListener extends ConsumerWidget {
  const LibraryDownloadsListener({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(libraryDownloadsProvider, (previous, next) {
      final l10n = AppLocalizations.of(context)!;
      for (final MapEntry(:key, value: download) in next.entries) {
        final before = previous?[key];
        if (download.isActive && (before == null || !before.isActive)) {
          AppToast.show(
            context: context,
            icon: AppIcons.download,
            title: Text(l10n.libraryDownloadStarted),
            description: Text(l10n.libraryDownloadStartedBody),
            action: AppToastAction(
              label: l10n.libraryDownloadsShow,
              onPressed: () => LibraryDownloadsSheet.show(context),
            ),
          );
        } else if (before != null && before.isActive) {
          final document = download.document;
          if (download.status == LibraryDownloadStatus.done &&
              document != null) {
            AppToast.show(
              context: context,
              icon: AppIcons.check,
              title: Text(l10n.libraryDownloaded),
              description: Text(document.name),
              action: AppToastAction(
                label: l10n.libraryOpen,
                onPressed: () => DocumentCommands.open(context, document),
              ),
            );
          } else if (download.status == LibraryDownloadStatus.failed) {
            AppToast.show(
              context: context,
              variant: AppToastVariant.destructive,
              title: Text(l10n.libraryDownloadFailed),
              description: Text(
                '${download.book.title} — '
                '${libraryErrorMessage(l10n, download.error ?? '')}',
              ),
              action: AppToastAction(
                label: l10n.retry,
                onPressed: () =>
                    ref.read(libraryDownloadsProvider.notifier).retry(key),
              ),
            );
          }
        }
      }
    });
    return child;
  }
}
