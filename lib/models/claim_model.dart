class ClaimModel {
  final String id;
  final String itemId;
  final String claimantUserId;
  final String claimantUserName;
  final String itemOwnerId;
  final String status;
  final Map<String, String> verificationAnswers;
  final List<String> proofImageUrls;
  final DateTime createdAt;
  final DateTime? verifiedAt;
  final String? rejectionReason;

  ClaimModel({
    required this.id,
    required this.itemId,
    required this.claimantUserId,
    required this.claimantUserName,
    required this.itemOwnerId,
    this.status = 'pending',
    this.verificationAnswers = const {},
    this.proofImageUrls = const [],
    required this.createdAt,
    this.verifiedAt,
    this.rejectionReason,
  });

  factory ClaimModel.fromMap(Map<String, dynamic> map, String id) {
    return ClaimModel(
      id: id,
      itemId: map['itemId'] ?? '',
      claimantUserId: map['claimantUserId'] ?? '',
      claimantUserName: map['claimantUserName'] ?? '',
      itemOwnerId: map['itemOwnerId'] ?? '',
      status: map['status'] ?? 'pending',
      verificationAnswers: Map<String, String>.from(map['verificationAnswers'] ?? {}),
      proofImageUrls: List<String>.from(map['proofImageUrls'] ?? []),
      createdAt: map['createdAt']?.toDate() ?? DateTime.now(),
      verifiedAt: map['verifiedAt']?.toDate(),
      rejectionReason: map['rejectionReason'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'itemId': itemId,
      'claimantUserId': claimantUserId,
      'claimantUserName': claimantUserName,
      'itemOwnerId': itemOwnerId,
      'status': status,
      'verificationAnswers': verificationAnswers,
      'proofImageUrls': proofImageUrls,
      'createdAt': createdAt,
      'verifiedAt': verifiedAt,
      'rejectionReason': rejectionReason,
    };
  }

  ClaimModel copyWith({
    String? status,
    Map<String, String>? verificationAnswers,
    List<String>? proofImageUrls,
    DateTime? verifiedAt,
    String? rejectionReason,
  }) {
    return ClaimModel(
      id: id,
      itemId: itemId,
      claimantUserId: claimantUserId,
      claimantUserName: claimantUserName,
      itemOwnerId: itemOwnerId,
      status: status ?? this.status,
      verificationAnswers: verificationAnswers ?? this.verificationAnswers,
      proofImageUrls: proofImageUrls ?? this.proofImageUrls,
      createdAt: createdAt,
      verifiedAt: verifiedAt ?? this.verifiedAt,
      rejectionReason: rejectionReason ?? this.rejectionReason,
    );
  }
}
