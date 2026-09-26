import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/network/api_service.dart';

class AdminLeaveApprovalScreen extends StatefulWidget {
  const AdminLeaveApprovalScreen({super.key});

  @override
  State<AdminLeaveApprovalScreen> createState() => _AdminLeaveApprovalScreenState();
}

class _AdminLeaveApprovalScreenState extends State<AdminLeaveApprovalScreen> {
  final ApiService _apiService = ApiService();
  bool _isLoading = true;
  List<dynamic> _pendingList = [];

  // Filter Kelas yang disesuaikan persis dengan struktur kelas di database
  String _selectedClassFilter = 'Semua';
  final List<String> _classesList = [
    'Semua',
    'X Seni Musik',
    'X Seni Tari',
    'X Seni Karawitan',
    'X Seni Teater',
    'XI Seni Musik',
    'XI Seni Tari',
    'XI Seni Karawitan',
    'XI Seni Teater',
  ];

  @override
  void initState() {
    super.initState();
    _fetchPendingPermits();
  }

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

  Future<void> _fetchPendingPermits() async {
    setState(() => _isLoading = true);
    try {
      final list = await _apiService.getPendingLeavePermits();
      
      // Filter status 'pending' secara akurat
      final pendingOnly = list.where((item) {
        final status = item['status']?.toString().toLowerCase() ?? '';
        return status == 'pending';
      }).toList();

      if (mounted) {
        setState(() {
          _pendingList = pendingOnly;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _processApproval(int permitId, String status) async {
    final success = await _apiService.updateLeavePermitStatus(permitId, status);
    if (mounted) {
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Pengajuan berhasil ${status == 'approved' ? 'Disetujui' : 'Ditolak'}!'),
            backgroundColor: Colors.green,
          ),
        );
        _fetchPendingPermits(); // Refresh data otomatis
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal memproses aksi.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // Fungsi Cerdas: Membuka PDF via url_launcher atau menampilkan Zoom gambar jika JPG/PNG
  Future<void> _openAttachment(String fileUrl) async {
    if (fileUrl.toLowerCase().endsWith('.pdf')) {
      final Uri uri = Uri.parse(fileUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Tidak dapat membuka file PDF.')),
          );
        }
      }
    } else {
      _showFullImagePreview(fileUrl);
    }
  }

  // Fungsi untuk menampilkan Pratinjau Foto Full Screen (Zoomable)
  void _showFullImagePreview(String imageUrl) {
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
    // Menyaring daftar pending berdasarkan filter kelas yang dipilih
    final filteredList = _pendingList.where((item) {
      final className = (item['class_name']?.toString() ?? '').trim();
      if (_selectedClassFilter == 'Semua') return true;
      return className.toLowerCase() == _selectedClassFilter.toLowerCase();
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E3A8A),
        title: const Text(
          'Persetujuan Izin & Sakit Siswa',
          style: TextStyle(color: Colors.white, fontSize: 16),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _fetchPendingPermits,
              child: NotificationListener<OverscrollIndicatorNotification>(
                onNotification: (OverscrollIndicatorNotification overscroll) {
                  overscroll.disallowIndicator(); // Menghilangkan efek melar/glow saat mentok
                  return true;
                },
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: ClampingScrollPhysics(), // Membuat scroll kokoh dan tidak memantul
                  ),
                  padding: const EdgeInsets.all(16),
                  children: [
                    // DROPDOWN FILTER KELAS
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Filter Berdasarkan Kelas',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E3A8A),
                          ),
                        ),
                        if (_selectedClassFilter != 'Semua')
                          TextButton.icon(
                            onPressed: () => setState(() => _selectedClassFilter = 'Semua'),
                            icon: const Icon(Icons.refresh, size: 16),
                            label: const Text('Reset', style: TextStyle(fontSize: 12)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _selectedClassFilter,
                          isExpanded: true,
                          items: _classesList.map((String className) {
                            return DropdownMenuItem<String>(
                              value: className,
                              child: Text(
                                className,
                                style: const TextStyle(fontSize: 14),
                              ),
                            );
                          }).toList(),
                          onChanged: (String? newValue) {
                            if (newValue != null) {
                              setState(() => _selectedClassFilter = newValue);
                            }
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // KETERANGAN JUMLAH DATA
                    Text(
                      'Menampilkan ${filteredList.length} pengajuan untuk kelas: $_selectedClassFilter',
                      style: const TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 12),

                    // DAFTAR PERSETUJUAN
                    filteredList.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 60),
                            child: Center(
                              child: Text(
                                'Tidak ada pengajuan izin atau sakit yang pending untuk filter ini.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: Colors.grey, fontSize: 14),
                              ),
                            ),
                          )
                        : ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: filteredList.length,
                            itemBuilder: (context, index) {
                              final item = filteredList[index];
                              final permitId = item['id'];
                              final studentName = _sanitize(item['student_name']);
                              final className = _sanitize(item['class_name']);
                              final type = _sanitize(item['type']).toUpperCase();
                              final date = _sanitize(item['formatted_date']);
                              final reason = _sanitize(item['reason']);
                              final attachmentPath = item['attachment_path']?.toString();

                              return Card(
                                margin: const EdgeInsets.only(bottom: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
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
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: type == 'IZIN'
                                                  ? Colors.blue.shade50
                                                  : Colors.orange.shade50,
                                              borderRadius: BorderRadius.circular(6),
                                              border: Border.all(
                                                color: type == 'IZIN'
                                                    ? Colors.blue.shade200
                                                    : Colors.orange.shade200,
                                              ),
                                            ),
                                            child: Text(
                                              type,
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                                color: type == 'IZIN'
                                                    ? Colors.blue.shade800
                                                    : Colors.orange.shade800,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Kelas: $className',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        'Tanggal: $date',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Alasan: "$reason"',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontStyle: FontStyle.italic,
                                          color: Colors.black87,
                                        ),
                                      ),

                                      // BAGIAN LAMPIRAN BUKTI (FOTO / DOKUMEN PDF)
                                      if (attachmentPath != null && attachmentPath.isNotEmpty) ...[
                                        const SizedBox(height: 12),
                                        const Text(
                                          'Bukti Lampiran:',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.grey,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        GestureDetector(
                                          onTap: () => _openAttachment(attachmentPath),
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
                                                              Text(
                                                                'Dokumen PDF (Tap untuk buka)',
                                                                style: TextStyle(fontSize: 11, color: Colors.black54, fontWeight: FontWeight.bold),
                                                              ),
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
                                                                Text(
                                                                  'Lampiran Berkas (Tap untuk lihat)',
                                                                  style: TextStyle(fontSize: 11, color: Colors.grey),
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                        ),
                                                  Positioned(
                                                    bottom: 8,
                                                    right: 8,
                                                    child: Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                      decoration: BoxDecoration(
                                                        color: Colors.black54,
                                                        borderRadius: BorderRadius.circular(4),
                                                      ),
                                                      child: Row(
                                                        mainAxisSize: MainAxisSize.min,
                                                        children: [
                                                          Icon(
                                                            attachmentPath.toLowerCase().endsWith('.pdf') ? Icons.open_in_new : Icons.zoom_in, 
                                                            color: Colors.white, 
                                                            size: 14,
                                                          ),
                                                          const SizedBox(width: 4),
                                                          Text(
                                                            attachmentPath.toLowerCase().endsWith('.pdf') ? 'Buka' : 'Zoom', 
                                                            style: const TextStyle(color: Colors.white, fontSize: 10),
                                                          ),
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
                                          OutlinedButton.icon(
                                            onPressed: () => _processApproval(permitId, 'rejected'),
                                            icon: const Icon(Icons.close, size: 16, color: Colors.red),
                                            label: const Text('Tolak', style: TextStyle(color: Colors.red)),
                                            style: OutlinedButton.styleFrom(
                                              side: const BorderSide(color: Colors.red),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          ElevatedButton.icon(
                                            onPressed: () => _processApproval(permitId, 'approved'),
                                            icon: const Icon(Icons.check, size: 16, color: Colors.white),
                                            label: const Text('Setujui', style: TextStyle(color: Colors.white)),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: Colors.green,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ],
                ),
              ),
            ),
    );
  }
}