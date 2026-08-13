class MatchModel {
  final String id;
  final String lostItemId;
  final String foundItemId;
  final String lostItemUserId;
  final String foundItemUserId;
  final double matchScore;
  final List<String> matchedKeywords;
  final DateTime createdAt;
  final String status;
  final bool notificationSent;

  MatchModel({
    required this.id,
    required this.lostItemId,
    required this.foundItemId,
    required this.lostItemUserId,
    required this.foundItemUserId,
    required this.matchScore,
    required this.matchedKeywords,
    required this.createdAt,
    this.status = 'pending',
    this.notificationSent = false,
  });

  factory MatchModel.fromMap(Map<String, dynamic> map, String id) {
    return MatchModel(
      id: id,
      lostItemId: map['lostItemId'] ?? '',
      foundItemId: map['foundItemId'] ?? '',
      lostItemUserId: map['lostItemUserId'] ?? '',
      foundItemUserId: map['foundItemUserId'] ?? '',
      matchScore: map['matchScore']?.toDouble() ?? 0.0,
      matchedKeywords: List<String>.from(map['matchedKeywords'] ?? []),
      createdAt: map['createdAt']?.toDate() ?? DateTime.now(),
      status: map['status'] ?? 'pending',
      notificationSent: map['notificationSent'] ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'lostItemId': lostItemId,
      'foundItemId': foundItemId,
      'lostItemUserId': lostItemUserId,
      'foundItemUserId': foundItemUserId,
      'matchScore': matchScore,
      'matchedKeywords': matchedKeywords,
      'createdAt': createdAt,
      'status': status,
      'notificationSent': notificationSent,
    };
  }

  MatchModel copyWith({
    String? status,
    bool? notificationSent,
  }) {
    return MatchModel(
      id: id,
      lostItemId: lostItemId,
      foundItemId: foundItemId,
      lostItemUserId: lostItemUserId,
      foundItemUserId: foundItemUserId,
      matchScore: matchScore,
      matchedKeywords: matchedKeywords,
      createdAt: createdAt,
      status: status ?? this.status,
      notificationSent: notificationSent ?? this.notificationSent,
    );
  }
}
