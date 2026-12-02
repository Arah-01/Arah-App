import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_model.dart';
import 'firestore_service.dart';

class SmartMatchingService {
  final FirebaseFirestore _db;
  final FirestoreService _firestoreService;

  SmartMatchingService({
    FirebaseFirestore? firestore,
    FirestoreService? firestoreService,
  })  : _db = firestore ?? FirebaseFirestore.instance,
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
      final List<String> uniqueBuyerIds =
          List<String>.from(data['uniqueBuyerIds'] ?? []);
      if (!uniqueBuyerIds.contains(buyerId)) {
        uniqueBuyerIds.add(buyerId);
      }

      // Update positive review buyer IDs & count
      final List<String> positiveReviewBuyerIds =
          List<String>.from(data['positiveReviewbuyerids'] ?? []);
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

      final String category =
          (data['sellerCategory'] ?? 'short_term').toString();
      bool isLongtermEligible = (data['isLongtermEligible'] ?? false) as bool;
      String verificationStatus =
          (data['verificationStatus'] ?? 'Not Verified').toString();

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
        'positiveReviewbuyerids': positiveReviewBuyerIds,
      });
    });
  }

  /// Smart Matching with Category Separation, Skill + Trust + Experience Weightage,
  /// and Balanced/Alternate Exposure for similarly matched profiles.
  Future<List<UserModel>> getSmartMatchedSellers({
    required String buyerCategory, // 'short_term' or 'long_term'
    required List<String> requiredSkills,
    String? buyerId,
  }) async {
    try {
      // 1. Base query: active, available, and matching seller category
      Query query = _db
          .collection('users')
          .where('accountStatus', isEqualTo: 'active')
          .where('isAvailable', isEqualTo: true)
          .where('sellerCategory', isEqualTo: buyerCategory);

      // 2. Strict verification and pause check for long-term opportunities
      if (buyerCategory == 'long_term') {
        query = query
            .where('verificationStatus', isEqualTo: 'approved')
            .where('isLongTermPaused', isEqualTo: false);
      }

      final snapshot = await query.get();
      final List> rawDocs = snapshot.docs
          .map((doc) => {
                'id': doc.id,
                'raw': doc.data() as Map<String, dynamic>,
                'model':
                    UserModel.fromMap(doc.data() as Map<String, dynamic>, doc.id),
              })
          .toList();

      // Exclude self if buyerId is passed
      final filteredDocs = buyerId != null && buyerId.isNotEmpty
          ? rawDocs.where((item) => item['id'] != buyerId).toList()
          : rawDocs;

      // 3. Scoring: Skills (50%) + Trust Score (30%) + Completed Work/Experience (20%)
      final List> scoredSellers = [];

      for (final item in filteredDocs) {
        final UserModel seller = item['model'] as UserModel;
        final Map<String, dynamic> raw = item['raw'] as Map<String, dynamic>;

        final int matchedSkillsCount = seller.skills
            .where((skill) =>
                requiredSkills.any((req) => req.toLowerCase() == skill.toLowerCase()))
            .length;

        if (requiredSkills.isNotEmpty && matchedSkillsCount == 0) {
          continue;
        }

        // Skill relevance score (up to 50 points)
        final double skillScore = requiredSkills.isNotEmpty
            ? (matchedSkillsCount / requiredSkills.length) * 50.0
            : 50.0;

        // Trust score weight (up to 30 points)
        final int trustScore = ((raw['trustScore'] ?? seller.trustScore) as num)
            .toInt()
            .clamp(0, 100);
        final double trustWeight = (trustScore / 100.0) * 30.0;

        // Completed work / experience weight (up to 20 points; saturates around 15 tasks)
        final int completedTasks = ((raw['completedshortTermTasks'] ??
                    raw['completedTasksCount'] ??
                    0) as num)
            .toInt();
        final double experienceWeight =
            ((completedTasks.clamp(0, 15)) / 15.0) * 20.0;

        final double finalScore = skillScore + trustWeight + experienceWeight;

        scoredSellers.add({
          'seller': seller,
          'score': finalScore,
        });
      }

      // 4. Sort descending by composite score
      scoredSellers.sort(
        (a, b) => (b['score'] as double).compareTo(a['score'] as double),
      );

      // 5. Balanced / Alternate Exposure within closely matched score bands (<= 6 points diff)
      const double scoreBandTolerance = 6.0;
      final List<UserModel> finalMatchedList = [];
      final int rotationSeed = DateTime.now().hour + DateTime.now().day;

      int i = 0;
      while (i < scoredSellers.length) {
        final double anchorScore = scoredSellers[i]['score'] as double;
        final List<UserModel> bandGroup = [];

        while (i < scoredSellers.length &&
            (anchorScore - (scoredSellers[i]['score'] as double)).abs() <=
                scoreBandTolerance) {
          bandGroup.add(scoredSellers[i]['seller'] as UserModel);
          i++;
        }

        if (bandGroup.length > 1) {
          final int shift = rotationSeed % bandGroup.length;
          final rotated = [
            ...bandGroup.sublist(shift),
            ...bandGroup.sublist(0, shift),
          ];
          finalMatchedList.addAll(rotated);
        } else {
          finalMatchedList.addAll(bandGroup);
        }
      }

      return finalMatchedList;
    } catch (_) {
      return [];
    }
  }

  /// Violation Case 1: Buyer paid via ARAH but did not submit a review -> 2-month suspension.
  Future<void> penalizeBuyerMissingReview({
    required String buyerId,
    required String orderId,
  }) async {
    final Timestamp suspendedUntil =
        Timestamp.fromDate(DateTime.now().add(const Duration(days: 60)));

    await _db.collection('users').doc(buyerId).update({
      'accountStatus': 'suspended',
      'suspensionReason': 'missing_review_after_payment',
      'suspendedOrderId': orderId,
      'suspendedAt': FieldValue.serverTimestamp(),
      'suspendedUntil': suspendedUntil,
      'appealStatus': 'none',
    });

    try {
      await _firestoreService.createNotification(
        userId: buyerId,
        title: 'Account Temporarily Suspended',
        body:
            'Your account has been suspended for 2 months due to missing review after payment. You can submit an appeal after the suspension period.',
        type: 'violation',
      );
    } catch (_) {}
  }

  /// Violation Case 2: Buyer & Seller bypass review + in-app payment for off-platform deal
  /// -> Both Trust Scores reset to 0 and both accounts suspended for 2 months.
  Future<void> penalizeOffPlatformDeal({
    required String buyerId,
    required String sellerId,
    String orderId = '',
  }) async {
    final Timestamp suspendedUntil =
        Timestamp.fromDate(DateTime.now().add(const Duration(days: 60)));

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