import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/user_model.dart';
import '../services/firestore_service.dart';

/// Debounced, race-safe "search people" helper owned by a home screen.
///
/// Fixes the old behaviour where every keystroke fired a Firestore query
/// (Seller screen) and slower, older responses could overwrite newer ones.
/// Exposes loading / error / empty information so the UI can show real
/// states instead of silently showing nothing.
class UserSearchController extends ChangeNotifier {
  UserSearchController({FirestoreService? service})
      : _service = service ?? FirestoreService();

  static const int minChars = 2;
  static const Duration debounce = Duration(milliseconds: 400);

  final FirestoreService _service;
  Timer? _timer;
  int _requestId = 0;
  String _lastSearched = '';
  bool _disposed = false;

  List<UserModel> users = [];
  bool isSearching = false;
  String? error;
  String query = '';

  /// True once the query is long enough to search.
  bool get isActive => query.trim().length >= minChars;

  /// True when a finished search found nobody.
  bool get hasNoResults =>
      isActive && !isSearching && error == null && users.isEmpty;

  void onQueryChanged(String raw, {required Set<String> excludeIds}) {
    query = raw.trim();
    _timer?.cancel();

    if (!isActive) {
      _requestId++; // discard any in-flight response
      _lastSearched = '';
      users = [];
      isSearching = false;
      error = null;
      _notify();
      return;
    }

    isSearching = true;
    error = null;
    _notify();

    _timer = Timer(debounce, () => _run(query, excludeIds));
  }

  Future<void> _run(String q, Set<String> excludeIds) async {
    // Same text as the last completed search → nothing to fetch.
    if (q == _lastSearched && error == null) {
      isSearching = false;
      _notify();
      return;
    }
    final id = ++_requestId;
    try {
      final found = await _service.searchUsers(q);
      if (_disposed || id != _requestId) return; // stale response
      _lastSearched = q;
      users = found.where((u) => !excludeIds.contains(u.id)).toList();
      error = null;
    } catch (e) {
      if (_disposed || id != _requestId) return;
      debugPrint('UserSearchController error: $e');
      users = [];
      error = "Couldn't search right now. Check your connection and try again.";
    }
    isSearching = false;
    _notify();
  }

  void clear() {
    _timer?.cancel();
    _requestId++;
    _lastSearched = '';
    query = '';
    users = [];
    isSearching = false;
    error = null;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
