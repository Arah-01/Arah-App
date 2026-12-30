import 'package:cloud_firestore/cloud_firestore.dart';

/// One rating + written feedback a user has RECEIVED.
///
/// Read-only view of a document in the existing `users/{uid}/ratings`
/// subcollection — the same documents [FirestoreService.saveRating] writes
/// (`rating`, `reviewText`, `raterId`, `orderId`, `createdAt`). This is NOT a
/// new collection or a new stored field; the legacy top-level `reviews`
/// collection (see [ReviewModel]) is not used by the order flow.
///
/// Parsing is deliberately tolerant: `createdAt` is null while a
/// `FieldValue.serverTimestamp()` write is still pending, and older documents
/// may lack optional fields.
class RatingFeedback {
  final String id;
  final double rating; // 0-5
  final String reviewText; // may be empty (rating without a written review)
  final String raterId;
  final String raterName; // resolved from users/{raterId}; '' if unknown
  final DateTime? createdAt;

  const RatingFeedback({
    required this.id,
    required this.rating,
    required this.reviewText,
    required this.raterId,
    this.raterName = '',
    this.createdAt,
  });

  bool get hasText => reviewText.trim().isNotEmpty;

  /// Returns null when the document has no usable numeric rating, so a single
  /// malformed document can't break the whole list.
  static RatingFeedback? tryParse(Map<String, dynamic> map, String id) {
    final rawRating = map['rating'];
    if (rawRating is! num) return null;

    final rawDate = map['createdAt'];
    return RatingFeedback(
      id: id,
      rating: rawRating.toDouble().clamp(0.0, 5.0).toDouble(),
      reviewText: (map['reviewText'] ?? '').toString().trim(),
      raterId: (map['raterId'] ?? '').toString(),
      createdAt: rawDate is Timestamp ? rawDate.toDate() : null,
    );
  }

  RatingFeedback withRaterName(String name) => RatingFeedback(
        id: id,
        rating: rating,
        reviewText: reviewText,
        raterId: raterId,
        raterName: name,
        createdAt: createdAt,
      );
}
