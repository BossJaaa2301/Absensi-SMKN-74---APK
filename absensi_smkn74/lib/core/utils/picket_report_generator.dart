import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'pdf_preview_screen.dart';

class PicketReportGenerator {
  // Fungsi untuk menghitung rentang tanggal mingguan (Senin s.d. Jumat)
  static String _getWeeklyDateRange(DateTime date) {
    int diffToMonday = date.weekday - 1;
    DateTime monday = date.subtract(Duration(days: diffToMonday));
    DateTime friday = monday.add(const Duration(days: 4));

    String format(DateTime d) => "${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year}";
    return "${format(monday)} s/d ${format(friday)}";
  }

  // Fungsi untuk mendapatkan nama bulan dalam Bahasa Indonesia
  static String _getMonthName(int month) {
    const months = [
      'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
    ];
    return (month >= 1 && month <= 12) ? months[month - 1] : 'Januari';
  }

  // Helper memformat status kehadiran ke Bahasa Indonesia rapi
  static String _formatStatusIndo(dynamic rawStatus) {
    final s = (rawStatus ?? '').toString().toLowerCase().trim();
    if (s == 'hadir') return 'Hadir';
    if (s == 'izin') return 'Izin';
    if (s == 'sakit') return 'Sakit';
    if (s == 'alfa' || s == 'alpha') return 'Alfa';
    if (s.isEmpty || s == '-' || s == 'belum absen') return 'Belum Absen';
    return s[0].toUpperCase() + s.substring(1);
  }

  // Helper format keterangan agar Otomatis Alpha menjadi Otomatis Alfa
  static String _formatNotesIndo(dynamic rawNotes) {
    if (rawNotes == null) return '-';
    String notes = rawNotes.toString().trim();
    if (notes.isEmpty || notes == '-') return '-';
    return notes
        .replaceAll(RegExp(r'\bOtomatis Alpha\b', caseSensitive: false), 'Otomatis Alfa')
        .replaceAll(RegExp(r'\bAlpha\b', caseSensitive: false), 'Alfa');
  }

