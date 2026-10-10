import 'dart:async';
import 'package:flutter/material.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    
    // Mengatur durasi tampilan splash screen (3 detik) sebelum pindah ke halaman login
    Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (context) => const LoginPage()),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // 1. Background Foto Sekolah (Penuhi Layar)
          Positioned.fill(
            child: Image.asset(
              'assets/sekolah_bg.png', // Disesuaikan dengan pubspec.yaml
              fit: BoxFit.cover,
            ),
          ),

          // 2. Overlay Gelap Semi-Transparan (Agar teks dan logo lebih kontras terbaca)
          Positioned.fill(
            child: Container(
              color: Colors.black.withValues(alpha: 0.5), // Sesuaikan tingkat kegelapan (0.0 - 1.0)
            ),
          ),

          // 3. Konten Utama (Logo, Teks, dan Badge)
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Logo dengan efek cahaya melingkar
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.cyanAccent.withValues(alpha: 0.6),
                          blurRadius: 30,
                          spreadRadius: 5,
                        ),
                      ],
                    ),
                    child: Image.asset(
                      'assets/logo.jpeg', // Disesuaikan dengan ekstensi dan path pubspec.yaml
                      width: 90,
                      height: 90,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(height: 30),

                  // Teks Instansi
                  const Text(
                    'S M K N   7 4   J A K A R T A',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 2.5,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Judul Aplikasi
                  const Text(
                    'My Presensi',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 35),

                  // Tombol/Badge "Smart Attendance System"
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.cyan.withValues(alpha: 0.5), width: 1.2),
                      borderRadius: BorderRadius.circular(30),
                      color: const Color(0xFF1C2541).withValues(alpha: 0.6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.auto_awesome,
                          color: Colors.cyanAccent,
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Smart Attendance System',
                          style: TextStyle(
                            color: Colors.cyan[100],
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Halaman Login Utama Anda (Ganti dengan file/halaman login asli yang sudah ada di proyek Anda)
class LoginPage extends StatelessWidget {
  const LoginPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Login - My Presensi'),
        backgroundColor: const Color(0xFF0B132B),
      ),
      body: const Center(
        child: Text(
          'Halaman Login Aplikasi',
          style: TextStyle(fontSize: 18, color: Colors.black87),
        ),
      ),
    );
  }
}