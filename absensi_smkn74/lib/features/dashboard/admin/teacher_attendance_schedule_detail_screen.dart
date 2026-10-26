import 'package:flutter/material.dart';
import '../../../../core/network/api_service.dart';

class TeacherAttendanceScheduleDetailScreen extends StatefulWidget {
  final String teacherId;
  final String teacherName;

  const TeacherAttendanceScheduleDetailScreen({
    super.key,
    required this.teacherId,
    required this.teacherName,
  });

  @override
  State<TeacherAttendanceScheduleDetailScreen> createState() =>
      _TeacherAttendanceScheduleDetailScreenState();
}

class _TeacherAttendanceScheduleDetailScreenState
    extends State<TeacherAttendanceScheduleDetailScreen> {
  final ApiService _apiService = ApiService();
  bool _isLoading = true;
  List<dynamic> _allSchedules = [];
  String? _selectedDay;

  final List<String> _daysList = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat'];

  @override
  void initState() {
    super.initState();
    _fetchTeacherSchedules();
  }

  Future<void> _fetchTeacherSchedules() async {
    setState(() => _isLoading = true);
    try {
      final schedules = await _apiService.getTeacherSchedulesByTeacherId(
        widget.teacherId,
      );
      if (mounted) {
        setState(() {
          _allSchedules = schedules;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal memuat jadwal guru: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Filter jadwal berdasarkan hari yang dipilih dari dropdown
    final filteredSchedules = _selectedDay == null
        ? []
        : _allSchedules.where((schedule) {
            final day =
                schedule['day']?.toString() ??
                schedule['hari']?.toString() ??
                '';
            return day.toLowerCase() == _selectedDay!.toLowerCase();
          }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(
          widget.teacherName,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Info Card Guru
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E3A8A).withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFF1E3A8A).withValues(alpha: 0.1),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.info_outline_rounded,
                          color: Color(0xFF1E3A8A),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Pilih hari terlebih dahulu untuk melihat jadwal KBM ${widget.teacherName}.',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF334155),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Dropdown Pilihan Hari
                  DropdownButtonFormField<String>(
                    initialValue: _selectedDay,
                    decoration: InputDecoration(
                      labelText: 'Pilih Hari Mengajar',
                      prefixIcon: const Icon(
                        Icons.calendar_today_rounded,
                        color: Color(0xFF1E3A8A),
                        size: 20,
                      ),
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
                      filled: true,
                      fillColor: Colors.white,
                    ),
                    items: _daysList.map((day) {
                      return DropdownMenuItem<String>(
                        value: day,
                        child: Text(day),
                      );
                    }).toList(),
                    onChanged: (val) {
                      setState(() {
                        _selectedDay = val;
                      });
                    },
                  ),
                  const SizedBox(height: 24),

                  // Bagian Daftar Jadwal KBM (Hanya tampil jika hari dipilih)
                  if (_selectedDay == null)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 40),
                        child: Column(
                          children: [
                            Icon(
                              Icons.touch_app_rounded,
                              size: 48,
                              color: Colors.grey,
                            ),
                            SizedBox(height: 12),
                            Text(
                              'Silakan pilih hari pada dropdown di atas.',
                              style: TextStyle(
                                color: Colors.grey,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else if (filteredSchedules.isEmpty)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.event_busy_rounded,
                              size: 48,
                              color: Colors.grey,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Tidak ada jadwal KBM untuk hari $_selectedDay.',
                              style: const TextStyle(
                                color: Colors.grey,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Jadwal Hari $_selectedDay (${filteredSchedules.length} Mapel)',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 12),
                        ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: filteredSchedules.length,
                          itemBuilder: (context, index) {
                            final schedule = filteredSchedules[index];
                            final subjectName =
                                schedule['subject_name'] ??
                                schedule['nama_mapel'] ??
                                'Mata Pelajaran';
                            final className =
                                schedule['class_name'] ??
                                schedule['kelas'] ??
                                'Kelas';
                            final jamKe = schedule['jam_ke'] ?? '-';
                            final startTime =
                                schedule['start_time'] ??
                                schedule['jam_mulai'] ??
                                '';
                            final endTime =
                                schedule['end_time'] ??
                                schedule['jam_selesai'] ??
                                '';

                            // Cek status kehadiran jika tersedia pada data guru
                            final bool isAttended =
                                schedule['is_attended'] == true ||
                                schedule['is_attended'] == 1 ||
                                schedule['is_attended'] == '1';

                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: isAttended
                                      ? const Color(
                                          0xFF16A34A,
                                        ).withValues(alpha: 0.35)
                                      : Colors.transparent,
                                  width: 1.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.03),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          subjectName,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15,
                                            color: Color(0xFF0F172A),
                                          ),
                                        ),
                                      ),
                                      if (isAttended)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFDCFCE7),
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                          ),
                                          child: const Text(
                                            'Sudah Absen',
                                            style: TextStyle(
                                              color: Color(0xFF16A34A),
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    '$className - $jamKe',
                                    style: const TextStyle(
                                      color: Colors.grey,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '$startTime - $endTime WIB',
                                    style: const TextStyle(
                                      color: Color(0xFF1E3A8A),
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                ],
              ),
            ),
    );
  }
}
