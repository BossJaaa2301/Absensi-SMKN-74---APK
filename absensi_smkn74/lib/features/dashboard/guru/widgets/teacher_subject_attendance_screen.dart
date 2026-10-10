import 'package:flutter/material.dart';
import '../../../../core/network/dio_client.dart';

class TeacherSubjectAttendanceScreen extends StatefulWidget {
  final Map<String, dynamic> teacherData;

  const TeacherSubjectAttendanceScreen({super.key, required this.teacherData});

  @override
  State<TeacherSubjectAttendanceScreen> createState() => _TeacherSubjectAttendanceScreenState();
}

class _TeacherSubjectAttendanceScreenState extends State<TeacherSubjectAttendanceScreen> {
  bool _isLoading = true;
  List<dynamic> _schedules = [];
  String _errorMessage = '';

  @override
  void initState() {
    super.initState();
    _fetchTeacherSchedules();
  }

  // Mengambil jadwal mengajar guru hari ini dari server
  Future<void> _fetchTeacherSchedules() async {
    try {
      final dio = DioClient().dio;
      final teacherId = widget.teacherData['id'];
      
      // Contoh endpoint API untuk mengambil jadwal guru hari ini
      final response = await dio.get('/teacher/schedules/today', queryParameters: {
        'teacher_id': teacherId,
      });

      if (response.data['success'] == true) {
        if (!mounted) return;
        setState(() {
          _schedules = response.data['data'] ?? [];
          _isLoading = false;
        });
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Gagal memuat jadwal mengajar.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        // Data Dummy untuk simulasi jika endpoint belum siap di backend
        _schedules = [
          {
            'id': 1,
            'subject_name': 'Seni Musik & Budaya',
            'class_name': 'X Seni Musik',
            'start_time': '07.30',
            'end_time': '09.00',
            'is_attended': false, // Status awal belum absen
          },
          {
            'id': 2,
            'subject_name': 'Kesenian Daerah',
            'class_name': 'XI Seni Tari',
            'start_time': '10.05',
            'end_time': '10.50',
            'is_attended': false, // Status awal belum absen
          },
        ];
      });
    }
  }

  // Fungsi saat tombol absen diklik
  Future<void> _submitSubjectAttendance(int index, int scheduleId) async {
    try {
      // Kirim request ke backend bahwa guru sudah melakukan absen di mapel ini
      // final dio = DioClient().dio;
      // final response = await dio.post('/teacher/subject-attendance', data: {
      //   'teacher_id': widget.teacherData['id'],
      //   'schedule_id': scheduleId,
      // });

      // Simulasi sukses langsung merubah state tombol menjadi hijau
      setState(() {
        _schedules[index]['is_attended'] = true;
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Berhasil Absen Mata Pelajaran!'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal melakukan absensi mapel.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('Absen Mata Pelajaran', style: TextStyle(color: Colors.white, fontSize: 18)),
        backgroundColor: const Color(0xFF1E3A8A),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _schedules.isEmpty
              ? Center(
                  child: Text(
                    _errorMessage.isNotEmpty ? _errorMessage : 'Tidak ada jadwal mengajar hari ini.',
                    style: const TextStyle(color: Colors.grey),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _schedules.length,
                  itemBuilder: (context, index) {
                    final item = _schedules[index];
                    final bool isAttended = item['is_attended'] ?? false;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.blue.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  item['class_name'] ?? '-',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A)),
                                ),
                              ),
                              Row(
                                children: [
                                  const Icon(Icons.access_time_rounded, size: 14, color: Colors.grey),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${item['start_time']} - ${item['end_time']} WIB',
                                    style: const TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.w500),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            item['subject_name'] ?? 'Mata Pelajaran',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                          ),
                          const SizedBox(height: 14),
                          SizedBox(
                            width: double.infinity,
                            height: 44,
                            child: ElevatedButton(
                              onPressed: isAttended
                                  ? null // Jika sudah absen, tombol dimatikan
                                  : () => _submitSubjectAttendance(index, item['id']),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: isAttended ? Colors.green : Colors.red, // Merah sebelum diklik, Hijau setelah diklik
                                foregroundColor: Colors.white,
                                disabledBackgroundColor: Colors.green.shade400,
                                disabledForegroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                elevation: 0,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    isAttended ? Icons.check_circle_rounded : Icons.touch_app_rounded,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    isAttended ? 'Berhasil Absen Mapel' : 'Klik Untuk Absen Mengajar',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}