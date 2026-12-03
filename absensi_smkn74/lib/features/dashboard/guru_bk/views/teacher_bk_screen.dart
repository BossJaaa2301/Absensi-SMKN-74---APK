import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../auth/login_screen.dart';
import 'student_detail_bk_screen.dart';

class TeacherBkScreen extends StatefulWidget {
  final Map<String, dynamic>? userData;

  const TeacherBkScreen({super.key, this.userData});

  @override
  State<TeacherBkScreen> createState() => _TeacherBkScreenState();
}

class _TeacherBkScreenState extends State<TeacherBkScreen> {
  bool _isLoadingClasses = true;
  bool _isLoadingStudents = false;
  List<dynamic> _classList = [];
  dynamic _selectedClass;
  List<dynamic> _studentList = [];

  // Data profil guru BK
  String _bkName = "Guru Bimbingan Konseling";
  String _bkNip = "-";
  String _currentDate = "";

  @override
  void initState() {
    super.initState();
    _setCurrentDate();
    _loadProfile();
    _fetchClasses();
  }

  void _loadProfile() async {
    if (widget.userData != null) {
      setState(() {
        if (widget.userData!['name'] != null && widget.userData!['name'].toString().isNotEmpty) {
          _bkName = widget.userData!['name'].toString();
        }
        if (widget.userData!['nis_nip'] != null && widget.userData!['nis_nip'].toString().isNotEmpty) {
          _bkNip = widget.userData!['nis_nip'].toString();
        }
      });
    } else {
      final prefs = await SharedPreferences.getInstance();
      final name = prefs.getString('user_name') ?? prefs.getString('name');
      final nip = prefs.getString('user_nip') ?? prefs.getString('nis_nip');
      if (mounted) {
        setState(() {
          if (name != null && name.isNotEmpty) _bkName = name;
          if (nip != null && nip.isNotEmpty) _bkNip = nip;
        });
      }
    }
  }

  void _setCurrentDate() {
    final now = DateTime.now();
    _currentDate = "${now.day.toString().padLeft(2, '0')}-${now.month.toString().padLeft(2, '0')}-${now.year}";
  }

  Future<void> _fetchClasses() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';

