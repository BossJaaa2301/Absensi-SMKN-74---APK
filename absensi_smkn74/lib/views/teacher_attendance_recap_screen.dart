import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../core/network/api_service.dart';
import '../core/utils/pdf_preview_screen.dart';

class TeacherAttendanceRecapScreen extends StatefulWidget {
  const TeacherAttendanceRecapScreen({super.key});

  @override
  State<TeacherAttendanceRecapScreen> createState() => _TeacherAttendanceRecapScreenState();
}

class _TeacherAttendanceRecapScreenState extends State<TeacherAttendanceRecapScreen> {
  final ApiService _apiService = ApiService();

  bool _isLoadingClasses = true;
  bool _isLoadingRecap = false;
  
  List<dynamic> _classList = [];
  List<dynamic> _recapList = [];

  // Filter State
  int? _selectedClassId;
  String _selectedClassName = '';
  String _selectedPeriodType = 'daily'; // 'daily', 'weekly', 'monthly'
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _fetchClasses();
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

  String _formatStatusDisplay(String rawStatus) {
    final lower = rawStatus.toLowerCase().trim();
    if (lower.contains('alpha') || lower.contains('alfa')) return 'Alfa';
    if (lower == 'hadir') return 'Hadir';
    if (lower == 'izin') return 'Izin';
    if (lower == 'sakit') return 'Sakit';
    if (lower == 'belum absen' || lower.isEmpty || lower == '-') return 'Belum Absen';
    return lower[0].toUpperCase() + lower.substring(1);
  }

  String _formatNotesDisplay(dynamic rawNotes) {
    if (rawNotes == null) return '-';
    String notes = rawNotes.toString().trim();
    if (notes.isEmpty || notes == '-') return '-';
    return notes
        .replaceAll(RegExp(r'\bOtomatis Alpha\b', caseSensitive: false), 'Otomatis Alfa')
        .replaceAll(RegExp(r'\bAlpha\b', caseSensitive: false), 'Alfa');
  }

  Color _getStatusColor(String status) {
    final s = status.toLowerCase().trim();
    if (s.contains('hadir')) return const Color(0xFF16A34A);
    if (s.contains('izin')) return const Color(0xFF2563EB);
    if (s.contains('sakit')) return const Color(0xFFD97706);
    if (s.contains('alfa') || s.contains('alpha')) return const Color(0xFFDC2626);
    return Colors.blueGrey;
  }

  static String _getMonthName(int month) {
    const months = [
      '', 'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
    ];
    return (month >= 1 && month <= 12) ? months[month] : '';
  }

