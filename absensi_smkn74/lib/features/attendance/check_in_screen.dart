import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../services/attendance_mobile_service.dart';

class CheckInPage extends StatefulWidget {
  const CheckInPage({super.key});

  @override
  State<CheckInPage> createState() => _CheckInPageState();
}

class _CheckInPageState extends State<CheckInPage> {
  // ============================================================
  // KONFIGURASI API
  // ============================================================

  static const String baseUrl =
      'https://spiral-bunny-cassette.ngrok-free.dev';

  static const String checkInEndpoint =
      '/api/v1/attendance/check-in';

  // ============================================================
  // KONFIGURASI SEKOLAH
  // GANTI DENGAN KOORDINAT SMKN 74 YANG SEBENARNYA
  // ============================================================

  static const double schoolLatitude = -6.200000;
  static const double schoolLongitude = 106.800000;

  // Radius maksimal siswa boleh melakukan absensi.
  static const double maxDistanceMeters = 100.0;

  // ============================================================
  // STATE
  // ============================================================

  bool _isLoading = false;

  String _statusMessage = '';
  String _locationMessage = '';

  double? _latitude;
  double? _longitude;
  double? _distanceMeters;

  // ============================================================
  // FUNGSI HITUNG JARAK HAVERSINE
  // ============================================================

  double _calculateDistance(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const double earthRadius = 6371000;

    final double dLat = _degreesToRadians(lat2 - lat1);
    final double dLon = _degreesToRadians(lon2 - lon1);

    final double a =
        sin(dLat / 2) * sin(dLat / 2) +
        cos(_degreesToRadians(lat1)) *
            cos(_degreesToRadians(lat2)) *
            sin(dLon / 2) *
            sin(dLon / 2);

    final double c = 2 * atan2(sqrt(a), sqrt(1 - a));

    return earthRadius * c;
  }

  double _degreesToRadians(double degrees) {
    return degrees * pi / 180;
  }

  // ============================================================
  // AMBIL USER ID
  // ============================================================
  //
  // JANGAN hard-code user_id = 1.
  //
  // Untuk sementara, fungsi ini menggunakan ID 4 karena pada
  // log sebelumnya aplikasi mengambil summary/history user ID 4.
  //
  // NANTI sebaiknya diganti dengan ID dari Auth/SharedPreferences.
  // ============================================================

  Future<String> _getUserId() async {
    // TODO:
    // Ambil user_id dari session/login.
    //
    // Contoh nantinya:
    // final prefs = await SharedPreferences.getInstance();
    // return prefs.getString('user_id') ?? '';

    return '4';
  }

  // ============================================================
  // PROSES ABSENSI
  // ============================================================

