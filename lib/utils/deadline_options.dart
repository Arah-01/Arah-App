/// Turns a choice from the Create Request "Deadline" dropdown into the date
/// that is stored on the task.
class DeadlineOptions {
  DeadlineOptions._();

  static const Map<String, int> presetDays = {
    'Tomorrow': 1,
    '3 Days': 3,
    '1 Week': 7,
    '2 Weeks': 14,
  };

  static const String custom = 'Custom Date';

  /// Date-only (local midnight), the same shape the date picker returns.
  /// Returns null when nothing usable is selected.
  static DateTime? resolve(String? option,
      {DateTime? customDate, DateTime? now}) {
    if (option == custom) {
      if (customDate == null) return null;
      return DateTime(customDate.year, customDate.month, customDate.day);
    }
    final days = presetDays[option];
    if (days == null) return null;
    final today = now ?? DateTime.now();
    // Calendar arithmetic (not Duration) so a DST change can't shift the day.
    return DateTime(today.year, today.month, today.day + days);
  }
}
