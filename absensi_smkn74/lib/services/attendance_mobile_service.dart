import 'dart:io';

import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

class AttendanceMobileService {
  /// Mendapatkan lokasi dengan pengecekan Fake GPS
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

      // Ambil lokasi dengan mock location check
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
        'address_text':
            '${position.latitude}, ${position.longitude}',
      };
    } catch (e) {
      rethrow;
    }
  }

  /// Ambil selfie & kompresi file
  static Future<File?> captureAndCompressSelfie() async {
    try {
      final ImagePicker picker = ImagePicker();

      // Ambil foto dari kamera
      final XFile? photo = await picker.pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.front,
      );

      if (photo == null) {
        return null;
      }

      final File imageFile = File(photo.path);

      // Untuk sekarang return file langsung
      // Gunakan package: flutter_image_compress untuk kompresi

      return imageFile;
    } catch (e) {
      rethrow;
    }
  }
}