import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/item_model.dart';
import '../models/match_model.dart';
import '../utils/constants.dart';

class MatchingService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  List<String> extractKeywords(String text) {
    final words = text.toLowerCase().split(RegExp(r'\s+'));
    final stopWords = {'a', 'an', 'the', 'is', 'at', 'on', 'in', 'to', 'for', 'of', 'and', 'or'};
    return words.where((word) => word.length > 2 && !stopWords.contains(word)).toList();
  }

  // Check if two titles share at least one significant word
  bool _titlesOverlap(String title1, String title2) {
    final words1 = title1.toLowerCase().split(RegExp(r'\s+')).where((w) => w.length > 2).toSet();
    final words2 = title2.toLowerCase().split(RegExp(r'\s+')).where((w) => w.length > 2).toSet();
    return words1.intersection(words2).isNotEmpty;
  }

  double calculateMatchScore(ItemModel item1, ItemModel item2) {
    double score = 0.0;

    // Title word overlap is the strongest signal — same name = strong match
    if (_titlesOverlap(item1.title, item2.title)) {
      score += 50.0;
    }

    if (item1.category == item2.category) {
      score += 20.0;
    }

    final keywords1 = item1.keywords.isEmpty
        ? extractKeywords('${item1.title} ${item1.description}')
        : item1.keywords;
    final keywords2 = item2.keywords.isEmpty
        ? extractKeywords('${item2.title} ${item2.description}')
        : item2.keywords;

    final commonKeywords = keywords1.toSet().intersection(keywords2.toSet());
    final keywordScore = (commonKeywords.length / keywords1.length.clamp(1, 100)) * 20.0;
    score += keywordScore;

    if (item1.geoLocation != null && item2.geoLocation != null) {
      final distance = item1.geoLocation!.distanceTo(item2.geoLocation!);
      if (distance < 500) {
        score += 10.0;
      } else if (distance < 2000) {
        score += 5.0;
      }
    }

    return score.clamp(0.0, 100.0);
  }

  Future<List<MatchModel>> findMatches(ItemModel newItem) async {
    try {
      final oppositeStatus = newItem.status == 'Lost' ? 'Found' : 'Lost';

      final querySnapshot = await _firestore
          .collection(AppConstants.itemsCollection)
          .where('status', isEqualTo: oppositeStatus)
          .get();

      final matches = <MatchModel>[];

      for (final doc in querySnapshot.docs) {
        final item = ItemModel.fromMap(doc.data(), doc.id);

        if (item.userId == newItem.userId) continue;
        if (item.isResolved) continue;
        if (item.category != newItem.category) continue;

        final score = calculateMatchScore(newItem, item);

        if (score >= 30.0) {
          final keywords1 = newItem.keywords.isEmpty
              ? extractKeywords('${newItem.title} ${newItem.description}')
              : newItem.keywords;
          final keywords2 = item.keywords.isEmpty
              ? extractKeywords('${item.title} ${item.description}')
              : item.keywords;
          final commonKeywords = keywords1.toSet().intersection(keywords2.toSet()).toList();

          final match = MatchModel(
            id: '',
            lostItemId: newItem.status == 'Lost' ? newItem.id : item.id,
            foundItemId: newItem.status == 'Found' ? newItem.id : item.id,
            lostItemUserId: newItem.status == 'Lost' ? newItem.userId : item.userId,
            foundItemUserId: newItem.status == 'Found' ? newItem.userId : item.userId,
            matchScore: score,
            matchedKeywords: commonKeywords,
            createdAt: DateTime.now(),
            status: 'pending',
            notificationSent: false,
          );

          final docRef = await _firestore
              .collection(AppConstants.matchesCollection)
              .add(match.toMap());

          matches.add(MatchModel(
            id: docRef.id,
            lostItemId: match.lostItemId,
            foundItemId: match.foundItemId,
            lostItemUserId: match.lostItemUserId,
            foundItemUserId: match.foundItemUserId,
            matchScore: match.matchScore,
            matchedKeywords: match.matchedKeywords,
            createdAt: match.createdAt,
            status: match.status,
            notificationSent: match.notificationSent,
          ));
        }
      }

      return matches;
    } catch (e) {
      debugPrint('MatchingService.findMatches error: $e');
      return [];
    }
  }

  // Live scan: finds matches for ALL of a user's items against the database.
  // Works for existing items (no pre-computed records needed).
  Future<List<MatchModel>> findLiveMatchesForUser(String userId) async {
    try {
      // Get all of this user's active items
      final mySnap = await _firestore
          .collection(AppConstants.itemsCollection)
          .where('userId', isEqualTo: userId)
          .get();

      final myItems = mySnap.docs
          .map((d) => ItemModel.fromMap(d.data(), d.id))
          .where((i) => !i.isResolved)
          .toList();

      if (myItems.isEmpty) return [];

      final seen = <String>{};
      final liveMatches = <MatchModel>[];

      for (final myItem in myItems) {
        final oppositeStatus = myItem.status == 'Lost' ? 'Found' : 'Lost';

        final otherSnap = await _firestore
            .collection(AppConstants.itemsCollection)
            .where('status', isEqualTo: oppositeStatus)
            .get();

        for (final doc in otherSnap.docs) {
          final other = ItemModel.fromMap(doc.data(), doc.id);
          if (other.userId == userId) continue;
          if (other.isResolved) continue;

          final score = calculateMatchScore(myItem, other);
          if (score < 20.0) continue;

          // Deduplicate pairs regardless of which side the user is on
          final pairParts = [myItem.id, other.id]..sort();
          final pairKey = pairParts.join('_');
          if (seen.contains(pairKey)) continue;
          seen.add(pairKey);

          final kw1 = extractKeywords('${myItem.title} ${myItem.description}');
          final kw2 = extractKeywords('${other.title} ${other.description}');
          final common = kw1.toSet().intersection(kw2.toSet()).toList();

          liveMatches.add(MatchModel(
            id: pairKey,
            lostItemId: myItem.status == 'Lost' ? myItem.id : other.id,
            foundItemId: myItem.status == 'Found' ? myItem.id : other.id,
            lostItemUserId: myItem.status == 'Lost' ? myItem.userId : other.userId,
            foundItemUserId: myItem.status == 'Found' ? myItem.userId : other.userId,
            matchScore: score,
            matchedKeywords: common,
            createdAt: DateTime.now(),
            status: 'pending',
            notificationSent: false,
          ));
        }
      }

      liveMatches.sort((a, b) => b.matchScore.compareTo(a.matchScore));
      return liveMatches;
    } catch (e) {
      debugPrint('MatchingService.findLiveMatchesForUser error: $e');
      return [];
    }
  }

  Future<List<MatchModel>> getUserMatches(String userId) async {
    try {
      final lostMatches = await _firestore
          .collection(AppConstants.matchesCollection)
          .where('lostItemUserId', isEqualTo: userId)
          .get();

      final foundMatches = await _firestore
          .collection(AppConstants.matchesCollection)
          .where('foundItemUserId', isEqualTo: userId)
          .get();

      final matches = <MatchModel>[];

      for (final doc in lostMatches.docs) {
        try {
          matches.add(MatchModel.fromMap(doc.data(), doc.id));
        } catch (e) {
          // skip malformed doc
        }
      }

      for (final doc in foundMatches.docs) {
        try {
          final match = MatchModel.fromMap(doc.data(), doc.id);
          if (!matches.any((m) => m.id == match.id)) {
            matches.add(match);
          }
        } catch (e) {
          // skip malformed doc
        }
      }

      matches.sort((a, b) => b.createdAt.compareTo(a.createdAt));

      return matches;
    } catch (e) {
      debugPrint('MatchingService.getUserMatches error: $e');
      return [];
    }
  }

  Future<void> updateMatchStatus(String matchId, String status) async {
    try {
      await _firestore
          .collection(AppConstants.matchesCollection)
          .doc(matchId)
          .update({'status': status});
    } catch (e) {
      rethrow;
    }
  }

  Future<void> markNotificationSent(String matchId) async {
    try {
      await _firestore
          .collection(AppConstants.matchesCollection)
          .doc(matchId)
          .update({'notificationSent': true});
    } catch (e) {
      // ignore
    }
  }
}
