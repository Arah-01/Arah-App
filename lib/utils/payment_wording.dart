/// Display-only wording for payment related text (pure Dart, unit testable).
///
/// The app has no payment integration, so it cannot verify that money was
/// received, held, released or refunded. These helpers change only what is
/// SHOWN for text already stored in Firestore. Nothing is written back.
library;

typedef NotificationText = ({String title, String message});

final RegExp _quoted = RegExp('"(.*)"');

final RegExp _legacyAssignMessage = RegExp(
  r'^✅ Task assigned to (.*)! Head to your Orders page to fund escrow and track progress\.$',
);

NotificationText displayNotificationText({
  required String type,
  required String title,
  required String message,
}) {
  final task = _quoted.firstMatch(message)?.group(1);
  final forTask = task == null ? 'this order' : '"$task"';

  switch (type) {
    case 'payment':
      return (
        title: 'Payment not verified',
        message: "The app can't verify payment for $forTask. "
            "Don't treat any amount as received or held.",
      );
    case 'released':
      return (
        title: 'Payout not verified',
        message: "The app can't verify a payout for $forTask.",
      );
    case 'refunded':
      return (
        title: 'Refund not verified',
        message: "The app can't verify a refund for $forTask.",
      );
    case 'delivered':
      return (
        title: title,
        message: message.replaceFirst(
          'Review and approve to release payment.',
          'Open the order to review it. Payment is not verified.',
        ),
      );
    case 'accepted':
      return (
        title: title,
        message: message.replaceFirst(
          'Waiting for buyer payment.',
          'Payment is not available yet.',
        ),
      );
    case 'violation':
      return (
        title: title,
        message: message.replaceFirst(
          'missing review after payment',
          'a missing review',
        ),
      );
    default:
      return (title: title, message: message);
  }
}

/// Rewrites the one legacy system chat message that told the buyer to fund
/// escrow. Every other message is returned unchanged.
String displayChatText(String text) {
  // The chat list prefixes the sender's own preview with "You: ".
  const you = 'You: ';
  final prefix = text.startsWith(you) ? you : '';
  final match = _legacyAssignMessage.firstMatch(text.substring(prefix.length));
  if (match == null) return text;
  return '$prefix✅ Task assigned to ${match.group(1)}! '
      'Track progress on your Orders page. Payment is not available yet.';
}
