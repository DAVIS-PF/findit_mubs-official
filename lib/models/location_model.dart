import 'dart:math' as math;

class LocationModel {
  final double latitude;
  final double longitude;
  final String? address;
  final String? placeName;
  final DateTime timestamp;

  LocationModel({
    required this.latitude,
    required this.longitude,
    this.address,
    this.placeName,
    required this.timestamp,
  });

  factory LocationModel.fromMap(Map<String, dynamic> map) {
    return LocationModel(
      latitude: map['latitude']?.toDouble() ?? 0.0,
      longitude: map['longitude']?.toDouble() ?? 0.0,
      address: map['address'],
      placeName: map['placeName'],
      timestamp: () {
        final t = map['timestamp'];
        if (t == null) return DateTime.now();
        try { return t.toDate() as DateTime; } catch (_) {}
        if (t is String) try { return DateTime.parse(t); } catch (_) {}
        return DateTime.now();
      }(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'latitude': latitude,
      'longitude': longitude,
      'address': address,
      'placeName': placeName,
      'timestamp': timestamp,
    };
  }

  // Haversine formula — returns distance in metres
  double distanceTo(LocationModel other) {
    const double earthRadius = 6371000;
    final double lat1 = latitude * math.pi / 180;
    final double lat2 = other.latitude * math.pi / 180;
    final double dLat = (other.latitude - latitude) * math.pi / 180;
    final double dLon = (other.longitude - longitude) * math.pi / 180;

    final double a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1) * math.cos(lat2) *
        math.sin(dLon / 2) * math.sin(dLon / 2);
    final double c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));

    return earthRadius * c;
  }

  String get displayAddress {
    if (address != null && address!.isNotEmpty) return address!;
    if (placeName != null && placeName!.isNotEmpty) return placeName!;
    return 'Lat: ${latitude.toStringAsFixed(5)}, Lon: ${longitude.toStringAsFixed(5)}';
  }
}
