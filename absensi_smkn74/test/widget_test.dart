// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:absensi_smkn74/features/attendance/scan_qr_screen.dart';
import 'package:absensi_smkn74/main.dart';

void main() {
  test('Validasi jam absen keluar menerima rentang 15.00 - 17.00', () {
    expect(ScanQrScreen.isCheckOutTimeAllowed(DateTime(2024, 1, 1, 14, 59)), isFalse);
    expect(ScanQrScreen.isCheckOutTimeAllowed(DateTime(2024, 1, 1, 15, 0)), isTrue);
    expect(ScanQrScreen.isCheckOutTimeAllowed(DateTime(2024, 1, 1, 17, 0)), isTrue);
    expect(ScanQrScreen.isCheckOutTimeAllowed(DateTime(2024, 1, 1, 17, 1)), isFalse);
  });

  testWidgets('Splash berpindah ke halaman login', (WidgetTester tester) async {
    await tester.pumpWidget(const AttendanceApp());

    expect(find.text('Absensi Kehadiran SMKN 74 Jakarta Selatan'), findsOneWidget);
    expect(find.byIcon(Icons.school_rounded), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 2600));
    await tester.pumpAndSettle();

    expect(find.text('Portal Absensi'), findsOneWidget);
    expect(find.text('MASUK'), findsOneWidget);
  });
}
