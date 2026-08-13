import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/claim_model.dart';
import '../models/item_model.dart';
import '../utils/constants.dart';
import 'notification_service.dart';
import 'reputation_service.dart';

class ClaimService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final NotificationService _notificationService = NotificationService();
  final ReputationService _reputationService = ReputationService();

  Future<ClaimModel?> createClaim({
    required String itemId,
    required String claimantUserId,
    required String claimantUserName,
    required String itemOwnerId,
    required Map<String, String> verificationAnswers,
    List<String> proofImageUrls = const [],
  }) async {
    try {
      final claim = ClaimModel(
        id: '',
        itemId: itemId,
        claimantUserId: claimantUserId,
        claimantUserName: claimantUserName,
        itemOwnerId: itemOwnerId,
        verificationAnswers: verificationAnswers,
        proofImageUrls: proofImageUrls,
        createdAt: DateTime.now(),
      );

      final docRef = await _firestore
          .collection(AppConstants.claimsCollection)
          .add(claim.toMap());

      final item = await _getItem(itemId);
      if (item != null) {
        await _notificationService.notifyClaim(
          itemOwnerId,
          item.title,
          claimantUserName,
        );

        await _firestore
            .collection(AppConstants.itemsCollection)
            .doc(itemId)
            .update({
          'claimId': docRef.id,
          'recoveryStatus': 'claimed',
        });
      }

      return claim.copyWith(
        status: claim.status,
        verificationAnswers: claim.verificationAnswers,
      );
    } catch (e) {
      return null;
    }
  }

  Future<void> approveClaim(String claimId, String itemId) async {
    try {
      final claim = await getClaim(claimId);
      if (claim == null) return;

      await _firestore
          .collection(AppConstants.claimsCollection)
          .doc(claimId)
          .update({
        'status': 'approved',
        'verifiedAt': DateTime.now(),
      });

      await _firestore
          .collection(AppConstants.itemsCollection)
          .doc(itemId)
          .update({
        'isResolved': true,
        'recoveryStatus': 'recovered',
      });

      final item = await _getItem(itemId);
      if (item != null) {
        await _notificationService.notifyClaimVerified(
          claim.claimantUserId,
          item.title,
          true,
        );

        await _reputationService.updateReputationOnSuccessfulClaim(
          claim.claimantUserId,
        );
        await _reputationService.updateReputationOnSuccessfulReturn(
          claim.itemOwnerId,
        );
      }
    } catch (e) {
      rethrow;
    }
  }

  Future<void> rejectClaim(String claimId, String itemId, String reason) async {
    try {
      final claim = await getClaim(claimId);
      if (claim == null) return;

      await _firestore
          .collection(AppConstants.claimsCollection)
          .doc(claimId)
          .update({
        'status': 'rejected',
        'rejectionReason': reason,
        'verifiedAt': DateTime.now(),
      });

      await _firestore
          .collection(AppConstants.itemsCollection)
          .doc(itemId)
          .update({
        'claimId': null,
        'recoveryStatus': null,
      });

      final item = await _getItem(itemId);
      if (item != null) {
        await _notificationService.notifyClaimVerified(
          claim.claimantUserId,
          item.title,
          false,
        );

        await _reputationService.updateReputationOnRejectedClaim(
          claim.claimantUserId,
        );
      }
    } catch (e) {
      rethrow;
    }
  }

  Future<ClaimModel?> getClaim(String claimId) async {
    try {
      final doc = await _firestore
          .collection(AppConstants.claimsCollection)
          .doc(claimId)
          .get();

      if (doc.exists) {
        return ClaimModel.fromMap(doc.data()!, doc.id);
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  Future<List<ClaimModel>> getItemClaims(String itemId) async {
    try {
      final snapshot = await _firestore
          .collection(AppConstants.claimsCollection)
          .where('itemId', isEqualTo: itemId)
          .orderBy('createdAt', descending: true)
          .get();

      return snapshot.docs
          .map((doc) => ClaimModel.fromMap(doc.data(), doc.id))
          .toList();
    } catch (e) {
      return [];
    }
  }

  Future<List<ClaimModel>> getUserClaims(String userId) async {
    try {
      final snapshot = await _firestore
          .collection(AppConstants.claimsCollection)
          .where('claimantUserId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .get();

      return snapshot.docs
          .map((doc) => ClaimModel.fromMap(doc.data(), doc.id))
          .toList();
    } catch (e) {
      return [];
    }
  }

  Future<ItemModel?> _getItem(String itemId) async {
    try {
      final doc = await _firestore
          .collection(AppConstants.itemsCollection)
          .doc(itemId)
          .get();

      if (doc.exists) {
        return ItemModel.fromMap(doc.data()!, doc.id);
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  bool verifyAnswers(
    Map<String, String> correctAnswers,
    Map<String, String> providedAnswers,
  ) {
    if (correctAnswers.isEmpty) return true;

    int correctCount = 0;
    int totalQuestions = correctAnswers.length;

    for (final entry in correctAnswers.entries) {
      final providedAnswer = providedAnswers[entry.key]?.toLowerCase().trim();
      final correctAnswer = entry.value.toLowerCase().trim();

      if (providedAnswer == correctAnswer) {
        correctCount++;
      }
    }

    final accuracy = correctCount / totalQuestions;
    return accuracy >= 0.7;
  }
}
