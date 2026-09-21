import 'dart:io';
import 'package:geolocator/geolocator.dart';

class AttendanceMobileService {
  /// Mendapatkan lokasi dengan pengecekan GPS yang aman
  static Future<Map<String, dynamic>> getCurrentLocationWithSecurity() async {
    try {
      // Cek permission
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.deniedForever) {
        throw Exception('Lokasi permission ditolak secara permanen');
      }

      // Ambil lokasi perangkat
      final Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );

      return {
        'latitude': position.latitude,
        'longitude': position.longitude,
        'accuracy': position.accuracy,
        'altitude': position.altitude,
        'address_text': '${position.latitude}, ${position.longitude}',
      };
    } catch (e) {
      rethrow;
    }
  }
}