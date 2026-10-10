// lib/services/kbm_api_service.dart
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'dio_client.dart';

class KbmApiService {
  final Dio _dio = DioClient().dio;

  Future<List<dynamic>> getKbmByClass(int classId) async {
    try {
      final response = await _dio.get(
        '/kbm/$classId',
        queryParameters: {'_t': DateTime.now().millisecondsSinceEpoch},
      );

      if (response.statusCode == 200 && response.data != null) {
        final data = response.data;
        if (data is Map) {
          if (data['data'] is List) return data['data'];
          if (data['result'] is List) return data['result'];
          for (var value in data.values) {
            if (value is List) return value;
          }
        }
        if (data is List) return data;
      }
      return [];
    } on DioException catch (e) {
      debugPrint('Gagal mengambil jadwal KBM: ${e.message}');
      return [];
    }
  }

  Future<List<dynamic>> getKbmSchedule(int classId) async {
    return await getKbmByClass(classId);
  }

  Future<bool> createKbmSchedule(Map<String, dynamic> scheduleData) async {
    try {
      final response = await _dio.post('/kbm', data: scheduleData);
      return response.statusCode == 201 || response.statusCode == 200;
    } on DioException catch (e) {
      debugPrint('Gagal menambah jadwal KBM: ${e.message}');
      return false;
    }
  }

  Future<bool> updateKbmSchedule(dynamic scheduleId, Map<String, dynamic> scheduleData) async {
    try {
      final response = await _dio.put('/kbm/$scheduleId', data: scheduleData);
      return response.statusCode == 200 ||
          response.statusCode == 201 ||
          (response.data is Map && response.data['success'] == true);
    } on DioException catch (e) {
      debugPrint('Gagal memperbarui jadwal KBM: ${e.message}');
      return false;
    }
  }

  Future<bool> deleteKbmSchedule(dynamic scheduleId) async {
    try {
      final response = await _dio.delete('/kbm/$scheduleId');
      return response.statusCode == 200 ||
          response.statusCode == 204 ||
          (response.data is Map && response.data['success'] == true);
    } on DioException catch (e) {
      debugPrint('Gagal menghapus jadwal: ${e.message}');
      return false;
    }
  }
}