  static Future<Uint8List> generatePdfBytes(
    List<dynamic> listByClass,
    String selectedClassFilter,
    DateTime selectedDate,
    String periodType,
  ) async {
    final pdf = pw.Document();
    
    final lowerPeriod = periodType.toLowerCase().trim();
    final bool isMingguan = lowerPeriod == 'mingguan' || lowerPeriod == 'weekly';
    final bool isBulanan = lowerPeriod == 'bulanan' || lowerPeriod == 'monthly';
    final bool isHarian = !isMingguan && !isBulanan;

    String periodLabelTitle = 'Harian';
    if (isMingguan) periodLabelTitle = 'Mingguan';
    if (isBulanan) periodLabelTitle = 'Bulanan';

    String periodTextStr = '';
    final formattedDateStr = "${selectedDate.day.toString().padLeft(2, '0')}-${selectedDate.month.toString().padLeft(2, '0')}-${selectedDate.year}";
    
    if (isMingguan) {
      periodTextStr = _getWeeklyDateRange(selectedDate);
    } else if (isBulanan) {
      periodTextStr = "${_getMonthName(selectedDate.month)} ${selectedDate.year}";
    } else {
      periodTextStr = formattedDateStr;
    }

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

    // Header dan data tabel: Harian memiliki Jam Masuk, Jam Keluar, dan Keterangan
    final List<String> tableHeaders = isHarian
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

    final List<List<String>> tableData = List.generate(listByClass.length, (index) {
      final item = listByClass[index];
      final studentName = item['student_name']?.toString() ?? item['name']?.toString() ?? 'Siswa';
      final nisVal = item['nis_nip']?.toString() ?? item['nisn']?.toString() ?? item['nis']?.toString() ?? '-';

      if (isHarian) {
        final statusStr = _formatStatusIndo(item['status']);
        final jamMasuk = (item['jam_masuk'] ?? item['check_in_time'] ?? '-').toString();
        final jamKeluar = (item['jam_keluar'] ?? item['check_out_time'] ?? '-').toString();
        final keterangan = _formatNotesIndo(item['notes'] ?? item['keterangan']);

        return [
          '${index + 1}',
          studentName,
          nisVal,
          statusStr,
          jamMasuk.trim().isEmpty ? '-' : jamMasuk,
          jamKeluar.trim().isEmpty ? '-' : jamKeluar,
          keterangan,
        ];
      } else {
        // Mode Mingguan & Bulanan tetap H, I, S, A
        int h = int.tryParse(item['total_hadir']?.toString() ?? item['hadir']?.toString() ?? '0') ?? 0;
        int i = int.tryParse(item['total_izin']?.toString() ?? item['izin']?.toString() ?? '0') ?? 0;
        int s = int.tryParse(item['total_sakit']?.toString() ?? item['sakit']?.toString() ?? '0') ?? 0;
        int a = int.tryParse(item['total_alpha']?.toString() ?? item['total_alfa']?.toString() ?? item['alfa']?.toString() ?? '0') ?? 0;

        if (h == 0 && i == 0 && s == 0 && a == 0 && item.containsKey('status')) {
          final status = (item['status'] ?? '').toString().toLowerCase();
          if (status == 'hadir') {
            h = 1;
          } else if (status == 'izin') {
            i = 1;
          } else if (status == 'sakit') {
            s = 1;
          } else if (status == 'alfa' || status == 'alpha') {
            a = 1;
          }
        }

        return [
          '${index + 1}',
          studentName,
          nisVal,
          '$h',
          '$i',
          '$s',
          '$a',
        ];
      }
    });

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
                  pw.Text('Laporan Kehadiran - $selectedClassFilter ($periodLabelTitle)', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                  pw.Text('Hal. ${context.pageNumber} dari ${context.pagesCount}', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                ],
              ),
            );
          }
          return pw.SizedBox();
        },
        build: (pw.Context context) {
          return [
            // KOP SURAT RESMI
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
                      pw.Text(
                        'PEMERINTAH PROVINSI DAERAH KHUSUS IBUKOTA JAKARTA',
                        style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold),
                        textAlign: pw.TextAlign.center,
                      ),
                      pw.Text(
                        'DINAS PENDIDIKAN',
                        style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold),
                        textAlign: pw.TextAlign.center,
                      ),
                      pw.Text(
                        'SUKU DINAS PENDIDIKAN WILAYAH I KOTA ADMINISTRASI JAKARTA SELATAN',
                        style: const pw.TextStyle(fontSize: 7),
                        textAlign: pw.TextAlign.center,
                      ),
                      pw.Text(
                        'SEKOLAH MENENGAH KEJURUAN NEGERI 74',
                        style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
                        textAlign: pw.TextAlign.center,
                      ),
                      pw.Text(
                        'Jl. Moch. Kahfi II, RT. 11, RW. 08 Srengseng Sawah, Jagakarsa, Jakarta Selatan\nTelp./Fax. -, Posel: smkn74jkt@gmail.com - Kode Pos 12640',
                        style: const pw.TextStyle(fontSize: 7),
                        textAlign: pw.TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 6),
            pw.Divider(thickness: 2, color: PdfColors.black),
            pw.SizedBox(height: 8),

            // JUDUL LAPORAN (Rata Kiri)
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'LAPORAN REKAPITULASI KEHADIRAN SISWA (${periodLabelTitle.toUpperCase()})',
                  style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
                  textAlign: pw.TextAlign.left,
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  'Kelas: $selectedClassFilter | Periode: $periodLabelTitle ($periodTextStr)',
                  style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                  textAlign: pw.TextAlign.left,
                ),
              ],
            ),
            pw.SizedBox(height: 12),

            // TABEL DATA
            pw.TableHelper.fromTextArray(
              columnWidths: columnWidths,
              headerAlignments: headerAlignments,
              cellAlignments: cellAlignments,
              headerStyle: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
              headerDecoration: const pw.BoxDecoration(
                color: PdfColor.fromInt(0xFF1E3A8A),
              ),
              rowDecoration: const pw.BoxDecoration(
                border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.5)),
              ),
              cellStyle: const pw.TextStyle(fontSize: 8),
              headers: tableHeaders,
              data: tableData,
            ),
            pw.SizedBox(height: 30),

            // TANDA TANGAN
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.end,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Text('Jakarta, $formattedDateStr', style: const pw.TextStyle(fontSize: 9.5)),
                    pw.SizedBox(height: 2),
                    pw.Text('Mengetahui,', style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold)),
                    pw.Text('Guru Piket / Administrator', style: const pw.TextStyle(fontSize: 9.5)),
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

  static void showPdfActionModal(
    BuildContext context,
    List<dynamic> listByClass,
    String selectedClassFilter,
    DateTime selectedDate,
    String periodType,
  ) {
    if (listByClass.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak ada data rekap untuk diproses ke PDF.')),
      );
      return;
    }

    final lowerPeriod = periodType.toLowerCase().trim();
    final bool isMingguan = lowerPeriod == 'mingguan' || lowerPeriod == 'weekly';
    final bool isBulanan = lowerPeriod == 'bulanan' || lowerPeriod == 'monthly';
    final String periodLabelIndo = isMingguan ? 'Mingguan' : isBulanan ? 'Bulanan' : 'Harian';

    final formattedDateStr = "${selectedDate.day.toString().padLeft(2, '0')}-${selectedDate.month.toString().padLeft(2, '0')}-${selectedDate.year}";
    final fileName = 'Rekap_${periodLabelIndo}_${selectedClassFilter.replaceAll(' ', '_')}_$formattedDateStr.pdf';

    PdfActionHelper.showActionModal(
      context: context,
      sheetTitle: 'Aksi PDF Rekap Kehadiran ($periodLabelIndo)',
      fileName: fileName,
      onGenerateBytes: () => generatePdfBytes(listByClass, selectedClassFilter, selectedDate, periodLabelIndo),
    );
  }
}