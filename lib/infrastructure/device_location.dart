import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'web_bridge.dart';

typedef DeviceLocation = ({double latitude, double longitude, double accuracy});

/// One-shot device position for Qibla and settlement lookup.
///
/// Throws [StateError] with a user-facing (untranslated Russian) message
/// when location is off, denied or unavailable.
Future<DeviceLocation> currentDeviceLocation() async {
  if (kIsWeb) {
    // Prefer browser geolocation through the PWA bridge (clear errors/HTTPS).
    try {
      final pos = await WebBridge.getPosition();
      return (latitude: pos.lat, longitude: pos.lng, accuracy: pos.accuracy);
    } catch (e) {
      if (e is String) throw StateError(e);
      // Bridge missing: fall through to Geolocator.
    }
  }
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw StateError('Включите геолокацию');
  }
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  if (permission == LocationPermission.denied ||
      permission == LocationPermission.deniedForever) {
    throw StateError('Разрешите геолокацию в настройках');
  }
  final result = await Geolocator.getCurrentPosition(
    locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.medium,
      timeLimit: Duration(seconds: 20),
    ),
  );
  return (
    latitude: result.latitude,
    longitude: result.longitude,
    accuracy: result.accuracy,
  );
}
