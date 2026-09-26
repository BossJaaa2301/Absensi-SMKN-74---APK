import 'package:flutter/material.dart';
import '../../../../core/network/api_service.dart';
import 'manage_student_screen.dart';

class StudentListScreen extends StatefulWidget {
  const StudentListScreen({super.key});

  @override
  State<StudentListScreen> createState() => _StudentListScreenState();
}

class _StudentListScreenState extends State<StudentListScreen> {
  final ApiService _apiService = ApiService();

  List<dynamic> _studentList = [];
  bool _isLoading = true;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadAllStudents();
  }

  // Karena di ApiService Anda belum ada method khusus `getAllStudents()` secara langsung tanpa classId, 
  // kita bisa iterate dari semua kelas atau sesuaikan dengan endpoint backend Anda.
  // Di bawah ini kita gunakan logika pemanggilan yang aman:
  Future<void> _loadAllStudents() async {
    setState(() => _isLoading = true);
    try {
      final classes = await _apiService.getAllClasses();
      List<dynamic> allStudents = [];
      
      for (var cls in classes) {
        final classId = int.tryParse(cls['id'].toString()) ?? 0;
        if (classId > 0) {
          final studentsInClass = await _apiService.getStudentsByClass(classId);
          allStudents.addAll(studentsInClass);
        }
      }

      setState(() {
        _studentList = allStudents;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('❌ Error memuat semua siswa: $e');
      setState(() => _isLoading = false);
    }
  }

  String _cleanString(String? text) {
    if (text == null) return '-';
    return text
        .replaceAll('&amp;', '&')
        .replaceAll(RegExp(r'&#x2F;', caseSensitive: false), '/')
        .replaceAll(RegExp(r'&#X2F;', caseSensitive: false), '/')
        .replaceAll('&#x27;', "'")
        .replaceAll('&quot;', '"');
  }

  Future<void> _deleteStudent(dynamic studentId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus Data Siswa'),
        content: const Text('Apakah Anda yakin ingin menghapus siswa ini dari sistem?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        final success = await _apiService.deleteStudent(studentId);
        if (!mounted) return;
        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Data siswa berhasil dihapus!')),
          );
          _loadAllStudents();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Gagal menghapus data siswa dari server.')),
          );
        }
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Terjadi kesalahan: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final filteredList = _studentList.where((student) {
      final name = _cleanString(student['name']?.toString()).toLowerCase();
      final nis = _cleanString(student['nis_nip'] ?? student['nis'] ?? '').toLowerCase();
      final query = _searchQuery.toLowerCase();
      return name.contains(query) || nis.contains(query);
    }).toList();

    // Kelompokkan siswa berdasarkan Kelas & Jurusan
    final Map<String, List<dynamic>> groupedStudents = {};

    for (var student in filteredList) {
      final className = _cleanString(student['class_name'] ?? student['class']?['name'] ?? 'Tanpa Kelas');
      final major = _cleanString(student['major'] ?? student['class']?['major'] ?? 'Umum');
      
      final groupKey = '$className • $major';

      if (!groupedStudents.containsKey(groupKey)) {
        groupedStudents[groupKey] = [];
      }
      groupedStudents[groupKey]!.add(student);
    }

    // Urutkan siswa di dalam kelompok berdasarkan NISN / NIS
    groupedStudents.forEach((key, list) {
      list.sort((a, b) {
        final nisA = _cleanString(a['nis_nip'] ?? a['nis'] ?? '');
        final nisB = _cleanString(b['nis_nip'] ?? b['nis'] ?? '');
        return nisA.compareTo(nisB);
      });
    });

    final sortedGroupKeys = groupedStudents.keys.toList()..sort();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('Kelola Data Siswa', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: TextField(
              onChanged: (val) => setState(() => _searchQuery = val),
              decoration: InputDecoration(
                hintText: 'Cari nama atau NISN siswa...',
                prefixIcon: const Icon(Icons.search, color: Color(0xFF1E3A8A)),
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF1E3A8A), width: 1.5)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : sortedGroupKeys.isEmpty
                    ? const Center(child: Text('Tidak ada data siswa ditemukan.', style: TextStyle(color: Colors.grey)))
                    : RefreshIndicator(
                        onRefresh: _loadAllStudents,
                        child: ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: sortedGroupKeys.length,
                          itemBuilder: (context, groupIndex) {
                            final groupKey = sortedGroupKeys[groupIndex];
                            final studentsInGroup = groupedStudents[groupKey]!;

                            return Container(
                              margin: const EdgeInsets.only(bottom: 20),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 4))],
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                    decoration: const BoxDecoration(
                                      color: Color(0xFF1E3A8A),
                                      borderRadius: BorderRadius.only(topLeft: Radius.circular(15), topRight: Radius.circular(15)),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.class_rounded, color: Colors.white, size: 20),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(groupKey, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(10)),
                                          child: Text('${studentsInGroup.length} Siswa', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w500)),
                                        ),
                                      ],
                                    ),
                                  ),
                                  ListView.separated(
                                    shrinkWrap: true,
                                    physics: const NeverScrollableScrollPhysics(),
                                    itemCount: studentsInGroup.length,
                                    separatorBuilder: (context, index) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
                                    itemBuilder: (context, studentIndex) {
                                      final student = studentsInGroup[studentIndex];
                                      final name = _cleanString(student['name']);
                                      final nisn = _cleanString(student['nis_nip'] ?? student['nis']);

                                      return ListTile(
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                                        title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF0F172A))),
                                        subtitle: Text('NISN: $nisn', style: const TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w500)),
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            IconButton(
                                              icon: const Icon(Icons.edit_rounded, color: Colors.orange, size: 20),
                                              onPressed: () async {
                                                await Navigator.push(
                                                  context,
                                                  MaterialPageRoute(builder: (_) => ManageStudentScreen(studentData: student)),
                                                );
                                                _loadAllStudents();
                                              },
                                            ),
                                            IconButton(
                                              icon: const Icon(Icons.delete_rounded, color: Colors.red, size: 20),
                                              onPressed: () => _deleteStudent(student['id']),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF1E3A8A),
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ManageStudentScreen()),
          );
          _loadAllStudents();
        },
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('Tambah Siswa', style: TextStyle(color: Colors.white)),
      ),
    );
  }
}