import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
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

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          // JANGAN KIRIM TOKEN SAAT LOGIN
          if (!options.path.contains('/auth/login')) {
            final prefs = await SharedPreferences.getInstance();
            final token = prefs.getString('admin_token') ?? prefs.getString('token');

            if (token != null && token.isNotEmpty) {
              options.headers['Authorization'] = 'Bearer $token';
            }
          }

          debugPrint('================ API REQUEST ================');
          debugPrint('${options.method} ${options.uri}');
          debugPrint('Headers: ${options.headers}');
          debugPrint('Query: ${options.queryParameters}');
          handler.next(options);
        },
        onResponse: (response, handler) {
          debugPrint('================ API RESPONSE ================');
          debugPrint('Status: ${response.statusCode}');
          debugPrint('URL: ${response.requestOptions.uri}');
          debugPrint('Data: ${response.data}');
          handler.next(response);
        },
        onError: (error, handler) {
          debugPrint('================ API ERROR ================');
          debugPrint('URL: ${error.requestOptions.uri}');
          debugPrint('Status: ${error.response?.statusCode}');
          debugPrint('Data: ${error.response?.data}');
          debugPrint('Message: ${error.message}');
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
      final data = e.response?.data;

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

  int _toInt(dynamic value) {
    if (value is int) return value;

    if (value is double) {
      return value.toInt();
    }

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(value?.toString() ?? '0') ?? 0;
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
  // HELPER AVATAR
  // ============================================================

  String? extractAvatarUrl(dynamic data) {
    try {
      final root = _findMap(data);

      if (root == null) {
        return null;
      }

      final directAvatar = root['avatar_url'];

      if (directAvatar != null &&
          directAvatar.toString().trim().isNotEmpty) {
        return directAvatar.toString().trim();
      }

      final directAvatar2 = root['avatar'];

      if (directAvatar2 != null &&
          directAvatar2.toString().trim().isNotEmpty) {
        return directAvatar2.toString().trim();
      }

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

        final user = _findMap(dataMap['user']);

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
      }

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
      debugPrint('Gagal membaca avatar URL: $e');
    }

    return null;
  }

  // ============================================================
  // HELPER MENCARI DATA SUMMARY
  // ============================================================

  Map<String, dynamic>? _extractSummaryData(dynamic responseData) {
    final root = _findMap(responseData);

    if (root == null) {
      return null;
    }

    if (_containsSummaryKey(root)) {
      return root;
    }

    final dataMap = _findMap(root['data']);

    if (dataMap != null && _containsSummaryKey(dataMap)) {
      return dataMap;
    }

    final resultMap = _findMap(root['result']);

    if (resultMap != null && _containsSummaryKey(resultMap)) {
      return resultMap;
    }

    final summaryMap = _findMap(root['summary']);

    if (summaryMap != null && _containsSummaryKey(summaryMap)) {
      return summaryMap;
    }

    return null;
  }

  bool _containsSummaryKey(Map<String, dynamic> map) {
    const possibleKeys = [
      'hadir',
      'izin',
      'sakit',
      'alpha',
      'alpa',
      'absen',
      'tidak_hadir',
      'tidak_hadir_count',
    ];

    return possibleKeys.any(map.containsKey);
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
  // 2. CHECK-IN & CHECK-OUT ABSENSI
  // ============================================================

  Future<Response> submitAttendance(
    Map<String, dynamic> payload,
  ) async {
    try {
      final response = await _dio.post(
        '/attendance/check-in',
        data: payload,
        options: Options(
          contentType: 'application/json',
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

  Future<Response> submitAttendanceOut(
    Map<String, dynamic> payload,
  ) async {
    try {
      final response = await _dio.post(
        '/attendance/check-out',
        data: payload,
        options: Options(
          contentType: 'application/json',
          sendTimeout: const Duration(seconds: 60),
          receiveTimeout: const Duration(seconds: 60),
        ),
      );

      return response;
    } on DioException catch (e) {
      throw _parseErrorMessage(
        e,
        'Gagal melakukan absen keluar.',
      );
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
      };

      if (classId != null) {
        payload['class_id'] = classId;
      }

      final response = await _dio.post(
        '/attendance/check-in',
        data: payload,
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
        queryParameters: {
          '_t': DateTime.now().millisecondsSinceEpoch,
        },
        options: Options(
          headers: {
            'Accept': 'application/json',
            'Cache-Control': 'no-cache',
            'Pragma': 'no-cache',
            'ngrok-skip-browser-warning': 'true',
          },
        ),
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
  // 3.1 RINGKASAN KEHADIRAN BULAN INI
  // ============================================================

  Future<Map<String, dynamic>> getAttendanceSummary(
    String userId,
  ) async {
    try {
      final response = await _dio.get(
        '/attendance/summary/$userId',
        queryParameters: {
          '_t': DateTime.now().millisecondsSinceEpoch,
        },
        options: Options(
          headers: {
            'Accept': 'application/json',
            'Cache-Control': 'no-cache',
            'Pragma': 'no-cache',
            'ngrok-skip-browser-warning': 'true',
          },
        ),
      );

      debugPrint('================ SUMMARY RESPONSE ================');
      debugPrint('Status: ${response.statusCode}');
      debugPrint('URL: ${response.requestOptions.uri}');
      debugPrint('Raw Data: ${response.data}');

      if (response.statusCode == 200 && response.data != null) {
        final summaryMap = _extractSummaryData(response.data);

        if (summaryMap != null) {
          final hadir = _toInt(summaryMap['hadir']);
          final izin = _toInt(summaryMap['izin']);
          final sakit = _toInt(summaryMap['sakit']);
          final alpha = _toInt(
            summaryMap['alpha'] ??
                summaryMap['alpa'] ??
                summaryMap['absen'] ??
                summaryMap['tidak_hadir'] ??
                summaryMap['tidak_hadir_count'],
          );

          final result = {
            'hadir': hadir,
            'izin': izin,
            'sakit': sakit,
            'alpha': alpha,
          };

          debugPrint('================ SUMMARY PARSED ================');
          debugPrint('Hadir : $hadir');
          debugPrint('Izin  : $izin');
          debugPrint('Sakit : $sakit');
          debugPrint('Alpha : $alpha');

          return result;
        }

        debugPrint(
          'PERINGATAN: Struktur response summary tidak dikenali.',
        );
      }

      return {
        'hadir': 0,
        'izin': 0,
        'sakit': 0,
        'alpha': 0,
      };
    } on DioException catch (e) {
      debugPrint(
        'Gagal mengambil ringkasan kehadiran: ${e.message}',
      );

      return {
        'hadir': 0,
        'izin': 0,
        'sakit': 0,
        'alpha': 0,
      };
    } catch (e) {
      debugPrint(
        'Error parsing ringkasan kehadiran: $e',
      );

      return {
        'hadir': 0,
        'izin': 0,
        'sakit': 0,
        'alpha': 0,
      };
    }
  }

  // ============================================================
  // 3.2 MONITORING HARIAN GURU PIKET
  // ============================================================

  Future<Map<String, dynamic>> getPicketDailyMonitoring(
    String date,
  ) async {
    try {
      final response = await _dio.get(
        '/picket/daily-monitoring',
        queryParameters: {
          'date': date,
          '_t': DateTime.now().millisecondsSinceEpoch,
        },
        options: Options(
          headers: {
            'Accept': 'application/json',
            'Cache-Control': 'no-cache',
            'Pragma': 'no-cache',
            'ngrok-skip-browser-warning': 'true',
          },
        ),
      );

      debugPrint('================ PICKET MONITORING RESPONSE ================');
      debugPrint('Status: ${response.statusCode}');
      debugPrint('URL: ${response.requestOptions.uri}');
      debugPrint('Raw Data: ${response.data}');

      if (response.statusCode == 200 && response.data != null) {
        final root = _findMap(response.data);

        if (root != null) {
          final summary = root['summary'];
          final attendanceList = root['attendance_list'];
          final leavesList = root['leaves_list'];

          return {
            'summary': summary is Map ? Map<String, dynamic>.from(summary) : {},
            'attendance_list': attendanceList is List ? attendanceList : [],
            'leaves_list': leavesList is List ? leavesList : [],
          };
        }
      }

      return {
        'summary': {},
        'attendance_list': [],
        'leaves_list': [],
      };
    } on DioException catch (e) {
      debugPrint('Gagal mengambil monitoring piket: ${e.message}');

      return {
        'summary': {},
        'attendance_list': [],
        'leaves_list': [],
      };
    } catch (e) {
      debugPrint('Error parsing monitoring piket: $e');

      return {
        'summary': {},
        'attendance_list': [],
        'leaves_list': [],
      };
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
        throw Exception('File foto tidak ditemukan.');
      }

      final fileName = imageFile.path.split(
        Platform.pathSeparator,
      ).last;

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

      String? uploadedAvatar = extractAvatarUrl(
        response.data,
      );

      if (uploadedAvatar != null &&
          uploadedAvatar.isNotEmpty) {
        uploadedAvatar = addCacheBuster(uploadedAvatar);
      }

      try {
        final profileResponse = await getUserProfile(userId);

        final latestAvatar = extractAvatarUrl(
          profileResponse.data,
        );

        if (latestAvatar != null &&
            latestAvatar.isNotEmpty) {
          final cacheBustedAvatar = addCacheBuster(
            latestAvatar,
          );

          final responseData = _findMap(response.data);

          if (responseData != null) {
            responseData['avatar_url'] = cacheBustedAvatar;
            responseData['success'] = true;

            if (responseData['data'] is Map) {
              final dataMap = Map<String, dynamic>.from(
                responseData['data'],
              );

              dataMap['avatar_url'] = cacheBustedAvatar;
              responseData['data'] = dataMap;
            }
          }

          return response;
        }
      } catch (e) {
        debugPrint(
          'Gagal mengambil profil setelah upload: $e',
        );
      }

      if (uploadedAvatar != null &&
          uploadedAvatar.isNotEmpty) {
        final responseData = _findMap(response.data);

        if (responseData != null) {
          responseData['avatar_url'] = uploadedAvatar;
          responseData['success'] = true;

          if (responseData['data'] is Map) {
            final dataMap = Map<String, dynamic>.from(
              responseData['data'],
            );

            dataMap['avatar_url'] = uploadedAvatar;
            responseData['data'] = dataMap;
          }
        }
      }

      return response;
    } on DioException catch (e) {
      throw _parseErrorMessage(
        e,
        'Gagal mengunggah foto profil.',
      );
    } catch (e) {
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

  // ============================================================
  // 7. PENGAJUAN IZIN / SAKIT (DENGAN VALIDASI WAJIB FILE/FOTO)
  // ============================================================

  Future<Response> submitLeavePermit({
    required String userId,
    required String type,
    required String date,
    required String reason,
    File? attachmentFile,
  }) async {
    try {
      // Validasi wajib lampirkan foto/file di tingkat Service/Client
      if (attachmentFile == null) {
        throw Exception('Wajib melampirkan foto / surat bukti untuk pengajuan Izin atau Sakit!');
      }

      final formData = FormData.fromMap({
        'user_id': userId,
        'type': type,
        'date': date,
        'reason': reason,
      });

      final fileName = attachmentFile.path.split(
        Platform.pathSeparator,
      ).last;

      formData.files.add(
        MapEntry(
          'attachment',
          await MultipartFile.fromFile(
            attachmentFile.path,
            filename: fileName,
          ),
        ),
      );

      final response = await _dio.post(
        '/leave-permit/submit',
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
        'Gagal mengirim pengajuan izin/sakit.',
      );
    } catch (e) {
      rethrow;
    }
  }

  Future<List<dynamic>> getStudentLeavePermits(
    String userId,
  ) async {
    try {
      final response = await _dio.get(
        '/leave-permit/student/$userId',
        queryParameters: {
          '_t': DateTime.now().millisecondsSinceEpoch,
        },
        options: Options(
          headers: {
            'Accept': 'application/json',
            'Cache-Control': 'no-cache',
            'Pragma': 'no-cache',
            'ngrok-skip-browser-warning': 'true',
          },
        ),
      );

      debugPrint('================ LEAVE PERMITS RESPONSE ================');
      debugPrint('Status: ${response.statusCode}');
      debugPrint('Data: ${response.data}');

      if (response.statusCode == 200 && response.data != null) {
        final data = response.data;

        if (data is Map) {
          if (data['data'] is List) {
            return data['data'];
          }
          if (data['result'] is List) {
            return data['result'];
          }
          for (var value in data.values) {
            if (value is List) {
              return value;
            }
          }
        }

        if (data is List) {
          return data;
        }
      }

      return [];
    } on DioException catch (e) {
      debugPrint(
        'Gagal mengambil riwayat izin/sakit siswa: ${e.message}',
      );

      return [];
    }
  }

  // ============================================================
  // 8. JADWAL KBM BERDASARKAN KELAS
  // ============================================================

  Future<List<dynamic>> getKbmByClass(
    int classId,
  ) async {
    try {
      debugPrint('🔍 Memanggil API getKbmByClass untuk classId: $classId');
      
      final response = await _dio.get(
        '/kbm/$classId',
        queryParameters: {
          '_t': DateTime.now().millisecondsSinceEpoch,
        },
        options: Options(
          headers: {
            'Accept': 'application/json',
            'Cache-Control': 'no-cache',
            'Pragma': 'no-cache',
            'ngrok-skip-browser-warning': 'true',
          },
        ),
      );

      debugPrint('================ KBM RESPONSE ================');
      debugPrint('Status: ${response.statusCode}');
      debugPrint('URL: ${response.requestOptions.uri}');
      debugPrint('Raw Data: ${response.data}');

      if (response.statusCode == 200 && response.data != null) {
        final data = response.data;

        if (data is Map) {
          if (data['data'] is List) {
            final listData = data['data'] as List;
            debugPrint('✅ Berhasil ekstrak KBM dari field "data": ${listData.length} item');
            return listData;
          }
          if (data['result'] is List) {
            final listResult = data['result'] as List;
            debugPrint('✅ Berhasil ekstrak KBM dari field "result": ${listResult.length} item');
            return listResult;
          }
          for (var value in data.values) {
            if (value is List) {
              debugPrint('✅ Berhasil ekstrak KBM dari map values: ${value.length} item');
              return value;
            }
          }
        }

        if (data is List) {
          debugPrint('✅ Berhasil ekstrak KBM berupa List langsung: ${data.length} item');
          return data;
        }
      }

      debugPrint('⚠️ Warning: Response KBM kosong atau format tidak dikenali.');
      return [];
    } on DioException catch (e) {
      debugPrint(
        '❌ Gagal mengambil jadwal KBM (DioException): ${e.message} | Status: ${e.response?.statusCode}',
      );
      return [];
    } catch (e) {
      debugPrint('❌ Gagal mengambil jadwal KBM (Exception umum): $e');
      return [];
    }
  }

  Future<List<dynamic>> getKbmSchedule(
    int classId,
  ) async {
    return await getKbmByClass(classId);
  }

  // ============================================================
  // 9. ADMIN: STATISTIK DASHBOARD
  // ============================================================

  Future<Map<String, dynamic>> getAdminStats() async {
    try {
      final response = await _dio.get(
        '/admin/dashboard-stats',
      );

      if (response.statusCode == 200 &&
          response.data != null) {
        final data = response.data;

        if (data is Map && data['data'] != null) {
          return Map<String, dynamic>.from(data['data']);
        }
      }

      return {
        'students_count': 0,
        'classes_count': 0,
        'schedules_count': 0,
      };
    } on DioException catch (e) {
      debugPrint(
        'Gagal mengambil statistik admin: ${e.message}',
      );

      return {
        'students_count': 0,
        'classes_count': 0,
        'schedules_count': 0,
      };
    }
  }

  // ============================================================
  // 10. ADMIN: REKAP ABSENSI PER KELAS
  // ============================================================

  Future<Response> getAttendanceRecapByClass({
    required int classId,
    required String type,
    required DateTime date,
  }) async {
    try {
      final response = await _dio.get(
        '/admin/attendance-recap-by-class',
        queryParameters: {
          'class_id': classId,
          'type': type,
          'date':
              '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
        },
      );

      return response;
    } on DioException catch (e) {
      throw _parseErrorMessage(
        e,
        'Gagal mengambil rekap absensi kelas.',
      );
    }
  }

  // ============================================================
  // 10.1 ADMIN: DAFTAR PENGAJUAN IZIN / SAKIT PENDING
  // ============================================================

  Future<List<dynamic>> getPendingLeavePermits() async {
    try {
      final response = await _dio.get(
        '/admin/leave-permits',
      );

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
      debugPrint(
        'Gagal mengambil data pengajuan izin: ${e.message}',
      );

      return [];
    }
  }

  // ============================================================
  // 10.2 ADMIN: APPROVE / REJECT IZIN / SAKIT
  // ============================================================

  Future<bool> updateLeavePermitStatus(
    int permitId,
    String status,
  ) async {
    try {
      final response = await _dio.put(
        '/admin/leave-permit/update-status',
        data: {
          'permit_id': permitId,
          'status': status,
        },
      );

      return response.statusCode == 200 &&
          response.data is Map &&
          response.data['success'] == true;
    } on DioException catch (e) {
      debugPrint(
        'Gagal memperbarui status izin: ${e.message}',
      );

      return false;
    }
  }

  // ============================================================
  // 11. ADMIN: SEMUA KELAS
  // ============================================================

  Future<List<dynamic>> getAllClasses() async {
    try {
      final response = await _dio.get('/classes');

      if (response.statusCode == 200 &&
          response.data != null) {
        final responseData = response.data;

        if (responseData is Map &&
            responseData.containsKey('data')) {
          final dataField = responseData['data'];

          if (dataField is List) {
            return dataField;
          }
        } else if (responseData is List) {
          return responseData;
        }
      }

      return [];
    } on DioException catch (e) {
      debugPrint(
        'Gagal memuat daftar kelas: ${e.message}',
      );

      return [];
    }
  }

  // ============================================================
  // 11.1 ADMIN: AMBIL SISWA BERDASARKAN KELAS
  // ============================================================

  Future<List<dynamic>> getStudentsByClass(int classId) async {
    try {
      final response = await _dio.get('/students?class_id=$classId');
      if (response.statusCode == 200 && response.data != null) {
        final data = response.data;
        if (data is Map && data['data'] is List) {
          return data['data'];
        }
        if (data is List) {
          return data;
        }
      }
      return [];
    } catch (e) {
      debugPrint('Gagal mengambil daftar siswa: $e');
      return [];
    }
  }

  // ============================================================
  // 12. ADMIN: TAMBAH / UPDATE JADWAL KBM
  // ============================================================

  Future<bool> createKbmSchedule(
    Map<String, dynamic> scheduleData,
  ) async {
    try {
      final response = await _dio.post(
        '/kbm',
        data: scheduleData,
      );

      return response.statusCode == 201 ||
          response.statusCode == 200;
    } on DioException catch (e) {
      debugPrint(
        'Gagal menambah/memperbarui jadwal KBM: ${e.message}',
      );

      return false;
    }
  }

  Future<bool> updateKbmSchedule(
    dynamic scheduleId,
    Map<String, dynamic> scheduleData,
  ) async {
    try {
      final response = await _dio.put(
        '/kbm/$scheduleId',
        data: scheduleData,
      );

      return response.statusCode == 200 ||
          response.statusCode == 201 ||
          (response.data is Map && response.data['success'] == true);
    } on DioException catch (e) {
      debugPrint(
        'Gagal memperbarui jadwal KBM: ${e.message}',
      );

      return false;
    }
  }

  // ============================================================
  // 13. ADMIN: HAPUS JADWAL KBM
  // ============================================================

  Future<bool> deleteKbmSchedule(
    dynamic scheduleId,
  ) async {
    try {
      final response = await _dio.delete(
        '/kbm/$scheduleId',
      );

      return response.statusCode == 200 ||
          response.statusCode == 204 ||
          (response.data is Map && response.data['success'] == true);
    } on DioException catch (e) {
      debugPrint(
        'Gagal menghapus jadwal: ${e.message}',
      );

      return false;
    }
  }

  // ============================================================
  // 14. ADMIN: TAMBAH SISWA BARU
  // ============================================================

  Future<bool> addStudent(
    Map<String, dynamic> studentData,
  ) async {
    try {
      final response = await _dio.post(
        '/admin/students',
        data: studentData,
      );

      return response.statusCode == 201 ||
          (response.statusCode == 200 &&
              response.data is Map &&
              response.data['success'] == true);
    } on DioException catch (e) {
      debugPrint(
        'Gagal mendaftarkan siswa baru: ${e.message}',
      );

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
      debugPrint(
        'Gagal memperbarui data siswa: ${e.message}',
      );

      return false;
    }
  }

  // ============================================================
  // 15. ADMIN: HAPUS SISWA
  // ============================================================

  Future<bool> deleteStudent(dynamic studentId) async {
    try {
      final response = await _dio.delete(
        '/admin/students/$studentId',
      );

      return response.statusCode == 200 ||
          (response.data is Map && response.data['success'] == true);
    } on DioException catch (e) {
      debugPrint(
        'Gagal menghapus siswa: ${e.message}',
      );

      return false;
    }
  }
}