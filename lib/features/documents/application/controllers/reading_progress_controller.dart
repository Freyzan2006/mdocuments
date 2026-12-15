import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:reader_documents/core/storage/primitive_document_store.dart';

/// Restores and saves either a page number or a scroll fraction.
class ReadingProgressController<T extends num> extends ChangeNotifier {
  ReadingProgressController({
    required this.repository,
    required T defaultPosition,
    required this.documentPath,
    this.onSaved,
  }) : _defaultPosition = defaultPosition,
       _initialPosition = defaultPosition;

  static const _saveDebounce = Duration(milliseconds: 400);

  final PrimitiveDocumentStore<T> repository;
  final T _defaultPosition;
  final String documentPath;

  /// Called after every completed write, including the one from [dispose].
  ///
  /// The home screen caches the saved value, and nothing else knows when a
  /// document has been read, so this is the signal for that cache to be
  /// dropped. Wired at the call site: the controller itself has no business
  /// knowing a home screen exists.
  final VoidCallback? onSaved;

  Timer? _saveTimer;
  T? _pendingPosition;

  bool _isReady = false;
  bool _disposed = false;
  T _initialPosition;

  bool get isReady => _isReady;
  T get initialPosition => _initialPosition;

  Future<void> load() async {
    final saved = await repository.load(documentPath);
    if (_disposed) return;
    _initialPosition = saved ?? _defaultPosition;
    _isReady = true;
    notifyListeners();
  }

  void onPositionChanged(T? position) {
    if (position == null) return;
    _pendingPosition = position;
    _saveTimer?.cancel();
    _saveTimer = Timer(_saveDebounce, flush);
  }

  /// Writes out anything still buffered, then reports back.
  ///
  /// Awaitable because callers that invalidate a cache of the saved value have
  /// to wait for the write to land, or they will re-read the previous value and
  /// keep showing it.
  Future<void> flush() async {
    final position = _pendingPosition;
    _pendingPosition = null;
    // Reporting only after an awaited write also keeps [onSaved] out of
    // [dispose], where the widget tree is locked.
    if (position == null) return;
    await repository.save(documentPath, position);
    onSaved?.call();
  }

  @override
  void dispose() {
    _disposed = true;
    _saveTimer?.cancel();
    unawaited(flush());
    super.dispose();
  }
}
