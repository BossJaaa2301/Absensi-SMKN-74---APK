import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class AdminQrPrintHelper {
  // Helper untuk membuat payload data QR yang konsisten
  static String buildQrPayload({
    required dynamic studentId,
    required dynamic nis,
    required String name,
    required String className,
    dynamic classId,
  }) {
    return jsonEncode({
      'user_id': studentId,
      'nis_nip': nis?.toString() ?? '',
      'name': name,
      'role': 'siswa',
      'class_name': className,
      'class_id': classId,
    });
  }

  // Helper untuk memuat logo sekolah dari assets
  static Future<pw.ImageProvider?> _loadSchoolLogo() async {
    try {
      final ByteData byteData = await rootBundle.load('assets/logo.jpeg');
      return pw.MemoryImage(byteData.buffer.asUint8List());
    } catch (_) {
      try {
        final ByteData byteData = await rootBundle.load('assets/logo_dki.png');
        return pw.MemoryImage(byteData.buffer.asUint8List());
      } catch (_) {
        return null;
      }
    }
  }

  // Helper untuk memuat logo DKI
  static Future<pw.ImageProvider?> _loadDkiLogo() async {
    try {
      final ByteData byteData = await rootBundle.load('assets/logo_dki.png');
      return pw.MemoryImage(byteData.buffer.asUint8List());
    } catch (_) {
      return null;
    }
  }

  // 1. CETAK QR CODE TUNGGAL (PER SISWA)
  static Future<void> printSingleStudentQr({
    required BuildContext context,
    required Map<String, dynamic> student,
    required String className,
  }) async {
    final schoolLogo = await _loadSchoolLogo();
    final dkiLogo = await _loadDkiLogo();

    final studentName = student['name']?.toString() ?? 'Siswa';
    final nis = student['nis']?.toString() ?? student['nis_nip']?.toString() ?? '-';
    final studentId = student['id'] ?? student['user_id'] ?? nis;
    final classId = student['class_id'];

    final qrData = buildQrPayload(
      studentId: studentId,
      nis: nis,
      name: studentName,
      className: className,
      classId: classId,
    );

    final pdf = pw.Document();

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return pw.Center(
            child: pw.Container(
              width: 320,
              padding: const pw.EdgeInsets.all(20),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.blue900, width: 2),
                borderRadius: pw.BorderRadius.circular(16),
                color: PdfColors.white,
              ),
              child: pw.Column(
                mainAxisSize: pw.MainAxisSize.min,
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  // Header Kartu dengan Logo
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.center,
                    children: [
                      if (dkiLogo != null)
                        pw.Container(
                          width: 32,
                          height: 32,
                          child: pw.Image(dkiLogo),
                        ),
                      if (dkiLogo != null) pw.SizedBox(width: 8),
                      pw.Column(
                        children: [
                          pw.Text(
                            'PEMERINTAH PROVINSI DKI JAKARTA',
                            style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold, color: PdfColors.grey700),
                          ),
                          pw.Text(
                            'SMKN 74 JAKARTA',
                            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900),
                          ),
                          pw.Text(
                            'KARTU IDENTITAS & ABSENSI SISWA',
                            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
                          ),
                        ],
                      ),
                      if (schoolLogo != null) pw.SizedBox(width: 8),
                      if (schoolLogo != null)
                        pw.Container(
                          width: 32,
                          height: 32,
                          child: pw.Image(schoolLogo),
                        ),
                    ],
                  ),
                  pw.SizedBox(height: 10),
                  pw.Divider(thickness: 1.5, color: PdfColors.blue900),
                  pw.SizedBox(height: 12),

                  // QR Code
                  pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: PdfColors.grey300),
                      borderRadius: pw.BorderRadius.circular(8),
                    ),
                    child: pw.BarcodeWidget(
                      barcode: pw.Barcode.qrCode(),
                      data: qrData,
                      width: 170,
                      height: 170,
                    ),
                  ),
                  pw.SizedBox(height: 14),

                  // Informasi Siswa
                  pw.Text(
                    studentName,
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'NIS: $nis',
                    style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey800),
                  ),
                  pw.SizedBox(height: 6),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.blue50,
                      borderRadius: pw.BorderRadius.circular(12),
                      border: pw.Border.all(color: PdfColors.blue300),
                    ),
                    child: pw.Text(
                      className,
                      style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900),
                    ),
                  ),
                  pw.SizedBox(height: 14),
                  pw.Divider(thickness: 0.5, color: PdfColors.grey400),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'Pindai QR ini pada mesin scanner untuk melakukan presensi.',
                    textAlign: pw.TextAlign.center,
                    style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
      name: 'QR_${studentName.replaceAll(' ', '_')}_$className.pdf',
    );
  }

  // 2. CETAK SELURUH QR CODE DALAM 1 KELAS (BATCH PRINT A4 SIAP POTONG)
  static Future<void> printClassQrs({
    required BuildContext context,
    required List<dynamic> students,
    required String className,
  }) async {
    if (students.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak ada data siswa di kelas ini untuk dicetak.')),
      );
      return;
    }

    final schoolLogo = await _loadSchoolLogo();
    final dkiLogo = await _loadDkiLogo();

    final now = DateTime.now();
    final dateStr = "${now.day.toString().padLeft(2, '0')}-${now.month.toString().padLeft(2, '0')}-${now.year}";

    final pdf = pw.Document();

    // 6 kartu per halaman (2 kolom x 3 baris)
    const int cardsPerPage = 6;
    final int pageCount = (students.length / cardsPerPage).ceil();

    for (int p = 0; p < pageCount; p++) {
      final startIndex = p * cardsPerPage;
      final endIndex = (startIndex + cardsPerPage < students.length)
          ? startIndex + cardsPerPage
          : students.length;
      final pageStudents = students.sublist(startIndex, endIndex);

      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          build: (pw.Context ctx) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                // Header Dokumen Halaman
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    if (dkiLogo != null)
                      pw.Container(width: 28, height: 28, child: pw.Image(dkiLogo)),
                    if (dkiLogo != null) pw.SizedBox(width: 8),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'LEMBAR KARTU QR CODE SISWA - SMKN 74 JAKARTA',
                            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900),
                          ),
                          pw.Text(
                            'Kelas: $className | Tanggal Cetak: $dateStr | Hal ${p + 1} dari $pageCount',
                            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
                          ),
                        ],
                      ),
                    ),
                    if (schoolLogo != null)
                      pw.Container(width: 28, height: 28, child: pw.Image(schoolLogo)),
                  ],
                ),
                pw.SizedBox(height: 6),
                pw.Divider(thickness: 1, color: PdfColors.grey500),
                pw.SizedBox(height: 10),

                // Grid Kartu Siswa (2 Kolom)
                pw.Expanded(
                  child: pw.GridView(
                    crossAxisCount: 2,
                    childAspectRatio: 1.25,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                    children: pageStudents.map<pw.Widget>((student) {
                      final sName = student['name']?.toString() ?? 'Siswa';
                      final sNis = student['nis']?.toString() ?? student['nis_nip']?.toString() ?? '-';
                      final sId = student['id'] ?? student['user_id'] ?? sNis;
                      final cId = student['class_id'];

                      final sQrData = buildQrPayload(
                        studentId: sId,
                        nis: sNis,
                        name: sName,
                        className: className,
                        classId: cId,
                      );

                      return pw.Container(
                        padding: const pw.EdgeInsets.all(10),
                        decoration: pw.BoxDecoration(
                          border: pw.Border.all(color: PdfColors.grey400, width: 1, style: pw.BorderStyle.dashed),
                          borderRadius: pw.BorderRadius.circular(8),
                          color: PdfColors.white,
                        ),
                        child: pw.Row(
                          children: [
                            // QR Code
                            pw.Container(
                              width: 95,
                              height: 95,
                              padding: const pw.EdgeInsets.all(4),
                              decoration: pw.BoxDecoration(
                                border: pw.Border.all(color: PdfColors.grey300),
                                borderRadius: pw.BorderRadius.circular(4),
                              ),
                              child: pw.BarcodeWidget(
                                barcode: pw.Barcode.qrCode(),
                                data: sQrData,
                              ),
                            ),
                            pw.SizedBox(width: 10),
                            // Info Siswa di samping
                            pw.Expanded(
                              child: pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.start,
                                mainAxisAlignment: pw.MainAxisAlignment.center,
                                children: [
                                  pw.Text(
                                    'SMKN 74 JAKARTA',
                                    style: pw.TextStyle(
                                      fontSize: 8,
                                      fontWeight: pw.FontWeight.bold,
                                      color: PdfColors.blue900,
                                    ),
                                  ),
                                  pw.SizedBox(height: 4),
                                  pw.Text(
                                    sName,
                                    maxLines: 2,
                                    overflow: pw.TextOverflow.clip,
                                    style: pw.TextStyle(
                                      fontSize: 10,
                                      fontWeight: pw.FontWeight.bold,
                                      color: PdfColors.black,
                                    ),
                                  ),
                                  pw.SizedBox(height: 3),
                                  pw.Text(
                                    'NIS: $sNis',
                                    style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey800),
                                  ),
                                  pw.SizedBox(height: 3),
                                  pw.Container(
                                    padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: pw.BoxDecoration(
                                      color: PdfColors.blue50,
                                      borderRadius: pw.BorderRadius.circular(4),
                                      border: pw.Border.all(color: PdfColors.blue200),
                                    ),
                                    child: pw.Text(
                                      className,
                                      style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),

                // Footer tanda gunting
                pw.Align(
                  alignment: pw.Alignment.centerRight,
                  child: pw.Text(
                    '✂ Garis putus-putus sebagai panduan potong kartu untuk siswa.',
                    style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey600),
                  ),
                ),
              ],
            );
          },
        ),
      );
    }

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
      name: 'Seluruh_QR_Siswa_$className.pdf',
    );
  }
}
