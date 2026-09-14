import 'package:flutter/material.dart';
import '../../core/network/api_service.dart';

class AttendanceHistoryScreen extends StatefulWidget {
  final Map<String, dynamic> userData;

  const AttendanceHistoryScreen({super.key, required this.userData});

  @override
  State<AttendanceHistoryScreen> createState() => _AttendanceHistoryScreenState();
}

class _AttendanceHistoryScreenState extends State<AttendanceHistoryScreen> {
  final ApiService _apiService = ApiService();
  bool _isLoading = true;
  List<dynamic> _historyList = [];
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _fetchHistory();
  }

  // Helper untuk memformat tanggal ke DD-MM-YYYY
  String _formatDateToDDMMYYYY(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return '-';
    try {
      final String cleanDate = dateStr.split('T')[0];
      final List<String> parts = cleanDate.split('-');

      if (parts.length == 3) {
        final String year = parts[0];
        final String month = parts[1].padLeft(2, '0');
        final String day = parts[2].padLeft(2, '0');
        return '$day-$month-$year';
      }
      return cleanDate;
    } catch (_) {
      return dateStr;
    }
  }

  Future<void> _fetchHistory() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final int userId = widget.userData['id'];
      final response = await _apiService.getAttendanceHistory(userId);

      if (mounted && response.data['success'] == true) {
        setState(() {
          _historyList = response.data['data'];
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceAll('Exception: ', '');
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // Modal Fullscreen Preview Foto Selfie Ber-watermark
  void _showFullScreenImage(String imageUrl) {
    showDialog(
      context: context,
      builder: (context) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            // Area Foto dengan Fitur Zoom & Pan
            Center(
              child: InteractiveViewer(
                panEnabled: true,
                minScale: 0.5,
                maxScale: 4.0,
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.contain,
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return const Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    );
                  },
                  errorBuilder: (context, error, stackTrace) => const Center(
                    child: Text(
                      'Gagal memuat foto watermark',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ),
            ),
            // Tombol Close di Pojok Kanan Atas
            Positioned(
              top: 40,
              right: 20,
              child: IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.white, size: 30),
                onPressed: () => Navigator.pop(context),
              ),
            ),
            // Petunjuk Zoom di Bawah
            const Positioned(
              bottom: 30,
              left: 0,
              right: 0,
              child: Center(
                child: Text(
                  'Gunakan 2 jari untuk memperbesar/zoom watermark',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Modal Dialog untuk Menampilkan Keseluruhan Detail Data Absensi
  void _showDetailDialog(Map<String, dynamic> item) {
    double distance = double.tryParse(item['distance_meters']?.toString() ?? '0') ?? 0;
    String selfieUrl = item['selfie_path']?.toString() ?? '';
    String formattedDate = _formatDateToDDMMYYYY(item['formatted_date'] ?? item['date']);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.verified_user_rounded, color: Color(0xFF1E3A8A), size: 24),
            SizedBox(width: 8),
            Text(
              'Rincian Presensi',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Preview Foto Selfie yang Bisa Diklik untuk Fullscreen
              if (selfieUrl.isNotEmpty)
                GestureDetector(
                  onTap: () => _showFullScreenImage(selfieUrl),
                  child: Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      Container(
                        height: 190,
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color: Colors.grey[200],
                          image: DecorationImage(
                            image: NetworkImage(selfieUrl),
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      Container(
                        margin: const EdgeInsets.only(bottom: 24, right: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.zoom_in, color: Colors.white, size: 14),
                            SizedBox(width: 4),
                            Text(
                              'Lihat Foto Watermark',
                              style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

              _buildDetailRow(Icons.badge_outlined, 'NISN', item['nisn'] ?? '-'),
              const SizedBox(height: 6),
              _buildDetailRow(Icons.person_outline, 'NAMA SISWA', item['student_name'] ?? widget.userData['name']),
              const SizedBox(height: 6),
              _buildDetailRow(Icons.class_outlined, 'KELAS', item['class_name'] ?? 'XII RPL 1'),
              const SizedBox(height: 6),
              _buildDetailRow(Icons.school_outlined, 'JURUSAN', item['major_name'] ?? 'Rekayasa Perangkat Lunak'),
              const SizedBox(height: 6),
              _buildDetailRow(Icons.location_city_outlined, 'NAMA SEKOLAH', item['school_name'] ?? 'SMKN 74 Jakarta'),
              const SizedBox(height: 6),
              _buildDetailRow(Icons.calendar_month, 'TANGGAL', formattedDate),
              const SizedBox(height: 6),
              _buildDetailRow(Icons.access_time_filled_rounded, 'WAKTU PRESENSI', '${item['check_in_time']} WIB'),
              const SizedBox(height: 6),
              _buildDetailRow(Icons.social_distance_outlined, 'JARAK RADIUS', '${distance.round()} Meter'),
              const SizedBox(height: 6),
              _buildDetailRow(Icons.check_circle_outline, 'STATUS PRESENSI', (item['status'] ?? 'HADIR').toString().toUpperCase()),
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
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: const Color(0xFF1E3A8A)),
        const SizedBox(width: 8),
        SizedBox(
          width: 125,
          child: Text(
            label,
            style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
          ),
        ),
        const Text(': ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
          ),
        ),
      ],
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
      body: RefreshIndicator(
        onRefresh: _fetchHistory,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator(color: Color(0xFF1E3A8A)))
            : _errorMessage != null
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.error_outline_rounded, size: 48, color: Colors.redAccent),
                        const SizedBox(height: 12),
                        Text(_errorMessage!, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: _fetchHistory,
                          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1E3A8A)),
                          child: const Text('Coba Lagi', style: TextStyle(color: Colors.white)),
                        ),
                      ],
                    ),
                  )
                : _historyList.isEmpty
                    ? const Center(
                        child: Text(
                          'Belum ada riwayat absensi.',
                          style: TextStyle(fontSize: 15, color: Colors.grey),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _historyList.length,
                        itemBuilder: (context, index) {
                          final item = _historyList[index];
                          final String formattedDate = _formatDateToDDMMYYYY(item['formatted_date'] ?? item['date']);
                          final String checkInTime = item['check_in_time'] ?? '-';
                          final String studentName = item['student_name'] ?? widget.userData['name'];
                          final String nisn = item['nisn'] ?? '-';
                          final String className = item['class_name'] ?? 'XII RPL 1';
                          final String majorName = item['major_name'] ?? 'Rekayasa Perangkat Lunak';
                          final String schoolName = item['school_name'] ?? 'SMKN 74 Jakarta';
                          final double distance = double.tryParse(item['distance_meters']?.toString() ?? '0') ?? 0;

                          return Card(
                            margin: const EdgeInsets.only(bottom: 14),
                            elevation: 2,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => _showDetailDialog(item),
                              child: Padding(
                                padding: const EdgeInsets.all(16.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Header Tanggal & Badge Status
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Row(
                                          children: [
                                            const Icon(Icons.calendar_today_rounded, size: 18, color: Color(0xFF1E3A8A)),
                                            const SizedBox(width: 8),
                                            Text(
                                              formattedDate,
                                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                            ),
                                          ],
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: Colors.green.shade50,
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(color: Colors.green.shade200),
                                          ),
                                          child: Text(
                                            (item['status'] ?? 'HADIR').toString().toUpperCase(),
                                            style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 12),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const Divider(height: 20),

                                    // Detail Informasi Utama
                                    _buildDetailRow(Icons.badge_outlined, 'NISN', nisn),
                                    const SizedBox(height: 6),
                                    _buildDetailRow(Icons.person_rounded, 'NAMA SISWA', studentName),
                                    const SizedBox(height: 6),
                                    _buildDetailRow(Icons.class_outlined, 'KELAS', className),
                                    const SizedBox(height: 6),
                                    _buildDetailRow(Icons.school_outlined, 'JURUSAN', majorName),
                                    const SizedBox(height: 6),
                                    _buildDetailRow(Icons.location_on_rounded, 'NAMA SEKOLAH', schoolName),
                                    const SizedBox(height: 6),
                                    _buildDetailRow(Icons.access_time_filled_rounded, 'WAKTU PRESENSI', '$checkInTime WIB'),
                                    const SizedBox(height: 6),
                                    _buildDetailRow(Icons.social_distance_outlined, 'JARAK RADIUS', '${distance.round()} Meter'),

                                    const SizedBox(height: 10),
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
      ),
    );
  }
}