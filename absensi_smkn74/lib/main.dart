import 'package:flutter/material.dart';
import 'features/auth/login_screen.dart'; // Sesuaikan path menuju halaman login Anda
import 'dart:math' as math;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AttendanceApp());
}

class AttendanceApp extends StatelessWidget {
  const AttendanceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MyPresensi74',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF030712)),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFF030712),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFF64748B), width: 1.5),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Colors.redAccent),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
          ),
        ),
      ),
      home: const SplashScreen(),
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late AnimationController _controller;
  late AnimationController _bgController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeTextAnimation;

  @override
  void initState() {
    super.initState();

    // 1. Controller Animasi Logo & Teks Muncul Mulus
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    );

    // 2. Controller Background Ombak & Daun
    _bgController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();

    _scaleAnimation = Tween<double>(begin: 0.6, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.7, curve: Curves.easeOutBack),
      ),
    );

    _fadeTextAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.4, 1.0, curve: Curves.easeIn),
      ),
    );

    _controller.forward();

    // Navigasi Otomatis ke Halaman Login setelah 3.5 detik
    Future.delayed(const Duration(milliseconds: 3500), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) => const LoginScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final curvedAnimation = CurvedAnimation(
              parent: animation,
              curve: Curves.easeInOutCubic,
            );

            return FadeTransition(
              opacity: curvedAnimation,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.95, end: 1.0).animate(curvedAnimation),
                child: child,
              ),
            );
          },
          transitionDuration: const Duration(milliseconds: 900),
        ),
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _bgController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // BACKGROUND LANDSCAPE: Pegunungan & Ombak Dinamis
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _bgController,
              builder: (context, child) {
                return CustomPaint(
                  painter: MountainWaveAndLeavesPainter(
                    progress: _bgController.value,
                  ),
                );
              },
            ),
          ),

          // KONTEN UTAMA DI TENGAH
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // 1. LOGO GAMBAR UTAMA (assets/logo.jpeg)
                ScaleTransition(
                  scale: _scaleAnimation,
                  child: Container(
                    width: 110,
                    height: 110,
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      border: Border.all(
                        color: const Color(0xFF38BDF8).withValues(alpha: 0.8),
                        width: 2.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF38BDF8).withValues(alpha: 0.4),
                          blurRadius: 25,
                          spreadRadius: 5,
                        ),
                      ],
                    ),
                    child: ClipOval(
                      child: Image.asset(
                        'assets/logo.jpeg',
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return const Icon(
                            Icons.school_rounded,
                            size: 55,
                            color: Color(0xFF0284C7),
                          );
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // 2. TEKS & KONTEN MUNCUL DENGAN FADE IN
                FadeTransition(
                  opacity: _fadeTextAnimation,
                  child: Column(
                    children: [
                      const Text(
                        'SMKN 74 JAKARTA',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: 6.0,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'My Presensi',
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A).withValues(alpha: 0.8),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: const Color(0xFF38BDF8).withValues(alpha: 0.3),
                            width: 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF38BDF8).withValues(alpha: 0.15),
                              blurRadius: 15,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.auto_awesome_rounded,
                              size: 14,
                              color: Color(0xFF38BDF8),
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Smart Attendance System',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.white70,
                                fontWeight: FontWeight.w500,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 40),

                // Loading Indikator Halus
                FadeTransition(
                  opacity: _fadeTextAnimation,
                  child: const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      color: Color(0xFF38BDF8),
                      strokeWidth: 2,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// Custom Painter untuk Background Pegunungan, Ombak, dan Daun Berguguran
class MountainWaveAndLeavesPainter extends CustomPainter {
  final double progress;
  MountainWaveAndLeavesPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final Paint skyPaint = Paint()
      ..shader = const LinearGradient(
        colors: [
          Color(0xFF020617),
          Color(0xFF0F172A),
          Color(0xFF1E293B),
        ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), skyPaint);

    final Paint mountainBackPaint = Paint()
      ..color = const Color(0xFF1E293B).withValues(alpha: 0.6)
      ..style = PaintingStyle.fill;

    Path mountainBack = Path();
    mountainBack.moveTo(0, size.height * 0.65);
    mountainBack.quadraticBezierTo(size.width * 0.25, size.height * 0.45, size.width * 0.5, size.height * 0.6);
    mountainBack.quadraticBezierTo(size.width * 0.75, size.height * 0.75, size.width, size.height * 0.55);
    mountainBack.lineTo(size.width, size.height);
    mountainBack.lineTo(0, size.height);
    mountainBack.close();
    canvas.drawPath(mountainBack, mountainBackPaint);

    final Paint mountainFrontPaint = Paint()
      ..color = const Color(0xFF0F172A)
      ..style = PaintingStyle.fill;

    Path mountainFront = Path();
    mountainFront.moveTo(0, size.height * 0.75);
    mountainFront.quadraticBezierTo(size.width * 0.3, size.height * 0.6, size.width * 0.65, size.height * 0.72);
    mountainFront.quadraticBezierTo(size.width * 0.85, size.height * 0.78, size.width, size.height * 0.7);
    mountainFront.lineTo(size.width, size.height);
    mountainFront.lineTo(0, size.height);
    mountainFront.close();
    canvas.drawPath(mountainFront, mountainFrontPaint);

    final Paint wavePaint1 = Paint()
      ..color = const Color(0xFF38BDF8).withValues(alpha: 0.25)
      ..style = PaintingStyle.fill;

    final Paint wavePaint2 = Paint()
      ..color = const Color(0xFF0284C7).withValues(alpha: 0.4)
      ..style = PaintingStyle.fill;

    double waveOffset = progress * 2 * math.pi;

    Path wavePath1 = Path();
    wavePath1.moveTo(0, size.height * 0.88);
    for (double x = 0; x <= size.width; x += 10) {
      double y = size.height * 0.88 + math.sin(x * 0.015 + waveOffset) * 12;
      wavePath1.lineTo(x, y);
    }
    wavePath1.lineTo(size.width, size.height);
    wavePath1.lineTo(0, size.height);
    wavePath1.close();
    canvas.drawPath(wavePath1, wavePaint1);

    Path wavePath2 = Path();
    wavePath2.moveTo(0, size.height * 0.92);
    for (double x = 0; x <= size.width; x += 10) {
      double y = size.height * 0.92 + math.cos(x * 0.02 - waveOffset) * 15;
      wavePath2.lineTo(x, y);
    }
    wavePath2.lineTo(size.width, size.height);
    wavePath2.lineTo(0, size.height);
    wavePath2.close();
    canvas.drawPath(wavePath2, wavePaint2);

    final Paint leafPaint = Paint()..style = PaintingStyle.fill;

    final List<Map<String, dynamic>> leaves = [
      {'xFactor': 0.15, 'baseSpeed': 0.7, 'size': 11.0, 'color': const Color(0xFF34D399)},
      {'xFactor': 0.45, 'baseSpeed': 0.5, 'size': 14.0, 'color': const Color(0xFF10B981)},
      {'xFactor': 0.85, 'baseSpeed': 0.85, 'size': 9.0, 'color': const Color(0xFF6EE7B7)},
      {'xFactor': 0.3, 'baseSpeed': 0.6, 'size': 13.0, 'color': const Color(0xFF059669)},
      {'xFactor': 0.7, 'baseSpeed': 0.65, 'size': 12.0, 'color': const Color(0xFF38BDF8)},
    ];

    for (var leaf in leaves) {
      double p = (progress * leaf['baseSpeed'] + leaf['xFactor']) % 1.0;
      double x = size.width * ((leaf['xFactor'] + math.sin(p * 2 * math.pi) * 0.15) % 1.0);
      double y = size.height * 0.8 * p;

      leafPaint.color = (leaf['color'] as Color).withValues(alpha: 0.5);

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p * 4 * math.pi);

      Path leafPath = Path();
      leafPath.moveTo(0, -leaf['size']);
      leafPath.quadraticBezierTo(leaf['size'] * 0.8, 0, 0, leaf['size']);
      leafPath.quadraticBezierTo(-leaf['size'] * 0.8, 0, 0, -leaf['size']);

      canvas.drawPath(leafPath, leafPaint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant MountainWaveAndLeavesPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}