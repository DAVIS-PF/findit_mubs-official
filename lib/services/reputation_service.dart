import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/reputation_model.dart';
import '../utils/constants.dart';

class ReputationService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<ReputationModel?> getUserReputation(String userId) async {
    try {
      final doc = await _firestore
          .collection(AppConstants.reputationCollection)
          .doc(userId)
          .get();

      if (doc.exists) {
        return ReputationModel.fromMap(doc.data()!, userId);
      }

      final newReputation = ReputationModel(
        userId: userId,
        lastUpdated: DateTime.now(),
      );

      await _firestore
          .collection(AppConstants.reputationCollection)
          .doc(userId)
          .set(newReputation.toMap());

      return newReputation;
    } catch (e) {
      return null;
    }
  }

  Future<void> updateReputationOnSuccessfulReturn(String userId) async {
    try {
      final reputation = await getUserReputation(userId);
      if (reputation == null) return;

      final newScore = _calculateNewScore(
        reputation.trustScore,
        reputation.successfulReturns + 1,
        reputation.rejectedClaims,
      );

      final updated = reputation.copyWith(
        trustScore: newScore,
        successfulReturns: reputation.successfulReturns + 1,
        totalReports: reputation.totalReports + 1,
        lastUpdated: DateTime.now(),
      );

      await _firestore
          .collection(AppConstants.reputationCollection)
          .doc(userId)
          .set(updated.toMap());

      await _updateUserTrustScore(userId, newScore);
    } catch (e) {
      // ignore
    }
  }

  Future<void> updateReputationOnSuccessfulClaim(String userId) async {
    try {
      final reputation = await getUserReputation(userId);
      if (reputation == null) return;

      final newScore = _calculateNewScore(
        reputation.trustScore,
        reputation.successfulClaims + 1,
        reputation.rejectedClaims,
      );

      final updated = reputation.copyWith(
        trustScore: newScore,
        successfulClaims: reputation.successfulClaims + 1,
        verifiedClaims: reputation.verifiedClaims + 1,
        lastUpdated: DateTime.now(),
      );

      await _firestore
          .collection(AppConstants.reputationCollection)
          .doc(userId)
          .set(updated.toMap());

      await _updateUserTrustScore(userId, newScore);
    } catch (e) {
      // ignore
    }
  }

  Future<void> updateReputationOnRejectedClaim(String userId) async {
    try {
      final reputation = await getUserReputation(userId);
      if (reputation == null) return;

      final newScore = _calculateNewScore(
        reputation.trustScore,
        reputation.successfulClaims,
        reputation.rejectedClaims + 1,
      );

      final updated = reputation.copyWith(
        trustScore: newScore,
        rejectedClaims: reputation.rejectedClaims + 1,
        lastUpdated: DateTime.now(),
      );

      await _firestore
          .collection(AppConstants.reputationCollection)
          .doc(userId)
          .set(updated.toMap());

      await _updateUserTrustScore(userId, newScore);
    } catch (e) {
      // ignore
    }
  }

  Future<void> addFeedback(
    String userId,
    String fromUserId,
    String fromUserName,
    int rating,
    String comment,
  ) async {
    try {
      final reputation = await getUserReputation(userId);
      if (reputation == null) return;

      final feedback = FeedbackModel(
        fromUserId: fromUserId,
        fromUserName: fromUserName,
        rating: rating,
        comment: comment,
        timestamp: DateTime.now(),
      );

      final recentFeedback = [...reputation.recentFeedback, feedback];
      if (recentFeedback.length > 10) {
        recentFeedback.removeAt(0);
      }

      final avgRating = recentFeedback.isEmpty
          ? 0
          : recentFeedback.map((f) => f.rating).reduce((a, b) => a + b) /
              recentFeedback.length;

      final newScore = ((reputation.trustScore * 0.7) + (avgRating * 20 * 0.3)).round();

      final updated = reputation.copyWith(
        trustScore: newScore,
        recentFeedback: recentFeedback,
        lastUpdated: DateTime.now(),
      );

      await _firestore
          .collection(AppConstants.reputationCollection)
          .doc(userId)
          .set(updated.toMap());

      await _updateUserTrustScore(userId, newScore);
    } catch (e) {
      // ignore
    }
  }

  int _calculateNewScore(int currentScore, int successCount, int failureCount) {
    final baseScore = currentScore > 0 ? currentScore : 50;
    
    final successBonus = successCount * 5;
    final failurePenalty = failureCount * 10;
    
    final newScore = baseScore + successBonus - failurePenalty;
    
    return newScore.clamp(0, 100);
  }

  Future<void> _updateUserTrustScore(String userId, int trustScore) async {
    try {
      await _firestore
          .collection(AppConstants.usersCollection)
          .doc(userId)
          .update({'trustScore': trustScore});
    } catch (e) {
      // ignore
    }
  }

  Future<List<ReputationModel>> getTopUsers({int limit = 10}) async {
    try {
      final snapshot = await _firestore
          .collection(AppConstants.reputationCollection)
          .orderBy('trustScore', descending: true)
          .limit(limit)
          .get();

      return snapshot.docs
          .map((doc) => ReputationModel.fromMap(doc.data(), doc.id))
          .toList();
    } catch (e) {
      return [];
    }
  }
}
