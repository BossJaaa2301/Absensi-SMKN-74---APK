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

  static bool isCheckOutTimeAllowed(DateTime dateTime) {
    final currentTimeInMinutes = dateTime.hour * 60 + dateTime.minute;
    const startTimeInMinutes = 15 * 60; // 15.00 WIB
    const endTimeInMinutes = 17 * 60; // 17.00 WIB

    return currentTimeInMinutes >= startTimeInMinutes && currentTimeInMinutes <= endTimeInMinutes;
  }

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

  // Helper untuk mengubah kata alpha/Alpha menjadi Alfa secara rapi pada pesan error/sukses
  String _formatMessage(String message) {
    return message
        .replaceAll(RegExp('alpha', caseSensitive: false), 'Alfa')
        .replaceAll(RegExp('alfa', caseSensitive: false), 'Alfa');
  }

  // Fungsi Validasi Waktu Pulang (Pukul 15.00 - 17.00 WIB) saat Halaman Dibuka
  void _validateCheckOutTimeOnOpen() {
    final now = DateTime.now();

    if (!ScanQrScreen.isCheckOutTimeAllowed(now)) {
      final message = now.hour * 60 + now.minute < 15 * 60
          ? 'Absen keluar (pulang) belum dibuka.\nJam absensi keluar dimulai pukul 15.00 s.d 17.00 WIB.'
          : 'Waktu absensi keluar hari ini sudah ditutup pada pukul 17.00 WIB.';

      _showTimeWarningDialog(
        now.hour * 60 + now.minute < 15 * 60 ? 'Belum Waktunya Pulang' : 'Waktu Absen Berakhir',
        message,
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
        content: Text(_formatMessage(message), style: const TextStyle(fontSize: 14)),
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
    if (widget.isCheckOut && !ScanQrScreen.isCheckOutTimeAllowed(DateTime.now())) {
      _showErrorDialog('Belum waktunya melakukan absen keluar (pulang).\nJam absensi keluar valid pukul 15.00 - 17.00 WIB.');
      return;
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
            studentData = {'user_id': firstItem.toString()};
          }
        } else {
          studentData = {'user_id': rawQrValue.trim()};
        }
      } catch (_) {
        studentData = {'user_id': rawQrValue.trim()};
      }

      // Ambil ID siswa dari data QR yang discan
      dynamic rawId = studentData['user_id'] ?? studentData['id'] ?? studentData['nis_nip'] ?? studentData['nis'];
      if (rawId == null || rawId.toString().trim().isEmpty) {
        rawId = rawQrValue.trim();
      }

      final String scannedStudentName = (studentData['name'] ?? '').toString();
      final String scannedClassName = (studentData['class_name'] ?? '').toString();

      dynamic rawClassId = studentData['class_id'];
      int? classId = rawClassId != null ? int.tryParse(rawClassId.toString()) : null;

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
          'Absen Tertolak! Posisi Guru/Perangkat ${rawDistance.round()}m di luar radius SMKN 74 Jakarta (Maksimal ${AppConstants.maxRadiusMeters.toInt()} meter).',
        );
      }

      // 2.5. Kirim Payload JSON ke Backend
      final Map<String, dynamic> payload = {
        'user_id': rawId,
        'status': 'hadir',
        'latitude': position.latitude.toString(),
        'longitude': position.longitude.toString(),
        'distance_meters': effectiveDistance,
        'device_id': 'TEACHER_SCANNER_APP',
      };
      if (classId != null) {
        payload['class_id'] = classId;
      }

      // PEMANGGILAN API DINAMIS: Berdasarkan mode isCheckOut (Masuk atau Keluar)
      final response = widget.isCheckOut
          ? await _apiService.submitAttendanceOut(payload)
          : await _apiService.submitAttendance(payload);

      if (mounted) {
        bool isSuccess = false;
        bool isAlpha = false;
        String successMessage = 'Absensi siswa berhasil dicatat.';
        String errorMessage = 'Gagal mencatat absensi di server.';
        String resolvedStudentName = scannedStudentName;

        // AMAN DARI ERROR INDEX STRING: Pengecekan tipe data respons secara menyeluruh
        final resData = response.data;
        if (resData != null) {
          if (resData is Map) {
            isSuccess = resData['success'] == true;
            isAlpha = resData['is_alpha'] == true;
            if (resData['student_name'] != null && resData['student_name'].toString().isNotEmpty) {
              resolvedStudentName = resData['student_name'].toString();
            }
            if (resData['message'] != null) {
              successMessage = resData['message'].toString();
              errorMessage = resData['message'].toString();
            }
          } else if (resData is List && resData.isNotEmpty) {
            final firstItem = resData[0];
            if (firstItem is Map) {
              isSuccess = firstItem['success'] == true;
              isAlpha = firstItem['is_alpha'] == true;
              if (firstItem['student_name'] != null && firstItem['student_name'].toString().isNotEmpty) {
                resolvedStudentName = firstItem['student_name'].toString();
              }
              if (firstItem['message'] != null) {
                successMessage = firstItem['message'].toString();
                errorMessage = firstItem['message'].toString();
              }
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
          _showSuccessDialog(
            studentName: resolvedStudentName.isNotEmpty ? resolvedStudentName : 'Siswa',
            className: scannedClassName,
            message: successMessage,
            isAlpha: isAlpha,
          ); 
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

  // 3. Pop-Up SweetAlert Ceklis Berhasil (Mendukung Multi-scan untuk Guru)
  void _showSuccessDialog({
    required String studentName,
    required String className,
    required String message,
    required bool isAlpha,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: isAlpha ? Colors.red.shade50 : Colors.green.shade50,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isAlpha ? Colors.red.shade400 : Colors.green.shade400,
                    width: 3,
                  ),
                ),
                child: Icon(
                  isAlpha ? Icons.warning_amber_rounded : Icons.check_rounded,
                  color: isAlpha ? Colors.red.shade600 : Colors.green.shade600,
                  size: 42,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                widget.isCheckOut
                    ? 'Absen Keluar Berhasil'
                    : (isAlpha ? 'Absen Terlambat (Alfa)' : 'Berhasil Hadir!'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: isAlpha ? Colors.red.shade800 : const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Text(
                      studentName,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1E3A8A),
                      ),
                    ),
                    if (className.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        'Kelas: $className',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                _formatMessage(message),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700),
              ),
              const SizedBox(height: 20),
              // Tombol Aksi: Lanjut Scan Siswa Berikutnya & Selesai
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        side: const BorderSide(color: Color(0xFF94A3B8)),
                      ),
                      onPressed: () {
                        Navigator.pop(context); // Tutup dialog
                        Navigator.pop(context, true); // Kembali ke dashboard guru dengan sinyal refresh
                      },
                      child: const Text(
                        'Selesai',
                        style: TextStyle(color: Color(0xFF475569), fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1E3A8A),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        elevation: 0,
                      ),
                      onPressed: () {
                        Navigator.pop(context); // Tutup Dialog
                        // Nyalakan kembali kamera untuk memindai siswa berikutnya
                        try {
                          cameraController.start();
                        } catch (_) {}
                      },
                      child: const Text(
                        'Scan Berikutnya',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // 4. Pop-Up Dialog Error / Gagal Absen (Diterapkan _formatMessage di sini)
  void _showErrorDialog(String errorMessage) {
    final formattedMessage = _formatMessage(errorMessage);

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
        content: Text(formattedMessage, style: const TextStyle(fontSize: 14)),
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