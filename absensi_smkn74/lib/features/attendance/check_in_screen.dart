import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../services/attendance_mobile_service.dart';

class CheckInPage extends StatefulWidget {
  const CheckInPage({super.key});

  @override
  State<CheckInPage> createState() => _CheckInPageState();
}

class _CheckInPageState extends State<CheckInPage> {
  bool _isLoading = false;

  Future<void> _prosesAbsensi() async {
    setState(() => _isLoading = true);

    try {
      // 1. Ambil Lokasi Realtime & Cek Fake GPS
      final locationData =
          await AttendanceMobileService.getCurrentLocationWithSecurity();

      // 2. Ambil Selfie Kamera & Kompresi File
      final File? selfieFile =
          await AttendanceMobileService.captureAndCompressSelfie();

      if (selfieFile == null) {
        if (mounted) {
          setState(() => _isLoading = false);
        }
        return; // Siswa membatalkan foto
      }

      // 3. Kirim Data via Multipart ke Backend Node.js Kita
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('http://10.10.10.198:5000/api/v1/attendance/check-in'),
      );

      request.fields['user_id'] = '1'; // ID Siswa
      request.fields['latitude'] =
          locationData['latitude'].toString();
      request.fields['longitude'] =
          locationData['longitude'].toString();
      request.fields['distance_meters'] =
          '10.5'; // Hitung jarak Haversine dari SMKN 74
      request.fields['address_text'] = locationData['address_text'] as String;
      request.fields['device_id'] = 'ANDROID_HP_SISWA';

      request.files.add(
        await http.MultipartFile.fromPath('selfie', selfieFile.path),
      );

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (!mounted) return;

      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Absensi Berhasil!')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal Absen: ${response.body}')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: ${e.toString()}')),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Absensi SMKN 74')),
      body: Center(
        child: _isLoading
            ? const CircularProgressIndicator()
            : ElevatedButton(
                onPressed: _prosesAbsensi,
                child: const Text('Foto Selfie & Absen'),
              ),
      ),
    );
  }
}
