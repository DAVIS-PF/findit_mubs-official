class ReputationModel {
  final String userId;
  final int trustScore;
  final int successfulReturns;
  final int successfulClaims;
  final int totalReports;
  final int verifiedClaims;
  final int rejectedClaims;
  final List<FeedbackModel> recentFeedback;
  final DateTime lastUpdated;

  ReputationModel({
    required this.userId,
    this.trustScore = 0,
    this.successfulReturns = 0,
    this.successfulClaims = 0,
    this.totalReports = 0,
    this.verifiedClaims = 0,
    this.rejectedClaims = 0,
    this.recentFeedback = const [],
    required this.lastUpdated,
  });

  factory ReputationModel.fromMap(Map<String, dynamic> map, String userId) {
    return ReputationModel(
      userId: userId,
      trustScore: map['trustScore'] ?? 0,
      successfulReturns: map['successfulReturns'] ?? 0,
      successfulClaims: map['successfulClaims'] ?? 0,
      totalReports: map['totalReports'] ?? 0,
      verifiedClaims: map['verifiedClaims'] ?? 0,
      rejectedClaims: map['rejectedClaims'] ?? 0,
      recentFeedback: (map['recentFeedback'] as List<dynamic>?)
              ?.map((f) => FeedbackModel.fromMap(f))
              .toList() ??
          [],
      lastUpdated: map['lastUpdated']?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'trustScore': trustScore,
      'successfulReturns': successfulReturns,
      'successfulClaims': successfulClaims,
      'totalReports': totalReports,
      'verifiedClaims': verifiedClaims,
      'rejectedClaims': rejectedClaims,
      'recentFeedback': recentFeedback.map((f) => f.toMap()).toList(),
      'lastUpdated': lastUpdated,
    };
  }

  String get reputationLevel {
    if (trustScore >= 90) return 'Excellent';
    if (trustScore >= 70) return 'Very Good';
    if (trustScore >= 50) return 'Good';
    if (trustScore >= 30) return 'Fair';
    return 'New User';
  }

  ReputationModel copyWith({
    int? trustScore,
    int? successfulReturns,
    int? successfulClaims,
    int? totalReports,
    int? verifiedClaims,
    int? rejectedClaims,
    List<FeedbackModel>? recentFeedback,
    DateTime? lastUpdated,
  }) {
    return ReputationModel(
      userId: userId,
      trustScore: trustScore ?? this.trustScore,
      successfulReturns: successfulReturns ?? this.successfulReturns,
      successfulClaims: successfulClaims ?? this.successfulClaims,
      totalReports: totalReports ?? this.totalReports,
      verifiedClaims: verifiedClaims ?? this.verifiedClaims,
      rejectedClaims: rejectedClaims ?? this.rejectedClaims,
      recentFeedback: recentFeedback ?? this.recentFeedback,
      lastUpdated: lastUpdated ?? this.lastUpdated,
    );
  }
}

class FeedbackModel {
  final String fromUserId;
  final String fromUserName;
  final int rating;
  final String comment;
  final DateTime timestamp;

  FeedbackModel({
    required this.fromUserId,
    required this.fromUserName,
    required this.rating,
    required this.comment,
    required this.timestamp,
  });

  factory FeedbackModel.fromMap(Map<String, dynamic> map) {
    return FeedbackModel(
      fromUserId: map['fromUserId'] ?? '',
      fromUserName: map['fromUserName'] ?? '',
      rating: map['rating'] ?? 0,
      comment: map['comment'] ?? '',
      timestamp: map['timestamp']?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'fromUserId': fromUserId,
      'fromUserName': fromUserName,
      'rating': rating,
      'comment': comment,
      'timestamp': timestamp,
    };
  }
}
