import 'package:flutter/material.dart';

class PicketStatGrid extends StatelessWidget {
  final String selectedClass;
  final List<Map<String, dynamic>> listHadir;
  final List<Map<String, dynamic>> listIzin;
  final List<Map<String, dynamic>> listSakit;
  final List<Map<String, dynamic>> listAlfa;
  final DateTime selectedDate;

  const PicketStatGrid({
    super.key,
    required this.selectedClass,
    required this.listHadir,
    required this.listIzin,
    required this.listSakit,
    required this.listAlfa,
    required this.selectedDate,
  });

  void _showStatisticDetailDialog(BuildContext context, String title, List<Map<String, dynamic>> items, Color color) {
    final formattedCurrentDate = "${selectedDate.day.toString().padLeft(2, '0')}-${selectedDate.month.toString().padLeft(2, '0')}-${selectedDate.year}";

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.analytics, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Detail Riwayat $title (${items.length})',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: items.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('Tidak ada data untuk kategori ini.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey)),
                )
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final item = items[index];
                    final rawStatus = item['status']?.toString().toUpperCase() ?? '-';
                    final statusText = rawStatus == 'ALPHA' ? 'ALFA' : rawStatus;

                    return Card(
                      elevation: 0,
                      color: Colors.grey.shade50,
                      margin: const EdgeInsets.only(bottom: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                        side: BorderSide(color: Colors.grey.shade200),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item['student_name'] ?? 'Siswa',
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: Color(0xFF1E3A8A)),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                const Icon(Icons.calendar_today, size: 12, color: Colors.grey),
                                const SizedBox(width: 4),
                                Text(
                                  'Tanggal: $formattedCurrentDate',
                                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                const Text('Status: ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                                Text(
                                  statusText,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: color,
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 12),
                            Text(
                              'Keterangan: ${item['notes'] ?? '-'}',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontStyle: FontStyle.italic,
                                  color: Colors.grey.shade800),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  Widget _buildStatBox(String title, String count, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 1.5),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 4,
              offset: const Offset(0, 2))
        ],
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 6),
          Text(count,
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.bold, color: color)),
          const SizedBox(height: 2),
          Text(title,
              style: const TextStyle(fontSize: 10, color: Colors.grey)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
            'Statistik Kehadiran Kelas: $selectedClass (Klik untuk Detail)',
            style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A))),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                onTap: () => _showStatisticDetailDialog(context, 'Hadir', listHadir, Colors.green),
                child: _buildStatBox('Hadir', '${listHadir.length}', Colors.green, Icons.check_circle_rounded),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: GestureDetector(
                onTap: () => _showStatisticDetailDialog(context, 'Izin', listIzin, Colors.blue),
                child: _buildStatBox('Izin', '${listIzin.length}', Colors.blue, Icons.mail_rounded),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: GestureDetector(
                onTap: () => _showStatisticDetailDialog(context, 'Sakit', listSakit, Colors.orange),
                child: _buildStatBox('Sakit', '${listSakit.length}', Colors.orange, Icons.sick_rounded),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: GestureDetector(
                onTap: () => _showStatisticDetailDialog(context, 'Alfa', listAlfa, Colors.red),
                child: _buildStatBox('Alfa', '${listAlfa.length}', Colors.red, Icons.cancel_rounded),
              ),
            ),
          ],
        ),
      ],
    );
  }
}