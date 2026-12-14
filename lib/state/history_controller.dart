import 'package:flutter/foundation.dart';

import '../data/json_store.dart';
import '../models/models.dart';

/// Holds the list of opened deeplinks, newest first.
///
/// A link appears at most once: opening it again moves it to the top.
class HistoryController extends ChangeNotifier {
  HistoryController(this._store, {DateTime Function()? clock, this.maxEntries = 100})
      : _clock = clock ?? DateTime.now;

  static const storageKey = 'history';

  final JsonStore _store;
  final DateTime Function() _clock;
  final int maxEntries;

  List<HistoryEntry> _entries = const [];

  List<HistoryEntry> get entries => List.unmodifiable(_entries);

  bool get isEmpty => _entries.isEmpty;

  Future<void> load() async {
    final raw = await _store.read(storageKey);
    final loaded = <HistoryEntry>[];
    if (raw is List) {
      for (final item in raw) {
        if (item is Map<String, Object?> && item['link'] is String) {
          loaded.add(HistoryEntry.fromJson(item));
        }
      }
    }
    loaded.sort((a, b) => b.openedAt.compareTo(a.openedAt));
    _entries = _dedupe(loaded);
    notifyListeners();
  }

  /// Records [link] as just opened. Blank links are ignored.
  Future<void> record(String link) async {
    final trimmed = link.trim();
    if (trimmed.isEmpty) return;
    final next = [
      HistoryEntry(link: trimmed, openedAt: _clock()),
      ..._entries.where((e) => e.link != trimmed),
    ];
    _entries = next.length > maxEntries ? next.sublist(0, maxEntries) : next;
    notifyListeners();
    await _save();
  }

  Future<void> remove(String link) async {
    final before = _entries.length;
    _entries = _entries.where((e) => e.link != link).toList();
    if (_entries.length == before) return;
    notifyListeners();
    await _save();
  }

  Future<void> clear() async {
    if (_entries.isEmpty) return;
    _entries = const [];
    notifyListeners();
    await _save();
  }

  List<HistoryEntry> _dedupe(List<HistoryEntry> sorted) {
    final seen = <String>{};
    return [
      for (final e in sorted)
        if (seen.add(e.link)) e,
    ].take(maxEntries).toList();
  }

  Future<void> _save() =>
      _store.write(storageKey, [for (final e in _entries) e.toJson()]);
}
