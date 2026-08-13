import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/item_model.dart';
import '../models/user_model.dart';
import '../models/location_model.dart';

class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  factory DatabaseService() => _instance;
  DatabaseService._internal();

  static Database? _database;

  Future<Database?> get database async {
    if (kIsWeb) return null;
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'findit_mubs.db');
    return await openDatabase(
      path,
      version: 1,
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE items (
        id TEXT PRIMARY KEY,
        userId TEXT NOT NULL,
        userName TEXT NOT NULL,
        title TEXT NOT NULL,
        description TEXT NOT NULL,
        status TEXT NOT NULL,
        category TEXT NOT NULL,
        location TEXT,
        contactInfo TEXT,
        imageUrl TEXT NOT NULL,
        createdAt TEXT NOT NULL,
        updatedAt TEXT,
        isResolved INTEGER NOT NULL DEFAULT 0,
        keywords TEXT NOT NULL DEFAULT '[]',
        geoLocation TEXT,
        verificationQuestions TEXT NOT NULL DEFAULT '{}',
        recoveryStatus TEXT,
        claimId TEXT,
        syncedAt TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE users (
        uid TEXT PRIMARY KEY,
        email TEXT NOT NULL,
        displayName TEXT NOT NULL,
        photoUrl TEXT,
        phoneNumber TEXT,
        createdAt TEXT NOT NULL,
        reportedItems TEXT NOT NULL DEFAULT '[]',
        savedItems TEXT NOT NULL DEFAULT '[]',
        trustScore INTEGER NOT NULL DEFAULT 0,
        successfulReturns INTEGER NOT NULL DEFAULT 0,
        successfulClaims INTEGER NOT NULL DEFAULT 0,
        fcmToken TEXT
      )
    ''');
  }

  // ─── ITEMS ──────────────────────────────────────────────────────────────────

  Future<void> insertOrUpdateItem(ItemModel item) async {
    if (kIsWeb) return;
    final db = await database;
    await db!.insert(
      'items',
      _itemToRow(item),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> insertOrUpdateItems(List<ItemModel> items) async {
    if (kIsWeb) return;
    final db = await database;
    final batch = db!.batch();
    for (final item in items) {
      batch.insert(
        'items',
        _itemToRow(item),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<List<ItemModel>> getAllItems() async {
    if (kIsWeb) return [];
    final db = await database;
    final rows = await db!.query('items', orderBy: 'createdAt DESC');
    return rows.map(_rowToItem).toList();
  }

  Future<List<ItemModel>> getItemsByUserId(String userId) async {
    if (kIsWeb) return [];
    final db = await database;
    final rows = await db!.query(
      'items',
      where: 'userId = ?',
      whereArgs: [userId],
      orderBy: 'createdAt DESC',
    );
    return rows.map(_rowToItem).toList();
  }

  Future<void> deleteItem(String itemId) async {
    if (kIsWeb) return;
    final db = await database;
    await db!.delete('items', where: 'id = ?', whereArgs: [itemId]);
  }

  // ─── USERS ──────────────────────────────────────────────────────────────────

  Future<void> insertOrUpdateUser(UserModel user) async {
    if (kIsWeb) return;
    final db = await database;
    await db!.insert(
      'users',
      _userToRow(user),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<UserModel?> getUser(String uid) async {
    if (kIsWeb) return null;
    final db = await database;
    final rows = await db!.query('users', where: 'uid = ?', whereArgs: [uid]);
    if (rows.isEmpty) return null;
    return _rowToUser(rows.first);
  }

  // ─── SERIALIZATION HELPERS ──────────────────────────────────────────────────

  Map<String, dynamic> _itemToRow(ItemModel item) {
    return {
      'id': item.id,
      'userId': item.userId,
      'userName': item.userName,
      'title': item.title,
      'description': item.description,
      'status': item.status,
      'category': item.category,
      'location': item.location,
      'contactInfo': item.contactInfo,
      'imageUrl': item.imageUrl,
      'createdAt': item.createdAt.toIso8601String(),
      'updatedAt': item.updatedAt?.toIso8601String(),
      'isResolved': item.isResolved ? 1 : 0,
      'keywords': jsonEncode(item.keywords),
      'geoLocation': item.geoLocation != null
          ? jsonEncode(_locationToJson(item.geoLocation!))
          : null,
      'verificationQuestions': jsonEncode(item.verificationQuestions),
      'recoveryStatus': item.recoveryStatus,
      'claimId': item.claimId,
      'syncedAt': DateTime.now().toIso8601String(),
    };
  }

  ItemModel _rowToItem(Map<String, dynamic> row) {
    final geoJson = row['geoLocation'] as String?;
    return ItemModel(
      id: row['id'] as String,
      userId: row['userId'] as String,
      userName: row['userName'] as String,
      title: row['title'] as String,
      description: row['description'] as String,
      status: row['status'] as String,
      category: row['category'] as String,
      location: row['location'] as String?,
      contactInfo: row['contactInfo'] as String?,
      imageUrl: row['imageUrl'] as String,
      createdAt: DateTime.parse(row['createdAt'] as String),
      updatedAt: row['updatedAt'] != null
          ? DateTime.parse(row['updatedAt'] as String)
          : null,
      isResolved: (row['isResolved'] as int) == 1,
      keywords: List<String>.from(
        jsonDecode(row['keywords'] as String) as List,
      ),
      geoLocation: geoJson != null
          ? _locationFromJson(jsonDecode(geoJson) as Map<String, dynamic>)
          : null,
      verificationQuestions: Map<String, String>.from(
        jsonDecode(row['verificationQuestions'] as String) as Map,
      ),
      recoveryStatus: row['recoveryStatus'] as String?,
      claimId: row['claimId'] as String?,
    );
  }

  Map<String, dynamic> _locationToJson(LocationModel loc) {
    return {
      'latitude': loc.latitude,
      'longitude': loc.longitude,
      'address': loc.address,
      'placeName': loc.placeName,
      'timestamp': loc.timestamp.toIso8601String(),
    };
  }

  LocationModel _locationFromJson(Map<String, dynamic> map) {
    return LocationModel(
      latitude: (map['latitude'] as num).toDouble(),
      longitude: (map['longitude'] as num).toDouble(),
      address: map['address'] as String?,
      placeName: map['placeName'] as String?,
      timestamp: map['timestamp'] != null
          ? DateTime.parse(map['timestamp'] as String)
          : DateTime.now(),
    );
  }

  Map<String, dynamic> _userToRow(UserModel user) {
    return {
      'uid': user.uid,
      'email': user.email,
      'displayName': user.displayName,
      'photoUrl': user.photoUrl,
      'phoneNumber': user.phoneNumber,
      'createdAt': user.createdAt.toIso8601String(),
      'reportedItems': jsonEncode(user.reportedItems),
      'savedItems': jsonEncode(user.savedItems),
      'trustScore': user.trustScore,
      'successfulReturns': user.successfulReturns,
      'successfulClaims': user.successfulClaims,
      'fcmToken': user.fcmToken,
    };
  }

  UserModel _rowToUser(Map<String, dynamic> row) {
    return UserModel(
      uid: row['uid'] as String,
      email: row['email'] as String,
      displayName: row['displayName'] as String,
      photoUrl: row['photoUrl'] as String?,
      phoneNumber: row['phoneNumber'] as String?,
      createdAt: DateTime.parse(row['createdAt'] as String),
      reportedItems: List<String>.from(
        jsonDecode(row['reportedItems'] as String) as List,
      ),
      savedItems: List<String>.from(
        jsonDecode(row['savedItems'] as String) as List,
      ),
      trustScore: row['trustScore'] as int,
      successfulReturns: row['successfulReturns'] as int,
      successfulClaims: row['successfulClaims'] as int,
      fcmToken: row['fcmToken'] as String?,
    );
  }
}
