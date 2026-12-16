import 'package:flutter/widgets.dart';
import 'package:reader_documents/core/ui_kit/ui_kit.dart';
import 'package:reader_documents/l10n/app_localizations.dart';

import '../../data/models/document_file.dart';

class DocumentFormatsButton extends StatelessWidget {
  const DocumentFormatsButton({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final title = l10n.supportedDocumentFormats;
    return AppTooltip(
      message: title,
      child: AppIconButton(
        icon: AppIcons.files,
        semanticsLabel: title,
        onPressed: () => AppSheet.showContent<void>(
          context: context,
          dismissLabel: l10n.cancel,
          builder: (context, scrollController) => SingleChildScrollView(
            controller: scrollController,
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.md,
              children: [
                Semantics(
                  header: true,
                  child: AppText(title, variant: AppTextVariant.title),
                ),
                AppList(
                  items: [
                    for (final type in DocumentType.supported)
                      AppListItem(
                        title: type.label,
                        subtitle: type.extensions
                            .map((ext) => '.$ext')
                            .join(', '),
                        leading: AppIcons.fileText,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
