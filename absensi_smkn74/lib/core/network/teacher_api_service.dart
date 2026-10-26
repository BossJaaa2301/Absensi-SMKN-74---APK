import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'dio_client.dart'; // Sesuaikan dengan konfigurasi Dio client Anda

class TeacherApiService {
  final DioClient _dioClient = DioClient(); // Sesuaikan dengan cara instisiasi Dio di project Anda

  Future<List<Map<String, dynamic>>> getTeacherSchedulesByTeacherId(
    String teacherId,
  ) async {
    final response = await _dioClient.dio.get(
      '/teacher/schedules/$teacherId',
    );
    final responseData = response.data;
    if (responseData is Map && responseData['data'] is List) {
      return List<Map<String, dynamic>>.from(responseData['data']);
    }
    throw const FormatException('Respons jadwal guru tidak valid.');
  }

  // Mengambil statistik dashboard guru
  Future<Response> getTeacherDashboardStats() async {
    return await _dioClient.dio.get('/teacher/dashboard-stats');
  }

  // Mengambil daftar absensi seluruh siswa hari ini
  Future<Response> getTodayAttendanceList() async {
    return await _dioClient.dio.get('/teacher/today-attendance');
  }

  // Mengambil rekapitulasi absensi kelas (Harian/Mingguan/Bulanan) - Sinkron dengan Backend endpoint
  Future<List<Map<String, dynamic>>> getClassAttendanceReport({
    required int classId,
    required String type,
    required String date,
  }) async {
    try {
      final response = await _dioClient.dio.get(
        '/teacher/attendance-recap-by-class',
        queryParameters: {
          'class_id': classId,
          'type': type,
          'date': date,
          '_t': DateTime.now().millisecondsSinceEpoch,
        },
      );

      if (response.statusCode == 200 && response.data != null) {
        final responseData = response.data;
        if (responseData is Map && responseData['data'] is List) {
          return List<Map<String, dynamic>>.from(responseData['data']);
        }
        if (responseData is List) {
          return List<Map<String, dynamic>>.from(responseData);
        }
      }

      return [];
    } on DioException catch (e) {
      // Menambahkan log error agar memudahkan proses debugging jika terjadi kendala jaringan/server
      debugPrint('❌ Error getClassAttendanceReport: ${e.response?.statusCode} - ${e.message}');
      return [];
    }
  }
}