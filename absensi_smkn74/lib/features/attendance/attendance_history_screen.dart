import 'package:flutter/material.dart';
import '../../core/network/api_service.dart';

class AttendanceScreen extends StatefulWidget {
  final Map<String, dynamic> userData;

  const AttendanceScreen({super.key, required this.userData});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  final ApiService _apiService = ApiService();
  
  bool _isLoadingHistory = true;
  List<dynamic> _historyList = [];

  @override
  void initState() {
    super.initState();
    _fetchAttendanceHistory();
  }

  // Ambil Riwayat Absensi (Fleksibel mendeteksi ID & Struktur Response API)
  Future<void> _fetchAttendanceHistory() async {
    try {
      final userIdDynamic = widget.userData['id'] ?? widget.userData['nis_nip'];
      if (userIdDynamic == null) {
        if (mounted) setState(() => _isLoadingHistory = false);
        return;
      }
      
      final int? userId = int.tryParse(userIdDynamic.toString());
      if (userId == null) {
        if (mounted) setState(() => _isLoadingHistory = false);
        return;
      }

      debugPrint('🔄 Mengambil riwayat absensi untuk user ID: $userId');
      
      final response = await _apiService.getAttendanceHistory(userId);
      debugPrint('📥 Response History API: ${response.data}');

      if (mounted) {
        setState(() {
          final responseData = response.data;
          
          if (responseData is Map) {
            if (responseData['data'] is List) {
              _historyList = responseData['data'];
            } else if (responseData['result'] is List) {
              _historyList = responseData['result'];
            } else {
              _historyList = [];
            }
          } else if (responseData is List) {
            _historyList = responseData;
          } else {
            _historyList = [];
          }

          _isLoadingHistory = false;
        });
      }
    } catch (e) {
      debugPrint('❌ Error fetch history: $e');
      if (mounted) {
        setState(() => _isLoadingHistory = false);
      }
    }
  }

  // Helper untuk memformat teks status agar menampilkan "Alfa" untuk status alpha/otomatis alpha
  String _formatStatusText(String rawStatus) {
    final lower = rawStatus.toLowerCase();
    if (lower.contains('alpha')) {
      return 'Alfa';
    }
    // Kapitalisasi huruf pertama untuk status lain (Hadir, Izin, Sakit)
    if (lower.isEmpty) return '-';
    return lower[0].toUpperCase() + lower.substring(1);
  }

  String _formatNotesText(dynamic rawNotes) {
    if (rawNotes == null) return '-';
    String notes = rawNotes.toString().trim();
    if (notes.isEmpty || notes == '-') return '-';
    return notes
        .replaceAll(RegExp(r'\bOtomatis Alpha\b', caseSensitive: false), 'Otomatis Alfa')
        .replaceAll(RegExp(r'\bAlpha\b', caseSensitive: false), 'Alfa');
  }

