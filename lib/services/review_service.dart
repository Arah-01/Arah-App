import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/review_model.dart';
import 'firestore_service.dart';
import 'smart_matching_service.dart';

class ReviewService {
  final FirebaseFirestore _firestore;
  final FirestoreService _firestoreService;
  final SmartMatchingService _smartMatchingService;

  ReviewService({
    FirebaseFirestore? firestore,
    FirestoreService? firestoreService,
    SmartMatchingService? smartMatchingService,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _firestoreService = firestoreService ?? FirestoreService(),
        _smartMatchingService =
            smartMatchingService ?? SmartMatchingService(firestore: firestore);

  /// Add Review 
  Future<void> addReview(ReviewModel review) async {
    await _firestore
        .collection('reviews')
        .doc(review.id)
        .set(review.toMap());
  }

  /// Get Reviews for a User 
  Stream<List<ReviewModel>> getUserReviews(String userId) {
    return _firestore
        .collection('reviews')
        .where('toUserId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => ReviewModel.fromMap(doc.data(), doc.id))
            .toList());
  }

  /// Calculate Average Rating from 'reviews' collection 
  Future<double> getAverageRating(String userId) async {
    final snapshot = await _firestore
        .collection('reviews')
        .where('toUserId', isEqualTo: userId)
        .get();

    if (snapshot.docs.isEmpty) return 0.0;

    double total = 0;
    for (var doc in snapshot.docs) {
      total += (doc['rating'] as num).toDouble();
    }

    return total / snapshot.docs.length;
  }

  /// Save order rating, update rated user's average rating,
  /// notify rated user, and trigger Smart Matching eligibility check.
  Future<void> saveRating({
    required String orderId,
    required String ratedUserId,
    required String raterId,
    required double rating,
    required bool isBuyerRating, // true = buyer rating seller
    String reviewText = '',
  }) async {
    final orderRef = _firestore.collection('orders').doc(orderId);
    final orderSnap = await orderRef.get();
    final orderData = orderSnap.data();

    final String orderStatus = (orderData?['status'] ?? '').toString();
    final String taskId = (orderData?['taskId'] ?? '').toString();

    // Prevent eligibility/trust updates on refunded orders
    final bool isRefundedOrder = orderStatus == 'Refunded';

    final batch = _firestore.batch();

    final orderField = isBuyerRating ? 'ratedByBuyer' : 'ratedBySeller';
    batch.update(orderRef, {
      orderField: true,
      '${orderField}At': FieldValue.serverTimestamp(),
    });

    final ratingRef = _firestore
        .collection('users')
        .doc(ratedUserId)
        .collection('ratings')
        .doc();

    batch.set(ratingRef, {
      'rating': rating,
      'reviewText': reviewText,
      'raterId': raterId,
      'orderId': orderId,
      'taskId': taskId,
      'isBuyerRating': isBuyerRating,
      'createdAt': FieldValue.serverTimestamp(),
    });

    await batch.commit();

    // Recalculate and store average rating on user profile
    try {
      final ratingsSnap = await _firestore
          .collection('users')
          .doc(ratedUserId)
          .collection('ratings')
          .get();

      if (ratingsSnap.docs.isNotEmpty) {
        final avg = ratingsSnap.docs
                .map((d) => (d.data()['rating'] as num).toDouble())
                .reduce((a, b) => a + b) /
            ratingsSnap.docs.length;

        await _firestore.collection('users').doc(ratedUserId).update({
          'avgRating': avg,
          'ratingCount': ratingsSnap.docs.length,
        });
      }
    } catch (_) {
      // Keep rating saved even if summary update fails
    }

    // Notify rated user using the new notifications flow
    try {
      await _firestoreService.createNotification(
        userId: ratedUserId,
        title: 'New Review Received',
        body: 'You received a ${rating.toStringAsFixed(1)}-star review.',
        type: 'review',
        senderId: raterId,
      );
    } catch (_) {
      // Non-blocking notification
    }

    // Trigger Smart Matching completion & eligibility check for buyer -> seller rating
    if (isBuyerRating && !isRefundedOrder) {
      await _smartMatchingService.recordTaskCompletionAndcheckEligibilty(
        sellerId: ratedUserId,
        buyerId: raterId,
        isPositiveReview: rating > 3.0,
        rating: rating,
      );
    }
  }
}