      final response = await http.get(
        Uri.parse('${AppConstants.baseUrl}/teacher-bk/classes'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && mounted) {
          setState(() {
            _classList = data['data'] ?? [];
            _isLoadingClasses = false;
          });
        }
      } else {
        if (mounted) setState(() => _isLoadingClasses = false);
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingClasses = false);
      debugPrint('Error fetch classes: $e');
    }
  }

  Future<void> _fetchStudentsByClass(dynamic classId) async {
    setState(() {
      _isLoadingStudents = true;
      _studentList = [];
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';

      final response = await http.get(
        Uri.parse('${AppConstants.baseUrl}/teacher-bk/class/$classId/students'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && mounted) {
          setState(() {
            _studentList = data['data'] ?? [];
            _isLoadingStudents = false;
          });
        }
      } else {
        if (mounted) setState(() => _isLoadingStudents = false);
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingStudents = false);
      debugPrint('Error fetch students: $e');
    }
  }

  void _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        elevation: 0,
        title: const Text(
          'Dashboard Guru BK',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout_rounded, color: Colors.redAccent),
            onPressed: _logout,
            tooltip: 'Keluar',
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // KARTU PROFIL UTAMA
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      border: Border.all(color: const Color(0xFF38BDF8), width: 2),
                    ),
                    child: const Icon(Icons.person_rounded, size: 35, color: Color(0xFF0284C7)),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _bkName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'NIP: $_bkNip',
                          style: const TextStyle(color: Color(0xFF38BDF8), fontSize: 13, fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Tanggal Hari Ini: $_currentDate',
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // LABEL PILIH KELAS
            const Text(
              'Pilih Kelas Bimbingan',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
            ),
            const SizedBox(height: 8),

            // DROPDOWN KELAS
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFCBD5E1)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 5,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: _isLoadingClasses
                  ? const Padding(
                      padding: EdgeInsets.all(14.0),
                      child: Center(child: SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))),
                    )
                  : DropdownButtonHideUnderline(
                      child: DropdownButton<dynamic>(
                        value: _selectedClass,
                        hint: const Text('-- Pilih Kelas --', style: TextStyle(color: Colors.grey)),
                        isExpanded: true,
                        items: _classList.map((cls) {
                          return DropdownMenuItem<dynamic>(
                            value: cls['id'],
                            child: Text(cls['name'] ?? cls['class_name'] ?? 'Kelas', style: const TextStyle(fontWeight: FontWeight.w500)),
                          );
                        }).toList(),
                        onChanged: (value) {
                          setState(() {
                            _selectedClass = value;
                          });
                          if (value != null) {
                            _fetchStudentsByClass(value);
                          }
                        },
                      ),
                    ),
            ),
            const SizedBox(height: 24),

            // DAFTAR SISWA KELAS
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Daftar Siswa',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                ),
                if (_studentList.isNotEmpty)
                  Text(
                    'Total: ${_studentList.length} Siswa',
                    style: const TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.w600),
                  ),
              ],
            ),
            const SizedBox(height: 8),

            // KOTAK TABEL / DAFTAR SISWA
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 5,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Column(
                  children: [
                    // Header Tabel
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      color: const Color(0xFF0F172A),
                      child: const Row(
                        children: [
                          SizedBox(width: 35, child: Text('No', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13))),
                          Expanded(child: Text('Nama Siswa', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13))),
                          SizedBox(width: 80, child: Text('NIS', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13), textAlign: TextAlign.right)),
                          SizedBox(width: 26),
                        ],
                      ),
                    ),
                    // Isi Konten Tabel
                    _isLoadingStudents
                        ? const Padding(
                            padding: EdgeInsets.all(30.0),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        : _selectedClass == null
                            ? const Padding(
                                padding: EdgeInsets.all(30.0),
                                child: Center(
                                  child: Text(
                                    'Silakan pilih kelas terlebih dahulu.',
                                    style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic),
                                  ),
                                ),
                              )
                            : _studentList.isEmpty
                                ? const Padding(
                                    padding: EdgeInsets.all(30.0),
                                    child: Center(
                                      child: Text(
                                        'Tidak ada data siswa pada kelas ini.',
                                        style: TextStyle(color: Colors.grey),
                                      ),
                                    ),
                                  )
                                : ListView.builder(
                                    shrinkWrap: true,
                                    physics: const NeverScrollableScrollPhysics(),
                                    itemCount: _studentList.length,
                                    itemBuilder: (context, index) {
                                      final student = _studentList[index];
                                      return Material(
                                        color: index % 2 == 0 ? Colors.white : const Color(0xFFF8FAFC),
                                        child: InkWell(
                                          onTap: () {
                                            final rawId = student['id'];
                                            final int studentId = rawId is int
                                                ? rawId
                                                : int.tryParse(rawId?.toString() ?? '0') ?? 0;
                                            final String studentName = student['name']?.toString() ?? 'Siswa';
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) => StudentDetailBkScreen(
                                                  studentId: studentId,
                                                  studentName: studentName,
                                                ),
                                              ),
                                            );
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                            decoration: BoxDecoration(
                                              border: Border(bottom: BorderSide(color: Colors.grey.shade100)),
                                            ),
                                            child: Row(
                                              children: [
                                                SizedBox(
                                                  width: 35,
                                                  child: Text('${index + 1}', style: const TextStyle(fontSize: 13, color: Colors.grey)),
                                                ),
                                                Expanded(
                                                  child: Text(
                                                    student['name'] ?? '-',
                                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF1E293B)),
                                                  ),
                                                ),
                                                SizedBox(
                                                  width: 80,
                                                  child: Text(
                                                    student['nis'] ?? '-',
                                                    style: const TextStyle(fontSize: 13, color: Colors.grey),
                                                    textAlign: TextAlign.right,
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                const Icon(Icons.chevron_right_rounded, size: 18, color: Colors.grey),
                                              ],
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
