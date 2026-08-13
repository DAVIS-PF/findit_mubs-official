import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import '../models/location_model.dart';

class LocationService {
  // ── Permission check ───────────────────────────────────────────────────────
  // Returns true when the caller may proceed to get a position.
  // Returns false when service is off or permission is denied.
  // Throws [LocationPermissionDeniedException] when permanently denied so the
  // caller can direct the user to app settings.
  Future<bool> checkPermissions() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return false;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return false;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw const LocationPermissionDeniedException();
    }

    return true;
  }

  // ── Get current position ───────────────────────────────────────────────────
  // Permissions MUST already be verified by the caller (no double-check).
  // Falls back to last-known position when GPS is slow.
  Future<LocationModel?> getCurrentLocation() async {
    Position? position;

    try {
      position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 15),
      );
    } catch (_) {
      // GPS timeout or unavailable — try last known position as fallback
      try {
        position = await Geolocator.getLastKnownPosition();
      } catch (_) {}
    }

    if (position == null) return null;

    final address = await _addressFromPosition(position);

    return LocationModel(
      latitude: position.latitude,
      longitude: position.longitude,
      address: address,
      placeName: null,
      timestamp: DateTime.now(),
    );
  }

  // ── Reverse geocode a position into a human-readable address ──────────────
  Future<String?> _addressFromPosition(Position position) async {
    if (kIsWeb) return null;
    try {
      final marks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      ).timeout(const Duration(seconds: 8));

      if (marks.isEmpty) return null;
      return _buildAddress(marks.first);
    } catch (_) {
      return null;
    }
  }

  // Build a clean address string — skip null/empty parts.
  String? _buildAddress(Placemark place) {
    final parts = <String>[
      if (_notEmpty(place.name)) place.name!,
      if (_notEmpty(place.street) && place.street != place.name)
        place.street!,
      if (_notEmpty(place.subLocality)) place.subLocality!,
      if (_notEmpty(place.locality)) place.locality!,
      if (_notEmpty(place.administrativeArea)) place.administrativeArea!,
      if (_notEmpty(place.country)) place.country!,
    ];

    if (parts.isEmpty) return null;
    // Keep the 3 most relevant parts to stay concise
    return parts.take(3).join(', ');
  }

  bool _notEmpty(String? s) => s != null && s.trim().isNotEmpty;

  // ── Reverse geocode by coordinates (public helper) ────────────────────────
  Future<String?> getAddressFromCoordinates(
    double latitude,
    double longitude,
  ) async {
    if (kIsWeb) return null;
    try {
      final marks = await placemarkFromCoordinates(latitude, longitude)
          .timeout(const Duration(seconds: 8));
      if (marks.isEmpty) return null;
      return _buildAddress(marks.first);
    } catch (_) {
      return null;
    }
  }

  // ── Distance utilities ────────────────────────────────────────────────────
  double calculateDistance(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) =>
      Geolocator.distanceBetween(lat1, lon1, lat2, lon2);

  String formatDistance(double distanceInMeters) {
    if (distanceInMeters < 1000) {
      return '${distanceInMeters.toStringAsFixed(0)} m';
    }
    return '${(distanceInMeters / 1000).toStringAsFixed(1)} km';
  }

  bool isNearby(
    LocationModel location1,
    LocationModel location2, {
    double radiusInMeters = 1000,
  }) {
    final distance = calculateDistance(
      location1.latitude,
      location1.longitude,
      location2.latitude,
      location2.longitude,
    );
    return distance <= radiusInMeters;
  }
}

// Thrown when the user has permanently denied location permission.
class LocationPermissionDeniedException implements Exception {
  const LocationPermissionDeniedException();

  @override
  String toString() => 'Location permission is permanently denied.';
}
