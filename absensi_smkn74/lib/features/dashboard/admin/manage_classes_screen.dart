import 'package:flutter/material.dart';
import '../../../core/network/api_service.dart';
import 'manage_students_by_class_screen.dart';

class ManageClassesScreen extends StatefulWidget {
  const ManageClassesScreen({super.key});

  @override
  State<ManageClassesScreen> createState() => _ManageClassesScreenState();
}

class _ManageClassesScreenState extends State<ManageClassesScreen> {
  bool _isLoading = true;
  List<dynamic> _classes = [];
  final ApiService _apiService = ApiService();

  @override
  void initState() {
    super.initState();
    _loadClasses();
  }

  Future<void> _loadClasses() async {
    setState(() => _isLoading = true);
    try {
      final classes = await _apiService.getAllClasses();
      setState(() {
        _classes = classes;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      debugPrint('Gagal memuat kelas: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white, // Latar belakang halaman diubah menjadi putih bersih
      appBar: AppBar(
        title: const Text(
          'Kelola Data Siswa',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        backgroundColor: const Color(0xFF0F172A), // AppBar tetap elegan selaras dengan tema admin
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF0F172A)))
          : _classes.isEmpty
              ? const Center(
                  child: Text(
                    'Tidak ada data kelas.',
                    style: TextStyle(color: Colors.grey, fontSize: 15),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16.0),
                  itemCount: _classes.length,
                  itemBuilder: (context, index) {
                    final itemClass = _classes[index];
                    final className = itemClass['name'] ?? 'Kelas';
                    final classId = itemClass['id'];

                    // Menentukan warna aksen gradasi berdasarkan tingkat kelas (X atau XI)
                    final isClassX = className.startsWith('X ');
                    final gradientColors = isClassX
                        ? [const Color(0xFF3B82F6), const Color(0xFF1D4ED8)] // Biru modern untuk Kelas X
                        : [const Color(0xFF8B5CF6), const Color(0xFF6D28D9)]; // Ungu elegan untuk Kelas XI

                    return Container(
                      margin: const EdgeInsets.only(bottom: 16.0),
                      decoration: BoxDecoration(
                        color: Colors.white, // Latar belakang card box menjadi putih
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey.shade200), // Border tipis yang rapi
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => ManageStudentsByClassScreen(
                                  classId: classId,
                                  className: className,
                                ),
                              ),
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(20.0),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: gradientColors,
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(
                                    Icons.school_rounded,
                                    color: Colors.white,
                                    size: 26,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        className,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF0F172A), // Warna teks judul kelas gelap & kontras
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      const Text(
                                        'Ketuk untuk mengelola data siswa',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey, // Warna teks sub judul abu-abu lembut
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade100,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.arrow_forward_ios_rounded,
                                    size: 14,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}