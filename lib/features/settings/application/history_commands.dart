import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:reader_documents/core/ui_kit/ui_kit.dart';
import 'package:reader_documents/features/documents/application/documents_providers.dart';
import 'package:reader_documents/l10n/app_localizations.dart';

abstract final class HistoryCommands {
  static Future<void> clearDocumentHistory(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final count = ref.read(recentlyOpenedProvider).value?.length ?? 0;
    if (count == 0) {
      if (!context.mounted) return;
      AppToast.show(
        context: context,
        title: Text(
          AppLocalizations.of(context)!.documentHistoryAlreadyEmptyToast,
        ),
      );
      return;
    }
    await ref.read(recentlyOpenedProvider.notifier).clearAll();
    ref.invalidate(recentlyOpenedProvider);
    if (!context.mounted) return;
    AppToast.show(
      context: context,
      title: Text(AppLocalizations.of(context)!.documentHistoryClearedToast),
    );
  }
}
