import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class PicketPendingLeaveCard extends StatelessWidget {
  final Map<String, dynamic> permit;
  final DateTime selectedDate;
  final Function(dynamic, String) onStatusUpdate;

  const PicketPendingLeaveCard({
    super.key,
    required this.permit,
    required this.selectedDate,
    required this.onStatusUpdate,
  });

  String _sanitize(String? val) {
    if (val == null) return '';
    return val
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&#x27;')
        .replaceAll('/', '&#x2F;');
  }

  Future<void> _openAttachment(BuildContext context, String fileUrl) async {
    if (fileUrl.toLowerCase().endsWith('.pdf')) {
      final Uri uri = Uri.parse(fileUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Tidak dapat membuka file PDF.')),
          );
        }
      }
    } else {
      _showFullImagePreview(context, fileUrl);
    }
  }

  void _showFullImagePreview(BuildContext context, String imageUrl) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          alignment: Alignment.center,
          children: [
            InteractiveViewer(
              panEnabled: true,
              boundaryMargin: const EdgeInsets.all(20),
              minScale: 0.5,
              maxScale: 4.0,
              child: Image.network(
                imageUrl,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => const Center(
                  child: Text(
                    'Gagal memuat gambar atau file bukan gambar.',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 40,
              right: 20,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white, size: 30),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final permitId = permit['id'];
    final studentName = _sanitize(permit['student_name']);
    final className = _sanitize(permit['class_name']);
    final type = _sanitize(permit['type']).toUpperCase();
    
    // Status kehadiran siswa hari ini dari data backend (misal: 'hadir', 'alpha', 'dispensasi', dll)
    final attendanceStatus = permit['attendance_status']?.toString().toLowerCase() ?? '';
    
    final rawDateStr = permit['date']?.toString() ?? '';
    
    // PERBAIKAN: Parsing tanggal dengan aman dan hilangkan format T...Z
    String formattedCleanDate = rawDateStr;
    if (rawDateStr.isNotEmpty) {
      try {
        DateTime parsedDate = DateTime.parse(rawDateStr).toLocal();
        formattedCleanDate = "${parsedDate.day.toString().padLeft(2, '0')}-${parsedDate.month.toString().padLeft(2, '0')}-${parsedDate.year}";
      } catch (_) {
        formattedCleanDate = rawDateStr.split('T')[0];
      }
    }

    final displayDate = _sanitize(permit['formatted_date'] ?? formattedCleanDate);
    final reason = _sanitize(permit['reason']);
    final attachmentPath = permit['attachment_path']?.toString() ?? permit['attachment']?.toString();

    // Validasi perbandingan tanggal (mengabaikan zona waktu / jam)
    final todayStr = "${selectedDate.year}-${selectedDate.month.toString().padLeft(2, '0')}-${selectedDate.day.toString().padLeft(2, '0')}";
    
    String cleanPermitDateStr = rawDateStr;
    if (rawDateStr.isNotEmpty) {
      try {
        DateTime parsedDate = DateTime.parse(rawDateStr).toLocal();
        cleanPermitDateStr = "${parsedDate.year}-${parsedDate.month.toString().padLeft(2, '0')}-${parsedDate.day.toString().padLeft(2, '0')}";
      } catch (_) {
        cleanPermitDateStr = rawDateStr.contains('T') ? rawDateStr.split('T')[0] : rawDateStr.split(' ')[0];
      }
    }

    final bool isToday = cleanPermitDateStr == todayStr;

    // Aturan Validasi Kehadiran & Status Baru
    final bool isAlreadyAlfa = attendanceStatus == 'alfa';
    final bool isAlreadyPresent = attendanceStatus == 'hadir';
    final bool isDispensasi = type.contains('DISPENSASI') || attendanceStatus == 'dispensasi';

    // Tombol hanya aktif jika hari ini DAN siswa TIDAK berstatus Alfa
    final bool canApproveOrReject = isToday && !isAlreadyAlfa;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: canApproveOrReject ? Colors.transparent : Colors.orange.shade300,
          width: canApproveOrReject ? 0 : 1.5,
        ),
      ),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  studentName,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E3A8A),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: type == 'IZIN' ? Colors.blue.shade50 : Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: type == 'IZIN' ? Colors.blue.shade200 : Colors.orange.shade200,
                    ),
                  ),
                  child: Text(
                    type,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: type == 'IZIN' ? Colors.blue.shade800 : Colors.orange.shade800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text('Kelas: $className', style: const TextStyle(fontSize: 12, color: Colors.grey)),
            const SizedBox(height: 8),

            // Peringatan jika siswa sudah berstatus ALFA (Mencegah perubahan status alfa)
            if (isAlreadyAlfa) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.block, size: 16, color: Colors.red),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Peringatan: Siswa sudah tercatat ALFA. Pengajuan izin/sakit ditolak dan riwayat alfa dipertahankan.',
                        style: TextStyle(fontSize: 11, color: Colors.red, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Peringatan jika siswa sudah hadir
            if (isAlreadyPresent && !isAlreadyAlfa) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.amber.shade300),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, size: 16, color: Color(0xFFFF8F00)),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Perhatian: Siswa ini sudah tercatat HADIR hari ini.',
                        style: TextStyle(fontSize: 11, color: Color(0xFFFF8F00), fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Informasi Dispensasi Lomba / Kegiatan
            if (isDispensasi) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.purple.shade50,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.purple.shade200),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.emoji_events, size: 16, color: Colors.purple),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Catatan: Pengajuan Dispensasi/Lomba terdeteksi untuk rekap statistik kelas.',
                        style: TextStyle(fontSize: 11, color: Colors.purple, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            Row(
              children: [
                const Text('Tanggal: ', style: TextStyle(fontSize: 13, color: Colors.grey)),
                Text(
                  displayDate,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isToday ? Colors.black87 : Colors.red.shade700,
                  ),
                ),
                if (!isToday) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text('Bukan Hari Ini', style: TextStyle(fontSize: 10, color: Colors.red, fontWeight: FontWeight.bold)),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 4),
            Text('Alasan: "$reason"', style: const TextStyle(fontSize: 13, fontStyle: FontStyle.italic, color: Colors.black87)),
            if (attachmentPath != null && attachmentPath.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text('Bukti Lampiran:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey)),
              const SizedBox(height: 6),
              GestureDetector(
                onTap: () => _openAttachment(context, attachmentPath),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    height: 120,
                    width: double.infinity,
                    color: Colors.grey.shade200,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        attachmentPath.toLowerCase().endsWith('.pdf')
                            ? Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: const [
                                    Icon(Icons.picture_as_pdf, color: Colors.red, size: 36),
                                    SizedBox(height: 4),
                                    Text('Dokumen PDF (Tap untuk buka)', style: TextStyle(fontSize: 11, color: Colors.black54, fontWeight: FontWeight.bold)),
                                  ],
                                ),
                              )
                            : Image.network(
                                attachmentPath,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) => Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: const [
                                      Icon(Icons.insert_drive_file, color: Colors.grey, size: 30),
                                      SizedBox(height: 4),
                                      Text('Lampiran Berkas (Tap untuk lihat)', style: TextStyle(fontSize: 11, color: Colors.grey)),
                                    ],
                                  ),
                                ),
                              ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            const Divider(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (!isToday || isAlreadyAlfa)
                  Expanded(
                    child: Text(
                      isAlreadyAlfa 
                          ? 'Siswa berstatus Alfa, pengajuan ditolak.' 
                          : 'Persetujuan hanya bisa dilakukan pada tanggal pengajuan.',
                      style: const TextStyle(fontSize: 11, color: Colors.orange, fontStyle: FontStyle.italic),
                    ),
                  ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: canApproveOrReject ? () => onStatusUpdate(permitId, 'rejected') : null,
                  icon: const Icon(Icons.close, size: 16),
                  label: const Text('Tolak'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    side: BorderSide(color: canApproveOrReject ? Colors.red : Colors.grey.shade300),
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: canApproveOrReject ? () => onStatusUpdate(permitId, 'approved') : null,
                  icon: const Icon(Icons.check, size: 16),
                  label: const Text('Setujui'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: canApproveOrReject ? Colors.green : Colors.grey.shade300,
                    foregroundColor: canApproveOrReject ? Colors.white : Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}