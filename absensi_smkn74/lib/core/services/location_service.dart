import 'package:geolocator/geolocator.dart';
import '../constants/app_constants.dart';

class LocationService {
  // 1. Cek & Minta Izin GPS
  Future<Position> getCurrentLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return Future.error('Layanan GPS di HP kamu belum aktif.');
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return Future.error('Izin lokasi ditolak.');
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return Future.error('Izin lokasi ditolak secara permanen. Harap aktifkan di Pengaturan HP.');
    }

    // Ambil posisi akurasi tinggi
    return await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
      ),
    );
  }

  // 2. Hitung Jarak ke Sekolah (dalam meter)
  double calculateDistance(double userLat, double userLng) {
    return Geolocator.distanceBetween(
      userLat,
      userLng,
      AppConstants.schoolLat,
      AppConstants.schoolLng,
    );
  }

  // 3. Validasi Apakah Berada di Dalam Radius (<= 50 meter)
  bool isWithinRadius(double userLat, double userLng) {
    double distance = calculateDistance(userLat, userLng);
    return distance <= AppConstants.maxRadiusMeters;
  }
}