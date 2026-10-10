import 'package:flutter/material.dart';
import '../../../../core/network/api_service.dart';
import 'teacher_attendance_schedule_detail_screen.dart';
import 'tambah_jadwal_absen_mapel_guru.dart';

class ManageTeacherAttendanceSchedulesScreen extends StatefulWidget {
  const ManageTeacherAttendanceSchedulesScreen({super.key});

  @override
  State<ManageTeacherAttendanceSchedulesScreen> createState() =>
      _ManageTeacherAttendanceSchedulesScreenState();
}

class _ManageTeacherAttendanceSchedulesScreenState
    extends State<ManageTeacherAttendanceSchedulesScreen> {
  final ApiService _apiService = ApiService();
  bool _isLoading = true;
  List<dynamic> _teachersList = [];
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _fetchTeachers();
  }

  Future<void> _fetchTeachers() async {
    setState(() => _isLoading = true);
    try {
      final response = await _apiService.getAllTeachers();
      if (mounted) {
        setState(() {
          _teachersList = response;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal memuat data guru: $e')));
      }
    }
  }

  Future<void> _addTeacherSchedule() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const TambahJadwalAbsenMapelScreen()),
    );
    if (saved == true) {
      await _fetchTeachers();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Filter pencarian nama guru atau NIP
    final filteredTeachers = _teachersList.where((teacher) {
      final name = teacher['name']?.toString().toLowerCase() ?? '';
      final nip = teacher['nip']?.toString().toLowerCase() ?? '';
      return name.contains(_searchQuery.toLowerCase()) ||
          nip.contains(_searchQuery.toLowerCase());
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text(
          'Jadwal Absen Guru',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          // Header / Search Bar
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: TextField(
              onChanged: (value) => setState(() => _searchQuery = value),
              decoration: InputDecoration(
                hintText: 'Cari nama guru atau NIP...',
                prefixIcon: const Icon(Icons.search, color: Color(0xFF1E3A8A)),
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                    color: Color(0xFF1E3A8A),
                    width: 1.5,
                  ),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
            ),
          ),
          const Divider(height: 1, thickness: 1, color: Color(0xFFE2E8F0)),

          // List Guru
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : filteredTeachers.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Icon(
                          Icons.person_off_rounded,
                          size: 50,
                          color: Colors.grey,
                        ),
                        SizedBox(height: 12),
                        Text(
                          'Tidak ada guru ditemukan.',
                          style: TextStyle(color: Colors.grey, fontSize: 14),
                        ),
                      ],
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _fetchTeachers,
                    child: ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: filteredTeachers.length,
                      itemBuilder: (context, index) {
                        final teacher = filteredTeachers[index];
                        final teacherId =
                            teacher['user_id']?.toString() ??
                            teacher['id']?.toString() ??
                            '';
                        final teacherName =
                            teacher['name']?.toString() ?? 'Tanpa Nama';
                        final teacherNip = teacher['nip']?.toString() ?? '-';

                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.03),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            leading: CircleAvatar(
                              backgroundColor: const Color(
                                0xFF1E3A8A,
                              ).withValues(alpha: 0.1),
                              child: const Icon(
                                Icons.person_rounded,
                                color: Color(0xFF1E3A8A),
                              ),
                            ),
                            title: Text(
                              teacherName,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                'NIP: $teacherNip',
                                style: const TextStyle(
                                  color: Colors.grey,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            trailing: const Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 16,
                              color: Color(0xFF1E3A8A),
                            ),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      TeacherAttendanceScheduleDetailScreen(
                                        teacherId: teacherId,
                                        teacherName: teacherName,
                                      ),
                                ),
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addTeacherSchedule,
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Tambah Jadwal'),
      ),
    );
  }
}
