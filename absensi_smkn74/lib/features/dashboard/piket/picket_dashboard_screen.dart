import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../../core/network/api_service.dart';
import '../../auth/login_screen.dart';

class PicketDashboardScreen extends StatefulWidget {
  final Map<String, dynamic> userData;

  const PicketDashboardScreen({super.key, required this.userData});

  @override
  State<PicketDashboardScreen> createState() => _PicketDashboardScreenState();
}

class _PicketDashboardScreenState extends State<PicketDashboardScreen>
    with SingleTickerProviderStateMixin {
  final ApiService _apiService = ApiService();
  bool _isLoading = true;
  Map<String, dynamic> _picketData = {};
  
  // Dikunci ke tanggal hari ini agar data real-time dan tidak tabrakan
  final DateTime _selectedDate = DateTime.now();

  late TabController _tabController;

  final List<String> _classesList = [
    'X Seni Musik',
    'X Seni Tari',
    'X Seni Karawitan',
    'X Seni Teater',
    'XI Seni Musik',
    'XI Seni Tari',
    'XI Seni Karawitan',
    'XI Seni Teater',
  ];

  late String _selectedClassFilter;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _selectedClassFilter = _classesList.first;
    _fetchData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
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

  Future<void> _fetchData() async {
    setState(() => _isLoading = true);
    final formattedDate =
        "${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}";

    final data = await _apiService.getPicketDailyMonitoring(formattedDate);
    if (mounted) {
      setState(() {
        _picketData = data;
        _isLoading = false;
      });
    }
  }

  Future<void> _updatePermitStatus(dynamic permitId, String status) async {
    final parsedPermitId = int.tryParse(permitId?.toString() ?? '');

    if (parsedPermitId == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ID izin tidak valid.'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    setState(() => _isLoading = true);
    final success = await _apiService.updateLeavePermitStatus(parsedPermitId, status);

    if (mounted) {
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              status == 'approved'
                  ? 'Pengajuan izin berhasil Disetujui!'
                  : 'Pengajuan izin berhasil Ditolak!',
            ),
            backgroundColor: status == 'approved' ? Colors.green : Colors.red,
          ),
        );
        await _fetchData();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal memperbarui status izin.'),
            backgroundColor: Colors.red,
          ),
        );
        setState(() => _isLoading = false);
      }
    }
  }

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

  // FUNGSI BUILDER BYTES PDF (BEBAS EROR PRINTING)
  Future<Uint8List> _generatePdfBytes(List<Map<String, dynamic>> listByClass) async {
    final pdf = pw.Document();
    final formattedDateStr = "${_selectedDate.day}-${_selectedDate.month}-${_selectedDate.year}";

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Header Laporan
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('LAPORAN REKAPITULASI KEHADIRAN SISWA',
                          style: pw.TextStyle(
                              fontSize: 14, fontWeight: pw.FontWeight.bold)),
                      pw.SizedBox(height: 4),
                      pw.Text(
                          'Kelas: $_selectedClassFilter | Periode: $formattedDateStr',
                          style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                    ],
                  ),
                  pw.Text('SMKN 74 Jakarta',
                      style: pw.TextStyle(
                          fontSize: 12,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.blue800)),
                ],
              ),
              pw.Divider(height: 20, thickness: 1.5),
              pw.SizedBox(height: 10),

              // Tabel Data Siswa
              pw.Table(
                columnWidths: {
                  0: const pw.FixedColumnWidth(28),
                  1: const pw.FixedColumnWidth(130),
                  2: const pw.FixedColumnWidth(60),
                  3: const pw.FixedColumnWidth(32),
                  4: const pw.FixedColumnWidth(32),
                  5: const pw.FixedColumnWidth(32),
                  6: const pw.FixedColumnWidth(32),
                },
                border: pw.TableBorder.all(
                  color: PdfColors.grey400,
                  width: 0.8,
                ),
                children: [
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(color: PdfColors.blueGrey900),
                    children: [
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                        child: pw.Text('No', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                        child: pw.Text('Nama Siswa', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                        child: pw.Text('NIS', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                        child: pw.Text('H', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                        child: pw.Text('I', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                        child: pw.Text('S', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                        child: pw.Text('A', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
                      ),
                    ],
                  ),
                  ...List.generate(listByClass.length, (index) {
                    final item = listByClass[index];
                    final status = item['status'].toString().toLowerCase();

                    int h = status == 'hadir' ? 1 : 0;
                    int i = status == 'izin' ? 1 : 0;
                    int s = status == 'sakit' ? 1 : 0;
                    int a = (status == 'alpha' || status == 'alfa') ? 1 : 0;

                    return pw.TableRow(
                      children: [
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 4),
                          child: pw.Text('${index + 1}', style: const pw.TextStyle(fontSize: 8)),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 4),
                          child: pw.Text(item['student_name'] ?? 'Siswa', style: const pw.TextStyle(fontSize: 8)),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 4),
                          child: pw.Text(item['nis_nip'] ?? '-', style: const pw.TextStyle(fontSize: 8)),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 4),
                          child: pw.Text('$h', style: const pw.TextStyle(fontSize: 8), textAlign: pw.TextAlign.center),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 4),
                          child: pw.Text('$i', style: const pw.TextStyle(fontSize: 8), textAlign: pw.TextAlign.center),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 4),
                          child: pw.Text('$s', style: const pw.TextStyle(fontSize: 8), textAlign: pw.TextAlign.center),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 4),
                          child: pw.Text('$a', style: const pw.TextStyle(fontSize: 8), textAlign: pw.TextAlign.center),
                        ),
                      ],
                    );
                  }),
                ],
              ),
              pw.Spacer(),

              // Tanda Tangan / Penutup
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.end,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      pw.Text('Jakarta, $formattedDateStr',
                          style: const pw.TextStyle(fontSize: 10)),
                      pw.Text('Mengetahui,',
                          style: pw.TextStyle(
                              fontSize: 10, fontWeight: pw.FontWeight.bold)),
                      pw.Text('Administrator Sekolah / Wali Kelas',
                          style: const pw.TextStyle(fontSize: 10)),
                      pw.SizedBox(height: 40),
                      pw.Text('( .................................................... )',
                          style: const pw.TextStyle(fontSize: 10)),
                    ],
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );

    return pdf.save();
  }

  // BOTTOM SHEET PILIHAN AKSI PDF (PRATINJAU, UNDUH, BAGIKAN)
  void _showPdfActionModal(List<Map<String, dynamic>> listByClass) {
    final formattedDateStr = "${_selectedDate.day}-${_selectedDate.month}-${_selectedDate.year}";
    final fileName = 'Rekap_Absen_${_selectedClassFilter.replaceAll(' ', '_')}_$formattedDateStr.pdf';

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext context) {
        return Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Aksi Dokumen PDF',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Pilih tindakan untuk laporan rekapitulasi kehadiran.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 16),
              
              // 1. Pratinjau (Preview) PDF
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.remove_red_eye, color: Colors.blue),
                ),
                title: const Text('Pratinjau (Preview) PDF',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                subtitle: const Text('Lihat tampilan dokumen sebelum dibagikan',
                    style: TextStyle(fontSize: 11, color: Colors.grey)),
                onTap: () async {
                  Navigator.pop(context);
                  final pdfBytes = await _generatePdfBytes(listByClass);
                  await Printing.layoutPdf(
                    onLayout: (_) async => pdfBytes,
                    name: fileName,
                  );
                },
              ),
              const Divider(height: 12),

              // 2. Unduh / Simpan PDF
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.download, color: Colors.green),
                ),
                title: const Text('Unduh / Simpan PDF',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                subtitle: const Text('Simpan file PDF langsung ke perangkat',
                    style: TextStyle(fontSize: 11, color: Colors.grey)),
                onTap: () async {
                  Navigator.pop(context);
                  final pdfBytes = await _generatePdfBytes(listByClass);
                  await Printing.sharePdf(bytes: pdfBytes, filename: fileName);
                },
              ),
              const Divider(height: 12),

              // 3. Bagikan PDF (WhatsApp / Email)
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.share, color: Colors.orange),
                ),
                title: const Text('Bagikan PDF (WhatsApp / Email)',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                subtitle: const Text('Kirim file ke aplikasi lain dengan aman',
                    style: TextStyle(fontSize: 11, color: Colors.grey)),
                onTap: () async {
                  Navigator.pop(context);
                  final pdfBytes = await _generatePdfBytes(listByClass);
                  await Printing.sharePdf(bytes: pdfBytes, filename: fileName);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _showStatisticDetailDialog(String title, List<Map<String, dynamic>> items, Color color) {
    final formattedCurrentDate = "${_selectedDate.day.toString().padLeft(2, '0')}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.year}";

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

  void _logout(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Konfirmasi Logout'),
        content: const Text('Keluar dari Akun Guru Piket?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              Navigator.pop(context);
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (route) => false,
              );
            },
            child: const Text('Keluar', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List attendanceList = _picketData['attendance_list'] ?? [];
    final List leavesList = _picketData['leaves_list'] ?? [];

    final Map<String, Map<String, dynamic>> consolidatedMap = {};

    for (var item in attendanceList) {
      final nis = item['nis_nip']?.toString() ?? '-';
      consolidatedMap[nis] = {
        'student_name': item['student_name'] ?? 'Siswa',
        'nis_nip': nis,
        'class_name': item['class_name'] ?? '-',
        'status': (item['status']?.toString().toLowerCase() ?? 'hadir'),
        'notes': item['notes'] ?? 'Tepat Waktu',
        'attachment': null,
      };
    }

    for (var permit in leavesList) {
      final statusPermit = permit['status']?.toString().toLowerCase() ?? 'pending';
      if (statusPermit == 'approved') {
        final nis = permit['nis_nip']?.toString() ?? '-';
        final type = permit['type']?.toString().toLowerCase() ?? 'izin';
        
        consolidatedMap[nis] = {
          'student_name': permit['student_name'] ?? 'Siswa',
          'nis_nip': nis,
          'class_name': permit['class_name'] ?? '-',
          'status': type,
          'notes': permit['reason'] ?? 'Pengajuan Disetujui',
          'attachment': permit['attachment_path'] ?? permit['attachment'],
        };
      }
    }

    final List<Map<String, dynamic>> combinedList = consolidatedMap.values.toList();

    final listByClass = combinedList.where((item) {
      final className = (item['class_name']?.toString() ?? '').trim();
      return className.toLowerCase() == _selectedClassFilter.toLowerCase();
    }).toList();

    final listHadir = listByClass.where((e) => e['status'] == 'hadir').toList();
    final listIzin = listByClass.where((e) => e['status'] == 'izin').toList();
    final listSakit = listByClass.where((e) => e['status'] == 'sakit').toList();
    final listAlfa = listByClass.where((e) => e['status'] == 'alpha' || e['status'] == 'alfa').toList();

    int countHadir = listHadir.length;
    int countIzin = listIzin.length;
    int countSakit = listSakit.length;
    int countAlfa = listAlfa.length;

    final pendingLeavesList = leavesList.where((item) {
      final status = item['status']?.toString().toLowerCase() ?? '';
      return status == 'pending';
    }).toList();

    final filteredLeaves = pendingLeavesList.where((item) {
      final className = (item['class_name']?.toString() ?? '').trim();
      return className.toLowerCase() == _selectedClassFilter.toLowerCase();
    }).toList();

    final formattedDateStr = "${_selectedDate.day}-${_selectedDate.month}-${_selectedDate.year}";

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        title: const Text('Dashboard Guru Piket',
            style: TextStyle(color: Colors.white, fontSize: 18)),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.today, color: Colors.cyanAccent),
            tooltip: 'Absensi Hari Ini (Real-time)',
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Absen dikunci otomatis untuk hari ini.')),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.redAccent),
            tooltip: 'Logout',
            onPressed: () => _logout(context),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.cyanAccent,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.cyanAccent,
          tabs: const [
            Tab(icon: Icon(Icons.analytics_rounded), text: 'Monitoring Kehadiran'),
            Tab(icon: Icon(Icons.mark_email_unread_rounded), text: 'Periksa Izin/Sakit'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                // TAB 1: MONITORING & TABEL REKAPITULASI HARIAN KELAS
                RefreshIndicator(
                  onRefresh: _fetchData,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // PROFIL GURU PIKET
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                            ),
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.1),
                                blurRadius: 8,
                                offset: const Offset(0, 4),
                              )
                            ],
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 60,
                                height: 60,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                      color: Colors.cyanAccent, width: 2),
                                ),
                                child: ClipOval(
                                  child: Image.asset(
                                    'assets/logo.jpeg',
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) {
                                      return const Icon(Icons.school,
                                          color: Colors.white, size: 30);
                                    },
                                  ),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      widget.userData['name']?.toString() ??
                                          'Guru Piket SMKN 74',
                                      style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'ID: ${widget.userData['nis_nip'] ?? '135749235'}',
                                      style: const TextStyle(
                                          fontSize: 12, color: Colors.cyanAccent),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Tanggal Hari Ini: $formattedDateStr',
                                      style: const TextStyle(
                                          fontSize: 11, color: Colors.white70),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        // DROPDOWN KELAS
                        const Text('Pilih Kelas yang Dicek',
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0F172A))),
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
                                    style: const TextStyle(
                                        fontSize: 14, fontWeight: FontWeight.bold),
                                  ),
                                );
                              }).toList(),
                              onChanged: (String? newValue) {
                                if (newValue != null) {
                                  setState(() {
                                    _selectedClassFilter = newValue;
                                  });
                                }
                              },
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),

                        // KARTU STATISTIK (KLIK UNTUK DETAIL)
                        Text(
                            'Statistik Kehadiran Kelas: $_selectedClassFilter (Klik untuk Detail)',
                            style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0F172A))),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap: () => _showStatisticDetailDialog(
                                    'Hadir', listHadir, Colors.green),
                                child: _buildStatBox('Hadir', '$countHadir',
                                    Colors.green, Icons.check_circle_rounded),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: GestureDetector(
                                onTap: () => _showStatisticDetailDialog(
                                    'Izin', listIzin, Colors.blue),
                                child: _buildStatBox('Izin', '$countIzin',
                                    Colors.blue, Icons.mail_rounded),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: GestureDetector(
                                onTap: () => _showStatisticDetailDialog(
                                    'Sakit', listSakit, Colors.orange),
                                child: _buildStatBox('Sakit', '$countSakit',
                                    Colors.orange, Icons.sick_rounded),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: GestureDetector(
                                onTap: () => _showStatisticDetailDialog(
                                    'Alfa', listAlfa, Colors.red),
                                child: _buildStatBox('Alfa', '$countAlfa',
                                    Colors.red, Icons.cancel_rounded),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),

                        // HEADER TABEL REKAPITULASI & TOMBOL PDF (MENAMPILKAN MODAL SHEET AKSI PDF)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Rekap Absen Harian: $_selectedClassFilter',
                              style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0F172A)),
                            ),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0F172A),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 6),
                                textStyle: const TextStyle(fontSize: 11),
                              ),
                              onPressed: () => _showPdfActionModal(listByClass),
                              icon: const Icon(Icons.picture_as_pdf, size: 14),
                              label: const Text('PDF Harian'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        // TABEL FULL DATA 1 KELAS SISWA
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey.shade300),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.03),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              )
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: const BoxDecoration(
                                  color: Color(0xFF0F172A),
                                  borderRadius: BorderRadius.only(
                                    topLeft: Radius.circular(11),
                                    topRight: Radius.circular(11),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Kelas: $_selectedClassFilter',
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13),
                                    ),
                                    Text(
                                      'Tanggal: $formattedDateStr',
                                      style: const TextStyle(
                                          color: Colors.cyanAccent,
                                          fontSize: 11),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    vertical: 8, horizontal: 8),
                                color: Colors.grey.shade100,
                                child: Row(
                                  children: const [
                                    SizedBox(
                                        width: 30,
                                        child: Text('No',
                                            style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold))),
                                    Expanded(
                                        flex: 3,
                                        child: Text('Nama Siswa',
                                            style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold))),
                                    Expanded(
                                        flex: 2,
                                        child: Text('NIS',
                                            style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold))),
                                    SizedBox(
                                        width: 35,
                                        child: Text('Hadir',
                                            style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold),
                                            textAlign: TextAlign.center)),
                                    SizedBox(
                                        width: 30,
                                        child: Text('Izin',
                                            style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold),
                                            textAlign: TextAlign.center)),
                                    SizedBox(
                                        width: 30,
                                        child: Text('Sakit',
                                            style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold),
                                            textAlign: TextAlign.center)),
                                    SizedBox(
                                        width: 32,
                                        child: Text('Alfa',
                                            style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold),
                                            textAlign: TextAlign.center)),
                                  ],
                                ),
                              ),
                              const Divider(height: 1),
                              listByClass.isEmpty
                                  ? const Padding(
                                      padding: EdgeInsets.all(20),
                                      child: Center(
                                        child: Text(
                                          'Tidak ada data siswa pada kelas ini.',
                                          style: TextStyle(
                                              color: Colors.grey, fontSize: 12),
                                        ),
                                      ),
                                    )
                                  : ListView.separated(
                                      shrinkWrap: true,
                                      physics:
                                          const NeverScrollableScrollPhysics(),
                                      itemCount: listByClass.length,
                                      separatorBuilder: (context, index) =>
                                          const Divider(height: 1),
                                      itemBuilder: (context, index) {
                                        final item = listByClass[index];
                                        final status = item['status']
                                            .toString()
                                            .toLowerCase();

                                        int h = status == 'hadir' ? 1 : 0;
                                        int i = status == 'izin' ? 1 : 0;
                                        int s = status == 'sakit' ? 1 : 0;
                                        int a = (status == 'alpha' || status == 'alfa') ? 1 : 0;

                                        return Padding(
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 10, horizontal: 8),
                                          child: Row(
                                            children: [
                                              SizedBox(
                                                width: 30,
                                                child: Text('${index + 1}',
                                                    style: const TextStyle(
                                                        fontSize: 11)),
                                              ),
                                              Expanded(
                                                flex: 3,
                                                child: Text(
                                                    item['student_name'] ??
                                                        'Siswa',
                                                    style: const TextStyle(
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.bold)),
                                              ),
                                              Expanded(
                                                flex: 2,
                                                child: Text(
                                                    item['nis_nip'] ?? '-',
                                                    style: const TextStyle(
                                                        fontSize: 11)),
                                              ),
                                              SizedBox(
                                                width: 35,
                                                child: Text('$h',
                                                    style: TextStyle(
                                                        fontSize: 11,
                                                        color: h > 0
                                                            ? Colors.green
                                                            : Colors.grey,
                                                        fontWeight: FontWeight.bold),
                                                    textAlign: TextAlign.center),
                                              ),
                                              SizedBox(
                                                width: 30,
                                                child: Text('$i',
                                                    style: TextStyle(
                                                        fontSize: 11,
                                                        color: i > 0
                                                            ? Colors.blue
                                                            : Colors.grey,
                                                        fontWeight: FontWeight.bold),
                                                    textAlign: TextAlign.center),
                                              ),
                                              SizedBox(
                                                width: 30,
                                                child: Text('$s',
                                                    style: TextStyle(
                                                        fontSize: 11,
                                                        color: s > 0
                                                            ? Colors.orange
                                                            : Colors.grey,
                                                        fontWeight: FontWeight.bold),
                                                    textAlign: TextAlign.center),
                                              ),
                                              SizedBox(
                                                width: 32,
                                                child: Text('$a',
                                                    style: TextStyle(
                                                        fontSize: 11,
                                                        color: a > 0
                                                            ? Colors.red
                                                            : Colors.grey,
                                                        fontWeight: FontWeight.bold),
                                                    textAlign: TextAlign.center),
                                              ),
                                            ],
                                          ),
                                        );
                                      },
                                    ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // TAB 2: PEMERIKSAAN & APPROVAL IZIN / SAKIT (PENDING)
                RefreshIndicator(
                  onRefresh: _fetchData,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(
                        'Pemeriksaan Izin/Sakit: $_selectedClassFilter',
                        style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A)),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Daftar pengajuan pending khusus hari ini:',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      const SizedBox(height: 16),
                      filteredLeaves.isEmpty
                          ? const Card(
                              elevation: 0,
                              child: Padding(
                                padding: EdgeInsets.all(30),
                                child: Center(
                                  child: Text(
                                    'Tidak ada pengajuan izin atau sakit yang pending untuk kelas ini.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: Colors.grey, fontSize: 14),
                                  ),
                                ),
                              ),
                            )
                          : ListView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: filteredLeaves.length,
                              itemBuilder: (context, index) {
                                final permit = filteredLeaves[index];
                                final permitId = permit['id'];
                                final studentName = _sanitize(permit['student_name']);
                                final className = _sanitize(permit['class_name']);
                                final type = _sanitize(permit['type']).toUpperCase();
                                
                                // Ambil tanggal mentah untuk validasi
                                final rawDateStr = permit['date']?.toString() ?? '';
                                final displayDate = _sanitize(permit['formatted_date'] ?? rawDateStr);
                                
                                final reason = _sanitize(permit['reason']);
                                final attachmentPath = permit['attachment_path']?.toString() ?? permit['attachment']?.toString();

                                // VALIDASI: Bandingkan tanggal izin dengan tanggal hari ini (YYYY-MM-DD)
                                final todayStr = "${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}";
                                final cleanPermitDate = rawDateStr.contains(' ') ? rawDateStr.split(' ')[0] : rawDateStr;
                                final bool isToday = cleanPermitDate == todayStr;

                                return Card(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    side: BorderSide(
                                      color: isToday ? Colors.transparent : Colors.orange.shade300,
                                      width: isToday ? 0 : 1.5,
                                    ),
                                  ),
                                  elevation: 2,
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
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
                                        Row(
                                          children: [
                                            const Text(
                                              'Tanggal: ',
                                              style: TextStyle(fontSize: 13, color: Colors.grey),
                                            ),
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
                                                child: const Text(
                                                  'Bukan Hari Ini',
                                                  style: TextStyle(fontSize: 10, color: Colors.red, fontWeight: FontWeight.bold),
                                                ),
                                              ),
                                            ],
                                          ],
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
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                        const Divider(height: 20),
                                        
                                        // VALIDASI TOMBOL: Disable jika bukan hari ini
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.end,
                                          children: [
                                            if (!isToday)
                                              const Expanded(
                                                child: Text(
                                                  'Persetujuan hanya bisa dilakukan pada tanggal pengajuan.',
                                                  style: TextStyle(fontSize: 11, color: Colors.orange, fontStyle: FontStyle.italic),
                                                ),
                                              ),
                                            const SizedBox(width: 8),
                                            OutlinedButton.icon(
                                              onPressed: isToday ? () => _updatePermitStatus(permitId, 'rejected') : null,
                                              icon: const Icon(Icons.close, size: 16),
                                              label: const Text('Tolak'),
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor: Colors.red,
                                                side: BorderSide(color: isToday ? Colors.red : Colors.grey.shade300),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            ElevatedButton.icon(
                                              onPressed: isToday ? () => _updatePermitStatus(permitId, 'approved') : null,
                                              icon: const Icon(Icons.check, size: 16),
                                              label: const Text('Setujui'),
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: isToday ? Colors.green : Colors.grey.shade300,
                                                foregroundColor: isToday ? Colors.white : Colors.grey.shade600,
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
}