import 'dart:io';
import 'dart:math' as math;
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/network/api_service.dart';
import '../dashboard/siswa/student_dashboard.dart';
import '../dashboard/admin/admin_dashboard.dart';
import '../dashboard/guru/teacher_dashboard.dart';
import '../dashboard/piket/picket_dashboard_screen.dart';
// Impor halaman Dashboard Guru BK
import '../dashboard/guru_bk/views/teacher_bk_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nisNipController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final ApiService _apiService = ApiService();

  bool _isObscure = true;
  bool _isLoading = false;

  late AnimationController _bgController;

  @override
  void initState() {
    super.initState();
    _bgController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
  }

  @override
  void dispose() {
    _bgController.dispose();
    _nisNipController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<String> _getDeviceId() async {
    final DeviceInfoPlugin deviceInfo = DeviceInfoPlugin();
    try {
      if (Platform.isAndroid) {
        final androidInfo = await deviceInfo.androidInfo;
        return androidInfo.id;
      }
      if (Platform.isIOS) {
        final iosInfo = await deviceInfo.iosInfo;
        return iosInfo.identifierForVendor ?? 'UNKNOWN_IOS';
      }
    } catch (e) {
      debugPrint('DEVICE ID ERROR: $e');
    }
    return 'UNKNOWN_DEVICE';
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
    });

    try {
      final String deviceId = await _getDeviceId();
      final response = await _apiService.login(
        nisNip: _nisNipController.text.trim(),
        password: _passwordController.text.trim(),
        deviceId: deviceId,
      );

      final responseData = response.data is Map
          ? Map<String, dynamic>.from(response.data)
          : <String, dynamic>{};

      final bool success = responseData['success'] == true;
      if (!success) {
        throw Exception(responseData['message'] ?? 'Login gagal.');
      }

      final String? token = responseData['token'] ?? 
                            responseData['access_token'] ?? 
                            (responseData['data'] is Map ? responseData['data']['token'] : null);

      if (token != null && token.isNotEmpty) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('token', token);
        await prefs.setString('admin_token', token);
        debugPrint('✅ Token berhasil disimpan ke SharedPreferences.');
      } else {
        debugPrint('⚠️ Peringatan: Token tidak ditemukan dalam response login.');
      }

      final dynamic rawUserData = responseData['data'] ?? responseData['user'];
      if (rawUserData is! Map) {
        throw Exception('Data pengguna tidak ditemukan.');
      }

      final Map<String, dynamic> userData = Map<String, dynamic>.from(rawUserData);
      final String role = userData['role']?.toString().toLowerCase() ?? 'siswa';

      // Routing Dashboard Berdasarkan Role Secara Eksplisit
      Widget targetDashboard;
      if (role == 'admin') {
        targetDashboard = AdminDashboard(userData: userData);
      } else if (role == 'bk') {
        // === TAMBAHAN KONDISI KHUSUS GURU BK ===
        targetDashboard = TeacherBkScreen(userData: userData);
      } else if (role == 'piket' || role == 'guru_piket') {
        targetDashboard = PicketDashboardScreen(userData: userData);
      } else if (role == 'guru' || role == 'teacher') {
        targetDashboard = TeacherDashboardScreen(teacherData: userData);
      } else {
        targetDashboard = StudentDashboard(userData: userData);
      }

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => targetDashboard),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
      _showLoginError(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  void _showLoginError(String message) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Row(
            children: [
              Icon(Icons.error_outline_rounded, color: Colors.red),
              SizedBox(width: 10),
              Text('Gagal Login'),
            ],
          ),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('OK'),
            ),
          ],
        );
      },
    );
  }

  void _openForgotPassword() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Lupa Password'),
        content: const Text(
          'Silakan hubungi administrator atau guru piket SMKN 74 Jakarta untuk melakukan reset password akun Anda.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _bgController,
              builder: (context, child) {
                return CustomPaint(
                  painter: OceanBlueSceneryPainter(
                    progress: _bgController.value,
                  ),
                );
              },
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight - 40),
                    child: IntrinsicHeight(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Spacer(),
                          Center(
                            child: Container(
                              width: 90,
                              height: 90,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.cyanAccent, width: 2.5),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.cyanAccent.withValues(alpha: 0.4),
                                    blurRadius: 15,
                                    spreadRadius: 2,
                                  ),
                                ],
                              ),
                              child: ClipOval(
                                child: Image.asset(
                                  'assets/logo.jpeg',
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) {
                                    return const Icon(Icons.school, color: Colors.white, size: 45);
                                  },
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Portal Absensi',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'SMKN 74 Jakarta Selatan',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 13, color: Colors.white70),
                          ),
                          const SizedBox(height: 24),
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.95),
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.2),
                                  blurRadius: 20,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: Form(
                              key: _formKey,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TextFormField(
                                    controller: _nisNipController,
                                    keyboardType: TextInputType.number,
                                    decoration: InputDecoration(
                                      labelText: 'NIS / NIP / ID Pegawai',
                                      prefixIcon: const Icon(Icons.person_outline_rounded, color: Color(0xFF0284C7)),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: const BorderSide(color: Color(0xFF0284C7), width: 1.5),
                                      ),
                                    ),
                                    validator: (value) {
                                      if (value == null || value.trim().isEmpty) {
                                        return 'Mohon isi nomor identitas anda';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 14),
                                  TextFormField(
                                    controller: _passwordController,
                                    obscureText: _isObscure,
                                    decoration: InputDecoration(
                                      labelText: 'Password',
                                      prefixIcon: const Icon(Icons.lock_outline_rounded, color: Color(0xFF0284C7)),
                                      suffixIcon: IconButton(
                                        icon: Icon(
                                          _isObscure ? Icons.visibility_off : Icons.visibility,
                                          color: Colors.grey,
                                        ),
                                        onPressed: () {
                                          setState(() {
                                            _isObscure = !_isObscure;
                                          });
                                        },
                                      ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: const BorderSide(color: Color(0xFF0284C7), width: 1.5),
                                      ),
                                    ),
                                    validator: (value) {
                                      if (value == null || value.trim().isEmpty) {
                                        return 'Mohon masukkan password';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 6),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: TextButton(
                                      onPressed: _isLoading ? null : _openForgotPassword,
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                                        minimumSize: Size.zero,
                                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      child: const Text(
                                        'Lupa Password?',
                                        style: TextStyle(
                                          color: Color(0xFF0284C7),
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  SizedBox(
                                    width: double.infinity,
                                    height: 48,
                                    child: ElevatedButton(
                                      onPressed: _isLoading ? null : _handleLogin,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF0284C7),
                                        foregroundColor: Colors.white,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        elevation: 2,
                                      ),
                                      child: _isLoading
                                          ? const SizedBox(
                                              width: 22,
                                              height: 22,
                                              child: CircularProgressIndicator(
                                                color: Colors.white,
                                                strokeWidth: 2,
                                              ),
                                            )
                                          : const Text(
                                              'MASUK',
                                              style: TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.bold,
                                                letterSpacing: 0.5,
                                              ),
                                            ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const Spacer(),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class OceanBlueSceneryPainter extends CustomPainter {
  final double progress;
  OceanBlueSceneryPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final Paint bgPaint = Paint()
      ..shader = const LinearGradient(
        colors: [
          Color(0xFF030712),
          Color(0xFF0C4A6E),
          Color(0xFF0284C7),
          Color(0xFF082F49),
        ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bgPaint);

    final Paint wave1 = Paint()
      ..color = const Color(0xFF38BDF8).withValues(alpha: 0.25)
      ..style = PaintingStyle.fill;

    final Paint wave2 = Paint()
      ..color = const Color(0xFF0284C7).withValues(alpha: 0.4)
      ..style = PaintingStyle.fill;

    double offset = progress * 2 * math.pi;

    Path wPath1 = Path();
    wPath1.moveTo(0, size.height * 0.90);
    for (double x = 0; x <= size.width; x += 10) {
      double y = size.height * 0.90 + math.sin(x * 0.015 + offset) * 10;
      wPath1.lineTo(x, y);
    }
    wPath1.lineTo(size.width, size.height);
    wPath1.lineTo(0, size.height);
    wPath1.close();
    canvas.drawPath(wPath1, wave1);

    Path wPath2 = Path();
    wPath2.moveTo(0, size.height * 0.94);
    for (double x = 0; x <= size.width; x += 10) {
      double y = size.height * 0.94 + math.cos(x * 0.02 - offset) * 12;
      wPath2.lineTo(x, y);
    }
    wPath2.lineTo(size.width, size.height);
    wPath2.lineTo(0, size.height);
    wPath2.close();
    canvas.drawPath(wPath2, wave2);

    final Paint leafPaint = Paint()..style = PaintingStyle.fill;
    final List<Map<String, dynamic>> leaves = [
      {'x': 0.10, 'speed': 0.7, 'size': 11.0, 'color': const Color(0xFF34D399)},
      {'x': 0.22, 'speed': 0.5, 'size': 14.0, 'color': const Color(0xFF38BDF8)},
      {'x': 0.35, 'speed': 0.8, 'size': 9.0, 'color': const Color(0xFF10B981)},
      {'x': 0.48, 'speed': 0.6, 'size': 13.0, 'color': const Color(0xFF7DD3FC)},
      {'x': 0.62, 'speed': 0.9, 'size': 12.0, 'color': const Color(0xFF059669)},
      {'x': 0.75, 'speed': 0.65, 'size': 10.0, 'color': const Color(0xFF6EE7B7)},
      {'x': 0.88, 'speed': 0.75, 'size': 15.0, 'color': const Color(0xFF0284C7)},
    ];

    for (var l in leaves) {
      double p = (progress * l['speed'] + l['x']) % 1.0;
      double lx = size.width * ((l['x'] + math.sin(p * 2 * math.pi) * 0.18) % 1.0);
      double ly = size.height * 0.85 * p;

      leafPaint.color = (l['color'] as Color).withValues(alpha: 0.7);

      canvas.save();
      canvas.translate(lx, ly);
      canvas.rotate(p * 5 * math.pi);

      Path leafPath = Path();
      leafPath.moveTo(0, -l['size']);
      leafPath.quadraticBezierTo(l['size'] * 0.7, 0, 0, l['size']);
      leafPath.quadraticBezierTo(-l['size'] * 0.7, 0, 0, -l['size']);

      canvas.drawPath(leafPath, leafPaint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant OceanBlueSceneryPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}