  Future<void> _prosesAbsensi() async {
    if (_isLoading) return;

    setState(() {
      _isLoading = true;
      _statusMessage = '';
      _locationMessage = '';
    });

    try {
      // ----------------------------------------------------------
      // 1. AMBIL USER ID
      // ----------------------------------------------------------

      final String userId = await _getUserId();

      if (userId.isEmpty) {
        throw Exception(
          'User ID tidak ditemukan. Silakan login kembali.',
        );
      }

      // ----------------------------------------------------------
      // 2. AMBIL LOKASI GPS
      // ----------------------------------------------------------

      setState(() {
        _statusMessage = 'Mengambil lokasi GPS...';
      });

      final locationData =
          await AttendanceMobileService
              .getCurrentLocationWithSecurity();

      // ----------------------------------------------------------
      // 3. VALIDASI DATA LOKASI
      // ----------------------------------------------------------

      final dynamic latitudeData = locationData['latitude'];
      final dynamic longitudeData = locationData['longitude'];

      if (latitudeData == null || longitudeData == null) {
        throw Exception(
          'Lokasi GPS tidak tersedia.',
        );
      }

      final double latitude =
          double.tryParse(latitudeData.toString()) ?? 0;

      final double longitude =
          double.tryParse(longitudeData.toString()) ?? 0;

      if (latitude == 0 || longitude == 0) {
        throw Exception(
          'Koordinat GPS tidak valid.',
        );
      }

      // ----------------------------------------------------------
      // 4. HITUNG JARAK KE SEKOLAH
      // ----------------------------------------------------------

      final double distance = _calculateDistance(
        latitude,
        longitude,
        schoolLatitude,
        schoolLongitude,
      );

      _latitude = latitude;
      _longitude = longitude;
      _distanceMeters = distance;

      setState(() {
        _locationMessage =
            'Lokasi ditemukan\n'
            'Latitude: ${latitude.toStringAsFixed(6)}\n'
            'Longitude: ${longitude.toStringAsFixed(6)}\n'
            'Jarak: ${distance.toStringAsFixed(1)} meter';
      });

      // ----------------------------------------------------------
      // 5. CEK RADIUS
      // ----------------------------------------------------------

      if (distance > maxDistanceMeters) {
        setState(() {
          _statusMessage =
              'Anda berada di luar radius absensi sekolah.';
        });

        _showError(
          'Absensi ditolak.\n'
          'Jarak Anda ${distance.toStringAsFixed(1)} meter '
          'dari sekolah.\n'
          'Maksimal ${maxDistanceMeters.toStringAsFixed(0)} meter.',
        );

        return;
      }

      // ----------------------------------------------------------
      // 6. AMBIL ADDRESS
      // ----------------------------------------------------------

      final String addressText =
          locationData['address_text']?.toString() ??
              'Lokasi GPS';

      // ----------------------------------------------------------
      // 7. DEVICE ID
      // ----------------------------------------------------------

      const String deviceId = 'ANDROID_HP_SISWA';

      // ----------------------------------------------------------
      // 8. KIRIM KE BACKEND
      // ----------------------------------------------------------

      setState(() {
        _statusMessage = 'Mengirim data absensi...';
      });

      final Uri url = Uri.parse(
        '$baseUrl$checkInEndpoint',
      );

      final request = http.MultipartRequest(
        'POST',
        url,
      );

      // ----------------------------------------------------------
      // FIELD REQUEST
      // ----------------------------------------------------------

      request.fields['user_id'] = userId;

      request.fields['latitude'] =
          latitude.toString();

      request.fields['longitude'] =
          longitude.toString();

      request.fields['distance_meters'] =
          distance.toStringAsFixed(2);

      request.fields['address_text'] =
          addressText;

      request.fields['device_id'] =
          deviceId;

      // ----------------------------------------------------------
      // HEADER NGROK
      // ----------------------------------------------------------

      request.headers['ngrok-skip-browser-warning'] = 'true';

      // ----------------------------------------------------------
      // SEND REQUEST
      // ----------------------------------------------------------

      final streamedResponse =
          await request.send();

      final response =
          await http.Response.fromStream(
        streamedResponse,
      );

      if (!mounted) return;

      // ----------------------------------------------------------
      // PARSE RESPONSE
      // ----------------------------------------------------------

      Map<String, dynamic>? responseData;

      try {
        final decoded =
            jsonDecode(response.body);

        if (decoded is Map<String, dynamic>) {
          responseData = decoded;
        }
      } catch (_) {
        responseData = null;
      }

      // ----------------------------------------------------------
      // BERHASIL
      // ----------------------------------------------------------

      if (response.statusCode >= 200 &&
          response.statusCode < 300) {
        final String message =
            responseData?['message']?.toString() ??
                'Absensi berhasil!';

        setState(() {
          _statusMessage = message;
        });

        _showSuccess(message);

        // Beri sedikit waktu agar SnackBar terlihat.
        await Future.delayed(
          const Duration(milliseconds: 700),
        );

        if (!mounted) return;

        Navigator.pop(
          context,
          true,
        );

        return;
      }

      // ----------------------------------------------------------
      // GAGAL
      // ----------------------------------------------------------

      final String message =
          responseData?['message']?.toString() ??
              'Absensi gagal.';

      setState(() {
        _statusMessage = message;
      });

      _showError(
        'Absensi ditolak.\n\n$message',
      );
    } on http.ClientException catch (e) {
      if (!mounted) return;

      _showError(
        'Tidak dapat terhubung ke server.\n\n'
        '${e.message}',
      );
    } catch (e) {
      if (!mounted) return;

      final String errorMessage =
          e.toString().replaceFirst(
                'Exception: ',
                '',
              );

      _showError(
        errorMessage,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // ============================================================
  // SNACKBAR BERHASIL
  // ============================================================

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(
                Icons.check_circle,
                color: Colors.white,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(message),
              ),
            ],
          ),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
        ),
      );
  }

  // ============================================================
  // SNACKBAR ERROR
  // ============================================================

  void _showError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.error_outline,
                color: Colors.white,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(message),
              ),
            ],
          ),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 5),
        ),
      );
  }

  // ============================================================
  // UI
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Absensi SMKN 74',
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const SizedBox(height: 30),

              // --------------------------------------------------
              // ICON
              // --------------------------------------------------

              Container(
                width: 110,
                height: 110,
                decoration: BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .primary
                      .withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.location_on,
                  size: 60,
                  color: Theme.of(context)
                      .colorScheme
                      .primary,
                ),
              ),

              const SizedBox(height: 25),

              const Text(
                'Absensi Kehadiran',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 10),

              Text(
                'Pastikan Anda berada di area sekolah '
                'saat melakukan absensi.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey.shade600,
                ),
              ),

              const SizedBox(height: 30),

              // --------------------------------------------------
              // INFORMASI LOKASI
              // --------------------------------------------------

              if (_locationMessage.isNotEmpty)
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    borderRadius:
                        BorderRadius.circular(12),
                    color: Colors.grey.shade100,
                  ),
                  child: Text(
                    _locationMessage,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                    ),
                  ),
                ),

              const Spacer(),

              // --------------------------------------------------
              // STATUS
              // --------------------------------------------------

              if (_statusMessage.isNotEmpty)
                Padding(
                  padding:
                      const EdgeInsets.only(
                    bottom: 15,
                  ),
                  child: Text(
                    _statusMessage,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),

              // --------------------------------------------------
              // BUTTON
              // --------------------------------------------------

              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  onPressed:
                      _isLoading
                          ? null
                          : _prosesAbsensi,
                  style: ElevatedButton.styleFrom(
                    shape:
                        RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.circular(12),
                    ),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child:
                              CircularProgressIndicator(
                            strokeWidth: 3,
                          ),
                        )
                      : const Row(
                          mainAxisAlignment:
                              MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons
                                  .fingerprint,
                            ),
                            SizedBox(width: 10),
                            Text(
                              'Absen Sekarang',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight:
                                    FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                ),
              ),

              const SizedBox(height: 20),

              Text(
                'GPS akan digunakan untuk memverifikasi '
                'lokasi absensi.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade500,
                ),
              ),

              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }
}