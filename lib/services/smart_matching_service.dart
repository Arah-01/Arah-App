import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_model.dart';
import 'firestore_service.dart';
import 'package:flutter/foundation.dart';

class SmartMatchingService {
  final FirebaseFirestore _db;
  final FirestoreService _firestoreService;

  SmartMatchingService({
    FirebaseFirestore? firestore,
    FirestoreService? firestoreService,
  }) : _db = firestore ?? FirebaseFirestore.instance,
       _firestoreService = firestoreService ?? FirestoreService();

  /// Record a completed task for a seller, update trust score,
  /// and check if they qualify for long-term promotion.
  Future<void> recordTaskCompletionAndcheckEligibilty({
    required String sellerId,
    required String buyerId,
    required bool isPositiveReview,
    required double rating,
  }) async {
    final userRef = _db.collection('users').doc(sellerId);

    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(userRef);
      if (!snapshot.exists) return;

      final data = snapshot.data()!;

      // Update completed short-term tasks
      final int completedTasks =
          ((data['completedshortTermTasks'] ?? 0) as num).toInt() + 1;

      // Update unique buyer IDs
      final List<String> uniqueBuyerIds = List<String>.from(
        data['uniqueBuyerIds'] ?? [],
      );
      if (!uniqueBuyerIds.contains(buyerId)) {
        uniqueBuyerIds.add(buyerId);
      }

      // Update positive review buyer IDs & count
      final List<String> positiveReviewBuyerIds = List<String>.from(
        data['positiveReviewBuyerIds'] ?? [],
      );
      if (isPositiveReview && !positiveReviewBuyerIds.contains(buyerId)) {
        positiveReviewBuyerIds.add(buyerId);
      }
      final int positiveReviewCount = positiveReviewBuyerIds.length;

      // Calculate new trust score
      int trustScore = ((data['trustScore'] ?? 50) as num).toInt();
      if (rating > 3.0) {
        trustScore = (trustScore + 3).clamp(0, 100);
      } else {
        trustScore = (trustScore - 5).clamp(0, 100);
      }

      final String category = (data['sellerCategory'] ?? 'short_term')
          .toString();
      bool isLongtermEligible = (data['isLongtermEligible'] ?? false) as bool;
      String verificationStatus = (data['verificationStatus'] ?? 'not_verified')
          .toString()
          .toLowerCase();
      // Pause check for long-term / approved sellers if trust score drops below 70
      bool isLongTermPaused = (data['isLongTermPaused'] ?? false) as bool;
      if (category == 'long_term' || verificationStatus == 'approved') {
        isLongTermPaused = trustScore < 70;
      }

      // 9-9-9-70% eligibility check for short-term -> long-term promotion
      if (category == 'short_term' && !isLongtermEligible) {
        if (completedTasks >= 9 &&
            trustScore >= 70 &&
            positiveReviewCount >= 9 &&
            uniqueBuyerIds.length >= 9) {
          isLongtermEligible = true;
          verificationStatus = 'pending_admin_review';
        }
      }

      transaction.update(userRef, {
        'completedshortTermTasks': completedTasks,
        'uniqueBuyerIds': uniqueBuyerIds,
        'positiveReviewCount': positiveReviewCount,
        'trustScore': trustScore,
        'isLongtermEligible': isLongtermEligible,
        'verificationStatus': verificationStatus,
        'isLongTermPaused': isLongTermPaused,
        'positiveReviewBuyerIds': positiveReviewBuyerIds,
      });
    });
  }

   /// Detailed Smart Matching returning score, rank, and fallback indicator.
  /// Handles both 'active' and 'Active' accountStatus without changing UserModel.
  Future<List<SmartMatchResult>> getSmartMatchedSellersWithDetails({
    required String buyerCategory,
    required List<String> requiredSkills,
    String? buyerId,
    int minExactMatches = 3,
  }) async {
    try {
      Query> query = _db
          .collection('users')
          .where('accountStatus', whereIn: ['active', 'Active'])
          .where('isAvailable', isEqualTo: true)
          .where('sellerCategory', isEqualTo: buyerCategory);

      if (buyerCategory == 'long_term') {
        query = query
            .where('verificationStatus', isEqualTo: 'approved')
            .where('isLongTermPaused', isEqualTo: false);
      }

      final snapshot = await query.get();

      final List> rawDocs = snapshot.docs
          .map(
            (doc) => <String, dynamic>{
              'id': doc.id,
              'raw': doc.data(),
              'model': UserModel.fromMap(doc.data(), doc.id),
            },
          )
          .toList();

      final filteredDocs = buyerId != null && buyerId.isNotEmpty
          ? rawDocs.where((item) => item['id'] != buyerId).toList()
          : rawDocs;

      final List> exactMatches = [];
      final List> fallbackCandidates = [];

      for (final item in filteredDocs) {
        final UserModel seller = item['model'] as UserModel;
        final Map<String, dynamic> raw = item['raw'] as Map<String, dynamic>;

        final int matchedSkillsCount = seller.skills
            .where(
              (skill) => requiredSkills.any(
                (req) => req.trim().toLowerCase() == skill.trim().toLowerCase(),
              ),
            )
            .length;

        final int trustScore = ((raw['trustScore'] ?? seller.trustScore) as num)
            .toInt()
            .clamp(0, 100);
        final double trustWeight = (trustScore / 100.0) * 30.0;

        final int completedTasks =
            ((raw['completedshortTermTasks'] ??
                        raw['tasksCompleted'] ??
                        raw['completedTasksCount'] ??
                        0)
                    as num)
                .toInt();
        final double experienceWeight =
            (completedTasks.clamp(0, 15).toDouble() / 15.0) * 20.0;

        final double skillScore = requiredSkills.isNotEmpty
            ? (matchedSkillsCount / requiredSkills.length) * 50.0
            : 50.0;

        final double finalScore = skillScore + trustWeight + experienceWeight;

        if (requiredSkills.isEmpty || matchedSkillsCount > 0) {
          exactMatches.add({
            'seller': seller,
            'score': finalScore,
            'isFallback': false,
          });
        } else {
          // 0 matched skills -> candidate for fallback (Trust + Experience only)
          fallbackCandidates.add({
            'seller': seller,
            'score': trustWeight + experienceWeight,
            'isFallback': true,
          });
        }
      }

      List> sortAndRotate(List> list) {
        list.sort(
          (a, b) => (b['score'] as double).compareTo(a['score'] as double),
        );

        const double scoreBandTolerance = 6.0;
        final List> result = [];
        final int rotationSeed = DateTime.now().hour + DateTime.now().day;

        int i = 0;
        while (i < list.length) {
          final double anchorScore = list[i]['score'] as double;
          final List> bandGroup = [];

          while (i < list.length &&
              (anchorScore - (list[i]['score'] as double)).abs() <=
                  scoreBandTolerance) {
            bandGroup.add(list[i]);
            i++;
          }

          if (bandGroup.length > 1) {
            final int shift = rotationSeed % bandGroup.length;
            result.addAll([
              ...bandGroup.sublist(shift),
              ...bandGroup.sublist(0, shift),
            ]);
          } else {
            result.addAll(bandGroup);
          }
        }
        return result;
      }

      final combined = sortAndRotate(exactMatches);

      if (combined.length < minExactMatches && fallbackCandidates.isNotEmpty) {
        final rotatedFallback = sortAndRotate(fallbackCandidates);
        final int needed = minExactMatches - combined.length;
        combined.addAll(rotatedFallback.take(needed));
      }

      return List<SmartMatchResult>.generate(combined.length, (index) {
        final entry = combined[index];
        return SmartMatchResult(
          seller: entry['seller'] as UserModel,
          score: entry['score'] as double,
          rank: index + 1,
          isFallback: entry['isFallback'] as bool,
        );
      });
    } catch (e, stackTrace) {
      debugPrint('getSmartMatchedSellersWithDetails error: $e');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }

  /// Backward-compatible wrapper returning only the ordered sellers.
  Future<List<UserModel>> getSmartMatchedSellers({
    required String buyerCategory,
    required List<String> requiredSkills,
    String? buyerId,
  }) async {
    final results = await getSmartMatchedSellersWithDetails(
      buyerCategory: buyerCategory,
      requiredSkills: requiredSkills,
      buyerId: buyerId,
    );
    return results.map((r) => r.seller).toList();
  }


  /// Violation Case 2: Buyer & Seller bypass review + in-app payment for off-platform deal
  /// -> Both Trust Scores reset to 0 and both accounts suspended for 2 months.
  Future<void> penalizeOffPlatformDeal({
    required String buyerId,
    required String sellerId,
    String orderId = '',
  }) async {
    final Timestamp suspendedUntil = Timestamp.fromDate(
      DateTime.now().add(const Duration(days: 60)),
    );

    final batch = _db.batch();

    final buyerRef = _db.collection('users').doc(buyerId);
    batch.update(buyerRef, {
      'trustScore': 0,
      'accountStatus': 'suspended',
      'suspensionReason': 'off_platform_payment_and_review_bypass',
      'suspendedOrderId': orderId,
      'suspendedAt': FieldValue.serverTimestamp(),
      'suspendedUntil': suspendedUntil,
      'appealStatus': 'none',
    });

    final sellerRef = _db.collection('users').doc(sellerId);
    batch.update(sellerRef, {
      'trustScore': 0,
      'accountStatus': 'suspended',
      'suspensionReason': 'off_platform_payment_and_review_bypass',
      'suspendedOrderId': orderId,
      'suspendedAt': FieldValue.serverTimestamp(),
      'suspendedUntil': suspendedUntil,
      'appealStatus': 'none',
      'isLongTermPaused': true,
    });

    await batch.commit();

    try {
      await _firestoreService.createNotification(
        userId: buyerId,
        title: 'Trust Score Reset & 2-Month Suspension',
        body:
            'Off-platform payment/review bypass detected. Your Trust Score is reset to 0 and your account is suspended for 2 months.',
        type: 'violation',
      );
      await _firestoreService.createNotification(
        userId: sellerId,
        title: 'Trust Score Reset & 2-Month Suspension',
        body:
            'Off-platform payment/review bypass detected. Your Trust Score is reset to 0 and your account is suspended for 2 months.',
        type: 'violation',
      );
    } catch (_) {}
  }

  /// Allows a suspended user to submit a review/appeal note.
  Future<void> submitSuspensionAppeal({
    required String userId,
    required String appealNote,
  }) async {
    await _db.collection('users').doc(userId).update({
      'appealStatus': 'pending_review',
      'appealNote': appealNote,
      'appealedAt': FieldValue.serverTimestamp(),
    });
  }
}
