import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/utils/picket_report_generator.dart';

class PicketPdfHelper {
  static Future<Uint8List> generatePdfBytes(
    List<Map<String, dynamic>> listByClass,
    String selectedClassFilter,
    DateTime selectedDate, {
    String periodType = 'harian',
  }) async {
    return await PicketReportGenerator.generatePdfBytes(
      listByClass,
      selectedClassFilter,
      selectedDate,
      periodType,
    );
  }

  static void showPdfActionModal(
    BuildContext context,
    List<Map<String, dynamic>> listByClass,
    String selectedClassFilter,
    DateTime selectedDate, {
    String periodType = 'harian',
  }) {
    PicketReportGenerator.showPdfActionModal(
      context,
      listByClass,
      selectedClassFilter,
      selectedDate,
      periodType,
    );
  }
}