  // Pop-up Rincian Presensi Saat Kartu Diketuk (Disesuaikan dengan Status & Keterangan Backend)
  void _showDetailDialog(BuildContext context, Map<String, dynamic> item) {
    final String studentName = widget.userData['name'] ?? 'Siswa';
    final String nisn = widget.userData['nis_nip'] ?? '-';
    
    // Pemetaan Tanggal & Waktu Presensi Masuk & Keluar
    final String date = item['formatted_date']?.toString() ?? item['date']?.toString().split('T')[0] ?? '-';
    final String checkInTime = item['check_in_time']?.toString() ?? item['time']?.toString() ?? '-';
    final String checkOutTime = item['check_out_time']?.toString() ?? '-';
    final String distance = item['distance_meters']?.toString() ?? '-';
    
    final String rawStatus = (item['status'] ?? '-').toString();
    final String statusDisplay = _formatStatusText(rawStatus);
    final String notes = _formatNotesText(item['notes']);

    // Pembersihan Format Kelas (Hanya mengambil tingkat X atau XI)
    final String rawClass = item['class_name']?.toString() ?? widget.userData['class_name'] ?? 'X';
    final String kelasTingkat = rawClass.toUpperCase().contains('XI') ? 'XI' : 'X';

    // Pembersihan & Normalisasi Jurusan Baku
    final String rawMajor = item['major_name']?.toString() ?? widget.userData['major'] ?? rawClass;
    String jurusanBersih = 'Seni Karawitan';
    if (rawMajor.toLowerCase().contains('teater')) {
      jurusanBersih = 'Seni Teater';
    } else if (rawMajor.toLowerCase().contains('musik')) {
      jurusanBersih = 'Seni Musik';
    } else if (rawMajor.toLowerCase().contains('tari')) {
      jurusanBersih = 'Seni Tari';
    } else {
      jurusanBersih = 'Seni Karawitan';
    }

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: const [
              Icon(Icons.verified, color: Color(0xFF1E3A8A)),
              SizedBox(width: 8),
              Text('Rincian Presensi', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Divider(),
                _buildDetailRow(Icons.badge, 'NISN', nisn),
                _buildDetailRow(Icons.person, 'NAMA SISWA', studentName),
                _buildDetailRow(Icons.class_, 'KELAS', kelasTingkat),
                _buildDetailRow(Icons.school, 'JURUSAN', jurusanBersih),
                _buildDetailRow(Icons.location_city, 'NAMA SEKOLAH', 'SMKN 74 Jakarta'),
                _buildDetailRow(Icons.calendar_today, 'TANGGAL', date),
                _buildDetailRow(Icons.access_time_filled, 'WAKTU MASUK', checkInTime == '-' ? '-' : '$checkInTime WIB'),
                _buildDetailRow(Icons.exit_to_app, 'WAKTU PULANG', checkOutTime == '-' || checkOutTime == 'Belum Absen Keluar' ? 'Belum Absen Keluar' : '$checkOutTime WIB'),
                _buildDetailRow(Icons.social_distance, 'JARAK RADIUS', distance == '-' ? '-' : '$distance Meter'),
                
                // Status dengan penanganan warna merah khusus untuk Alfa
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline, size: 18, color: Colors.grey[700]),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 110,
                        child: Text('STATUS', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey[700])),
                      ),
                      const Text(': ', style: TextStyle(fontWeight: FontWeight.bold)),
                      Expanded(
                        child: Text(
                          statusDisplay,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: statusDisplay == 'Alfa' ? Colors.red : const Color(0xFF0F172A),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                _buildDetailRow(Icons.notes, 'KETERANGAN', notes),
              ],
            ),
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1E3A8A),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () => Navigator.pop(context),
              child: const Text('Tutup', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: Colors.grey[700]),
          const SizedBox(width: 10),
          SizedBox(
            width: 110,
            child: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey[700])),
          ),
          const Text(': ', style: TextStyle(fontWeight: FontWeight.bold)),
          Expanded(
            child: Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF0F172A))),
          ),
        ],
      ),
    );
  }

  Widget _buildCardRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(icon, size: 14, color: Colors.grey[600]),
          const SizedBox(width: 8),
          SizedBox(
            width: 105,
            child: Text(label, style: TextStyle(fontSize: 11, color: Colors.grey[600], fontWeight: FontWeight.w500)),
          ),
          const Text(': ', style: TextStyle(fontSize: 11, color: Colors.grey)),
          Expanded(
            child: Text(value, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF1E293B))),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text(
          'Riwayat Absensi Saya',
          style: TextStyle(color: Colors.white, fontSize: 18),
        ),
        backgroundColor: const Color(0xFF1E3A8A),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: _isLoadingHistory
          ? const Center(child: CircularProgressIndicator())
          : _historyList.isEmpty
              ? const Center(
                  child: Text(
                    'Belum ada riwayat absensi.',
                    style: TextStyle(color: Colors.grey, fontSize: 14),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _historyList.length,
                  itemBuilder: (context, index) {
                    final item = _historyList[index];
                    final String rawStatus = (item['status'] ?? '-').toString();
                    final String statusDisplay = _formatStatusText(rawStatus);
                    
                    // Pewarnaan status yang dinamis (Hadir, Izin, Sakit, Alfa)
                    Color statusColor = Colors.grey;
                    final upperStatus = statusDisplay.toUpperCase();
                    if (upperStatus == 'HADIR') {
                      statusColor = Colors.green;
                    } else if (upperStatus == 'IZIN' || upperStatus == 'SAKIT') {
                      statusColor = Colors.orange;
                    } else if (upperStatus == 'ALFA') {
                      statusColor = Colors.red;
                    }
                    
                    // Pemetaan Tanggal & Waktu pada Card Riwayat
                    final String date = item['formatted_date']?.toString() ?? item['date']?.toString().split('T')[0] ?? '-';
                    final String checkInTime = item['check_in_time']?.toString() ?? item['time']?.toString() ?? '-';
                    final String checkOutTime = item['check_out_time']?.toString() ?? '-';
                    final String distance = item['distance_meters']?.toString() ?? '-';
                    final String notes = _formatNotesText(item['notes']);

                    // Pembersihan Format Kelas & Jurusan untuk Card
                    final String rawClass = item['class_name']?.toString() ?? widget.userData['class_name'] ?? 'X';
                    final String kelasTingkat = rawClass.toUpperCase().contains('XI') ? 'XI' : 'X';

                    final String rawMajor = item['major_name']?.toString() ?? widget.userData['major'] ?? rawClass;
                    String jurusanBersih = 'Seni Karawitan';
                    if (rawMajor.toLowerCase().contains('teater')) {
                      jurusanBersih = 'Seni Teater';
                    } else if (rawMajor.toLowerCase().contains('musik')) {
                      jurusanBersih = 'Seni Musik';
                    } else if (rawMajor.toLowerCase().contains('tari')) {
                      jurusanBersih = 'Seni Tari';
                    } else {
                      jurusanBersih = 'Seni Karawitan';
                    }

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => _showDetailDialog(context, item),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.calendar_month_rounded, size: 18, color: Color(0xFF1E3A8A)),
                                      const SizedBox(width: 8),
                                      Text(
                                        date,
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF0F172A)),
                                      ),
                                    ],
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: statusColor.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: statusColor.withValues(alpha: 0.4)),
                                    ),
                                    child: Text(
                                      statusDisplay, // Menggunakan teks "Alfa" (atau status lain) dengan warna merah/sesuai
                                      style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ],
                              ),
                              const Divider(height: 20),

                              _buildCardRow(Icons.badge_outlined, 'NISN', widget.userData['nis_nip'] ?? '-'),
                              _buildCardRow(Icons.person_outline, 'NAMA SISWA', widget.userData['name'] ?? 'Siswa'),
                              _buildCardRow(Icons.class_outlined, 'KELAS', kelasTingkat),
                              _buildCardRow(Icons.school_outlined, 'JURUSAN', jurusanBersih),
                              _buildCardRow(Icons.location_city_outlined, 'NAMA SEKOLAH', 'SMKN 74 Jakarta'),
                              _buildCardRow(Icons.access_time_rounded, 'WAKTU MASUK', checkInTime == '-' ? '-' : '$checkInTime WIB'),
                              _buildCardRow(Icons.exit_to_app_rounded, 'WAKTU PULANG', checkOutTime == '-' ? 'Belum Absen' : '$checkOutTime WIB'),
                              _buildCardRow(Icons.social_distance_rounded, 'JARAK', distance == '-' ? 'Belum ada data' : '$distance Meter'),
                              _buildCardRow(Icons.info_outline, 'KETERANGAN', notes),

                              const SizedBox(height: 12),
                              
                              Align(
                                alignment: Alignment.centerRight,
                                child: Text(
                                  'Ketuk untuk detail selengkapnya >',
                                  style: TextStyle(fontSize: 11, color: Colors.blue[700], fontStyle: FontStyle.italic),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}