import 'package:flutter/widgets.dart';
import 'package:office_viewer/office_viewer.dart';
import 'package:reader_documents/features/documents/data/models/document_file.dart';

import 'document_thumbnail_engine.dart';

final class PowerPointDocumentThumbnailEngine
    implements DocumentThumbnailEngine {
  const PowerPointDocumentThumbnailEngine();

  @override
  Widget build(
    BuildContext context,
    DocumentFile file, {
    bool preview = true,
  }) => _PowerPointDocumentThumbnail(file: file);
}

class _PowerPointDocumentThumbnail extends StatefulWidget {
  const _PowerPointDocumentThumbnail({required this.file});

  final DocumentFile file;

  @override
  State<_PowerPointDocumentThumbnail> createState() =>
      _PowerPointDocumentThumbnailState();
}

class _PowerPointDocumentThumbnailState
    extends State<_PowerPointDocumentThumbnail> {
  static const _width = 220.0;

  late final OfficeDocumentController _controller = OfficeDocumentController(
    viewOptions: const OfficeViewOptions(selectionEnabled: false),
  );
  late Future<void> _load = _controller.load(
    DocumentSource.file(widget.file.path),
  );

  @override
  void didUpdateWidget(covariant _PowerPointDocumentThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.file.path != widget.file.path) {
      _load = _controller.load(DocumentSource.file(widget.file.path));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: _load,
    builder: (context, snapshot) {
      if (snapshot.hasError ||
          snapshot.connectionState != ConnectionState.done) {
        return const SizedBox.shrink();
      }
      if (_controller.parts.isEmpty) return const SizedBox.shrink();
      return Center(
        child: OfficeThumbnail(controller: _controller, part: 0, width: _width),
      );
    },
  );
}
