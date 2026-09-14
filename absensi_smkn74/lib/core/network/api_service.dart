import 'dart:io';

import 'package:dio/dio.dart';

import '../constants/app_constants.dart';

class ApiService {
  late final Dio _dio;

  ApiService() {
    _dio = Dio(
      BaseOptions(
        baseUrl: AppConstants.baseUrl,
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
        sendTimeout: const Duration(seconds: 60),

        headers: {
          'Accept': 'application/json',
          'ngrok-skip-browser-warning': 'true',
          'Cache-Control': 'no-cache',
          'Pragma': 'no-cache',
        },

        validateStatus: (status) {
          return status != null && status >= 200 && status < 500;
        },
      ),
    );

    // Debug interceptor
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          print('================ API REQUEST ================');
          print('${options.method} ${options.uri}');
          print('Headers: ${options.headers}');
          handler.next(options);
        },
        onResponse: (response, handler) {
          print('================ API RESPONSE ================');
          print('Status: ${response.statusCode}');
          print('URL: ${response.requestOptions.uri}');
          print('Data: ${response.data}');
          handler.next(response);
        },
        onError: (error, handler) {
          print('================ API ERROR ================');
          print('URL: ${error.requestOptions.uri}');
          print('Status: ${error.response?.statusCode}');
          print('Data: ${error.response?.data}');
          print('Message: ${error.message}');
          handler.next(error);
        },
      ),
    );
  }

  // ============================================================
  // HELPER ERROR
  // ============================================================

  String _parseErrorMessage(
    DioException e,
    String fallbackMessage,
  ) {
    try {
      if (e.response?.data != null) {
        final data = e.response!.data;

        if (data is Map) {
          if (data['message'] != null) {
            return data['message'].toString();
          }

          if (data['error'] != null) {
            return data['error'].toString();
          }

          if (data['errors'] is Map) {
            final errors = data['errors'] as Map;

            if (errors.isNotEmpty) {
              final firstValue = errors.values.first;

              if (firstValue is List && firstValue.isNotEmpty) {
                return firstValue.first.toString();
              }

              return firstValue.toString();
            }
          }
        }

        if (data is List && data.isNotEmpty) {
          final first = data.first;

          if (first is Map && first['message'] != null) {
            return first['message'].toString();
          }
        }

        if (data is String && data.isNotEmpty) {
          return data;
        }
      }

      if (e.message != null && e.message!.isNotEmpty) {
        return e.message!;
      }
    } catch (_) {}

    return fallbackMessage;
  }

  // ============================================================
  // HELPER RESPONSE
  // ============================================================

  Map<String, dynamic>? _findMap(dynamic data) {
    if (data is Map<String, dynamic>) {
      return data;
    }

    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }

    return null;
  }

  // ============================================================
  // HELPER MENCARI AVATAR URL
  // ============================================================

  String? extractAvatarUrl(dynamic data) {
    try {
      final root = _findMap(data);

      if (root == null) {
        return null;
      }

      // --------------------------------------------------------
      // Kemungkinan response:
      //
      // {
      //   "avatar_url": "https://..."
      // }
      // --------------------------------------------------------

      final directAvatar = root['avatar_url'];

      if (directAvatar != null &&
          directAvatar.toString().trim().isNotEmpty) {
        return directAvatar.toString().trim();
      }

      // --------------------------------------------------------
      // Kemungkinan:
      //
      // {
      //   "avatar": "https://..."
      // }
      // --------------------------------------------------------

      final directAvatar2 = root['avatar'];

      if (directAvatar2 != null &&
          directAvatar2.toString().trim().isNotEmpty) {
        return directAvatar2.toString().trim();
      }

      // --------------------------------------------------------
      // Kemungkinan:
      //
      // {
      //   "data": {
      //      "avatar_url": "https://..."
      //   }
      // }
      // --------------------------------------------------------

      final dataField = root['data'];

      final dataMap = _findMap(dataField);

      if (dataMap != null) {
        final avatar = dataMap['avatar_url'];

        if (avatar != null &&
            avatar.toString().trim().isNotEmpty) {
          return avatar.toString().trim();
        }

        final avatar2 = dataMap['avatar'];

        if (avatar2 != null &&
            avatar2.toString().trim().isNotEmpty) {
          return avatar2.toString().trim();
        }

        // nested user
        final user = _findMap(dataMap['user']);

        if (user != null) {
          final userAvatar = user['avatar_url'];

          if (userAvatar != null &&
              userAvatar.toString().trim().isNotEmpty) {
            return userAvatar.toString().trim();
          }
        }
      }

      // --------------------------------------------------------
      // Kemungkinan:
      //
      // {
      //   "user": {
      //      "avatar_url": "https://..."
      //   }
      // }
      // --------------------------------------------------------

      final user = _findMap(root['user']);

      if (user != null) {
        final userAvatar = user['avatar_url'];

        if (userAvatar != null &&
            userAvatar.toString().trim().isNotEmpty) {
          return userAvatar.toString().trim();
        }

        final userAvatar2 = user['avatar'];

        if (userAvatar2 != null &&
            userAvatar2.toString().trim().isNotEmpty) {
          return userAvatar2.toString().trim();
        }
      }
    } catch (e) {
      print('Gagal membaca avatar URL: $e');
    }

    return null;
  }

  // ============================================================
  // HELPER CACHE BUSTER
  // ============================================================

  String addCacheBuster(String url) {
    if (url.trim().isEmpty) {
      return url;
    }

    final separator = url.contains('?') ? '&' : '?';

    return '$url${separator}t=${DateTime.now().millisecondsSinceEpoch}';
  }

  // ============================================================
  // 1. LOGIN
  // ============================================================

  Future<Response> login({
    required String nisNip,
    required String password,
    required String deviceId,
  }) async {
    try {
      final response = await _dio.post(
        '/auth/login',
        data: {
          'nis_nip': nisNip,
          'password': password,
          'device_id': deviceId,
        },
      );

      return response;
    } on DioException catch (e) {
      throw _parseErrorMessage(
        e,
        'Gagal terhubung ke server.',
      );
    }
  }

  // ============================================================
  // 2. CHECK-IN ABSENSI
  // ============================================================

  Future<Response> checkIn({
    required int userId,
    required double latitude,
    required double longitude,
    required double distanceMeters,
    required String deviceId,
    required File selfieFile,
    String? addressText,
  }) async {
    try {
      final fileName = selfieFile.path.split(Platform.pathSeparator).last;

      final formData = FormData.fromMap({
        'user_id': userId,
        'latitude': latitude,
        'longitude': longitude,
        'distance_meters': distanceMeters,
        'device_id': deviceId,
        'address_text': addressText ??
            'Jl. Moch. Kahfi II, RT.11/RW.8, Srengseng Sawah, Jagakarsa, Jakarta Selatan',
        'selfie': await MultipartFile.fromFile(
          selfieFile.path,
          filename: fileName,
        ),
      });

      final response = await _dio.post(
        '/attendance/check-in',
        data: formData,
        options: Options(
          sendTimeout: const Duration(seconds: 60),
          receiveTimeout: const Duration(seconds: 60),
        ),
      );

      return response;
    } on DioException catch (e) {
      throw _parseErrorMessage(
        e,
        'Gagal melakukan absensi.',
      );
    }
  }

  // ============================================================
  // 3. RIWAYAT ABSENSI
  // ============================================================

  Future<Response> getAttendanceHistory(
    int userId,
  ) async {
    try {
      final response = await _dio.get(
        '/attendance/history/$userId',
      );

      return response;
    } on DioException catch (e) {
      throw _parseErrorMessage(
        e,
        'Gagal mengambil data riwayat absensi.',
      );
    }
  }

  // ============================================================
  // 4. GANTI PASSWORD
  // ============================================================

  Future<Response> changePassword({
    required int userId,
    required String oldPassword,
    required String newPassword,
  }) async {
    try {
      final response = await _dio.put(
        '/auth/change-password',
        data: {
          'user_id': userId,
          'old_password': oldPassword,
          'new_password': newPassword,
        },
      );

      return response;
    } on DioException catch (e) {
      throw _parseErrorMessage(
        e,
        'Gagal mengganti password.',
      );
    }
  }

  // ============================================================
  // 4.1 LUPA PASSWORD
  // ============================================================

  Future<Response> forgotPassword({
    required String nisNip,
    required String newPassword,
  }) async {
    try {
      final response = await _dio.post(
        '/auth/forgot-password',
        data: {
          'nis_nip': nisNip,
          'new_password': newPassword,
        },
      );

      return response;
    } on DioException catch (e) {
      throw _parseErrorMessage(
        e,
        'Gagal reset password.',
      );
    }
  }

  // ============================================================
  // 5. UPDATE FOTO PROFIL
  // ============================================================

  Future<Response> updateProfilePicture({
    required int userId,
    required File imageFile,
  }) async {
    try {
      if (!await imageFile.exists()) {
        throw Exception(
          'File foto tidak ditemukan.',
        );
      }

      final fileName = imageFile.path.split(
        Platform.pathSeparator,
      ).last;

      print('============================================');
      print('UPLOAD FOTO PROFIL');
      print('User ID : $userId');
      print('File    : ${imageFile.path}');
      print('Name    : $fileName');
      print('============================================');

      final formData = FormData.fromMap({
        'user_id': userId,
        'avatar': await MultipartFile.fromFile(
          imageFile.path,
          filename: fileName,
        ),
      });

      final response = await _dio.post(
        '/users/profile-picture',
        data: formData,
        options: Options(
          sendTimeout: const Duration(seconds: 60),
          receiveTimeout: const Duration(seconds: 60),

          headers: {
            'Accept': 'application/json',
            'ngrok-skip-browser-warning': 'true',
            'Cache-Control': 'no-cache',
          },
        ),
      );

      print('============================================');
      print('UPLOAD BERHASIL');
      print('STATUS : ${response.statusCode}');
      print('DATA   : ${response.data}');
      print('============================================');

      /*
       * Jangan hanya mengandalkan response upload.
       *
       * Beberapa backend hanya mengembalikan:
       *
       * {
       *   "success": true,
       *   "message": "Foto berhasil diperbarui"
       * }
       *
       * sehingga avatar_url tidak ada.
       *
       * Karena itu kita ambil profil terbaru setelah upload.
       */

      String? uploadedAvatar =
          extractAvatarUrl(response.data);

      if (uploadedAvatar != null &&
          uploadedAvatar.isNotEmpty) {
        uploadedAvatar = addCacheBuster(
          uploadedAvatar,
        );

        print(
          'Avatar dari response upload: $uploadedAvatar',
        );
      }

      /*
       * Ambil profil terbaru dari server.
       */
      try {
        final profileResponse =
            await getUserProfile(userId);

        print(
          'Profil setelah upload: ${profileResponse.data}',
        );

        final latestAvatar =
            extractAvatarUrl(
          profileResponse.data,
        );

        if (latestAvatar != null &&
            latestAvatar.isNotEmpty) {
          final cacheBustedAvatar =
              addCacheBuster(latestAvatar);

          print(
            'Avatar terbaru dari profile: '
            '$cacheBustedAvatar',
          );

          /*
           * Gabungkan response profile terbaru
           * ke response upload supaya AccountSettingsScreen
           * bisa langsung membaca avatar_url.
           */
          final responseData =
              _findMap(response.data);

          if (responseData != null) {
            responseData['avatar_url'] =
                cacheBustedAvatar;

            responseData['success'] = true;

            if (responseData['data'] is Map) {
              final dataMap =
                  Map<String, dynamic>.from(
                responseData['data'],
              );

              dataMap['avatar_url'] =
                  cacheBustedAvatar;

              responseData['data'] = dataMap;
            }
          }

          return response;
        }
      } catch (e) {
        print(
          'Gagal mengambil profil setelah upload: $e',
        );
      }

      /*
       * Jika GET profile gagal tetapi upload response
       * punya avatar URL, gunakan URL tersebut.
       */
      if (uploadedAvatar != null &&
          uploadedAvatar.isNotEmpty) {
        final responseData =
            _findMap(response.data);

        if (responseData != null) {
          responseData['avatar_url'] =
              uploadedAvatar;

          responseData['success'] = true;
        }
      }

      return response;
    } on DioException catch (e) {
      print(
        'UPLOAD FOTO ERROR: ${e.response?.data}',
      );

      throw _parseErrorMessage(
        e,
        'Gagal mengunggah foto profil.',
      );
    } catch (e) {
      print(
        'UPLOAD FOTO ERROR: $e',
      );

      rethrow;
    }
  }

  // ============================================================
  // 6. AMBIL PROFIL USER TERBARU
  // ============================================================

  Future<Response> getUserProfile(
    int userId,
  ) async {
    try {
      final response = await _dio.get(
        '/users/profile/$userId',
        queryParameters: {
          '_t': DateTime.now().millisecondsSinceEpoch,
        },
        options: Options(
          headers: {
            'Accept': 'application/json',
            'ngrok-skip-browser-warning': 'true',
            'Cache-Control': 'no-cache',
            'Pragma': 'no-cache',
          },
        ),
      );

      return response;
    } on DioException catch (e) {
      throw _parseErrorMessage(
        e,
        'Gagal mengambil data profil terbaru.',
      );
    }
  }
}