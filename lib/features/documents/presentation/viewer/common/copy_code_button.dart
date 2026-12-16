import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:reader_documents/core/ui_kit/ui_kit.dart';
import 'package:reader_documents/l10n/app_localizations.dart';

class CopyCodeButton extends StatefulWidget {
  const CopyCodeButton({
    required this.source,
    this.inlineFeedback = false,
    super.key,
  });

  final String source;
  final bool inlineFeedback;

  @override
  State<CopyCodeButton> createState() => _CopyCodeButtonState();
}

class _CopyCodeButtonState extends State<CopyCodeButton> {
  Timer? _reset;
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.source));
    if (!mounted) return;
    if (widget.inlineFeedback) {
      _reset?.cancel();
      setState(() => _copied = true);
      _reset = Timer(const Duration(milliseconds: 1500), () {
        setState(() => _copied = false);
      });
      return;
    }
    AppToast.show(
      context: context,
      icon: AppIcons.copy,
      title: Text(AppLocalizations.of(context)!.copiedToClipboard),
    );
  }

  @override
  void dispose() {
    _reset?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AppButton(
      onPressed: _copy,
      variant: AppButtonVariant.ghost,
      size: AppButtonSize.sm,
      mainAxisSize: MainAxisSize.min,
      prefix: AppPop(
        active: _copied,
        child: Icon(_copied ? AppIcons.check : AppIcons.copy),
      ),
      child: Text(_copied ? l10n.codeCopyConfirmed : l10n.contextMenuCopy),
    );
  }
}
