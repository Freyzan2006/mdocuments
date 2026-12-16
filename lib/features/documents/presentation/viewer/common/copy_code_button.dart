import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:reader_documents/core/ui_kit/ui_kit.dart';
import 'package:reader_documents/l10n/app_localizations.dart';

class CopyCodeButton extends StatelessWidget {
  const CopyCodeButton({required this.source, super.key});

  final String source;

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: source));
    if (!context.mounted) return;
    AppToast.show(
      context: context,
      icon: AppIcons.copy,
      title: Text(AppLocalizations.of(context)!.copiedToClipboard),
    );
  }

  @override
  Widget build(BuildContext context) => AppButton(
    onPressed: () => _copy(context),
    variant: AppButtonVariant.ghost,
    size: AppButtonSize.sm,
    mainAxisSize: MainAxisSize.min,
    prefix: const Icon(AppIcons.copy),
    child: Text(AppLocalizations.of(context)!.contextMenuCopy),
  );
}
