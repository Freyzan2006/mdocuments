import 'package:shared_preferences/shared_preferences.dart';

import 'package:reader_documents/core/storage/json_document_store.dart';

class RecentlyOpenedRepository extends JsonDocumentStore<DateTime> {
  const RecentlyOpenedRepository();

  @override
  String get keyPrefix => 'document_recently_opened.';

  @override
  Object? encode(DateTime value) => value.toIso8601String();

  @override
  DateTime decode(Object? json) => DateTime.parse(json as String);

  /// Forgets every recently opened document at once.
  Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    for (final key
        in prefs.getKeys().where((key) => key.startsWith(keyPrefix)).toList()) {
      await prefs.remove(key);
    }
  }
}
