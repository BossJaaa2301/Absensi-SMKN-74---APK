// lib/services/auth_api_service.dart
import 'package:dio/dio.dart';
import 'api_helpers.dart';
import 'dio_client.dart';

class AuthApiService {
  final Dio _dio = DioClient().dio;

  Future<Response> login({
    required String nisNip,
    required String password,
    required String deviceId,
  }) async {
    try {
      return await _dio.post(
        '/auth/login',
        data: {
          'nis_nip': nisNip,
          'password': password,
          'device_id': deviceId,
        },
      );
    } on DioException catch (e) {
      throw ApiHelpers.parseErrorMessage(e, 'Gagal terhubung ke server.');
    }
  }

  Future<Response> changePassword({
    required int userId,
    required String oldPassword,
    required String newPassword,
  }) async {
    try {
      return await _dio.put(
        '/auth/change-password',
        data: {
          'user_id': userId,
          'old_password': oldPassword,
          'new_password': newPassword,
        },
      );
    } on DioException catch (e) {
      throw ApiHelpers.parseErrorMessage(e, 'Gagal mengganti password.');
    }
  }

  Future<Response> forgotPassword({
    required String nisNip,
    required String newPassword,
  }) async {
    try {
      return await _dio.post(
        '/auth/forgot-password',
        data: {
          'nis_nip': nisNip,
          'new_password': newPassword,
        },
      );
    } on DioException catch (e) {
      throw ApiHelpers.parseErrorMessage(e, 'Gagal reset password.');
    }
  }
}