  String _getWeeklyDateRangeText(DateTime date) {
    int diffToMonday = date.weekday - 1;
    DateTime monday = date.subtract(Duration(days: diffToMonday));
    DateTime friday = monday.add(const Duration(days: 4));
    return "${monday.day.toString().padLeft(2, '0')} ${_getMonthName(monday.month).substring(0, 3)} - ${friday.day.toString().padLeft(2, '0')} ${_getMonthName(friday.month).substring(0, 3)} ${friday.year}";
  }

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
            _fetchRecapData();
          }
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingClasses = false);
      debugPrint('Gagal memuat kelas: $e');
    }
  }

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
          List<dynamic> fetchedData = response.data['data'] ?? [];
          fetchedData.sort((a, b) {
            String nameA = (a['student_name'] ?? '').toString().toLowerCase();
            String nameB = (b['student_name'] ?? '').toString().toLowerCase();
            return nameA.compareTo(nameB);
          });
          setState(() {
            _recapList = fetchedData;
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

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
      helpText: _selectedPeriodType == 'weekly'
          ? 'PILIH MINGGU (PILIH TANGGAL DI MINGGU TERSEBUT)'
          : _selectedPeriodType == 'monthly'
              ? 'PILIH BULAN (PILIH TANGGAL DI BULAN TERSEBUT)'
              : 'PILIH TANGGAL',
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
      _fetchRecapData();
    }
  }

  // ─── PDF GENERATOR ────────────────────────────────────────────────────────
  Future<Uint8List> _generatePdfBytes() async {
    final pdf = pw.Document();

    pw.ImageProvider? dkiLogo;
    try {
      final imageByteData = await rootBundle.load('assets/logo_dki.png');
      dkiLogo = pw.MemoryImage(imageByteData.buffer.asUint8List());
    } catch (_) {
      try {
        final imageByteData = await rootBundle.load('assets/logo.jpeg');
        dkiLogo = pw.MemoryImage(imageByteData.buffer.asUint8List());
      } catch (_) {
        dkiLogo = null;
      }
    }

    final lowerPeriod = _selectedPeriodType.toLowerCase().trim();
    final bool isMingguan = lowerPeriod == 'mingguan' || lowerPeriod == 'weekly';
    final bool isBulanan = lowerPeriod == 'bulanan' || lowerPeriod == 'monthly';
    final bool isHarian = !isMingguan && !isBulanan;

    String periodLabelTitle = 'Harian';
    String periodTextFormatted = '';

    if (isBulanan) {
      periodLabelTitle = 'Bulanan';
      periodTextFormatted = '${_getMonthName(_selectedDate.month)} ${_selectedDate.year}';
    } else if (isMingguan) {
      periodLabelTitle = 'Mingguan';
      periodTextFormatted = _getWeeklyDateRangeText(_selectedDate);
    } else {
      periodLabelTitle = 'Harian';
      periodTextFormatted = "${_selectedDate.day.toString().padLeft(2, '0')} ${_getMonthName(_selectedDate.month)} ${_selectedDate.year}";
    }

    final formattedDateStr = "${_selectedDate.day.toString().padLeft(2, '0')}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.year}";

    final List<String> headers = isHarian
        ? ['No', 'Nama Siswa', 'NIS', 'Status', 'Jam Masuk', 'Jam Keluar', 'Keterangan']
        : ['No', 'Nama Siswa', 'NIS', 'H', 'I', 'S', 'A'];

    final Map<int, pw.TableColumnWidth> columnWidths = isHarian
        ? {
            0: const pw.FixedColumnWidth(26), // No
            1: const pw.FlexColumnWidth(3.0), // Nama Siswa
            2: const pw.FlexColumnWidth(1.9), // NIS
            3: const pw.FlexColumnWidth(1.7), // Status
            4: const pw.FlexColumnWidth(2.1), // Jam Masuk
            5: const pw.FlexColumnWidth(2.1), // Jam Keluar
            6: const pw.FlexColumnWidth(2.4), // Keterangan
          }
        : {
            0: const pw.FixedColumnWidth(28),
            1: const pw.FlexColumnWidth(3.6),
            2: const pw.FlexColumnWidth(2.2),
            3: const pw.FixedColumnWidth(32),
            4: const pw.FixedColumnWidth(32),
            5: const pw.FixedColumnWidth(32),
            6: const pw.FixedColumnWidth(32),
          };

    final Map<int, pw.Alignment> headerAlignments = isHarian
        ? {
            0: pw.Alignment.center,
            1: pw.Alignment.centerLeft,
            2: pw.Alignment.center,
            3: pw.Alignment.center,
            4: pw.Alignment.center,
            5: pw.Alignment.center,
            6: pw.Alignment.centerLeft,
          }
        : {
            0: pw.Alignment.center,
            1: pw.Alignment.centerLeft,
            2: pw.Alignment.center,
            3: pw.Alignment.center,
            4: pw.Alignment.center,
            5: pw.Alignment.center,
            6: pw.Alignment.center,
          };

    final Map<int, pw.Alignment> cellAlignments = isHarian
        ? {
            0: pw.Alignment.center,
            1: pw.Alignment.centerLeft,
            2: pw.Alignment.center,
            3: pw.Alignment.center,
            4: pw.Alignment.center,
            5: pw.Alignment.center,
            6: pw.Alignment.centerLeft,
          }
        : {
            0: pw.Alignment.center,
            1: pw.Alignment.centerLeft,
            2: pw.Alignment.center,
            3: pw.Alignment.center,
            4: pw.Alignment.center,
            5: pw.Alignment.center,
            6: pw.Alignment.center,
          };

    final List<List<String>> tableData;

    if (isHarian) {
      tableData = List.generate(_recapList.length, (index) {
        final item = _recapList[index];
        final jamMasuk = (item['check_in_time'] ?? item['jam_masuk'] ?? '-').toString();
        final jamKeluar = (item['check_out_time'] ?? item['jam_keluar'] ?? '-').toString();
        final notes = _formatNotesDisplay(item['notes'] ?? item['keterangan']);

        return [
          '${index + 1}',
          item['student_name'] ?? '-',
          item['nisn'] ?? '-',
          _formatStatusDisplay(item['status'] ?? '-'),
          jamMasuk.trim().isEmpty ? '-' : jamMasuk,
          jamKeluar.trim().isEmpty ? '-' : jamKeluar,
          notes,
        ];
      });
    } else {
      tableData = List.generate(_recapList.length, (index) {
        final item = _recapList[index];
        return [
          '${index + 1}',
          item['student_name'] ?? '-',
          item['nisn'] ?? '-',
          '${item['total_hadir'] ?? 0}',
          '${item['total_izin'] ?? 0}',
          '${item['total_sakit'] ?? 0}',
          '${item['total_alpha'] ?? item['total_alfa'] ?? 0}',
        ];
      });
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        header: (pw.Context context) {
          if (context.pageNumber > 1) {
            return pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 12),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('Laporan Kehadiran Guru - $_selectedClassName ($periodLabelTitle)', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                  pw.Text('Hal. ${context.pageNumber} dari ${context.pagesCount}', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                ],
              ),
            );
          }
          return pw.SizedBox();
        },
        build: (pw.Context context) {
          return [
            // Kop Surat Resmi
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                if (dkiLogo != null) ...[
                  pw.Image(dkiLogo, width: 45, height: 45),
                  pw.SizedBox(width: 14),
                ],
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      pw.Text('PEMERINTAH PROVINSI DAERAH KHUSUS IBUKOTA JAKARTA',
                          style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold), textAlign: pw.TextAlign.center),
                      pw.SizedBox(height: 2),
                      pw.Text('DINAS PENDIDIKAN',
                          style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold), textAlign: pw.TextAlign.center),
                      pw.SizedBox(height: 2),
                      pw.Text('SUKU DINAS PENDIDIKAN WILAYAH I KOTA ADMINISTRASI JAKARTA SELATAN',
                          style: const pw.TextStyle(fontSize: 7), textAlign: pw.TextAlign.center),
                      pw.SizedBox(height: 2),
                      pw.Text('SEKOLAH MENENGAH KEJURUAN NEGERI 74',
                          style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold), textAlign: pw.TextAlign.center),
                      pw.SizedBox(height: 2),
                      pw.Text('Jl. Moch. Kahfi II, RT. 11, RW. 08 Srengseng Sawah, Jagakarsa, Jakarta Selatan\nTelp./Fax. -, Posel: smkn74jkt@gmail.com - Kode Pos 12640',
                          style: const pw.TextStyle(fontSize: 7), textAlign: pw.TextAlign.center),
                    ],
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 6),
            pw.Divider(thickness: 2, color: PdfColors.black),
            pw.SizedBox(height: 8),

            // Judul Laporan (Rata Kiri)
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('LAPORAN REKAPITULASI KEHADIRAN SISWA (${periodLabelTitle.toUpperCase()})',
                    style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
                    textAlign: pw.TextAlign.left),
                pw.SizedBox(height: 3),
                pw.Text('Kelas: $_selectedClassName | Periode: $periodLabelTitle ($periodTextFormatted)',
                    style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                    textAlign: pw.TextAlign.left),
              ],
            ),
            pw.SizedBox(height: 12),

            // Tabel
            pw.TableHelper.fromTextArray(
              columnWidths: columnWidths,
              headerAlignments: headerAlignments,
              cellAlignments: cellAlignments,
              headerStyle: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
              headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF1E3A8A)),
              rowDecoration: const pw.BoxDecoration(
                border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.5)),
              ),
              cellStyle: const pw.TextStyle(fontSize: 8),
              headers: headers,
              data: tableData,
            ),
            pw.SizedBox(height: 30),

            // Tanda Tangan
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.end,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Text('Jakarta, $formattedDateStr', style: const pw.TextStyle(fontSize: 9.5)),
                    pw.SizedBox(height: 2),
                    pw.Text('Mengetahui,', style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold)),
                    pw.Text('Guru / Guru Piket Sekolah', style: const pw.TextStyle(fontSize: 9.5)),
                    pw.SizedBox(height: 38),
                    pw.Text('( .................................................... )', style: const pw.TextStyle(fontSize: 9.5)),
                  ],
                ),
              ],
            ),
          ];
        },
      ),
    );

    return pdf.save();
  }

  void _showPdfActionModal() {
    if (_recapList.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tidak ada data rekap untuk diproses ke PDF.')));
      return;
    }

    final lowerPeriod = _selectedPeriodType.toLowerCase().trim();
    final bool isMingguan = lowerPeriod == 'mingguan' || lowerPeriod == 'weekly';
    final bool isBulanan = lowerPeriod == 'bulanan' || lowerPeriod == 'monthly';
    final String periodLabelIndo = isMingguan ? 'Mingguan' : isBulanan ? 'Bulanan' : 'Harian';

    final formattedDateStr = "${_selectedDate.day.toString().padLeft(2, '0')}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.year}";
    final fileName = 'Rekap_${periodLabelIndo}_${_selectedClassName.replaceAll(' ', '_')}_$formattedDateStr.pdf';

    PdfActionHelper.showActionModal(
      context: context,
      sheetTitle: 'Aksi PDF Rekap Kehadiran ($periodLabelIndo)',
      fileName: fileName,
      onGenerateBytes: _generatePdfBytes,
    );
  }

  // ─── AGREGAT PERHITUNGAN KELAS ───────────────────────────────────────────
  Map<String, int> _calculateClassTotals() {
    int hadir = 0;
    int izin = 0;
    int sakit = 0;
    int alfa = 0;

    for (final item in _recapList) {
      if (_selectedPeriodType == 'daily') {
        final st = (item['status'] ?? '').toString().toLowerCase();
        if (st == 'hadir') {
          hadir++;
        } else if (st == 'izin') {
          izin++;
        } else if (st == 'sakit') {
          sakit++;
        } else if (st == 'alpha' || st == 'alfa') {
          alfa++;
        }
      } else {
        hadir += (item['total_hadir'] as num? ?? 0).toInt();
        izin += (item['total_izin'] as num? ?? 0).toInt();
        sakit += (item['total_sakit'] as num? ?? 0).toInt();
        alfa += (item['total_alpha'] as num? ?? item['total_alfa'] as num? ?? 0).toInt();
      }
    }
    return {'hadir': hadir, 'izin': izin, 'sakit': sakit, 'alfa': alfa};
  }

  // ─── BUILD UI ────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final totals = _calculateClassTotals();
    final totalPresensi = totals['hadir']! + totals['izin']! + totals['sakit']! + totals['alfa']!;
    final attendanceRate = totalPresensi > 0 ? ((totals['hadir']! / totalPresensi) * 100).toStringAsFixed(1) : '0';

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E3A8A),
        title: const Text('Rekap Kehadiran (Guru / Piket)', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600)),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf_rounded, color: Colors.white),
            tooltip: 'Cetak / Unduh PDF',
            onPressed: _showPdfActionModal,
          ),
        ],
      ),
      body: _isLoadingClasses
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF1E3A8A)))
          : Column(
              children: [
                // ─── FILTER CONTROL PANEL ─────────────────────────────
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 6,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      // Dropdown Pilih Kelas
                      DropdownButtonFormField<int>(
                        initialValue: _selectedClassId,
                        decoration: InputDecoration(
                          labelText: 'Pilih Kelas',
                          prefixIcon: const Icon(Icons.school_rounded, color: Color(0xFF1E3A8A), size: 20),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        ),
                        items: _classList.map<DropdownMenuItem<int>>((cls) {
                          return DropdownMenuItem<int>(
                            value: cls['id'],
                            child: Text(_sanitize(cls['name']), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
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
                      const SizedBox(height: 10),

                      // Mode Periode TABS / CHIPS
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                children: [
                                  _buildPeriodTab('daily', 'Harian'),
                                  _buildPeriodTab('weekly', 'Mingguan'),
                                  _buildPeriodTab('monthly', 'Bulanan'),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Tombol Pilih Tanggal
                          OutlinedButton.icon(
                            onPressed: () => _selectDate(context),
                            icon: const Icon(Icons.calendar_month_rounded, size: 16, color: Color(0xFF1E3A8A)),
                            label: Text(
                              _selectedPeriodType == 'weekly'
                                  ? _getWeeklyDateRangeText(_selectedDate)
                                  : _selectedPeriodType == 'monthly'
                                      ? "${_getMonthName(_selectedDate.month).substring(0, 3)} ${_selectedDate.year}"
                                      : "${_selectedDate.day.toString().padLeft(2, '0')}/${_selectedDate.month.toString().padLeft(2, '0')}/${_selectedDate.year}",
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A)),
                            ),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              side: const BorderSide(color: Color(0xFF93C5FD)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // ─── RINGKASAN AKUMULASI KELAS (SUMMARY BANNER) ───────
                if (_recapList.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF1E3A8A), Color(0xFF3B82F6)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF1E3A8A).withValues(alpha: 0.18),
                          blurRadius: 8,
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
                            Text(
                              _selectedPeriodType == 'daily'
                                  ? 'Ringkasan Kehadiran Hari Ini'
                                  : _selectedPeriodType == 'weekly'
                                      ? 'Total Akumulasi Mingguan'
                                      : 'Total Akumulasi Bulanan',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '$attendanceRate% Kehadiran',
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _buildSummaryStatItem('Hadir', '${totals['hadir']}', const Color(0xFF4ADE80)),
                            _buildSummaryStatItem('Izin', '${totals['izin']}', const Color(0xFF93C5FD)),
                            _buildSummaryStatItem('Sakit', '${totals['sakit']}', const Color(0xFFFDE047)),
                            _buildSummaryStatItem('Alfa', '${totals['alfa']}', const Color(0xFFFCA5A5)),
                          ],
                        ),
                      ],
                    ),
                  ),

                // ─── DAFTAR SISWA (REKAPAN) ───────────────────────────
                Expanded(
                  child: _isLoadingRecap
                      ? const Center(child: CircularProgressIndicator(color: Color(0xFF1E3A8A)))
                      : _recapList.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.assignment_outlined, size: 54, color: Colors.grey.shade400),
                                  const SizedBox(height: 10),
                                  Text(
                                    'Tidak ada data rekap untuk kelas ini.',
                                    style: TextStyle(fontSize: 14, color: Colors.grey.shade600, fontWeight: FontWeight.w500),
                                  ),
                                ],
                              ),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              itemCount: _recapList.length,
                              itemBuilder: (context, index) {
                                final student = _recapList[index];
                                final name = _sanitize(student['student_name']);
                                final nisn = _sanitize(student['nisn']);

                                if (_selectedPeriodType == 'daily') {
                                  // ─── TAMPILAN KARTU HARIAN ─────────────────
                                  final rawStatus = student['status'] ?? '-';
                                  final displayStatus = _formatStatusDisplay(rawStatus);
                                  final statusColor = _getStatusColor(rawStatus);
                                  final checkIn = student['check_in_time'] ?? student['jam_masuk'] ?? '-';
                                  final checkOut = student['check_out_time'] ?? student['jam_keluar'] ?? '-';
                                  final notes = _formatNotesDisplay(student['notes'] ?? student['keterangan']);

                                  return Card(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                    elevation: 1.5,
                                    child: Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              CircleAvatar(
                                                radius: 18,
                                                backgroundColor: const Color(0xFFEFF6FF),
                                                child: Text(
                                                  name.isNotEmpty ? name[0].toUpperCase() : 'S',
                                                  style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A)),
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                                                    const SizedBox(height: 2),
                                                    Text('NISN: $nisn', style: const TextStyle(fontSize: 11, color: Colors.blueGrey)),
                                                  ],
                                                ),
                                              ),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: statusColor.withValues(alpha: 0.12),
                                                  borderRadius: BorderRadius.circular(8),
                                                  border: Border.all(color: statusColor.withValues(alpha: 0.35)),
                                                ),
                                                child: Text(
                                                  displayStatus,
                                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: statusColor),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const Divider(height: 16),
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Row(
                                                children: [
                                                  const Icon(Icons.login_rounded, size: 14, color: Colors.green),
                                                  const SizedBox(width: 4),
                                                  Text('Masuk: $checkIn', style: const TextStyle(fontSize: 11, color: Colors.black87)),
                                                ],
                                              ),
                                              Row(
                                                children: [
                                                  const Icon(Icons.logout_rounded, size: 14, color: Colors.orange),
                                                  const SizedBox(width: 4),
                                                  Text('Keluar: ${checkOut == '-' ? '-' : checkOut}', style: const TextStyle(fontSize: 11, color: Colors.black87)),
                                                ],
                                              ),
                                            ],
                                          ),
                                          if (notes != '-' && notes.isNotEmpty) ...[
                                            const SizedBox(height: 6),
                                            Container(
                                              width: double.infinity,
                                              padding: const EdgeInsets.all(6),
                                              decoration: BoxDecoration(
                                                color: Colors.grey.shade50,
                                                borderRadius: BorderRadius.circular(6),
                                                border: Border.all(color: Colors.grey.shade200),
                                              ),
                                              child: Text('Ket: $notes', style: const TextStyle(fontSize: 10.5, fontStyle: FontStyle.italic, color: Colors.blueGrey)),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  );
                                } else {
                                  // ─── TAMPILAN KARTU MINGGUAN & BULANAN ──────
                                  final hadir = (student['total_hadir'] as num? ?? 0).toInt();
                                  final izin = (student['total_izin'] as num? ?? 0).toInt();
                                  final sakit = (student['total_sakit'] as num? ?? 0).toInt();
                                  final alpha = (student['total_alpha'] as num? ?? student['total_alfa'] as num? ?? 0).toInt();
                                  final studentTotal = hadir + izin + sakit + alpha;
                                  final studentPercent = studentTotal > 0 ? (hadir / studentTotal) : 0.0;

                                  return Card(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                    elevation: 1.5,
                                    child: Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            crossAxisAlignment: CrossAxisAlignment.center,
                                            children: [
                                              CircleAvatar(
                                                radius: 18,
                                                backgroundColor: const Color(0xFFEEF2FF),
                                                child: Text(
                                                  name.isNotEmpty ? name[0].toUpperCase() : 'S',
                                                  style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A)),
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                                                    const SizedBox(height: 2),
                                                    Text('NISN: $nisn', style: const TextStyle(fontSize: 11, color: Colors.blueGrey)),
                                                  ],
                                                ),
                                              ),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: studentPercent >= 0.8
                                                      ? Colors.green.shade50
                                                      : studentPercent >= 0.6
                                                          ? Colors.orange.shade50
                                                          : Colors.red.shade50,
                                                  borderRadius: BorderRadius.circular(8),
                                                  border: Border.all(
                                                    color: studentPercent >= 0.8
                                                        ? Colors.green.shade300
                                                        : studentPercent >= 0.6
                                                            ? Colors.orange.shade300
                                                            : Colors.red.shade300,
                                                  ),
                                                ),
                                                child: Text(
                                                  '${(studentPercent * 100).toInt()}%',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.bold,
                                                    color: studentPercent >= 0.8
                                                        ? Colors.green.shade800
                                                        : studentPercent >= 0.6
                                                            ? Colors.orange.shade800
                                                            : Colors.red.shade800,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 10),
                                          // Progress Bar Kehadiran
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(4),
                                            child: LinearProgressIndicator(
                                              value: studentPercent,
                                              backgroundColor: Colors.grey.shade200,
                                              valueColor: AlwaysStoppedAnimation<Color>(
                                                studentPercent >= 0.8
                                                    ? const Color(0xFF16A34A)
                                                    : studentPercent >= 0.6
                                                        ? const Color(0xFFD97706)
                                                        : const Color(0xFFDC2626),
                                              ),
                                              minHeight: 5,
                                            ),
                                          ),
                                          const SizedBox(height: 12),
                                          // Badge Akumulasi
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                                            children: [
                                              _buildBadgeItem('Hadir', '$hadir', const Color(0xFF16A34A)),
                                              _buildBadgeItem('Izin', '$izin', const Color(0xFF2563EB)),
                                              _buildBadgeItem('Sakit', '$sakit', const Color(0xFFD97706)),
                                              _buildBadgeItem('Alfa', '$alpha', const Color(0xFFDC2626)),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }
                              },
                            ),
                ),
              ],
            ),
    );
  }

  Widget _buildPeriodTab(String type, String title) {
    final isSelected = _selectedPeriodType == type;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() => _selectedPeriodType = type);
          _fetchRecapData();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF1E3A8A) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              color: isSelected ? Colors.white : Colors.blueGrey,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryStatItem(String label, String value, Color color) {
    return Column(
      children: [
        Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.white70, fontWeight: FontWeight.w500)),
      ],
    );
  }

  Widget _buildBadgeItem(String label, String count, Color color) {
    return Column(
      children: [
        Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: color)),
        const SizedBox(height: 3),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Text(count, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: color)),
        ),
      ],
    );
  }
}