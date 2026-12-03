import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/constants/app_constants.dart';

class TeacherBkService {
  final String baseUrl = AppConstants.baseUrl; 

  // 1. Ambil daftar kelas untuk dropdown
  Future<List<dynamic>> getClasses() async {
    final response = await http.get(Uri.parse('$baseUrl/teacher-bk/classes'));
    if (response.statusCode == 200) {
      final json = jsonDecode(response.body);
      return json['data'] ?? [];
    }
    throw Exception('Gagal memuat daftar kelas');
  }

  // 2. Ambil daftar siswa berdasarkan kelas
  Future<List<dynamic>> getStudentsByClass(int classId) async {
    final response = await http.get(Uri.parse('$baseUrl/teacher-bk/class/$classId/students'));
    if (response.statusCode == 200) {
      final json = jsonDecode(response.body);
      return json['data'] ?? [];
    }
    throw Exception('Gagal memuat daftar siswa');
  }

  // 3. Ambil detail 3 data BK siswa (Kehadiran, Keterlambatan, Pelanggaran)
  Future<Map<String, dynamic>> getStudentDetails(int studentId) async {
    final response = await http.get(Uri.parse('$baseUrl/teacher-bk/student/$studentId/details'));
    if (response.statusCode == 200) {
      final json = jsonDecode(response.body);
      if (json is Map && json['data'] is Map) {
        return Map<String, dynamic>.from(json['data']);
      }
      return {};
    }
    throw Exception('Gagal memuat detail siswa');
  }

  // 4. Tambah catatan baru BK (Kehadiran / Keterlambatan / Pelanggaran)
  Future<bool> storeBkRecord(int studentId, Map<String, dynamic> recordData) async {
    final response = await http.post(
      Uri.parse('$baseUrl/teacher-bk/student/$studentId/record'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(recordData),
    );

    if (response.statusCode == 201) {
      return true;
    }
    throw Exception('Gagal menyimpan catatan BK');
  }
}
