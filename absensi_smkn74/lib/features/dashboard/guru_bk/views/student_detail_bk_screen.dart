import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/pdf_preview_screen.dart';
import '../models/pelanggaran_model.dart';

// Model Pendukung untuk Keterlambatan
class LateItem {
  final dynamic id;
  final String title;
  final String date;
  final String notes;
  final String timeIn;
  final String timeOut;
  final String actionTaken;

  LateItem({
    required this.id,
    required this.title,
    required this.date,
    required this.notes,
    required this.timeIn,
    required this.timeOut,
    required this.actionTaken,
  });

  factory LateItem.fromJson(Map<String, dynamic> json) {
    return LateItem(
      id: json['id'] ?? 0,
      title: json['title'] ?? json['status']?.toString().toUpperCase() ?? 'Keterlambatan',
      date: json['date'] ?? '',
      notes: json['notes'] ?? json['time'] ?? '',
      timeIn: json['time_in'] ?? json['check_in'] ?? '',
      timeOut: json['time_out'] ?? json['check_out'] ?? '',
      actionTaken: json['action_taken'] ?? 'Sistem Absensi Otomatis',
    );
  }
}

class StudentDetailBkScreen extends StatefulWidget {
  final int studentId;
  final String studentName;

  const StudentDetailBkScreen({
    super.key,
    required this.studentId,
    required this.studentName,
  });

  @override
  State<StudentDetailBkScreen> createState() => _StudentDetailBkScreenState();
}

