// lib/services/core/dio_client.dart
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/app_constants.dart';

class DioClient {
  late final Dio dio;

  DioClient() {
    dio = Dio(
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

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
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
}