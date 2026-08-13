import 'location_model.dart';

class ItemModel {
  final String id;
  final String userId;
  final String userName;
  final String title;
  final String description;
  final String status; // 'Lost' or 'Found'
  final String category;
  final String? location;
  final String? contactInfo;
  final String imageUrl;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final bool isResolved;
  final List<String> keywords;
  final LocationModel? geoLocation;
  final Map<String, String> verificationQuestions;
  final String? recoveryStatus;
  final String? claimId;

  ItemModel({
    required this.id,
    required this.userId,
    required this.userName,
    required this.title,
    required this.description,
    required this.status,
    required this.category,
    this.location,
    this.contactInfo,
    required this.imageUrl,
    required this.createdAt,
    this.updatedAt,
    this.isResolved = false,
    this.keywords = const [],
    this.geoLocation,
    this.verificationQuestions = const {},
    this.recoveryStatus,
    this.claimId,
  });

  static String _resolveImageUrl(Map<String, dynamic> map) {
    final url = (map['imageUrl'] as String?) ?? '';
    if (url.isNotEmpty) return url;
    final b64 = (map['imageBase64'] as String?) ?? '';
    if (b64.isNotEmpty) return 'data:image/jpeg;base64,$b64';
    return '';
  }

  factory ItemModel.fromMap(Map<String, dynamic> map, String id) {
    return ItemModel(
      id: id,
      userId: map['userId'] ?? '',
      userName: map['userName'] ?? '',
      title: map['title'] ?? '',
      description: map['description'] ?? '',
      status: map['status'] ?? '',
      category: map['category'] ?? '',
      location: map['location'],
      contactInfo: map['contactInfo'],
      imageUrl: _resolveImageUrl(map),
      createdAt: map['createdAt']?.toDate() ?? DateTime.now(),
      updatedAt: map['updatedAt']?.toDate(),
      isResolved: map['isResolved'] ?? false,
      keywords: (map['keywords'] as List?)?.map((e) => e.toString()).toList() ?? [],
      geoLocation: () {
        try {
          return map['geoLocation'] != null
              ? LocationModel.fromMap(map['geoLocation'] as Map<String, dynamic>)
              : null;
        } catch (_) {
          return null;
        }
      }(),
      verificationQuestions: (map['verificationQuestions'] as Map?)?.map(
            (k, v) => MapEntry(k.toString(), v?.toString() ?? ''),
          ) ?? {},
      recoveryStatus: map['recoveryStatus'],
      claimId: map['claimId'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'userName': userName,
      'title': title,
      'description': description,
      'status': status,
      'category': category,
      'location': location,
      'contactInfo': contactInfo,
      'imageUrl': imageUrl,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
      'isResolved': isResolved,
      'keywords': keywords,
      'geoLocation': geoLocation?.toMap(),
      'verificationQuestions': verificationQuestions,
      'recoveryStatus': recoveryStatus,
      'claimId': claimId,
    };
  }

  ItemModel copyWith({
    String? userId,
    String? userName,
    String? title,
    String? description,
    String? status,
    String? category,
    String? location,
    String? contactInfo,
    String? imageUrl,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isResolved,
    List<String>? keywords,
    LocationModel? geoLocation,
    Map<String, String>? verificationQuestions,
    String? recoveryStatus,
    String? claimId,
  }) {
    return ItemModel(
      id: id,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      title: title ?? this.title,
      description: description ?? this.description,
      status: status ?? this.status,
      category: category ?? this.category,
      location: location ?? this.location,
      contactInfo: contactInfo ?? this.contactInfo,
      imageUrl: imageUrl ?? this.imageUrl,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isResolved: isResolved ?? this.isResolved,
      keywords: keywords ?? this.keywords,
      geoLocation: geoLocation ?? this.geoLocation,
      verificationQuestions: verificationQuestions ?? this.verificationQuestions,
      recoveryStatus: recoveryStatus ?? this.recoveryStatus,
      claimId: claimId ?? this.claimId,
    );
  }
}