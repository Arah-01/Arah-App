/// Single source of truth for who may sell (offer services) on ARAH.
///
/// Business rule (per the Version 1.0 MVP task list):
///   • Ages [minAge]–[maxAge] (inclusive) may be a Seller or "Both".
///   • Anyone above [maxAge] — or below [minAge] — may NOT sell.
///   • Buyers are never restricted by this rule.
///
/// Every place that grants or keeps selling ability (Profile Setup,
/// Settings → Change Workspace, workspace switching, app start-up) must go
/// through this file so the rule can only drift in one place.
///
/// NOTE: before this file existed the code enforced the opposite rule
/// ("must be 23 or older"). If the product owner confirms that was the
/// intended rule, flip [minAge]/[maxAge] here and the explanations below —
/// nothing else needs to change.
enum SellerEligibility { eligible, tooYoung, tooOld, unknownAge }

class SellerRules {
  SellerRules._();

  static const int minAge = 15;
  static const int maxAge = 23;

  /// True for the two roles that allow offering services.
  static bool isSellingRole(String role) => role == 'Seller' || role == 'Both';

  /// Whole years between [dob] and [now] (defaults to today).
  static int ageFrom(DateTime dob, {DateTime? now}) {
    final today = now ?? DateTime.now();
    int age = today.year - dob.year;
    if (today.month < dob.month ||
        (today.month == dob.month && today.day < dob.day)) {
      age--;
    }
    return age;
  }

  static SellerEligibility check(int? age) {
    if (age == null) return SellerEligibility.unknownAge;
    if (age < minAge) return SellerEligibility.tooYoung;
    if (age > maxAge) return SellerEligibility.tooOld;
    return SellerEligibility.eligible;
  }

  static bool canSell(int? age) => check(age) == SellerEligibility.eligible;

  /// Short note safe to show before the user's age is known
  /// (e.g. on the role-selection screen).
  static const String generalNotice =
      'Seller accounts are available for ages $minAge–$maxAge. '
      'We confirm this with your date of birth.';

  /// User-facing explanation for a non-eligible result.
  static String explanation(SellerEligibility result) {
    switch (result) {
      case SellerEligibility.eligible:
        return '';
      case SellerEligibility.tooYoung:
        return 'Offering services on ARAH is available from age $minAge. '
            'You can still use ARAH as a Buyer.';
      case SellerEligibility.tooOld:
        return 'Offering services on ARAH is open to ages $minAge–$maxAge. '
            'You can still use ARAH as a Buyer.';
      case SellerEligibility.unknownAge:
        return 'We need your date of birth to confirm you can offer services '
            'on ARAH. Please finish setting up your profile first.';
    }
  }
}

/// Thrown when an action would give an ineligible user selling ability.
/// [toString] returns just the message so existing
/// `e.toString().replaceFirst('Exception: ', '')` call sites stay correct.
class SellerRestrictionException implements Exception {
  final String message;
  const SellerRestrictionException(this.message);

  @override
  String toString() => message;
}
