import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:reader_documents/core/ui_kit/ui_kit.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';

import '../../application/documents_providers.dart';
import '../../data/models/document_file.dart';
import '../viewer/document_viewer_factory.dart';
import '../viewer/document_viewer_screen.dart';

abstract final class SharedDocumentIntake {
  static bool _handling = false;

  static Future<bool> checkInitial(
    BuildContext context,
    WidgetRef ref, {
    required VoidCallback onBeforeNavigate,
    ValueChanged<String>? onOpening,
  }) async {
    final media = await ReceiveSharingIntent.instance.getInitialMedia();
    unawaited(ReceiveSharingIntent.instance.reset());
    if (!context.mounted) return false;
    return _handleAll(
      context,
      ref,
      media,
      onBeforeNavigate: onBeforeNavigate,
      onOpening: onOpening,
    );
  }

  static StreamSubscription<List<SharedMediaFile>> listen(
    BuildContext context,
    WidgetRef ref,
  ) => ReceiveSharingIntent.instance.getMediaStream().listen((media) {
    if (!context.mounted) return;
    unawaited(_handleAll(context, ref, media, onBeforeNavigate: () {}));
  });

  static Future<bool> _handleAll(
    BuildContext context,
    WidgetRef ref,
    List<SharedMediaFile> media, {
    required VoidCallback onBeforeNavigate,
    ValueChanged<String>? onOpening,
  }) async {
    for (final item in media) {
      final extension = p.extension(item.path).replaceFirst('.', '');
      if (!DocumentViewerFactory.supports(
        documentTypeFromExtension(extension),
      )) {
        continue;
      }
      if (_handling) continue;
      if (!context.mounted) return false;

      _handling = true;
      onOpening?.call(p.basename(item.path));
      try {
        final file = await ref
            .read(documentsProvider.notifier)
            .import(item.path, consumeSource: true);
        if (!context.mounted) return false;

        onBeforeNavigate();
        await WidgetsBinding.instance.endOfFrame;
        if (!context.mounted) return false;

        await Navigator.of(context).push(
          AppPageRoute(builder: (context) => DocumentViewerScreen(file: file)),
        );
        return true;
      } finally {
        _handling = false;
      }
    }
    return false;
  }
}
