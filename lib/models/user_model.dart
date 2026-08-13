class UserModel {
  final String uid;
  final String email;
  final String displayName;
  final String? photoUrl;
  final String? phoneNumber;
  final DateTime createdAt;
  final List<String> reportedItems;
  final List<String> savedItems;
  final int trustScore;
  final int successfulReturns;
  final int successfulClaims;
  final String? fcmToken;

  UserModel({
    required this.uid,
    required this.email,
    required this.displayName,
    this.photoUrl,
    this.phoneNumber,
    required this.createdAt,
    this.reportedItems = const [],
    this.savedItems = const [],
    this.trustScore = 0,
    this.successfulReturns = 0,
    this.successfulClaims = 0,
    this.fcmToken,
  });

  factory UserModel.fromMap(Map<String, dynamic> map, String uid) {
    return UserModel(
      uid: uid,
      email: map['email'] ?? '',
      displayName: map['displayName'] ?? '',
      photoUrl: map['photoUrl'],
      phoneNumber: map['phoneNumber'],
      createdAt: map['createdAt']?.toDate() ?? DateTime.now(),
      reportedItems: List<String>.from(map['reportedItems'] ?? []),
      savedItems: List<String>.from(map['savedItems'] ?? []),
      trustScore: map['trustScore'] ?? 0,
      successfulReturns: map['successfulReturns'] ?? 0,
      successfulClaims: map['successfulClaims'] ?? 0,
      fcmToken: map['fcmToken'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'email': email,
      'displayName': displayName,
      'photoUrl': photoUrl,
      'phoneNumber': phoneNumber,
      'createdAt': createdAt,
      'reportedItems': reportedItems,
      'savedItems': savedItems,
      'trustScore': trustScore,
      'successfulReturns': successfulReturns,
      'successfulClaims': successfulClaims,
      'fcmToken': fcmToken,
    };
  }

  UserModel copyWith({
    String? email,
    String? displayName,
    String? photoUrl,
    String? phoneNumber,
    DateTime? createdAt,
    List<String>? reportedItems,
    List<String>? savedItems,
    int? trustScore,
    int? successfulReturns,
    int? successfulClaims,
    String? fcmToken,
  }) {
    return UserModel(
      uid: uid,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      photoUrl: photoUrl ?? this.photoUrl,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      createdAt: createdAt ?? this.createdAt,
      reportedItems: reportedItems ?? this.reportedItems,
      savedItems: savedItems ?? this.savedItems,
      trustScore: trustScore ?? this.trustScore,
      successfulReturns: successfulReturns ?? this.successfulReturns,
      successfulClaims: successfulClaims ?? this.successfulClaims,
      fcmToken: fcmToken ?? this.fcmToken,
    );
  }

  String get reputationLevel {
    if (trustScore >= 90) return 'Excellent';
    if (trustScore >= 70) return 'Very Good';
    if (trustScore >= 50) return 'Good';
    if (trustScore >= 30) return 'Fair';
    return 'New User';
  }
}