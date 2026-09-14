import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/constants/app_constants.dart';
import '../../core/network/api_service.dart';

class ScanQrScreen extends StatefulWidget {
  final Map<String, dynamic> userData;

  const ScanQrScreen({super.key, required this.userData});

  @override
  State<ScanQrScreen> createState() => _ScanQrScreenState();
}

class _ScanQrScreenState extends State<ScanQrScreen> {
  final ApiService _apiService = ApiService();
  final ImagePicker _picker = ImagePicker();
  bool _isProcessing = false;
  MobileScannerController cameraController = MobileScannerController();

  // 1. Fungsi Mengambil Lokasi GPS Presisi Tinggi + Anti Fake GPS Check
  Future<Position> _getCurrentLocation() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception('Layanan GPS di perangkat scanner belum aktif. Mohon aktifkan GPS.');
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw Exception('Izin lokasi ditolak. Perangkat butuh GPS untuk validasi radius.');
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw Exception('Izin lokasi ditolak permanen. Aktifkan izin lokasi via Pengaturan HP.');
    }

    // Mengambil posisi dengan presisi tinggi
    Position position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.best,
        timeLimit: Duration(seconds: 10),
      ),
    );

    // Filter deviasi sinyal indoor
    if (position.accuracy > 40.0) {
      await Future.delayed(const Duration(milliseconds: 600));
      position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.bestForNavigation,
        ),
      );
    }

    // PROTEKSI ANTI-SPOOFING: Deteksi Penggunaan Fake GPS / Mock Location
    if (position.isMocked) {
      throw Exception('Sistem mendeteksi penggunaan Fake GPS! Harap matikan aplikasi pemalsu lokasi.');
    }

    return position;
  }

  // 2. Fungsi Memproses Hasil Scan QR + GPS Radius + Selfie + Send Backend
  Future<void> _processStudentCheckIn(String rawQrValue) async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);

    try {
      // 2.1. Validasi Format & Parse Data QR Code Siswa
      Map<String, dynamic> studentData = {};
      try {
        final decoded = jsonDecode(rawQrValue);
        if (decoded is Map<String, dynamic>) {
          studentData = decoded;
        } else if (decoded is List && decoded.isNotEmpty) {
          final firstItem = decoded.first;
          studentData = firstItem is Map
              ? Map<String, dynamic>.from(firstItem)
              : {'user_id': int.tryParse(firstItem.toString()) ?? 1};
        } else {
          studentData = {'user_id': int.tryParse(rawQrValue) ?? 1};
        }
      } catch (_) {
        studentData = {'user_id': int.tryParse(rawQrValue) ?? 1};
      }

      dynamic rawId = studentData['user_id'] ?? studentData['id'] ?? 1;
      int studentId = int.tryParse(rawId.toString()) ?? 1;

      // 2.2. Ambil Posisi GPS Perangkat + Cek Fake GPS
      Position position = await _getCurrentLocation().timeout(
        const Duration(seconds: 10),
        onTimeout: () => throw Exception('Sinyal GPS lemah di dalam ruangan. Pastikan dekat jendela/pintu.'),
      );

      // 2.3. Hitung Jarak Mentah (Raw Distance) Perangkat ke SMKN 74
      double rawDistance = Geolocator.distanceBetween(
        position.latitude,
        position.longitude,
        AppConstants.schoolLat,
        AppConstants.schoolLng,
      );

      // 2.4. FORMULA TOLERANSI DEVIASI INDOOR (RADIUS 120M)
      double gpsAccuracy = position.accuracy;
      double effectiveDistance = rawDistance;

      // Jika jarak fisik sedikit melewati 120m akibat interferensi tembok/atap indoor,
      // tetapi dikompensasi oleh margin akurasi HP, sistem mengizinkan absensi.
      if (rawDistance > AppConstants.maxRadiusMeters &&
          (rawDistance - gpsAccuracy) <= AppConstants.maxRadiusMeters) {
        effectiveDistance = AppConstants.maxRadiusMeters - 1.0; // Masuk ke batas radius toleransi
      }

      // Validasi Radius Rigit
      if (effectiveDistance > AppConstants.maxRadiusMeters) {
        throw Exception(
          'Absen Tertolak! Posisi Anda ${rawDistance.round()}m di luar radius SMKN 74 Jakarta (Maksimal ${AppConstants.maxRadiusMeters.toInt()} meter).',
        );
      }

      // 2.5. Ambil Foto Selfie Siswa (Kompresi Ringan 50% & Width 800px)
      final XFile? photo = await _picker.pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.front,
        imageQuality: 50,
        maxWidth: 800,
      );

      if (photo == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Absensi Dibatalkan! Foto selfie wajib diambil sebagai bukti.'),
              backgroundColor: Colors.orangeAccent,
            ),
          );
        }
        return;
      }

      File selfieFile = File(photo.path);

      // 2.6. Kirim Payload ke Backend Node.js
      final response = await _apiService.checkIn(
        userId: studentId,
        latitude: position.latitude,
        longitude: position.longitude,
        distanceMeters: effectiveDistance,
        deviceId: 'SCANNER_DEVICE_APP',
        selfieFile: selfieFile,
      );

      if (mounted && response.data['success'] == true) {
        _showSuccessDialog(); // Tampilkan Pop-Up Ceklis SweetAlert
      }
    } catch (e) {
      if (mounted) {
        _showErrorDialog(e.toString().replaceAll('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  // 3. Pop-Up SweetAlert Ceklis Berhasil (Minimalis Tanpa Detail Text)
  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Icon Ceklis Hijau Bergaya SweetAlert
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.green.shade400, width: 3),
                ),
                child: Icon(
                  Icons.check_rounded,
                  color: Colors.green.shade600,
                  size: 48,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Berhasil Absen',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green.shade600,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    elevation: 0,
                  ),
                  onPressed: () {
                    Navigator.pop(context); // Tutup Dialog
                    cameraController.start(); // Rescan Otomatis
                  },
                  child: const Text(
                    'OK',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // 4. Pop-Up Dialog Error / Gagal Absen
  void _showErrorDialog(String errorMessage) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.error_rounded, color: Colors.redAccent, size: 28),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Gagal Absen',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Text(errorMessage, style: const TextStyle(fontSize: 14)),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              Navigator.pop(context);
              cameraController.start();
            },
            child: const Text('Scan Berikutnya', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    cameraController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scanner QR Absensi Siswa', style: TextStyle(color: Colors.white, fontSize: 18)),
        backgroundColor: const Color(0xFF1E3A8A),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Stack(
        children: [
          // 1. Kamera Scanner QR Code
          MobileScanner(
            controller: cameraController,
            onDetect: (capture) {
              final List<Barcode> barcodes = capture.barcodes;
              for (final barcode in barcodes) {
                if (barcode.rawValue != null && !_isProcessing) {
                  cameraController.stop();
                  _processStudentCheckIn(barcode.rawValue!);
                  break;
                }
              }
            },
          ),

          // 2. Bingkai Petunjuk Area Scan
          Center(
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.amber, width: 3),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: EdgeInsets.all(8.0),
                  child: Text(
                    'Arahkan Kamera ke QR Siswa',
                    style: TextStyle(
                      color: Colors.white,
                      backgroundColor: Colors.black54,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ),
          ),

          // 3. Indicator Loading Status Processing
          if (_isProcessing)
            Container(
              color: Colors.black54,
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: Colors.white),
                    SizedBox(height: 16),
                    Text(
                      'Memproses Presensi...',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}