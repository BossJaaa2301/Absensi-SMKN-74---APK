// lib/services/attendance_api_service.dart
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'api_helpers.dart';
import 'dio_client.dart';

class AttendanceApiService {
  final Dio _dio = DioClient().dio;

  Future<Response> submitAttendance(Map<String, dynamic> payload) async {
    try {
      return await _dio.post(
        '/attendance/check-in',
        data: payload,
        options: Options(
          contentType: 'application/json',
          sendTimeout: const Duration(seconds: 60),
          receiveTimeout: const Duration(seconds: 60),
        ),
      );
    } on DioException catch (e) {
      throw ApiHelpers.parseErrorMessage(e, 'Gagal melakukan absensi.');
    }
  }

  Future<Response> submitAttendanceOut(Map<String, dynamic> payload) async {
    try {
      return await _dio.post(
        '/attendance/check-out',
        data: payload,
        options: Options(
          contentType: 'application/json',
          sendTimeout: const Duration(seconds: 60),
          receiveTimeout: const Duration(seconds: 60),
        ),
      );
    } on DioException catch (e) {
      throw ApiHelpers.parseErrorMessage(e, 'Gagal melakukan absen keluar.');
    }
  }

  Future<Response> checkIn({
    required int userId,
    required double latitude,
    required double longitude,
    required double distanceMeters,
    required String deviceId,
    int? classId,
  }) async {
    try {
      final payload = {
        'user_id': userId,
        'latitude': latitude.toString(),
        'longitude': longitude.toString(),
        'distance_meters': distanceMeters,
        'device_id': deviceId,
        'status': 'hadir',
        'class_id': classId,
      };

      return await _dio.post('/attendance/check-in', data: payload);
    } on DioException catch (e) {
      throw ApiHelpers.parseErrorMessage(e, 'Gagal melakukan absensi.');
    }
  }

  Future<Response> getAttendanceHistory(int userId) async {
    try {
      return await _dio.get(
        '/attendance/history/$userId',
        queryParameters: {'_t': DateTime.now().millisecondsSinceEpoch},
      );
    } on DioException catch (e) {
      throw ApiHelpers.parseErrorMessage(e, 'Gagal mengambil data riwayat absensi.');
    }
  }

  // Fungsi untuk mengambil rekap absensi kelas secara real-time (Mendukung LEFT JOIN / Abdul tetap muncul)
  Future<List<Map<String, dynamic>>> getClassAttendanceReport({
    required int classId,
    required String date,
  }) async {
    try {
      final response = await _dio.get(
        '/attendance/class-report',
        queryParameters: {
          'class_id': classId,
          'date': date,
          '_t': DateTime.now().millisecondsSinceEpoch,
        },
      );

      if (response.statusCode == 200 && response.data != null) {
        final responseData = response.data;
        if (responseData is Map && responseData['data'] is List) {
          return List<Map<String, dynamic>>.from(responseData['data']);
        } else if (responseData is List) {
          return List<Map<String, dynamic>>.from(responseData);
        }
      }
      return [];
    } on DioException catch (e) {
      throw ApiHelpers.parseErrorMessage(e, 'Gagal mengambil laporan absensi kelas.');
    }
  }

  Future<Map<String, dynamic>> getAttendanceSummary(String userId) async {
    try {
      final response = await _dio.get(
        '/attendance/summary/$userId',
        queryParameters: {'_t': DateTime.now().millisecondsSinceEpoch},
      );

      if (response.statusCode == 200 && response.data != null) {
        final summaryMap = ApiHelpers.extractSummaryData(response.data);
        if (summaryMap != null) {
          final hadir = ApiHelpers.toInt(summaryMap['hadir']);
          final izin = ApiHelpers.toInt(summaryMap['izin']);
          final sakit = ApiHelpers.toInt(summaryMap['sakit']);
          final alfa = ApiHelpers.toInt(
            summaryMap['alfa'] ??
                summaryMap['alfa'] ??
                summaryMap['absen'] ??
                summaryMap['tidak_hadir'] ??
                summaryMap['tidak_hadir_count'],
          );

          return {'hadir': hadir, 'izin': izin, 'sakit': sakit, 'alfa': alfa};
        }
      }
      return {'hadir': 0, 'izin': 0, 'sakit': 0, 'alfa': 0};
    } catch (e) {
      debugPrint('Error ringkasan kehadiran: $e');
      return {'hadir': 0, 'izin': 0, 'sakit': 0, 'alfa': 0};
    }
  }

  Future<Map<String, dynamic>> getPicketDailyMonitoring(String date) async {
    try {
      final response = await _dio.get(
        '/picket/daily-monitoring',
        queryParameters: {'date': date, '_t': DateTime.now().millisecondsSinceEpoch},
      );

      if (response.statusCode == 200 && response.data != null) {
        final root = ApiHelpers.findMap(response.data);
        if (root != null) {
          final summary = root['summary'];
          final attendanceList = root['attendance_list'];
          final leavesList = root['leaves_list'];

          // Normalisasi status 'alpha' menjadi 'alfa' agar terbaca pada Card Statistik & Tabel Guru Piket
          List<dynamic> normalizedAttendance = [];
          if (attendanceList is List) {
            normalizedAttendance = attendanceList.map((item) {
              if (item is Map<String, dynamic>) {
                final Map<String, dynamic> newItem = Map.from(item);
                final String status = (newItem['status'] ?? '').toString().toLowerCase().trim();
                if (status == 'alpha') {
                  newItem['status'] = 'alfa';
                }
                return newItem;
              }
              return item;
            }).toList();
          }

          return {
            'summary': summary is Map ? Map<String, dynamic>.from(summary) : {},
            'attendance_list': normalizedAttendance,
            'leaves_list': leavesList is List ? leavesList : const [],
          };
        }
      }

      return const {'summary': {}, 'attendance_list': [], 'leaves_list': []};
    } catch (e) {
      debugPrint('Error monitoring piket: $e');
      return const {'summary': {}, 'attendance_list': [], 'leaves_list': []};
    }
  }
}