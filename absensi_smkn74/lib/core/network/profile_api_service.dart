// lib/services/profile_api_service.dart
import 'dart:io';
import 'package:dio/dio.dart';
import 'api_helpers.dart';
import 'dio_client.dart';

class ProfileApiService {
  final Dio _dio = DioClient().dio;

  Future<Response> getUserProfile(int userId) async {
    try {
      return await _dio.get(
        '/users/profile/$userId',
        queryParameters: {'_t': DateTime.now().millisecondsSinceEpoch},
      );
    } on DioException catch (e) {
      throw ApiHelpers.parseErrorMessage(e, 'Gagal mengambil data profil terbaru.');
    }
  }

  Future<Response> updateProfilePicture({
    required int userId,
    required File imageFile,
  }) async {
    try {
      if (!await imageFile.exists()) {
        throw Exception('File foto tidak ditemukan.');
      }

      final fileName = imageFile.path.split(Platform.pathSeparator).last;
      final formData = FormData.fromMap({
        'user_id': userId,
        'avatar': await MultipartFile.fromFile(imageFile.path, filename: fileName),
      });

      final response = await _dio.post(
        '/users/profile-picture',
        data: formData,
        options: Options(sendTimeout: const Duration(seconds: 60), receiveTimeout: const Duration(seconds: 60)),
      );

      // Sinkronisasi Avatar Cache Buster
      String? uploadedAvatar = ApiHelpers.extractAvatarUrl(response.data);
      if (uploadedAvatar != null && uploadedAvatar.isNotEmpty) {
        uploadedAvatar = ApiHelpers.addCacheBuster(uploadedAvatar);
      }

      try {
        final profileResponse = await getUserProfile(userId);
        final latestAvatar = ApiHelpers.extractAvatarUrl(profileResponse.data);
        if (latestAvatar != null && latestAvatar.isNotEmpty) {
          final cacheBustedAvatar = ApiHelpers.addCacheBuster(latestAvatar);
          final responseData = ApiHelpers.findMap(response.data);
          if (responseData != null) {
            responseData['avatar_url'] = cacheBustedAvatar;
            responseData['success'] = true;
            if (responseData['data'] is Map) {
              final dataMap = Map<String, dynamic>.from(responseData['data']);
              dataMap['avatar_url'] = cacheBustedAvatar;
              responseData['data'] = dataMap;
            }
          }
          return response;
        }
      } catch (_) {}

      return response;
    } on DioException catch (e) {
      throw ApiHelpers.parseErrorMessage(e, 'Gagal mengunggah foto profil.');
    }
  }
}