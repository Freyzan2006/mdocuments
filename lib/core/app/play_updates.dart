import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:reader_documents/core/ui_kit/ui_kit.dart';
import 'package:reader_documents/l10n/app_localizations.dart';

/// Connects the Android Play update flow to the app's install notification.
class PlayUpdates extends StatefulWidget {
  const PlayUpdates({super.key});

  @override
  State<PlayUpdates> createState() => _PlayUpdatesState();
}

class _PlayUpdatesState extends State<PlayUpdates> {
  static const _channel = MethodChannel(
    'uz.freyzan.mdocumentsmanager/play_updates',
  );

  late final AppLifecycleListener _lifecycle;
  bool _checking = false;
  bool _installing = false;
  bool _readyNoticeShown = false;

  bool get _isForeground =>
      mounted &&
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  @override
  void initState() {
    super.initState();
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'downloaded') _showReady();
    });
    _lifecycle = AppLifecycleListener(
      onResume: () {
        _readyNoticeShown = false;
        unawaited(_check());
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_check()));
  }

  Future<void> _check() async {
    if (!_isForeground || _checking) return;
    _checking = true;
    try {
      if (await _callPlay('check')) _showReady();
    } finally {
      _checking = false;
    }
  }

  void _showReady() {
    if (!_isForeground || _readyNoticeShown || _installing) return;
    _readyNoticeShown = true;
    final l10n = AppLocalizations.of(context)!;
    AppToast.show(
      context: context,
      title: Text(l10n.playUpdateReady),
      visibleFor: const Duration(seconds: 20),
      action: AppToastAction(
        label: l10n.playUpdateInstall,
        onPressed: () => unawaited(_install()),
      ),
    );
  }

  Future<void> _install() async {
    if (!_isForeground || _installing) return;
    _installing = true;
    try {
      if (await _callPlay('install') || !mounted) return;
      final l10n = AppLocalizations.of(context)!;
      AppToast.show(
        context: context,
        title: Text(l10n.playUpdateInstallFailed),
        variant: AppToastVariant.destructive,
        action: AppToastAction(
          label: l10n.retry,
          onPressed: () => unawaited(_install()),
        ),
      );
    } finally {
      _installing = false;
    }
  }

  Future<bool> _callPlay(String method) async {
    try {
      return await _channel.invokeMethod<bool>(method) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _channel.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
