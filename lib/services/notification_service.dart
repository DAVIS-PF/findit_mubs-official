import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/constants.dart';
import '../models/match_model.dart';

// Top-level background handler — must be outside the class
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  StreamSubscription? _firestoreListener;
  int _notificationId = 0;

  // Set by main.dart so we can show in-app banners from anywhere
  GlobalKey<ScaffoldMessengerState>? _scaffoldMessengerKey;
  void setScaffoldKey(GlobalKey<ScaffoldMessengerState> key) {
    _scaffoldMessengerKey = key;
  }

  // ── Initialise everything ──────────────────────────────────────────────────
  Future<void> initialize() async {
    // 1. Set up flutter_local_notifications
    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    await _localNotifications.initialize(
      const InitializationSettings(
          android: androidSettings, iOS: iosSettings),
      onDidReceiveNotificationResponse: _onNotificationTap,
    );

    // Create Android notification channel
    const channel = AndroidNotificationChannel(
      'findit_channel',
      'FindIT Notifications',
      description: 'Lost & Found alerts',
      importance: Importance.high,
    );
    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);

    // 2. Request FCM permission
    await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    // 3. Show device notification for foreground FCM messages
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final notification = message.notification;
      if (notification != null) {
        _showLocalNotification(
          title: notification.title ?? 'FindIT MUBS',
          body: notification.body ?? '',
          payload: message.data['type'],
        );
      }
    });

    // 4. Handle notification tap when app is in background (not terminated)
    FirebaseMessaging.onMessageOpenedApp.listen((_) {});

    // 5. Check if app was opened from a terminated-state notification
    await _messaging.getInitialMessage();
  }

  // ── Save / refresh FCM token ───────────────────────────────────────────────
  Future<void> saveTokenForUser(String userId) async {
    try {
      final token = await _messaging.getToken();
      if (token != null) {
        await _firestore
            .collection(AppConstants.usersCollection)
            .doc(userId)
            .update({'fcmToken': token});
      }
      _messaging.onTokenRefresh.listen((newToken) {
        _firestore
            .collection(AppConstants.usersCollection)
            .doc(userId)
            .update({'fcmToken': newToken}).catchError((_) {});
      });
    } catch (e) {
      // ignore
    }
  }

  // ── Listen to Firestore notifications for this user ───────────────────────
  // Uses only a single equality filter (auto-indexed — no composite index
  // needed in Firebase Console). Timestamp filtering is done in code.
  void startListeningForUser(String userId) {
    _firestoreListener?.cancel();
    final listenStart = DateTime.now();
    final seen = <String>{};

    _firestoreListener = _firestore
        .collection(AppConstants.notificationsCollection)
        .where('userId', isEqualTo: userId)
        .snapshots()
        .listen((snapshot) {
      for (final change in snapshot.docChanges) {
        if (change.type != DocumentChangeType.added) continue;
        final docId = change.doc.id;
        if (seen.contains(docId)) continue;
        seen.add(docId);

        final data = change.doc.data();
        if (data == null) continue;

        // Skip docs that existed before this session started.
        // A null/pending server timestamp means it was just written — always alert.
        final ts = data['timestamp'];
        if (ts is Timestamp && ts.toDate().isBefore(listenStart)) continue;

        _showLocalNotification(
          title: data['title'] ?? 'FindIT MUBS',
          body: data['body'] ?? '',
          payload: docId,
        );
      }
    }, onError: (_) {});
  }

  void stopListening() {
    _firestoreListener?.cancel();
    _firestoreListener = null;
  }

  // ── Show a local device notification ──────────────────────────────────────
  Future<void> _showLocalNotification({
    required String title,
    required String body,
    String? payload,
  }) async {
    if (kIsWeb) {
      // flutter_local_notifications doesn't support web — show an in-app banner
      _showInAppBanner(title: title, body: body);
      return;
    }
    const androidDetails = AndroidNotificationDetails(
      'findit_channel',
      'FindIT Notifications',
      channelDescription: 'Lost & Found alerts',
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
    );
    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    await _localNotifications.show(
      _notificationId++,
      title,
      body,
      const NotificationDetails(android: androidDetails, iOS: iosDetails),
      payload: payload,
    );
  }

  void _showInAppBanner({required String title, required String body}) {
    // Import is resolved via the global key defined in main.dart
    // ignore: avoid_dynamic_calls
    try {
      final messenger = _scaffoldMessengerKey?.currentState;
      if (messenger == null) return;
      messenger.showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 5),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(12),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          backgroundColor: const Color(0xFF1E3A5F),
          content: Row(
            children: [
              const Icon(Icons.notifications, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.bold)),
                    Text(body,
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    } catch (_) {}
  }

  void _onNotificationTap(NotificationResponse response) {}

  // ── Mark a notification as read ───────────────────────────────────────────
  Future<void> markAsRead(String notificationId) async {
    try {
      await _firestore
          .collection(AppConstants.notificationsCollection)
          .doc(notificationId)
          .update({'isRead': true});
    } catch (e) {
      // ignore
    }
  }

  // ── Write notification records to Firestore ───────────────────────────────
  Future<void> _writeNotification({
    required String userId,
    required String title,
    required String body,
    String type = 'general',
    Map<String, dynamic> extra = const {},
  }) async {
    try {
      await _firestore.collection(AppConstants.notificationsCollection).add({
        'userId': userId,
        'title': title,
        'body': body,
        'type': type,
        'timestamp': FieldValue.serverTimestamp(),
        'isRead': false,
        ...extra,
      });
    } catch (e) {
      // ignore
    }
  }

  Future<void> notifyMatchingItem(String userId, String itemTitle) =>
      _writeNotification(
        userId: userId,
        title: 'Possible Match Found!',
        body: 'A similar item to "$itemTitle" has been posted.',
        type: 'match',
      );

  Future<void> notifyMatch(
          MatchModel match, String userId, String itemTitle) =>
      _writeNotification(
        userId: userId,
        title: 'Possible Match Found!',
        body:
            'A ${match.matchScore.toStringAsFixed(0)}% match found for "$itemTitle"',
        type: 'match',
        extra: {'matchId': match.id},
      );

  Future<void> notifyClaim(
          String userId, String itemTitle, String claimantName) =>
      _writeNotification(
        userId: userId,
        title: 'New Claim Request',
        body: '$claimantName has claimed "$itemTitle"',
        type: 'claim',
      );

  Future<void> notifyClaimVerified(
          String userId, String itemTitle, bool approved) =>
      _writeNotification(
        userId: userId,
        title: approved ? 'Claim Approved' : 'Claim Rejected',
        body: approved
            ? 'Your claim for "$itemTitle" has been approved!'
            : 'Your claim for "$itemTitle" was not approved.',
        type: 'claim_status',
      );

  Future<void> notifyItemResolved(
          String userId, String itemTitle, String resolvedByName) =>
      _writeNotification(
        userId: userId,
        title: 'Your Item Was Resolved! 🎉',
        body: '$resolvedByName has marked "$itemTitle" as recovered.',
        type: 'resolved',
      );

  Future<void> notifyItemFound(
          String userId, String itemTitle, String finderName) =>
      _writeNotification(
        userId: userId,
        title: 'Someone Found Your Item! 🔍',
        body:
            '$finderName says they found "$itemTitle". Open the app to chat with them.',
        type: 'item_found',
      );

  Future<void> notifyItemClaimed(
          String userId, String itemTitle, String claimerName) =>
      _writeNotification(
        userId: userId,
        title: 'Someone Recognises This Item! 🙋',
        body:
            '$claimerName thinks "$itemTitle" belongs to them. Open the app to chat.',
        type: 'item_claimed',
      );

  Future<void> notifyMessage(
          String userId, String senderName, String message) =>
      _writeNotification(
        userId: userId,
        title: 'New Message from $senderName',
        body: message.length > 50 ? '${message.substring(0, 50)}...' : message,
        type: 'message',
      );

  // ── Check for matching items ───────────────────────────────────────────────
  Future<void> checkForMatches(
      String itemId, String status, List<String> keywords) async {
    try {
      final oppositeStatus = status == AppConstants.statusLost
          ? AppConstants.statusFound
          : AppConstants.statusLost;

      final snapshot = await _firestore
          .collection(AppConstants.itemsCollection)
          .where('status', isEqualTo: oppositeStatus)
          .get();

      for (final doc in snapshot.docs) {
        final data = doc.data();
        final itemKeywords =
            (data['keywords'] as List?)?.map((e) => e.toString()).toList() ??
                [];
        final hasMatch =
            keywords.any((kw) => itemKeywords.contains(kw));
        if (hasMatch) {
          await notifyMatchingItem(
              data['userId'] ?? '', data['title'] ?? 'an item');
        }
      }
    } catch (e) {
      // ignore
    }
  }
}