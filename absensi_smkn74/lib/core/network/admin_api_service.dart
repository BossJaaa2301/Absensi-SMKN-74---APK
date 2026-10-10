// lib/services/admin_api_service.dart
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'dio_client.dart';
import 'api_helpers.dart';

class AdminApiService {
  final Dio _dio = DioClient().dio;

  Future<Map<String, dynamic>> getAdminStats() async {
    try {
      final response = await _dio.get('/admin/dashboard-stats');
      if (response.statusCode == 200 && response.data != null) {
        final data = response.data;
        if (data is Map && data['data'] != null) {
          return Map<String, dynamic>.from(data['data']);
        }
      }
      return {'students_count': 0, 'classes_count': 0, 'schedules_count': 0};
    } on DioException catch (e) {
      debugPrint('Gagal mengambil statistik admin: ${e.message}');
      return {'students_count': 0, 'classes_count': 0, 'schedules_count': 0};
    }
  }

  Future<Response> getAttendanceRecapByClass({
    required int classId,
    required String type,
    required DateTime date,
  }) async {
    try {
      final formattedDate =
          '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      return await _dio.get(
        '/admin/attendance-recap-by-class',
        queryParameters: {
          'class_id': classId,
          'type': type,
          'date': formattedDate,
          '_t': DateTime.now().millisecondsSinceEpoch,
        },
      );
    } on DioException catch (e) {
      throw ApiHelpers.parseErrorMessage(
        e,
        'Gagal mengambil rekap absensi kelas.',
      );
    }
  }

  Future<List<dynamic>> getPendingLeavePermits() async {
    try {
      final response = await _dio.get('/admin/leave-permits');
      if (response.statusCode == 200 &&
          response.data is Map &&
          response.data['success'] == true) {
        final list = response.data['data'] ?? [];
        if (list is List) {
          return list.where((item) {
            final status = item['status']?.toString().toLowerCase() ?? '';
            return status == 'pending';
          }).toList();
        }
      }
      return [];
    } on DioException catch (e) {
      debugPrint('Gagal mengambil data pengajuan izin: ${e.message}');
      return [];
    }
  }

  Future<bool> updateLeavePermitStatus(int permitId, String status) async {
    try {
      final response = await _dio.put(
        '/admin/leave-permit/update-status',
        data: {'permit_id': permitId, 'status': status},
      );
      return response.statusCode == 200 &&
          response.data is Map &&
          response.data['success'] == true;
    } on DioException catch (e) {
      debugPrint('Gagal memperbarui status izin: ${e.message}');
      return false;
    }
  }

  Future<List<dynamic>> getAllClasses() async {
    try {
      final response = await _dio.get('/classes');
      if (response.statusCode == 200 && response.data != null) {
        final responseData = response.data;
        if (responseData is Map && responseData.containsKey('data')) {
          if (responseData['data'] is List) return responseData['data'];
        } else if (responseData is List) {
          return responseData;
        }
      }
      return [];
    } on DioException catch (e) {
      debugPrint('Gagal memuat daftar kelas: ${e.message}');
      return [];
    }
  }

  Future<List<dynamic>> getStudentsByClass(int classId) async {
    try {
      final url = classId > 0 ? '/students?class_id=$classId' : '/students';
      final response = await _dio.get(url);
      if (response.statusCode == 200 && response.data != null) {
        final data = response.data;
        if (data is Map && data['data'] is List) return data['data'];
        if (data is List) return data;
      }
      return [];
    } catch (e) {
      debugPrint('Gagal mengambil daftar siswa: $e');
      return [];
    }
  }

  Future<bool> addStudent(Map<String, dynamic> studentData) async {
    try {
      final response = await _dio.post('/admin/students', data: studentData);
      return response.statusCode == 201 ||
          (response.statusCode == 200 &&
              response.data is Map &&
              response.data['success'] == true);
    } on DioException catch (e) {
      debugPrint('Gagal mendaftarkan siswa baru: ${e.message}');
      return false;
    }
  }

  Future<bool> updateStudent(
    dynamic studentId,
    Map<String, dynamic> studentData,
  ) async {
    try {
      final response = await _dio.put(
        '/admin/students/$studentId',
        data: studentData,
      );
      return response.statusCode == 200 ||
          response.statusCode == 201 ||
          (response.data is Map && response.data['success'] == true);
    } on DioException catch (e) {
      debugPrint('Gagal memperbarui data siswa: ${e.message}');
      return false;
    }
  }

  Future<bool> deleteStudent(dynamic studentId) async {
    try {
      final response = await _dio.delete('/admin/students/$studentId');
      return response.statusCode == 200 ||
          (response.data is Map && response.data['success'] == true);
    } on DioException catch (e) {
      debugPrint('Gagal menghapus siswa: ${e.message}');
      return false;
    }
  }

  Future<bool> addTeacher(Map<String, dynamic> teacherData) async {
    try {
      final response = await _dio.post('/admin/teachers', data: teacherData);
      return response.statusCode == 201 ||
          (response.statusCode == 200 &&
              response.data is Map &&
              response.data['success'] == true);
    } on DioException catch (e) {
      debugPrint('Gagal mendaftarkan guru baru: ${e.message}');
      return false;
    }
  }

  Future<List<dynamic>> getAllTeachers() async {
    try {
      final response = await _dio.get('/admin/teachers');
      if (response.statusCode == 200 && response.data != null) {
        final data = response.data;
        if (data is Map && data['data'] is List) return data['data'];
        if (data is List) return data;
      }
      return [];
    } catch (e) {
      debugPrint('Gagal mengambil daftar guru: $e');
      return [];
    }
  }

  // Peningkatan parsing JSON untuk mendukung format list langsung, data->data, maupun pagination Laravel
  Future<List<dynamic>> getTeacherAttendanceSchedules() async {
    try {
      final response = await _dio.get('/admin/teacher-attendance-schedules');
      final data = response.data;
      
      if (response.statusCode == 200 && data != null) {
        if (data is Map) {
          // Tangani format paginasi Laravel (data -> data -> List)
          if (data['data'] is Map && data['data']['data'] is List) {
            return data['data']['data'] as List<dynamic>;
          }
          // Tangani format standar (data -> List)
          if (data['data'] is List) {
            return data['data'] as List<dynamic>;
          } 
          // Tangani format result -> List
          if (data['result'] is List) {
            return data['result'] as List<dynamic>;
          }
        } else if (data is List) {
          return data;
        }
      }
      return [];
    } on DioException catch (e) {
      debugPrint('Gagal mengambil jadwal absen guru: ${e.message}');
      return [];
    }
  }

  Future<bool> saveTeacherAttendanceSchedule(
    dynamic scheduleId,
    Map<String, dynamic> scheduleData,
  ) async {
    try {
      final response = scheduleId == null
          ? await _dio.post(
              '/admin/teacher-attendance-schedules',
              data: scheduleData,
            )
          : await _dio.put(
              '/admin/teacher-attendance-schedules/$scheduleId',
              data: scheduleData,
            );
      final success =
          (response.statusCode == 200 || response.statusCode == 201) &&
          (response.data is Map &&
              (response.data['success'] == true || response.statusCode == 200));
      if (!success) {
        final message = response.data is Map
            ? response.data['message']?.toString()
            : null;
        throw StateError(message ?? 'Gagal menyimpan jadwal absen guru.');
      }
      return true;
    } on DioException catch (e) {
      debugPrint('Gagal menyimpan jadwal absen guru: ${e.message}');
      return false;
    }
  }

  Future<bool> deleteTeacherAttendanceSchedule(dynamic scheduleId) async {
    try {
      final response = await _dio.delete(
        '/admin/teacher-attendance-schedules/$scheduleId',
      );
      final success =
          response.statusCode == 200 &&
          (response.data is Map &&
              (response.data['success'] == true || response.statusCode == 200));
      if (!success) {
        final message = response.data is Map
            ? response.data['message']?.toString()
            : null;
        throw StateError(message ?? 'Gagal menghapus jadwal absen guru.');
      }
      return true;
    } on DioException catch (e) {
      debugPrint('Gagal menghapus jadwal absen guru: ${e.message}');
      return false;
    }
  }
}