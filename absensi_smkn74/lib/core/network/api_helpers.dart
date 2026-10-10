// lib/services/core/api_helpers.dart
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

class ApiHelpers {
  static String parseErrorMessage(DioException e, String fallbackMessage) {
    try {
      final data = e.response?.data;

      if (data is Map) {
        if (data['message'] != null) return data['message'].toString();
        if (data['error'] != null) return data['error'].toString();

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

      if (data is String && data.isNotEmpty) return data;
      if (e.message != null && e.message!.isNotEmpty) return e.message!;
    } catch (_) {}

    return fallbackMessage;
  }

  static Map<String, dynamic>? findMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return null;
  }

  static int toInt(dynamic value) {
    if (value is int) return value;
    if (value is double) return value.toInt();
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '0') ?? 0;
  }

  static String addCacheBuster(String url) {
    if (url.trim().isEmpty) return url;
    final separator = url.contains('?') ? '&' : '?';
    return '$url${separator}t=${DateTime.now().millisecondsSinceEpoch}';
  }

  static String? extractAvatarUrl(dynamic data) {
    try {
      final root = findMap(data);
      if (root == null) return null;

      final directAvatar = root['avatar_url'] ?? root['avatar'];
      if (directAvatar != null && directAvatar.toString().trim().isNotEmpty) {
        return directAvatar.toString().trim();
      }

      final dataMap = findMap(root['data']);
      if (dataMap != null) {
        final avatar = dataMap['avatar_url'] ?? dataMap['avatar'];
        if (avatar != null && avatar.toString().trim().isNotEmpty) {
          return avatar.toString().trim();
        }

        final user = findMap(dataMap['user']);
        if (user != null) {
          final userAvatar = user['avatar_url'] ?? user['avatar'];
          if (userAvatar != null && userAvatar.toString().trim().isNotEmpty) {
            return userAvatar.toString().trim();
          }
        }
      }

      final user = findMap(root['user']);
      if (user != null) {
        final userAvatar = user['avatar_url'] ?? user['avatar'];
        if (userAvatar != null && userAvatar.toString().trim().isNotEmpty) {
          return userAvatar.toString().trim();
        }
      }
    } catch (e) {
      debugPrint('Gagal membaca avatar URL: $e');
    }
    return null;
  }

  static Map<String, dynamic>? extractSummaryData(dynamic responseData) {
    final root = findMap(responseData);
    if (root == null) return null;

    if (_containsSummaryKey(root)) return root;

    for (var key in ['data', 'result', 'summary']) {
      final nestedMap = findMap(root[key]);
      if (nestedMap != null && _containsSummaryKey(nestedMap)) {
        return nestedMap;
      }
    }
    return null;
  }

  static bool _containsSummaryKey(Map<String, dynamic> map) {
    const possibleKeys = [
      'hadir', 'izin', 'sakit', 'alfa', 'alfa', 'absen', 'tidak_hadir', 'tidak_hadir_count'
    ];
    return possibleKeys.any(map.containsKey);
  }
}