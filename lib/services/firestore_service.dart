import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/item_model.dart';
import '../models/chat_message_model.dart';
import '../utils/constants.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Add item
  Future<String> addItem(ItemModel item) async {
    try {
      final docRef = await _firestore
          .collection(AppConstants.itemsCollection)
          .add(item.toMap());
      return docRef.id;
    } catch (e) {
      rethrow;
    }
  }

  // Get all items
  Stream<List<ItemModel>> getItems() {
    return _firestore
        .collection(AppConstants.itemsCollection)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      final items = <ItemModel>[];
      for (final doc in snapshot.docs) {
        try {
          items.add(ItemModel.fromMap(doc.data(), doc.id));
        } catch (e) {
          // skip malformed doc
        }
      }
      return items;
    });
  }

  // Get items by status
  Stream<List<ItemModel>> getItemsByStatus(String status) {
    return _firestore
        .collection(AppConstants.itemsCollection)
        .where('status', isEqualTo: status)
        .snapshots()
        .map((snapshot) {
      final items = <ItemModel>[];
      for (final doc in snapshot.docs) {
        try {
          items.add(ItemModel.fromMap(doc.data(), doc.id));
        } catch (e) {
          // skip malformed doc
        }
      }
      items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return items;
    });
  }

  // Get user items
  Stream<List<ItemModel>> getUserItems(String userId) {
    return _firestore
        .collection(AppConstants.itemsCollection)
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
      final items = <ItemModel>[];
      for (final doc in snapshot.docs) {
        try {
          items.add(ItemModel.fromMap(doc.data(), doc.id));
        } catch (e) {
          // skip malformed doc
        }
      }
      items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return items;
    });
  }

  // Search items
  Future<List<ItemModel>> searchItems(String query) async {
    try {
      final snapshot = await _firestore
          .collection(AppConstants.itemsCollection)
          .where('keywords', arrayContains: query.toLowerCase())
          .get();

      return snapshot.docs
          .map((doc) => ItemModel.fromMap(doc.data(), doc.id))
          .toList();
    } catch (e) {
      rethrow;
    }
  }

  // Update item
  Future<void> updateItem(String itemId, Map<String, dynamic> data) async {
    try {
      await _firestore
          .collection(AppConstants.itemsCollection)
          .doc(itemId)
          .update(data);
    } catch (e) {
      rethrow;
    }
  }

  // Delete item
  Future<void> deleteItem(String itemId) async {
    try {
      await _firestore
          .collection(AppConstants.itemsCollection)
          .doc(itemId)
          .delete();
    } catch (e) {
      rethrow;
    }
  }

  // Send message
  Future<void> sendMessage(ChatMessageModel message) async {
    try {
      await _firestore
          .collection(AppConstants.chatsCollection)
          .doc(message.chatId)
          .collection(AppConstants.messagesCollection)
          .add(message.toMap());

      // Update chat metadata
      await _firestore
          .collection(AppConstants.chatsCollection)
          .doc(message.chatId)
          .set({
        'lastMessage': message.message,
        'lastMessageTime': message.timestamp,
        'participants': FieldValue.arrayUnion([message.senderId]),
      }, SetOptions(merge: true));
    } catch (e) {
      rethrow;
    }
  }

  // Get messages
  Stream<List<ChatMessageModel>> getMessages(String chatId) {
    return _firestore
        .collection(AppConstants.chatsCollection)
        .doc(chatId)
        .collection(AppConstants.messagesCollection)
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => ChatMessageModel.fromMap(doc.data(), doc.id))
          .toList();
    });
  }
}