/// Display-only wording for an account restriction (pure Dart).
String suspensionReasonText(String? reason) {
  switch (reason) {
    case 'missing_review_after_payment':
      return 'Recorded reason: a missing review.';
    case 'off_platform_payment_and_review_bypass':
      return 'Recorded reason: payment or review outside ARAH.';
    default:
      return 'No reason is available in the app.';
  }
}
