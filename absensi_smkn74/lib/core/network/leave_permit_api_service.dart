// lib/services/leave_permit_api_service.dart
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'api_helpers.dart';
import 'dio_client.dart';

class LeavePermitApiService {
  final Dio _dio = DioClient().dio;

  Future<Response> submitLeavePermit({
    required String userId,
    required String type,
    required String date,
    required String reason,
    File? attachmentFile,
  }) async {
    try {
      if (attachmentFile == null) {
        throw Exception('Wajib melampirkan foto / surat bukti untuk pengajuan Izin atau Sakit!');
      }

      final formData = FormData.fromMap({
        'user_id': userId,
        'type': type,
        'date': date,
        'reason': reason,
      });

      final fileName = attachmentFile.path.split(Platform.pathSeparator).last;
      formData.files.add(
        MapEntry(
          'attachment',
          await MultipartFile.fromFile(attachmentFile.path, filename: fileName),
        ),
      );

      return await _dio.post(
        '/leave-permit/submit',
        data: formData,
        options: Options(sendTimeout: const Duration(seconds: 60), receiveTimeout: const Duration(seconds: 60)),
      );
    } on DioException catch (e) {
      // Memastikan pesan error spesifik dari backend (seperti status 400 Alpha) tertangkap dengan benar
      if (e.response != null && e.response?.data != null) {
        final responseData = e.response?.data;
        if (responseData is Map && responseData['message'] != null) {
          throw Exception(responseData['message']);
        }
      }
      throw Exception(ApiHelpers.parseErrorMessage(e, 'Gagal mengirim pengajuan izin/sakit.'));
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  Future<List<dynamic>> getStudentLeavePermits(String userId) async {
    try {
      final response = await _dio.get(
        '/leave-permit/student/$userId',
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
      debugPrint('Gagal mengambil riwayat izin/sakit siswa: ${e.message}');
      return [];
    }
  }
}