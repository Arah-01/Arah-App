import '../models/task_model.dart';

/// A parsed price (or price range) found in a task's free-text `price`.
class PriceRange {
  final double min;
  final double max;
  const PriceRange(this.min, this.max);
}

/// ONE implementation of "which tasks match the search + filters", used by
/// both the Buyer and Seller home screens (previously each had its own,
/// slightly different copy). Pure Dart — no Flutter or Firebase — so it can
/// be unit-tested directly.
///
/// Filtering is done on the client over the open tasks that are already
/// streamed to the app (see HomeProvider). If the backend adds server-side
/// search, the same fields map 1:1 onto query parameters.
class TaskFilter {
  final String query;
  final String category; // "All" = no category filter
  final String? subCategory;
  final double? minPrice;
  final double? maxPrice;
  final String? skill;

  const TaskFilter({
    this.query = '',
    this.category = 'All',
    this.subCategory,
    this.minPrice,
    this.maxPrice,
    this.skill,
  });

  bool get hasPriceFilter => minPrice != null || maxPrice != null;
  bool get hasSkillFilter => (skill ?? '').trim().isNotEmpty;

  /// Number of "Filters" sheet options currently active (price range and
  /// skill each count once). Used for the chip badge.
  int get sheetFilterCount =>
      (hasPriceFilter ? 1 : 0) + (hasSkillFilter ? 1 : 0);

  /// Extracts the numbers from strings such as "₹1,500", "₹500 - 1000" or
  /// "500/hr". Returns the lowest and highest number found, or null when
  /// there is no number at all.
  static PriceRange? parsePrice(String raw) {
    final cleaned = raw.replaceAll(',', '');
    final numbers = RegExp(r'\d+(?:\.\d+)?')
        .allMatches(cleaned)
        .map((m) => double.parse(m.group(0)!))
        .toList();
    if (numbers.isEmpty) return null;
    double lo = numbers.first;
    double hi = numbers.first;
    for (final n in numbers) {
      if (n < lo) lo = n;
      if (n > hi) hi = n;
    }
    return PriceRange(lo, hi);
  }

  bool matches(TaskModel t) {
    // Category → sub-category
    if (category != 'All') {
      if (t.category != category) return false;
      if (subCategory != null && t.subCategory != subCategory) return false;
    }

    // Text query: every word must appear somewhere in the task's text, so
    // "logo design" finds "Design a logo" and still ignores unrelated tasks.
    final tokens = query
        .trim()
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (tokens.isNotEmpty) {
      final haystack = [
        t.title,
        t.description,
        t.buyerName,
        t.category,
        t.subCategory,
        ...t.tags,
      ].join(' ').toLowerCase();
      for (final tok in tokens) {
        if (!haystack.contains(tok)) return false;
      }
    }

    // Skill: matches a task tag or its sub-category, or the title.
    final sk = (skill ?? '').trim().toLowerCase();
    if (sk.isNotEmpty) {
      final inTags = t.tags.any((tag) => tag.toLowerCase() == sk);
      if (!inTags &&
          t.subCategory.toLowerCase() != sk &&
          !t.title.toLowerCase().contains(sk)) {
        return false;
      }
    }

    // Price: the task's price (or range) must overlap [minPrice, maxPrice].
    // Tasks whose price has no number can't be compared and are kept, as
    // before.
    if (hasPriceFilter) {
      final range = parsePrice(t.price);
      if (range != null) {
        if (minPrice != null && range.max < minPrice!) return false;
        if (maxPrice != null && range.min > maxPrice!) return false;
      }
    }
    return true;
  }

  List<TaskModel> apply(Iterable<TaskModel> tasks) =>
      tasks.where(matches).toList();

  /// Distinct skills to offer in the filter sheet: tags used by the tasks
  /// currently loaded, plus [extra] (e.g. the signed-in user's own skills),
  /// alphabetical, capped at [limit].
  static List<String> availableSkills(
    Iterable<TaskModel> tasks, {
    Iterable<String> extra = const [],
    int limit = 30,
  }) {
    final byLower = <String, String>{};
    for (final raw in [...extra, ...tasks.expand((t) => t.tags)]) {
      final s = raw.trim();
      if (s.isEmpty) continue;
      byLower.putIfAbsent(s.toLowerCase(), () => s);
    }
    final list = byLower.values.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return list.length > limit ? list.sublist(0, limit) : list;
  }
}
