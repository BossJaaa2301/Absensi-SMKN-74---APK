import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/utils/admin_report_generator.dart';

class PicketPdfHelper {
  static List<Map<String, dynamic>> _toAdminReportData(
    List<Map<String, dynamic>> listByClass,
  ) {
    return listByClass.map((student) {
      return {
        'student_name': student['student_name'] ?? student['name'] ?? '-',
        'nis_nip':
            student['nisn'] ?? student['nis_nip'] ?? student['nis'] ?? '-',
        'status': student['status'] ?? '-',
        'check_in_time':
            student['check_in_time'] ?? student['jam_masuk'] ?? '-',
        'check_out_time':
            student['check_out_time'] ?? student['jam_keluar'] ?? '-',
        'notes': student['notes'] ?? student['keterangan'] ?? '-',
        'hadir':
            student['h'] ?? student['total_hadir'] ?? student['hadir'] ?? 0,
        'izin': student['i'] ?? student['total_izin'] ?? student['izin'] ?? 0,
        'sakit':
            student['s'] ?? student['total_sakit'] ?? student['sakit'] ?? 0,
        'alfa':
            student['a'] ??
            student['total_alfa'] ??
            student['total_alpha'] ??
            student['alfa'] ??
            0,
      };
    }).toList();
  }

  static Future<Uint8List> generatePdfBytes(
    List<Map<String, dynamic>> listByClass,
    String selectedClassFilter,
    DateTime selectedDate, {
    String periodType = 'harian',
  }) async {
    return AdminReportGenerator.generatePdfBytes(
      reportData: _toAdminReportData(listByClass),
      className: selectedClassFilter,
      selectedDate: selectedDate,
      periodType: periodType,
    );
  }

  static void showPdfActionModal(
    BuildContext context,
    List<Map<String, dynamic>> listByClass,
    String selectedClassFilter,
    DateTime selectedDate, {
    String periodType = 'harian',
  }) {
    AdminReportGenerator.showPdfActionModal(
      context: context,
      reportData: _toAdminReportData(listByClass),
      className: selectedClassFilter,
      selectedDate: selectedDate,
      periodType: periodType,
    );
  }
}
