import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:geolocator/geolocator.dart';
import '../../core/constants/app_constants.dart';
import '../../core/network/api_service.dart';

class ScanQrScreen extends StatefulWidget {
  final Map<String, dynamic> userData;
  final bool isCheckOut; // PARAMETER: Penanda apakah ini absen keluar (pulang)

  const ScanQrScreen({
    super.key, 
    required this.userData, 
    this.isCheckOut = false, // Default false (Absen Masuk)
  });

  @override
  State<ScanQrScreen> createState() => _ScanQrScreenState();
}

class _ScanQrScreenState extends State<ScanQrScreen> {
  final ApiService _apiService = ApiService();
  bool _isProcessing = false;
  MobileScannerController cameraController = MobileScannerController();

  @override
  void initState() {
    super.initState();
    // Validasi jam operasional saat pertama kali membuka halaman Absen Keluar (Pulang)
    if (widget.isCheckOut) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _validateCheckOutTimeOnOpen();
      });
    }
  }

  // Fungsi Validasi Waktu Pulang (Pukul 15.00 - 17.00 WIB) saat Halaman Dibuka
  void _validateCheckOutTimeOnOpen() {
    final now = DateTime.now();
    final currentHour = now.hour;
    final currentMinute = now.minute;
    final currentTimeInMinutes = currentHour * 60 + currentMinute;

    const startTimeInMinutes = 15 * 60; // 15.00 WIB
    const endTimeInMinutes = 17 * 60;   // 17.00 WIB

    if (currentTimeInMinutes < startTimeInMinutes) {
      _showTimeWarningDialog(
        'Belum Waktunya Pulang',
        'Absen keluar (pulang) belum dibuka.\nJam absensi keluar dimulai pukul 15.00 s.d 17.00 WIB.',
      );
    } else if (currentTimeInMinutes > endTimeInMinutes) {
      _showTimeWarningDialog(
        'Waktu Absen Berakhir',
        'Waktu absensi keluar hari ini sudah ditutup pada pukul 17.00 WIB.',
      );
    }
  }

  void _showTimeWarningDialog(String title, String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.access_time_rounded, color: Colors.orange, size: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Text(message, style: const TextStyle(fontSize: 14)),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange.shade800,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              Navigator.pop(context); // Tutup dialog
              Navigator.pop(context); // Kembali ke dashboard
            },
            child: const Text('OK / Kembali', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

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

  // 2. Fungsi Memproses Hasil Scan QR + GPS Radius + Send Backend (Masuk atau Keluar)
  Future<void> _processStudentCheckIn(String rawQrValue) async {
    if (_isProcessing) return;

    // Validasi ulang jam kepulangan saat tombol scan ditekan
    if (widget.isCheckOut) {
      final now = DateTime.now();
      final currentHour = now.hour;
      final currentMinute = now.minute;
      final currentTimeInMinutes = currentHour * 60 + currentMinute;

      const startTimeInMinutes = 15 * 60; // 15.00
      const endTimeInMinutes = 17 * 60;   // 17.00

      if (currentTimeInMinutes < startTimeInMinutes || currentTimeInMinutes > endTimeInMinutes) {
        _showErrorDialog('Belum waktunya melakukan absen keluar (pulang).\nJam absensi keluar valid pukul 15.00 - 17.00 WIB.');
        return;
      }
    }

    setState(() => _isProcessing = true);

    try {
      // 2.1. Validasi Format & Parse Data QR Code Siswa secara Aman
      Map<String, dynamic> studentData = {};
      try {
        final decoded = jsonDecode(rawQrValue);
        if (decoded is Map<String, dynamic>) {
          studentData = decoded;
        } else if (decoded is List && decoded.isNotEmpty) {
          final firstItem = decoded.first;
          if (firstItem is Map) {
            studentData = Map<String, dynamic>.from(firstItem);
          } else {
            studentData = {'user_id': int.tryParse(firstItem.toString()) ?? 1};
          }
        } else {
          studentData = {'user_id': int.tryParse(rawQrValue) ?? 1};
        }
      } catch (_) {
        studentData = {'user_id': int.tryParse(rawQrValue) ?? 1};
      }

      dynamic rawId = studentData['user_id'] ?? studentData['id'] ?? widget.userData['id'] ?? 1;
      int studentId = int.tryParse(rawId.toString()) ?? 1;
      
      dynamic rawClassId = studentData['class_id'] ?? widget.userData['class_id'] ?? 1;
      int classId = int.tryParse(rawClassId.toString()) ?? 1;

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

      if (rawDistance > AppConstants.maxRadiusMeters &&
          (rawDistance - gpsAccuracy) <= AppConstants.maxRadiusMeters) {
        effectiveDistance = AppConstants.maxRadiusMeters - 1.0; 
      }

      // Validasi Radius Rigit
      if (effectiveDistance > AppConstants.maxRadiusMeters) {
        throw Exception(
          'Absen Tertolak! Posisi Anda ${rawDistance.round()}m di luar radius SMKN 74 Jakarta (Maksimal ${AppConstants.maxRadiusMeters.toInt()} meter).',
        );
      }

      // 2.5. Kirim Payload JSON ke Backend
      final Map<String, dynamic> payload = {
        'user_id': studentId,
        'class_id': classId,
        'status': 'hadir',
        'latitude': position.latitude.toString(),
        'longitude': position.longitude.toString(),
        'distance_meters': effectiveDistance,
        'device_id': 'SCANNER_DEVICE_APP',
      };

      // PEMANGGILAN API DINAMIS: Berdasarkan mode isCheckOut (Masuk atau Keluar)
      final response = widget.isCheckOut
          ? await _apiService.submitAttendanceOut(payload)
          : await _apiService.submitAttendance(payload);

      if (mounted) {
        bool isSuccess = false;
        String errorMessage = 'Gagal mencatat absensi di server.';

        // AMAN DARI ERROR INDEX STRING: Pengecekan tipe data respons secara menyeluruh
        final resData = response.data;
        if (resData != null) {
          if (resData is Map) {
            isSuccess = resData['success'] == true;
            errorMessage = resData['message']?.toString() ?? errorMessage;
          } else if (resData is List && resData.isNotEmpty) {
            final firstItem = resData[0];
            if (firstItem is Map) {
              isSuccess = firstItem['success'] == true;
              errorMessage = firstItem['message']?.toString() ?? errorMessage;
            }
          } else if (resData is bool) {
            isSuccess = resData;
          }
        } else {
          // Jika status code sukses (200-299), anggap berhasil walau body data kosong
          final statusCode = response.statusCode;
          if (statusCode != null && statusCode >= 200 && statusCode < 300) {
            isSuccess = true;
          }
        }

        if (isSuccess) {
          _showSuccessDialog(); 
        } else {
          throw Exception(errorMessage);
        }
      }
    } catch (e) {
      if (mounted) {
        // Bersihkan pesan error agar tampil rapi di dialog
        String cleanError = e.toString().replaceAll('Exception: ', '');
        if (cleanError.contains("type 'String' is not a subtype of type 'int' of 'index'")) {
          cleanError = "Terjadi kesalahan format data dari server. Absensi tetap tercatat atau silakan coba lagi.";
        }
        _showErrorDialog(cleanError);
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  // 3. Pop-Up SweetAlert Ceklis Berhasil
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
                    Navigator.pop(context, true); // Kirim sinyal true ke dashboard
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
              Navigator.pop(context); // Tutup Dialog Error
              // Nyalakan kembali kamera jika gagal agar bisa scan ulang
              try {
                cameraController.start();
              } catch (_) {}
            },
            child: const Text('OK / Kembali', style: TextStyle(color: Colors.white)),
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
    final String appBarTitle = widget.isCheckOut ? 'Scanner Absen Keluar (Pulang)' : 'Scanner Absen Masuk';
    final Color primaryColor = widget.isCheckOut ? Colors.orange.shade900 : const Color(0xFF1E3A8A);
    final Color borderColor = widget.isCheckOut ? Colors.orange : Colors.amber;

    return Scaffold(
      appBar: AppBar(
        title: Text(appBarTitle, style: const TextStyle(color: Colors.white, fontSize: 18)),
        backgroundColor: primaryColor,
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
                border: Border.all(color: borderColor, width: 3),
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