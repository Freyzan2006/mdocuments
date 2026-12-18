import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:reader_documents/core/config/app_brand.dart';
import 'package:reader_documents/core/ui_kit/ui_kit.dart';
import 'package:reader_documents/features/documents/application/documents_providers.dart';
import 'package:reader_documents/features/documents/data/models/document_file.dart';
import 'package:reader_documents/l10n/app_localizations.dart';

class SideMenuBrand extends ConsumerWidget {
  const SideMenuBrand({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final stats = ref.watch(documentStatsProvider).value;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      child: Row(
        spacing: AppSpacing.md,
        children: [
          const AppBrandMark(),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                AppText(
                  AppBrand.name,
                  variant: AppTextVariant.item,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (stats != null)
                  AppText(
                    '${l10n.menuDocumentsCount(stats.count)} · '
                    '${DocumentFile.formatBytes(stats.totalBytes)}',
                    variant: AppTextVariant.meta,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
