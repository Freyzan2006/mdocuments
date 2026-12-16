import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:reader_documents/core/ui_kit/ui_kit.dart';
import 'package:reader_documents/l10n/app_localizations.dart';

import '../../application/document_conversion.dart';
import '../../data/conversion/document_conversion_failure.dart';
import '../../data/models/document_file.dart';
import 'document_commands.dart';

abstract final class DocumentConversionAction {
  static Future<void> show(BuildContext context, DocumentFile file) async {
    final host = Navigator.of(context).context;
    final providers = ProviderScope.containerOf(context, listen: false);
    final conversion = await AppSheet.showContent<DocumentConversion>(
      context: context,
      builder: (context, scrollController) =>
          _ConversionSheet(file: file, scrollController: scrollController),
    );
    if (conversion == null || !host.mounted) return;

    if (providers.read(documentConversionProvider).contains((
      file.path,
      conversion,
    ))) {
      return;
    }

    final l10n = AppLocalizations.of(host)!;
    final progress = AppToast.show(
      context: host,
      title: Text(l10n.documentConversionProgress),
      description: Text(conversion.outputName(file)),
    );
    try {
      final result = await providers
          .read(documentConversionProvider.notifier)
          .convert(file, conversion);
      if (!host.mounted || result == null) return;
      final l10n = AppLocalizations.of(host)!;
      AppToast.show(
        context: host,
        title: Text(l10n.documentConversionDone),
        description: Text(result.name),
        action: AppToastAction(
          label: l10n.documentConversionOpen,
          onPressed: () {
            if (host.mounted) DocumentCommands.open(host, result);
          },
        ),
      );
    } catch (error) {
      if (!host.mounted) return;
      final l10n = AppLocalizations.of(host)!;
      AppToast.show(
        context: host,
        title: Text(switch (error) {
          DocumentConversionFailure.noEditableText =>
            l10n.documentConversionNeedsOcr,
          DocumentConversionFailure.protectedPdf =>
            l10n.documentConversionProtectedPdf,
          _ => l10n.documentConversionError,
        }),
        variant: AppToastVariant.destructive,
      );
    } finally {
      if (host.mounted) progress.dismiss();
    }
  }
}

class _ConversionSheet extends ConsumerWidget {
  const _ConversionSheet({required this.file, required this.scrollController});

  final DocumentFile file;
  final ScrollController scrollController;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final running = ref.watch(documentConversionProvider);

    return ListView(
      controller: scrollController,
      shrinkWrap: true,
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        AppText(l10n.documentConvertAction, variant: AppTextVariant.title),
        const AppGap.sm(),
        AppText(file.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        if (file.type == DocumentType.pdf) ...[
          const AppGap.sm(),
          AppText(
            l10n.documentConversionPdfHint,
            variant: AppTextVariant.caption,
          ),
        ],
        for (final conversion in DocumentConversion.forType(file.type)) ...[
          const AppGap.sm(),
          Row(
            spacing: AppSpacing.sm,
            children: [
              const Icon(AppIcons.arrowRight, size: 18),
              Expanded(
                child: AppText(
                  conversion.outputName(file),
                  variant: AppTextVariant.item,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const AppGap.lg(),
          AppButton(
            onPressed: running.contains((file.path, conversion))
                ? null
                : () => Navigator.of(context).pop(conversion),
            child: Text(
              running.contains((file.path, conversion))
                  ? l10n.documentConversionProgress
                  : l10n.documentConversionCreate(conversion.target.label),
            ),
          ),
        ],
      ],
    );
  }
}
