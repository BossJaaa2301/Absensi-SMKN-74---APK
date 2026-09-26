import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../../core/network/api_service.dart';

class AdminAttendanceRecapScreen extends StatefulWidget {
  const AdminAttendanceRecapScreen({super.key});

  @override
  State<AdminAttendanceRecapScreen> createState() => _AdminAttendanceRecapScreenState();
}

class _AdminAttendanceRecapScreenState extends State<AdminAttendanceRecapScreen> {
  final ApiService _apiService = ApiService();

  bool _isLoadingClasses = true;
  bool _isLoadingRecap = false;
  
  List<dynamic> _classList = [];
  List<dynamic> _recapList = [];

  // Filter State
  int? _selectedClassId;
  String _selectedClassName = '';
  String _selectedPeriodType = 'monthly'; // 'monthly' atau 'weekly'
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _fetchClasses();
  }

  // Helper sanitasi teks ringan untuk Flutter (XSS Prevention)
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

  // 1. Ambil Daftar Kelas untuk Dropdown
  Future<void> _fetchClasses() async {
    try {
      final classes = await _apiService.getAllClasses();
      if (mounted) {
        setState(() {
          _classList = classes;
          _isLoadingClasses = false;
          if (_classList.isNotEmpty) {
            _selectedClassId = _classList[0]['id'];
            _selectedClassName = _classList[0]['name'] ?? '';
            _fetchRecapData(); // Otomatis ambil data rekap kelas pertama
          }
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingClasses = false);
      debugPrint('Gagal memuat kelas: $e');
    }
  }

  // 2. Ambil Data Rekapitulasi Berdasarkan Kelas & Periode
  Future<void> _fetchRecapData() async {
    if (_selectedClassId == null) return;

    setState(() => _isLoadingRecap = true);

    try {
      final response = await _apiService.getAttendanceRecapByClass(
        classId: _selectedClassId!,
        type: _selectedPeriodType,
        date: _selectedDate,
      );

      if (response.statusCode == 200 && response.data['success'] == true) {
        if (mounted) {
          setState(() {
            _recapList = response.data['data'] ?? [];
            _isLoadingRecap = false;
          });
        }
      } else {
        if (mounted) setState(() => _isLoadingRecap = false);
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingRecap = false);
      debugPrint('Gagal mengambil rekap: $e');
    }
  }

  // Pilih Tanggal
  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2025),
      lastDate: DateTime(2030),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
      _fetchRecapData();
    }
  }

  // 3. Fungsi Opsi Menu PDF (Preview, Download, atau Share) yang Aman dari Bug Print Service
  Future<void> _generateAndPrintPdf() async {
    if (_recapList.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak ada data rekap untuk dicetak ke PDF.')),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Aksi Dokumen PDF',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A)),
              ),
              const SizedBox(height: 4),
              const Text(
                'Pilih tindakan untuk laporan rekapitulasi kehadiran.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.preview_rounded, color: Colors.blue),
                title: const Text('Pratinjau (Preview) PDF'),
                subtitle: const Text('Lihat tampilan dokumen sebelum dibagikan'),
                onTap: () async {
                  Navigator.pop(context);
                  await _processPdfAction(action: 'preview');
                },
              ),
              ListTile(
                leading: const Icon(Icons.download_rounded, color: Colors.green),
                title: const Text('Unduh / Simpan PDF'),
                subtitle: const Text('Simpan file PDF langsung ke perangkat'),
                onTap: () async {
                  Navigator.pop(context);
                  await _processPdfAction(action: 'download');
                },
              ),
              ListTile(
                leading: const Icon(Icons.share_rounded, color: Colors.orange),
                title: const Text('Bagikan PDF (WhatsApp / Email)'),
                subtitle: const Text('Kirim file ke aplikasi lain dengan aman'),
                onTap: () async {
                  Navigator.pop(context);
                  await _processPdfAction(action: 'share');
                },
              ),
            ],
          ),
        );
      },
    );
  }

  // Helper Pemrosesan Pembuatan PDF
  Future<void> _processPdfAction({required String action}) async {
    try {
      final pdf = pw.Document();

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(24),
          build: (pw.Context context) {
            return [
              // Kop Laporan / Header
              pw.Header(
                level: 0,
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('LAPORAN REKAPITULASI KEHADIRAN SISWA',
                            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
                        pw.SizedBox(height: 4),
                        pw.Text('Kelas: $_selectedClassName | Periode: ${_selectedPeriodType.toUpperCase()} (${_selectedDate.day}-${_selectedDate.month}-${_selectedDate.year})',
                            style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700)),
                      ],
                    ),
                    pw.Text('SMKN 74 Jakarta',
                        style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.blue800)),
                  ],
                ),
              ),
              pw.SizedBox(height: 16),

              // Tabel Rincian Kehadiran
              pw.TableHelper.fromTextArray(
                headers: ['No', 'Nama Siswa', 'NISN', 'Hadir', 'Izin', 'Sakit', 'Alpha'],
                data: List<List<String>>.generate(_recapList.length, (index) {
                  final student = _recapList[index];
                  return [
                    (index + 1).toString(),
                    student['student_name']?.toString() ?? '-',
                    student['nisn']?.toString() ?? '-',
                    student['total_hadir']?.toString() ?? '0',
                    student['total_izin']?.toString() ?? '0',
                    student['total_sakit']?.toString() ?? '0',
                    student['total_alpha']?.toString() ?? '0',
                  ];
                }),
                headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white, fontSize: 10),
                headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF1E3A8A)),
                rowDecoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.5))),
                cellStyle: const pw.TextStyle(fontSize: 10),
                cellAlignment: pw.Alignment.centerLeft,
                columnWidths: {
                  0: const pw.FlexColumnWidth(0.5),
                  1: const pw.FlexColumnWidth(3.0),
                  2: const pw.FlexColumnWidth(1.5),
                  3: const pw.FlexColumnWidth(1.0),
                  4: const pw.FlexColumnWidth(1.0),
                  5: const pw.FlexColumnWidth(1.0),
                  6: const pw.FlexColumnWidth(1.0),
                },
              ),

              pw.SizedBox(height: 30),

              // Bagian Tanda Tangan Pengesahan Guru / Admin
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.end,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      pw.Text('Jakarta, ${DateTime.now().day}-${DateTime.now().month}-${DateTime.now().year}',
                          style: const pw.TextStyle(fontSize: 10)),
                      pw.SizedBox(height: 4),
                      pw.Text('Mengetahui,\nAdministrator Sekolah / Wali Kelas',
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                      pw.SizedBox(height: 45),
                      pw.Text('( ......................................... )',
                          style: const pw.TextStyle(fontSize: 10)),
                    ],
                  ),
                ],
              ),
            ];
          },
        ),
      );

      final bytes = await pdf.save();
      final fileName = 'Rekap_Absensi_${_selectedClassName.replaceAll(' ', '_')}.pdf';

      if (action == 'preview') {
        await Printing.layoutPdf(
          onLayout: (PdfPageFormat format) async => bytes,
          name: fileName,
        );
      } else {
        await Printing.sharePdf(bytes: bytes, filename: fileName);
        if (action == 'download' && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('File PDF berhasil disiapkan untuk diunduh/disimpan!'), backgroundColor: Colors.green),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memproses PDF: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  // 4. Dialog Detail Siswa untuk Cross-Check Data
  void _showStudentDetailDialog(Map<String, dynamic> student) {
    final name = _sanitize(student['student_name']);
    final nisn = _sanitize(student['nisn']);
    final hadir = student['total_hadir'] ?? 0;
    final izin = student['total_izin'] ?? 0;
    final sakit = student['total_sakit'] ?? 0;
    final alpha = student['total_alpha'] ?? 0;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A))),
              const SizedBox(height: 4),
              Text('NISN: $nisn', style: const TextStyle(fontSize: 13, color: Colors.grey)),
            ],
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Rincian Detail Kehadiran:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.black87),
                  ),
                  const SizedBox(height: 10),
                  _buildDetailRow('Hadir', '$hadir hari', Colors.green, 'Siswa melakukan absensi tepat waktu.'),
                  _buildDetailRow('Izin', '$izin hari', Colors.blue, 'Pengajuan izin disetujui (dengan lampiran).'),
                  _buildDetailRow('Sakit', '$sakit hari', Colors.orange, 'Pengajuan sakit disetujui (dengan lampiran surat dokter).'),
                  _buildDetailRow('Alpha', '$alpha hari', Colors.red, 'Tidak hadir tanpa keterangan / terlambat melewati batas jam 07:00 WIB.'),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.blue.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.blue.withValues(alpha: 0.2)),
                    ),
                    child: const Text(
                      '💡 Catatan Cross-Check:\nData di atas dihitung berdasarkan akumulasi absensi dan perizinan resmi yang disetujui pada periode ini. Gunakan rincian ini apabila terdapat perdebatan rekapitulasi dengan siswa atau wali murid.',
                      style: TextStyle(fontSize: 11, color: Colors.blueGrey, height: 1.3),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Tutup', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A))),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDetailRow(String title, String value, Color color, String description) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: color)),
                const SizedBox(height: 2),
                Text(description, style: const TextStyle(fontSize: 11, color: Colors.grey)),
              ],
            ),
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
        backgroundColor: const Color(0xFF1E3A8A),
        title: const Text('Rekapitulasi Kehadiran Siswa', style: TextStyle(color: Colors.white, fontSize: 16)),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf_rounded, color: Colors.white),
            tooltip: 'Cetak / Unduh PDF',
            onPressed: _generateAndPrintPdf,
          ),
        ],
      ),
      body: _isLoadingClasses
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Bagian Filter Panel (Pilih Kelas, Periode, & Tanggal)
                Container(
                  padding: const EdgeInsets.all(16),
                  color: Colors.white,
                  child: Column(
                    children: [
                      DropdownButtonFormField<int>(
                        initialValue: _selectedClassId,
                        decoration: InputDecoration(
                          labelText: 'Pilih Kelas',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        ),
                        items: _classList.map<DropdownMenuItem<int>>((cls) {
                          return DropdownMenuItem<int>(
                            value: cls['id'],
                            child: Text(_sanitize(cls['name'])),
                          );
                        }).toList(),
                        onChanged: (val) {
                          setState(() {
                            _selectedClassId = val;
                            _selectedClassName = _classList.firstWhere((c) => c['id'] == val)['name'] ?? '';
                          });
                          _fetchRecapData();
                        },
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: _selectedPeriodType,
                              decoration: InputDecoration(
                                labelText: 'Periode',
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              ),
                              items: const [
                                DropdownMenuItem(value: 'monthly', child: Text('Bulanan')),
                                DropdownMenuItem(value: 'weekly', child: Text('Mingguan')),
                              ],
                              onChanged: (val) {
                                setState(() => _selectedPeriodType = val!);
                                _fetchRecapData();
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _selectDate(context),
                              icon: const Icon(Icons.calendar_today, size: 16),
                              label: Text("${_selectedDate.day}-${_selectedDate.month}-${_selectedDate.year}"),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),

                // Bagian Tabel / Daftar Rekapitulasi Siswa
                Expanded(
                  child: _isLoadingRecap
                      ? const Center(child: CircularProgressIndicator())
                      : _recapList.isEmpty
                          ? const Center(child: Text('Tidak ada data rekap untuk kelas ini.'))
                          : ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: _recapList.length,
                              itemBuilder: (context, index) {
                                final student = _recapList[index];
                                final name = _sanitize(student['student_name']);
                                final nisn = _sanitize(student['nisn']);
                                final hadir = student['total_hadir'] ?? 0;
                                final izin = student['total_izin'] ?? 0;
                                final sakit = student['total_sakit'] ?? 0;
                                final alpha = student['total_alpha'] ?? 0;

                                return Card(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  elevation: 2,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(12),
                                    onTap: () => _showStudentDetailDialog(student), // Card bisa diklik untuk cross-check detail
                                    child: Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                name,
                                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A)),
                                              ),
                                              const Icon(Icons.info_outline_rounded, size: 18, color: Colors.blueGrey),
                                            ],
                                          ),
                                          const SizedBox(height: 2),
                                          Text('NISN: $nisn', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                                          const Divider(height: 16),
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                                            children: [
                                              _buildBadge('Hadir', '$hadir', Colors.green),
                                              _buildBadge('Izin', '$izin', Colors.blue),
                                              _buildBadge('Sakit', '$sakit', Colors.orange),
                                              _buildBadge('Alpha', '$alpha', Colors.red),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                ),
              ],
            ),
    );
  }

  Widget _buildBadge(String label, String count, Color color) {
    return Column(
      children: [
        Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Text(
            count,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: color),
          ),
        ),
      ],
    );
  }
}