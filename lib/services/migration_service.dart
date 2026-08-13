import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/constants.dart';

class MigrationService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<void> migrateUserData(String userId) async {
    try {
      final userDoc = await _firestore
          .collection(AppConstants.usersCollection)
          .doc(userId)
          .get();

      if (!userDoc.exists) return;

      final data = userDoc.data()!;

      final updates = <String, dynamic>{};
      
      if (!data.containsKey('trustScore')) {
        updates['trustScore'] = 50;
      }
      if (!data.containsKey('successfulReturns')) {
        updates['successfulReturns'] = 0;
      }
      if (!data.containsKey('successfulClaims')) {
        updates['successfulClaims'] = 0;
      }
      if (!data.containsKey('fcmToken')) {
        updates['fcmToken'] = null;
      }

      if (updates.isNotEmpty) {
        await _firestore
            .collection(AppConstants.usersCollection)
            .doc(userId)
            .update(updates);
      }
    } catch (e) {
      // ignore migration errors
    }
  }

  Future<void> migrateAllItems() async {
    try {
      final itemsSnapshot = await _firestore
          .collection(AppConstants.itemsCollection)
          .get();

      for (final doc in itemsSnapshot.docs) {
        final data = doc.data();
        final updates = <String, dynamic>{};

        if (!data.containsKey('geoLocation')) {
          updates['geoLocation'] = null;
        }
        if (!data.containsKey('verificationQuestions')) {
          updates['verificationQuestions'] = {};
        }
        if (!data.containsKey('recoveryStatus')) {
          updates['recoveryStatus'] = null;
        }
        if (!data.containsKey('claimId')) {
          updates['claimId'] = null;
        }
        if (!data.containsKey('keywords')) {
          updates['keywords'] = [];
        }

        if (updates.isNotEmpty) {
          await _firestore
              .collection(AppConstants.itemsCollection)
              .doc(doc.id)
              .update(updates);
        }
      }
    } catch (e) {
      // ignore migration errors
    }
  }
}
