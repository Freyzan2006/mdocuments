import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:reader_documents/core/ui_kit/ui_kit.dart';
import 'package:reader_documents/features/documents/presentation/actions/document_commands.dart';
import 'package:reader_documents/l10n/app_localizations.dart';

import '../../application/library_downloads_notifier.dart';
import '../../data/models/library_book.dart';

/// Download / progress + cancel / open / retry for one file, driven by
/// [libraryDownloadsProvider]. Starting never blocks: the download runs in
/// the background and the shell reports it.
class LibraryDownloadControl extends ConsumerWidget {
  const LibraryDownloadControl({
    required this.book,
    required this.file,
    super.key,
  });

  static const _progressWidth = 64.0;

  final LibraryBook book;
  final LibraryFile file;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final download = ref.watch(
      libraryDownloadsProvider.select((downloads) => downloads[file.key]),
    );
    final notifier = ref.read(libraryDownloadsProvider.notifier);
    final document = download?.document;

    return switch (download?.status) {
      LibraryDownloadStatus.downloading => Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.sm,
        children: [
          SizedBox(
            width: _progressWidth,
            child: AppProgress(value: download?.progress),
          ),
          AppIconButton(
            icon: AppIcons.x,
            semanticsLabel: l10n.libraryCancelDownload,
            onPressed: () => notifier.cancel(file.key),
          ),
        ],
      ),
      LibraryDownloadStatus.done when document != null => AppButton(
        size: AppButtonSize.sm,
        variant: AppButtonVariant.ghost,
        mainAxisSize: MainAxisSize.min,
        onPressed: () => DocumentCommands.open(context, document),
        child: Text(l10n.libraryOpen),
      ),
      LibraryDownloadStatus.failed => AppIconButton(
        icon: AppIcons.rotateCw,
        semanticsLabel: l10n.retry,
        onPressed: () => unawaited(notifier.retry(file.key)),
      ),
      _ => AppIconButton(
        icon: AppIcons.download,
        semanticsLabel: l10n.libraryDownload,
        onPressed: () => unawaited(notifier.start(book, file)),
      ),
    };
  }
}
