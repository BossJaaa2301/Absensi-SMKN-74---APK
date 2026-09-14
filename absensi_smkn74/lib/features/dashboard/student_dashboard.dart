import 'package:flutter/material.dart';
import '../widgets/app_drawer.dart';
import '../widgets/profile_avatar.dart';
import '../attendance/attendance_history_screen.dart';
import '../attendance/scan_qr_screen.dart';
import '../profile/student_qr_card_screen.dart';

class StudentDashboard extends StatefulWidget {
  final Map<String, dynamic> userData;

  const StudentDashboard({super.key, required this.userData});

  @override
  State<StudentDashboard> createState() => _StudentDashboardState();
}

class _StudentDashboardState extends State<StudentDashboard> {
  String? _avatarUrl;

  @override
  void initState() {
    super.initState();
    _avatarUrl = widget.userData['avatar_url']?.toString();
  }

  void _updateAvatar(String newAvatarUrl) {
    if (!mounted) return;
    setState(() {
      _avatarUrl = newAvatarUrl;
      widget.userData['avatar_url'] = newAvatarUrl;
    });
  }

  @override
  Widget build(BuildContext context) {
    final String className = widget.userData['class_name']?.toString() ?? 'XII RPL 1';
    final String major = widget.userData['major']?.toString() ?? 'Rekayasa Perangkat Lunak';

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E3A8A),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'Dashboard Siswa',
          style: TextStyle(color: Colors.white, fontSize: 18),
        ),
      ),
      drawer: AppDrawer(
        userData: widget.userData,
        role: 'siswa',
        onAvatarUpdated: _updateAvatar,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF1E3A8A), Color(0xFF2563EB)],
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF1E3A8A).withValues(alpha: 0.3),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: [
                  ProfileAvatar(
                    imageUrl: _avatarUrl,
                    radius: 34,
                    backgroundColor: Colors.white24,
                    iconColor: Colors.white70,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.userData['name']?.toString() ?? 'Siswa SMKN 74',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'NIS: ${widget.userData['nis_nip'] ?? '-'}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xEEFFFFFF),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '$className • $major',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Menu Utama Absensi',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 12),
            _DashboardMenuCard(
              icon: Icons.qr_code_scanner_rounded,
              title: 'Absen Masuk (Scan QR)',
              subtitle: 'Validasi GPS Radius 120m & QR Kelas',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ScanQrScreen(userData: widget.userData),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            _DashboardMenuCard(
              icon: Icons.qr_code_rounded,
              title: 'Kartu QR Saya',
              subtitle: 'Tampilkan & Simpan QR Pelajar Siswa',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => StudentQrCardScreen(userData: widget.userData),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            _DashboardMenuCard(
              icon: Icons.history_rounded,
              title: 'Riwayat Absensi',
              subtitle: 'Lihat riwayat kehadiran Anda',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AttendanceHistoryScreen(userData: widget.userData),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _DashboardMenuCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _DashboardMenuCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.blue.shade100),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF1E3A8A).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 32, color: const Color(0xFF1E3A8A)),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded, size: 16),
          ],
        ),
      ),
    );
  }
}