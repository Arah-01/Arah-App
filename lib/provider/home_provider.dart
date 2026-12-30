import 'dart:async';
import 'package:flutter/material.dart';
import '../models/task_model.dart';
import '../services/firestore_service.dart';
import '../utils/task_filter.dart';

class HomeProvider with ChangeNotifier {
  String _selectedCategory = "All";
  String? _selectedSubCategory;
  String _searchQuery = "";
  double? _maxBudget;
  double? _minBudget;
  String? _selectedSkill;
  List<TaskModel> _firestoreTasks = [];
  bool _isLoadingTasks = false;
  bool _hasLoadError = false;
  StreamSubscription<List<TaskModel>>? _taskSubscription;

  final FirestoreService _firestoreService = FirestoreService();

  // Deadlines of tasks this session has already loaded. A task leaves the open
  // feed once an order starts, so they are kept here. No extra reads.
  final Map<String, DateTime> _seenDeadlines = {};

  /// Null when the task was never loaded in this session or has no deadline.
  DateTime? deadlineFor(String taskId) => _seenDeadlines[taskId];

  // ─── Getters ───────────────────────────────────────────────────────────────

  String get selectedCategory => _selectedCategory;
  String? get selectedSubCategory => _selectedSubCategory;
  String get searchQuery => _searchQuery;
  double? get maxBudget => _maxBudget;
  double? get minBudget => _minBudget;
  String? get selectedSkill => _selectedSkill;

  /// Number of Filters-sheet options active (price range, skill).
  int get sheetFilterCount => _currentFilter.sheetFilterCount;

  TaskFilter get _currentFilter => TaskFilter(
        query: _searchQuery,
        category: _selectedCategory,
        subCategory: _selectedSubCategory,
        minPrice: _minBudget,
        maxPrice: _maxBudget,
        skill: _selectedSkill,
      );
  bool get isLoadingTasks => _isLoadingTasks;
  bool get hasLoadError => _hasLoadError;

  /// All open tasks from Firestore (already filtered by subscribeToOpenTasks)
  List<TaskModel> get allTasks => _firestoreTasks;

  List<TaskModel> get filteredTasks => _currentFilter.apply(_firestoreTasks);

  // ─── Load from Firestore ───────────────────────────────────────────────────

  /// Subscribe to open tasks, excluding tasks posted by [excludeUserId].
  /// Pass the current user's UID so buyers/sellers never see their own tasks.
  void subscribeToOpenTasks({String excludeUserId = ''}) {
    _taskSubscription?.cancel();
    _isLoadingTasks = true;
    _hasLoadError = false;
    notifyListeners();

    // Always fetch all open tasks so users can see their own requests on the home feeds
    final stream = _firestoreService.fetchOpenTasksStream();

    _taskSubscription = stream.listen(
      (tasks) {
        _firestoreTasks = tasks;
        for (final task in tasks) {
          final deadline = task.deadline;
          if (deadline != null) _seenDeadlines[task.id] = deadline;
        }
        _isLoadingTasks = false;
        _hasLoadError = false;
        notifyListeners();
      },
      onError: (e) {
        debugPrint('HomeProvider stream error: $e');
        _isLoadingTasks = false;
        _hasLoadError = true;
        notifyListeners();
      },
    );
  }

  void cancelSubscription() {
    _taskSubscription?.cancel();
  }

  // ─── Filters ───────────────────────────────────────────────────────────────

  void selectCategory(String category) {
    _selectedCategory = category;
    // A new main category was picked, so any previously selected
    // sub-category (which belonged to the old category) no longer applies.
    _selectedSubCategory = null;
    notifyListeners();
  }

  /// Toggle a sub-category chip: tapping the already-selected one clears it.
  void selectSubCategory(String? subCategory) {
    _selectedSubCategory =
        _selectedSubCategory == subCategory ? null : subCategory;
    notifyListeners();
  }

  void updateSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void updateMaxBudget(double? budget) {
    _maxBudget = budget;
    notifyListeners();
  }

  /// Sets the Filters-sheet values in one go (null = "Any").
  void updateSheetFilters({double? minPrice, double? maxPrice, String? skill}) {
    _minBudget = minPrice;
    _maxBudget = maxPrice;
    _selectedSkill = (skill == null || skill.isEmpty) ? null : skill;
    notifyListeners();
  }

  void resetFilters() {
    _minBudget = null;
    _selectedSkill = null;
    _selectedCategory = "All";
    _selectedSubCategory = null;
    _searchQuery = "";
    _maxBudget = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _taskSubscription?.cancel();
    super.dispose();
  }
}
