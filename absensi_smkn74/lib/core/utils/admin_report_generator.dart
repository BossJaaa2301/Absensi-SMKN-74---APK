import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'pdf_preview_screen.dart';

class AdminReportGenerator {
  static String _getMonthName(int month) {
    const months = [
      '',
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];
    return (month >= 1 && month <= 12) ? months[month] : '';
  }

  // Helper status Indonesia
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
        .replaceAll(
          RegExp(r'\bOtomatis Alpha\b', caseSensitive: false),
          'Otomatis Alfa',
        )
        .replaceAll(RegExp(r'\bAlpha\b', caseSensitive: false), 'Alfa');
  }

  /// Generate PDF bytes dari data rekap (Harian / Mingguan / Bulanan)
  static Future<Uint8List> generatePdfBytes({
    required List<Map<String, dynamic>> reportData,
    required String className,
    required DateTime selectedDate,
    required String periodType,
  }) async {
    Uint8List? schoolLogoBytes;
    try {
      final imageByteData = await rootBundle.load('assets/logo_dki.png');
      schoolLogoBytes = imageByteData.buffer.asUint8List();
    } catch (_) {
      try {
        final imageByteData = await rootBundle.load('assets/logo.jpeg');
        schoolLogoBytes = imageByteData.buffer.asUint8List();
      } catch (_) {
        schoolLogoBytes = null;
      }
    }

    final isolateReportData = reportData
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
    Future<Uint8List> buildPdf() async {
      final pw.ImageProvider? schoolLogo = schoolLogoBytes == null
          ? null
          : pw.MemoryImage(schoolLogoBytes);
      final pdf = pw.Document();

      final lowerPeriod = periodType.toLowerCase().trim();
      final bool isMingguan =
          lowerPeriod == 'mingguan' || lowerPeriod == 'weekly';
      final bool isBulanan =
          lowerPeriod == 'bulanan' || lowerPeriod == 'monthly';
      final bool isHarian = !isMingguan && !isBulanan;

      String periodLabelTitle = 'Harian';
      String periodTextFormatted = '';

      if (isBulanan) {
        periodLabelTitle = 'Bulanan';
        periodTextFormatted =
            '${_getMonthName(selectedDate.month)} ${selectedDate.year}';
      } else if (isMingguan) {
        periodLabelTitle = 'Mingguan';
        int weekday = selectedDate.weekday;
        DateTime startDate = selectedDate.subtract(Duration(days: weekday - 1));
        DateTime endDate = startDate.add(const Duration(days: 4));
        periodTextFormatted =
            '${startDate.day} ${_getMonthName(startDate.month)} - ${endDate.day} ${_getMonthName(endDate.month)} ${endDate.year}';
      } else {
        periodLabelTitle = 'Harian';
        periodTextFormatted =
            "${selectedDate.day.toString().padLeft(2, '0')} ${_getMonthName(selectedDate.month)} ${selectedDate.year}";
      }

      final String currentDateStr =
          "${selectedDate.day.toString().padLeft(2, '0')}-${selectedDate.month.toString().padLeft(2, '0')}-${selectedDate.year}";

      // Headers & Column Widths
      final List<String> tableHeaders = isHarian
          ? [
              'No',
              'Nama Siswa',
              'NIS',
              'Status',
              'Jam Masuk',
              'Jam Keluar',
              'Keterangan',
            ]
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

      final List<List<String>> tableData = List.generate(
        isolateReportData.length,
        (index) {
          final item = isolateReportData[index];
          final no = (index + 1).toString();
          final name = item['student_name'] ?? '-';
          final nis = item['nis_nip'] ?? '-';

          if (isHarian) {
            final status = _formatStatusIndo(item['status']);
            final checkIn = (item['check_in_time'] ?? item['jam_masuk'] ?? '-')
                .toString();
            final checkOut =
                (item['check_out_time'] ?? item['jam_keluar'] ?? '-')
                    .toString();
            final notes = _formatNotesIndo(item['notes'] ?? item['keterangan']);

            return [
              no,
              name,
              nis,
              status,
              checkIn.trim().isEmpty ? '-' : checkIn,
              checkOut.trim().isEmpty ? '-' : checkOut,
              notes,
            ];
          } else {
            final h = (item['hadir'] ?? item['total_hadir'] ?? 0).toString();
            final i = (item['izin'] ?? item['total_izin'] ?? 0).toString();
            final s = (item['sakit'] ?? item['total_sakit'] ?? 0).toString();
            final a =
                (item['alfa'] ?? item['total_alfa'] ?? item['total_alpha'] ?? 0)
                    .toString();
            return [no, name, nis, h, i, s, a];
          }
        },
      );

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
                    pw.Text(
                      'Laporan Kehadiran - $className ($periodLabelTitle)',
                      style: const pw.TextStyle(
                        fontSize: 8,
                        color: PdfColors.grey700,
                      ),
                    ),
                    pw.Text(
                      'Hal. ${context.pageNumber} dari ${context.pagesCount}',
                      style: const pw.TextStyle(
                        fontSize: 8,
                        color: PdfColors.grey700,
                      ),
                    ),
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
                  if (schoolLogo != null)
                    pw.Container(
                      width: 45,
                      height: 45,
                      child: pw.Image(schoolLogo),
                    ),
                  if (schoolLogo != null) pw.SizedBox(width: 14),
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.center,
                      children: [
                        pw.Text(
                          'PEMERINTAH PROVINSI DAERAH KHUSUS IBUKOTA JAKARTA',
                          style: pw.TextStyle(
                            fontSize: 8.5,
                            fontWeight: pw.FontWeight.bold,
                          ),
                          textAlign: pw.TextAlign.center,
                        ),
                        pw.Text(
                          'DINAS PENDIDIKAN',
                          style: pw.TextStyle(
                            fontSize: 9.5,
                            fontWeight: pw.FontWeight.bold,
                          ),
                          textAlign: pw.TextAlign.center,
                        ),
                        pw.Text(
                          'SUKU DINAS PENDIDIKAN WILAYAH I KOTA ADMINISTRASI JAKARTA SELATAN',
                          style: const pw.TextStyle(fontSize: 7),
                          textAlign: pw.TextAlign.center,
                        ),
                        pw.Text(
                          'SEKOLAH MENENGAH KEJURUAN NEGERI 74',
                          style: pw.TextStyle(
                            fontSize: 12,
                            fontWeight: pw.FontWeight.bold,
                          ),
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
                    style: pw.TextStyle(
                      fontSize: 11,
                      fontWeight: pw.FontWeight.bold,
                    ),
                    textAlign: pw.TextAlign.left,
                  ),
                  pw.SizedBox(height: 3),
                  pw.Text(
                    'Kelas: $className | Periode: $periodLabelTitle ($periodTextFormatted)',
                    style: const pw.TextStyle(
                      fontSize: 9,
                      color: PdfColors.grey700,
                    ),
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
                  border: pw.Border(
                    bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.5),
                  ),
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
                      pw.Text(
                        'Jakarta, $currentDateStr',
                        style: const pw.TextStyle(fontSize: 9.5),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        'Mengetahui,',
                        style: pw.TextStyle(
                          fontSize: 9.5,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Text(
                        'Administrator Sekolah',
                        style: const pw.TextStyle(fontSize: 9.5),
                      ),
                      pw.SizedBox(height: 38),
                      pw.Text(
                        '( .................................................... )',
                        style: const pw.TextStyle(fontSize: 9.5),
                      ),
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

    if (kIsWeb) return buildPdf();
    return Isolate.run(buildPdf);
  }

  /// Menampilkan Bottom Sheet Modal Aksi PDF Admin (Pratinjau, Unduh, Bagikan)
  static void showPdfActionModal({
    required BuildContext context,
    required List<Map<String, dynamic>> reportData,
    required String className,
    required DateTime selectedDate,
    required String periodType,
  }) {
    if (reportData.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak ada data rekap untuk diproses ke PDF.'),
        ),
      );
      return;
    }

    final lowerPeriod = periodType.toLowerCase().trim();
    final bool isMingguan =
        lowerPeriod == 'mingguan' || lowerPeriod == 'weekly';
    final bool isBulanan = lowerPeriod == 'bulanan' || lowerPeriod == 'monthly';
    final String periodLabelIndo = isMingguan
        ? 'Mingguan'
        : isBulanan
        ? 'Bulanan'
        : 'Harian';

    final formattedDateStr =
        "${selectedDate.day.toString().padLeft(2, '0')}-${selectedDate.month.toString().padLeft(2, '0')}-${selectedDate.year}";
    final fileName =
        'Rekap_${periodLabelIndo}_${className.replaceAll(' ', '_')}_$formattedDateStr.pdf';

    PdfActionHelper.showActionModal(
      context: context,
      sheetTitle: 'Aksi PDF Rekap Kehadiran ($periodLabelIndo)',
      fileName: fileName,
      onGenerateBytes: () => generatePdfBytes(
        reportData: reportData,
        className: className,
        selectedDate: selectedDate,
        periodType: periodLabelIndo,
      ),
    );
  }

  /// Backward-compatible method
  static Future<void> generateAndPrintPdf({
    required BuildContext context,
    required List<Map<String, dynamic>> reportData,
    required String className,
    required DateTime selectedDate,
    required String periodType,
  }) async {
    showPdfActionModal(
      context: context,
      reportData: reportData,
      className: className,
      selectedDate: selectedDate,
      periodType: periodType,
    );
  }
}