class _StudentDetailBkScreenState extends State<StudentDetailBkScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = true;
  Map<String, dynamic> _studentData = {};
  List<dynamic> _attendances = [];
  List<LateItem> _lates = [];
  List<dynamic> _violations = [];

  // State untuk Filter Periode Rekapitulasi (Dikunci ke Bulanan Saja)
  final String _selectedPeriode = 'Bulanan';
  int _selectedMonth = DateTime.now().month;
  final int _selectedYear = DateTime.now().year;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _fetchStudentDetails();
  }

  // Helper Format Tanggal agar Akurat dan Sesuai Waktu Asli (Tanpa Bergeser)
  String _formatDate(dynamic rawDate) {
    if (rawDate == null) return '-';
    String str = rawDate.toString().trim();
    if (str.isEmpty || str == '-') return '-';

    try {
      if (str.contains('T')) {
        str = str.split('T')[0];
      } else if (str.contains(' ')) {
        str = str.split(' ')[0];
      }

      final parts = str.split('-');
      if (parts.length == 3) {
        final intYear = int.tryParse(parts[0]) ?? 2026;
        final intMonth = int.tryParse(parts[1]) ?? 1;
        final intDay = int.tryParse(parts[2]) ?? 1;

        final parsedDate = DateTime(intYear, intMonth, intDay);
        final day = parsedDate.day.toString().padLeft(2, '0');
        final month = parsedDate.month.toString().padLeft(2, '0');
        final year = parsedDate.year.toString();

        return '$day-$month-$year';
      }
    } catch (_) {}

    return str;
  }

  // Helper untuk Format Keterangan Tanggal pada Kertas Cetak PDF (Dinamis Sesuai Data Riil)
  String _getPdfPrintDateRange() {
    const List<String> monthNames = [
      '', 'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
    ];
    String monthName = (_selectedMonth >= 1 && _selectedMonth <= 12) ? monthNames[_selectedMonth] : '$_selectedMonth';
    return "$monthName Tahun $_selectedYear";
  }

  // Helper Bersihkan Catatan & Tampilkan Jam Masuk/Keluar secara Rapi
  String _cleanNotes(dynamic rawNotes, {String? timeIn, String? timeOut}) {
    List<String> details = [];

    if (timeIn != null && timeIn.toString().isNotEmpty && timeIn != 'null') {
      details.add('Masuk: $timeIn');
    }
    if (timeOut != null && timeOut.toString().isNotEmpty && timeOut != 'null') {
      details.add('Keluar: $timeOut');
    }

    if (rawNotes != null) {
      String str = rawNotes.toString().trim();
      if (str.isNotEmpty && str != '-' && str != 'null') {
        str = str.replaceAll('.000Z', '').replaceAll('T00:00:00', '');
        str = str.replaceAll('Keluar: null', 'Keluar: -').replaceAll('Keluar: undefined', 'Keluar: -');
        str = str.replaceAll('Masuk: null', 'Masuk: -').replaceAll('Masuk: undefined', 'Masuk: -');
        details.add(str);
      }
    }

    if (details.isEmpty) return 'Keterangan tidak tersedia';
    return details.join(' | ');
  }

  // Ambil Data Siswa & Catatan BK dari Database via API dengan Parameter Filter Bulanan
  Future<void> _fetchStudentDetails() async {
    try {
      setState(() => _isLoading = true);
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';

      // Membentuk Query Parameter khusus Bulanan
      String queryParams = '?type=bulanan&month=$_selectedMonth&year=$_selectedYear';

      final url = '${AppConstants.baseUrl}/teacher-bk/student/${widget.studentId}/details$queryParams';
      debugPrint('🌐 Memuat detail siswa dari: $url');

      final response = await http.get(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
          'ngrok-skip-browser-warning': 'true',
        },
      );

      debugPrint('📥 Status Code: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && mounted) {
          final rawLates = data['data']['lates'] ?? [];
          setState(() {
            _studentData = data['data']['student'] ?? {};
            _attendances = data['data']['attendances'] ?? [];
            _lates = (rawLates as List).map((item) => LateItem.fromJson(item)).toList();
            _violations = data['data']['violations'] ?? [];
            _isLoading = false;
          });
        }
      } else {
        if (mounted) setState(() => _isLoading = false);
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
      debugPrint('❌ Error fetch student details: $e');
    }
  }

  // Kirim / Simpan Pelanggaran Baru ke Database (API POST)
  Future<void> _saveViolationToDatabase({
    required String title,
    required String detail,
    required String frequencyLevel,
    required String actionTaken,
  }) async {
    final newLocalViolation = {
      'id': DateTime.now().millisecondsSinceEpoch,
      'student_id': widget.studentId,
      'title': title,
      'detail': detail,
      'frequency_level': frequencyLevel,
      'point': 5,
      'action_taken': actionTaken,
      'date': DateTime.now().toIso8601String().split('T')[0],
    };

    setState(() {
      _violations.insert(0, newLocalViolation);
      _tabController.index = 2; // Otomatis pindah ke tab Pelanggaran
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';

      final url = '${AppConstants.baseUrl}/teacher-bk/student/violation';
      debugPrint('🌐 Menyimpan pelanggaran ke: $url');

      final response = await http.post(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
          'ngrok-skip-browser-warning': 'true',
        },
        body: json.encode({
          'student_id': widget.studentId,
          'title': title,
          'detail': detail,
          'frequency_level': frequencyLevel,
          'point': 5,
          'action_taken': actionTaken,
        }),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        await _fetchStudentDetails();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Berhasil mencatat pelanggaran ke database'), backgroundColor: Colors.green),
        );
      } else {
        throw Exception('Server mengembalikan kode ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('❌ Gagal sinkron ke database: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Pelanggaran tampil di aplikasi (offline mode): $e'), backgroundColor: Colors.orange),
      );
    }
  }

  // Update / Edit Pelanggaran ke Database (API PUT)
  Future<void> _updateViolationInDatabase({
    required dynamic violationId,
    required String title,
    required String detail,
    required String frequencyLevel,
    required String actionTaken,
  }) async {
    final cleanId = violationId is int ? violationId : int.tryParse(violationId?.toString() ?? '0') ?? 0;

    setState(() {
      final idx = _violations.indexWhere((v) => (v['id'] is int ? v['id'] : int.tryParse(v['id'].toString())) == cleanId);
      if (idx != -1) {
        _violations[idx] = {
          ..._violations[idx],
          'title': title,
          'detail': detail,
          'frequency_level': frequencyLevel,
          'action_taken': actionTaken,
        };
      }
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';

      final url = '${AppConstants.baseUrl}/teacher-bk/student/violation/$cleanId';
      final response = await http.put(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
          'ngrok-skip-browser-warning': 'true',
        },
        body: json.encode({
          'title': title,
          'detail': detail,
          'frequency_level': frequencyLevel,
          'point': 5,
          'action_taken': actionTaken,
        }),
      );

      if (response.statusCode == 200) {
        await _fetchStudentDetails();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Berhasil memperbarui pelanggaran'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      debugPrint('Error update violation: $e');
    }
  }

  // Hapus Pelanggaran dari Database (API DELETE)
  Future<void> _deleteViolationFromDatabase(dynamic violationId) async {
    final cleanId = violationId is int ? violationId : int.tryParse(violationId?.toString() ?? '0') ?? 0;

    setState(() {
      _violations.removeWhere((v) => (v['id'] is int ? v['id'] : int.tryParse(v['id'].toString())) == cleanId);
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';

      final url = '${AppConstants.baseUrl}/teacher-bk/student/violation/$cleanId';
      final response = await http.delete(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
          'ngrok-skip-browser-warning': 'true',
        },
      );

      if (response.statusCode == 200) {
        await _fetchStudentDetails();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Catatan pelanggaran berhasil dihapus'), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      debugPrint('Error delete: $e');
    }
  }

  // Modal Form Tambah / Edit Pelanggaran
  void _showViolationFormModal({Map<String, dynamic>? existingData}) {
    String? selectedKategori;
    PelanggaranItem? selectedPelanggaran;
    String? selectedPembinaan;
    final formKey = GlobalKey<FormState>();

    final List<String> listKategoriPelanggaran = [
      'Kategori I (Ringan)',
      'Kategori II (Sedang)',
      'Kategori III (Berat)',
      'Kategori IV (Sangat Berat)',
    ];

    if (existingData != null) {
      try {
        selectedPelanggaran = daftarSemuaPelanggaran.firstWhere(
          (item) => existingData['title'].toString().contains(item.judul),
        );
        selectedKategori = selectedPelanggaran.kategori;
      } catch (_) {}
      selectedPembinaan = existingData['frequency_level']?.toString();
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            List<PelanggaranItem> filteredPelanggaranList = selectedKategori == null
                ? []
                : daftarSemuaPelanggaran.where((item) => item.kategori == selectedKategori).toList();

            List<String> getPembinaanOptions() {
              if (selectedKategori == 'Kategori II (Sedang)') {
                return [
                  '1 kali Surat Peringatan & pembinaan edukatif Guru Wali, Wali Kelas, BK',
                  '2 kali Surat Peringatan kedua Guru Wali, Wali Kelas, BK, dan Kesiswaan',
                ];
              } else if (selectedKategori == 'Kategori III (Berat)') {
                return [
                  '1-2 kali Penugasan edukatif, Peringatan dan Surat Perjanjian Terakhir (Wali Kelas, BK, Kesiswaan)',
                  'Diserahkan kepada orangtua/pihak berwenang (Hasil Keputusan Dewan Guru)',
                ];
              } else if (selectedKategori == 'Kategori IV (Sangat Berat)') {
                return [
                  'Keterangan 1 kali - Diserahkan kepada orangtua/pihak berwenang (Hasil Keputusan Dewan Guru)',
                ];
              }
              return [
                'Pembinaan secara lisan / edukatif',
                'Surat Peringatan Pertama (SP 1)',
              ];
            }

            return DraggableScrollableSheet(
              initialChildSize: 0.85,
              minChildSize: 0.5,
              maxChildSize: 0.95,
              builder: (_, scrollController) {
                return Container(
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(24),
                      topRight: Radius.circular(24),
                    ),
                  ),
                  padding: const EdgeInsets.all(24),
                  child: SingleChildScrollView(
                    controller: scrollController,
                    child: Form(
                      key: formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Center(
                            child: Container(
                              width: 40,
                              height: 4,
                              decoration: BoxDecoration(
                                color: Colors.grey.shade300,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            existingData == null ? 'Input Catatan Pelanggaran' : 'Edit Catatan Pelanggaran',
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                          ),
                          const SizedBox(height: 20),
                          DropdownButtonFormField<String>(
                            isExpanded: true,
                            initialValue: selectedKategori,
                            decoration: InputDecoration(
                              labelText: 'Pilih Kategori Pelanggaran',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.0)),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            ),
                            hint: const Text('-- Pilih Kategori --', style: TextStyle(fontSize: 13)),
                            items: listKategoriPelanggaran.map((kat) {
                              return DropdownMenuItem<String>(
                                value: kat,
                                child: Text(kat, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                              );
                            }).toList(),
                            onChanged: (String? newValue) {
                              setModalState(() {
                                selectedKategori = newValue;
                                selectedPelanggaran = null;
                                selectedPembinaan = null;
                              });
                            },
                            validator: (value) => value == null ? 'Silakan pilih kategori pelanggaran' : null,
                          ),
                          const SizedBox(height: 16),
                          DropdownButtonFormField<PelanggaranItem>(
                            isExpanded: true,
                            initialValue: selectedPelanggaran,
                            decoration: InputDecoration(
                              labelText: selectedKategori == null ? 'Pilih Kategori Terlebih Dahulu' : 'Pilih Jenis Pelanggaran',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.0)),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            ),
                            hint: const Text('-- Pilih Jenis Pelanggaran --', style: TextStyle(fontSize: 13)),
                            items: filteredPelanggaranList.map((PelanggaranItem item) {
                              return DropdownMenuItem<PelanggaranItem>(
                                value: item,
                                child: Text('${item.id}. ${item.judul}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                              );
                            }).toList(),
                            onChanged: selectedKategori == null
                                ? null
                                : (PelanggaranItem? newValue) {
                                    setModalState(() {
                                      selectedPelanggaran = newValue;
                                    });
                                  },
                            validator: (value) => value == null ? 'Silakan pilih jenis pelanggaran' : null,
                          ),
                          const SizedBox(height: 16),
                          DropdownButtonFormField<String>(
                            isExpanded: true,
                            initialValue: selectedPembinaan,
                            decoration: InputDecoration(
                              labelText: 'Tingkat Pembinaan',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.0)),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            ),
                            hint: const Text('-- Pilih Tingkat Pembinaan --', style: TextStyle(fontSize: 13)),
                            items: getPembinaanOptions().map((pembinaan) {
                              return DropdownMenuItem<String>(
                                value: pembinaan,
                                child: Text(pembinaan, style: const TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis),
                              );
                            }).toList(),
                            onChanged: (String? newValue) {
                              setModalState(() {
                                selectedPembinaan = newValue;
                              });
                            },
                            validator: (value) => value == null ? 'Silakan pilih tingkat pembinaan' : null,
                          ),
                          const SizedBox(height: 24),
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0F172A),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              onPressed: () {
                                if (formKey.currentState!.validate()) {
                                  Navigator.pop(context);
                                  if (existingData == null) {
                                    _saveViolationToDatabase(
                                      title: selectedPelanggaran!.judul,
                                      detail: '${selectedPelanggaran!.detail} | Tindakan: $selectedPembinaan',
                                      frequencyLevel: selectedPembinaan!,
                                      actionTaken: selectedPembinaan!,
                                    );
                                  } else {
                                    _updateViolationInDatabase(
                                      violationId: existingData['id'],
                                      title: selectedPelanggaran!.judul,
                                      detail: '${selectedPelanggaran!.detail} | Tindakan: $selectedPembinaan',
                                      frequencyLevel: selectedPembinaan!,
                                      actionTaken: selectedPembinaan!,
                                    );
                                  }
                                }
                              },
                              child: Text(
                                existingData == null ? 'Simpan Pelanggaran' : 'Perbarui Pelanggaran',
                                style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  // Dialog Konfirmasi Hapus Pelanggaran
  void _confirmDeleteViolation(dynamic violationId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus Catatan Pelanggaran'),
        content: const Text('Apakah Anda yakin ingin menghapus catatan pelanggaran ini dari database?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              Navigator.pop(context);
              _deleteViolationFromDatabase(violationId);
            },
            child: const Text('Hapus', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // Generate Dokumen PDF Resmi SMKN 74 Jakarta (Tanggal Cetak Sinkron dengan Filter Bulan Aktif)
  Future<pw.Document> _generatePdfDocument() async {
    final pdf = pw.Document();

    pw.MemoryImage? dkiLogo;
    try {
      final ByteData data = await rootBundle.load('assets/logo_dki.png');
      dkiLogo = pw.MemoryImage(data.buffer.asUint8List());
    } catch (_) {
      try {
        final ByteData data = await rootBundle.load('assets/logo.jpeg');
        dkiLogo = pw.MemoryImage(data.buffer.asUint8List());
      } catch (_) {
        dkiLogo = null;
      }
    }

    final nis = _studentData['nis'] ?? _studentData['nisn'] ?? '-';
    final className = _studentData['class_name'] ?? '-';
    final activePrintDate = _getPdfPrintDateRange();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        header: (context) => pw.Column(
          children: [
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                if (dkiLogo != null) ...[
                  pw.Image(dkiLogo, width: 50, height: 50),
                  pw.SizedBox(width: 12),
                ],
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      pw.Text('PEMERINTAH PROVINSI DAERAH KHUSUS IBUKOTA JAKARTA',
                          style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
                      pw.Text('DINAS PENDIDIKAN',
                          style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
                      pw.Text('SUKU DINAS PENDIDIKAN WILAYAH I KOTA ADMINISTRASI JAKARTA SELATAN',
                          style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold)),
                      pw.Text('SEKOLAH MENENGAH KEJURUAN NEGERI 74',
                          style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                      pw.SizedBox(height: 2),
                      pw.Text('Jl. Moch. Kahfi II, RT. 11, RW. 08 Srengseng Sawah, Jagakarsa, Jakarta Selatan',
                          style: const pw.TextStyle(fontSize: 6)),
                      pw.Text('Telp./Fax. -, Pospel: smkn74jkt@gmail.com - Kode Pos 12640',
                          style: const pw.TextStyle(fontSize: 6)),
                    ],
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 4),
            pw.Divider(thickness: 2, color: PdfColors.black),
            pw.SizedBox(height: 8),
          ],
        ),
        build: (context) => [
          pw.Center(
            child: pw.Text(
              'LAPORAN REKAPITULASI BULANAN BIMBINGAN KONSELING & ABSENSI SISWA',
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
              textAlign: pw.TextAlign.center,
            ),
          ),
          pw.SizedBox(height: 14),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey400),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
            ),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('Nama Siswa : ${widget.studentName}',
                          style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)),
                      pw.SizedBox(height: 4),
                      pw.Text('NIS / NISN : $nis', style: const pw.TextStyle(fontSize: 10)),
                    ],
                  ),
                ),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('Kelas : $className', style: const pw.TextStyle(fontSize: 10)),
                      pw.SizedBox(height: 4),
                      pw.Text('Periode : $_selectedPeriode', style: const pw.TextStyle(fontSize: 10)),
                      pw.SizedBox(height: 4),
                      pw.Text('Bulan / Tahun : $activePrintDate',
                          style: const pw.TextStyle(fontSize: 10)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),
          pw.Text('1. Riwayat Kehadiran',
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          _buildPdfTable(
            ['Tanggal', 'Status', 'Keterangan'],
            _attendances.map((e) => [
              _formatDate(e['date']),
              e['status']?.toString().toUpperCase() ?? '-',
              _cleanNotes(e['notes'], timeIn: e['time_in'] ?? e['check_in'], timeOut: e['time_out'] ?? e['check_out']),
            ]).toList(),
          ),
          pw.SizedBox(height: 14),
          pw.Text('2. Riwayat Keterlambatan',
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          _buildPdfTable(
            ['Tanggal', 'Keterangan / Jam', 'Tindakan'],
            _lates.map((e) => [
              _formatDate(e.date),
              _cleanNotes(e.notes, timeIn: e.timeIn, timeOut: e.timeOut),
              e.actionTaken,
            ]).toList(),
          ),
          pw.SizedBox(height: 14),
          pw.Text('3. Catatan Pelanggaran',
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          _buildPdfTable(
            ['Tanggal', 'Judul & Bentuk Pelanggaran', 'Tindakan'],
            _violations.map((e) {
              final title = e['title']?.toString() ?? '-';
              final detail = e['detail']?.toString();
              final displayTitle = (detail != null && detail.isNotEmpty && detail != 'null' && detail != title)
                  ? '$title\n($detail)'
                  : title;
              return [
                _formatDate(e['date']),
                displayTitle,
                e['action_taken']?.toString() ?? '-',
              ];
            }).toList(),
          ),
        ],
        footer: (context) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text('Sistem Informasi Akademik & BK - SMKN 74 Jakarta',
                style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
            pw.Text('Halaman ${context.pageNumber} dari ${context.pagesCount}',
                style: pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
          ],
        ),
      ),
    );

    return pdf;
  }

  pw.Widget _buildPdfTable(List<String> headers, List<List<String>> data) {
    if (data.isEmpty) {
      return pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 6),
        child: pw.Text('Tidak ada catatan untuk periode ini[cite: 3].',
            style: pw.TextStyle(fontSize: 8, fontStyle: pw.FontStyle.italic, color: PdfColors.grey700)),
      );
    }
    return pw.TableHelper.fromTextArray(
      headers: headers,
      data: data,
      headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8, color: PdfColors.white),
      headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF0F172A)),
      cellStyle: const pw.TextStyle(fontSize: 7),
      cellPadding: const pw.EdgeInsets.all(5),
      columnWidths: {0: const pw.FixedColumnWidth(70)},
    );
  }

  Future<void> _previewPdf() async {
    final pdf = await _generatePdfDocument();
    final bytes = await pdf.save();
    if (!mounted) return;
    PdfActionHelper.previewPdf(
      context: context,
      pdfBytes: bytes,
      fileName: 'Rekap_Bulanan_BK_${widget.studentName}.pdf',
      title: 'Rekap Bulanan Siswa - ${widget.studentName}',
    );
  }

  Future<void> _downloadPdf() async {
    final pdf = await _generatePdfDocument();
    final bytes = await pdf.save();
    if (!mounted) return;
    await PdfActionHelper.savePdf(
      context: context,
      pdfBytes: bytes,
      fileName: 'Rekap_Bulanan_BK_${widget.studentName}.pdf',
    );
  }

  Future<void> _sharePdf() async {
    final pdf = await _generatePdfDocument();
    final bytes = await pdf.save();
    if (!mounted) return;
    await PdfActionHelper.sharePdf(
      context: context,
      pdfBytes: bytes,
      fileName: 'Rekap_Bulanan_BK_${widget.studentName}.pdf',
    );
  }

  void _showPdfActionModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(24),
              topRight: Radius.circular(24),
            ),
          ),
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Aksi PDF Rekap Bulanan Siswa',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
              ),
              const SizedBox(height: 4),
              const Text(
                'Pilih tindakan yang ingin dilakukan untuk dokumen ini:',
                style: TextStyle(fontSize: 13, color: Colors.grey),
              ),
              const SizedBox(height: 20),
              _buildActionTile(
                icon: Icons.visibility_rounded,
                iconColor: const Color(0xFF0284C7),
                iconBgColor: const Color(0xFFE0F2FE),
                title: 'Pratinjau (Preview) PDF',
                subtitle: 'Buka dan lihat tampilan dokumen di dalam aplikasi',
                onTap: () {
                  Navigator.pop(context);
                  _previewPdf();
                },
              ),
              const SizedBox(height: 12),
              _buildActionTile(
                icon: Icons.download_rounded,
                iconColor: const Color(0xFF16A34A),
                iconBgColor: const Color(0xFFDCFCE7),
                title: 'Unduh / Simpan PDF',
                subtitle: 'Simpan PDF langsung ke folder perangkat',
                onTap: () {
                  Navigator.pop(context);
                  _downloadPdf();
                },
              ),
              const SizedBox(height: 12),
              _buildActionTile(
                icon: Icons.share_rounded,
                iconColor: const Color(0xFFD97706),
                iconBgColor: const Color(0xFFFEF3C7),
                title: 'Bagikan (Share) PDF',
                subtitle: 'Kirim dokumen via WhatsApp, Email, Telegram, dll.',
                onTap: () {
                  Navigator.pop(context);
                  _sharePdf();
                },
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  Widget _buildActionTile({
    required IconData icon,
    required Color iconColor,
    required Color iconBgColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: iconBgColor,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF0F172A))),
                  const SizedBox(height: 2),
                  Text(subtitle, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Colors.grey),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        elevation: 0,
        title: Text(
          widget.studentName,
          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf_rounded, color: Color(0xFF38BDF8)),
            tooltip: 'Aksi PDF Rekap',
            onPressed: () => _showPdfActionModal(context),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFF38BDF8),
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          tabs: const [
            Tab(text: 'Kehadiran'),
            Tab(text: 'Keterlambatan'),
            Tab(text: 'Pelanggaran'),
          ],
        ),
      ),
      body: Column(
        children: [
          // PANEL KONTROL PERIODE REKAP (DIKUNCI HANYA BULANAN SAJA)
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Label Informasi Rekap Bulanan
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A).withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                  ),
                  child: Row(
                    children: const [
                      Icon(Icons.calendar_month_rounded, size: 16, color: Color(0xFF0F172A)),
                      SizedBox(width: 8),
                      Text(
                        'Rekapan Bulanan',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                ),

                // Dropdown Pemilih Bulan
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                    borderRadius: BorderRadius.circular(8),
                    color: Colors.white,
                  ),
                  child: DropdownButton<int>(
                    value: _selectedMonth,
                    underline: const SizedBox(),
                    icon: const Icon(Icons.arrow_drop_down, size: 18),
                    items: [
                      {'id': 1, 'name': 'Januari'},
                      {'id': 2, 'name': 'Februari'},
                      {'id': 3, 'name': 'Maret'},
                      {'id': 4, 'name': 'April'},
                      {'id': 5, 'name': 'Mei'},
                      {'id': 6, 'name': 'Juni'},
                      {'id': 7, 'name': 'Juli'},
                      {'id': 8, 'name': 'Agustus'},
                      {'id': 9, 'name': 'September'},
                      {'id': 10, 'name': 'Oktober'},
                      {'id': 11, 'name': 'November'},
                      {'id': 12, 'name': 'Desember'},
                    ].map((monthData) {
                      return DropdownMenuItem<int>(
                        value: monthData['id'] as int,
                        child: Text(
                          monthData['name'] as String,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _selectedMonth = val);
                        _fetchStudentDetails();
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1, color: Color(0xFFE2E8F0)),

          // KONTEN UTAMA TAB (Kehadiran, Keterlambatan, Pelanggaran)
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : TabBarView(
                    controller: _tabController,
                    children: [
                      _buildGenericList(_attendances, 'Kehadiran', isLateOrViolation: false),
                      _buildLateList(_lates),
                      _buildGenericList(_violations, 'Pelanggaran', isLateOrViolation: true),
                    ],
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showViolationFormModal(),
        backgroundColor: const Color(0xFF0F172A),
        tooltip: 'Tambah Pelanggaran',
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  // Builder khusus untuk Tab Keterlambatan berbasis LateItem
  Widget _buildLateList(List<LateItem> lates) {
    return RefreshIndicator(
      onRefresh: _fetchStudentDetails,
      child: lates.isEmpty
          ? _buildEmptyState('Keterlambatan')
          : ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: lates.length,
              itemBuilder: (context, index) {
                final item = lates[index];
                final cleanedNotes = _cleanNotes(item.notes, timeIn: item.timeIn, timeOut: item.timeOut);

                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.title,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF1E293B)),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0F172A).withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              _formatDate(item.date),
                              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text('Keterangan: $cleanedNotes', style: const TextStyle(fontSize: 13, color: Color(0xFF334155))),
                      const SizedBox(height: 4),
                      Text('Tindakan: ${item.actionTaken}', style: const TextStyle(fontSize: 13, color: Color(0xFF0284C7), fontWeight: FontWeight.w500)),
                    ],
                  ),
                );
              },
            ),
    );
  }

  // Builder umum untuk Kehadiran & Pelanggaran
  Widget _buildGenericList(List<dynamic> items, String categoryName, {bool isLateOrViolation = false}) {
    return RefreshIndicator(
      onRefresh: _fetchStudentDetails,
      child: items.isEmpty
          ? _buildEmptyState(categoryName)
          : ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                final timeIn = item['time_in'] ?? item['check_in'];
                final timeOut = item['time_out'] ?? item['check_out'];
                final cleanedNotes = _cleanNotes(item['notes'] ?? item['time'], timeIn: timeIn, timeOut: timeOut);

                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item['title'] ?? item['status']?.toString().toUpperCase() ?? categoryName,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF1E293B)),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0F172A).withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              _formatDate(item['date']),
                              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
                            ),
                          ),
                          if (isLateOrViolation) ...[
                            const SizedBox(width: 8),
                            PopupMenuButton<String>(
                              icon: const Icon(Icons.more_vert, size: 18, color: Colors.grey),
                              onSelected: (value) {
                                if (value == 'edit') {
                                  _showViolationFormModal(existingData: item);
                                } else if (value == 'delete') {
                                  _confirmDeleteViolation(item['id']);
                                }
                              },
                              itemBuilder: (context) => [
                                const PopupMenuItem(value: 'edit', child: Text('Edit')),
                                const PopupMenuItem(value: 'delete', child: Text('Hapus', style: TextStyle(color: Colors.red))),
                              ],
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (isLateOrViolation && item['detail'] != null && item['detail'].toString().isNotEmpty) ...[
                        Text(
                          item['detail'].toString(),
                          style: const TextStyle(fontSize: 13, color: Color(0xFF334155), height: 1.3),
                        ),
                      ] else ...[
                        Text('Keterangan: $cleanedNotes', style: const TextStyle(fontSize: 13, color: Color(0xFF334155))),
                      ],
                      if (item['action_taken'] != null && item['action_taken'].toString().isNotEmpty && item['action_taken'].toString() != 'null') ...[
                        const SizedBox(height: 6),
                        Text(
                          'Tindakan: ${item['action_taken']}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF0284C7),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
    );
  }

  Widget _buildEmptyState(String categoryName) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.5,
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.folder_open_rounded, size: 48, color: Colors.grey.shade400),
                const SizedBox(height: 12),
                Text(
                  'Belum ada catatan $categoryName untuk periode ini[cite: 3].',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 14, fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 6),
                const Text('Tarik ke bawah untuk memuat ulang', style: TextStyle(color: Colors.grey, fontSize: 11)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}