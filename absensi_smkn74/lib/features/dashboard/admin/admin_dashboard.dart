import 'package:flutter/material.dart';
import '../../../core/network/api_service.dart';
import '../../auth/login_screen.dart';
import 'admin_attendance_recap_screen.dart';
import 'manage_schedule_list_screen.dart'; // <-- Halaman CRUD List Jadwal KBM Admin
import 'manage_teacher_attendance_schedules_screen.dart';
import 'admin_leave_approval_screen.dart';
import 'admin_add_student_screen.dart'; // <-- Halaman Tambah Siswa & QR Code
import 'manage_classes_screen.dart'; // <-- Mengganti student_list_screen menjadi halaman Kelola Card Box Kelas
import 'admin_student_qr_screen.dart'; // <-- Halaman Cetak & Kelola Seluruh QR Siswa per Kelas
import 'admin_add_teacher_screen.dart'; // <-- Halaman Tambah Guru
import 'admin_teacher_screen.dart'; // <-- Halaman Kelola Data Guru (List, Edit, Delete)

class AdminDashboard extends StatefulWidget {
  final Map<String, dynamic> userData;

  const AdminDashboard({super.key, required this.userData});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  final ApiService _apiService = ApiService();
  bool _isLoadingStats = true;
  int _studentsCount = 0;
  int _classesCount = 0;
  int _schedulesCount = 0;

  @override
  void initState() {
    super.initState();
    _fetchStats();
  }

  Future<void> _fetchStats() async {
    final stats = await _apiService.getAdminStats();
    if (mounted) {
      setState(() {
        _studentsCount = stats['students_count'] ?? 0;
        _classesCount = stats['classes_count'] ?? 0;
        _schedulesCount = stats['schedules_count'] ?? 0;
        _isLoadingStats = false;
      });
    }
  }

  // Fungsi untuk merefresh data saat ditarik ke bawah (Pull-to-Refresh)
  Future<void> _onRefresh() async {
    setState(() => _isLoadingStats = true);
    await _fetchStats();
  }

  // Fungsi untuk menangani proses Logout dengan Konfirmasi Dialog
  void _logout(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Konfirmasi Logout'),
          content: const Text(
            'Apakah Anda yakin ingin keluar dari Akun Admin?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () {
                Navigator.pop(context);
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (context) => const LoginScreen()),
                  (route) => false,
                );
              },
              child: const Text(
                'Keluar',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        elevation: 0,
        title: const Text(
          'Dashboard Admin',
          style: TextStyle(color: Colors.white, fontSize: 18),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),

      // ADMIN DRAWER DENGAN INTEGRASI MENU LENGKAP & LOGO SEKOLAH
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            UserAccountsDrawerHeader(
              accountName: Text(
                widget.userData['name']?.toString() ?? 'Administrator Utama',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              accountEmail: Text(
                widget.userData['nis_nip']?.toString() ?? 'admin@smkn74.sch.id',
              ),
              currentAccountPicture: const CircleAvatar(
                backgroundColor: Colors.white,
                backgroundImage: AssetImage('assets/logo.jpeg'),
              ),
              decoration: const BoxDecoration(color: Color(0xFF0F172A)),
            ),
            ListTile(
              leading: const Icon(Icons.dashboard, color: Color(0xFF0F172A)),
              title: const Text('Dashboard Admin'),
              onTap: () => Navigator.pop(context),
            ),
            ListTile(
              leading: const Icon(
                Icons.person_add_rounded,
                color: Colors.green,
              ),
              title: const Text('Tambah Siswa & QR Code'),
              subtitle: const Text('Daftarkan siswa baru & buat QR Code'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const AdminAddStudentScreen(),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.person_add_alt_1_rounded,
                color: Color(0xFF1E3A8A),
              ),
              title: const Text('Tambah Guru'),
              subtitle: const Text('Daftarkan guru baru & password akun'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const AdminAddTeacherScreen(),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.badge_rounded,
                color: Colors.indigo,
              ),
              title: const Text('Kelola Data Guru'),
              subtitle: const Text('Daftar, edit & hapus data guru'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const AdminTeacherScreen(),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.groups_rounded,
                color: Color(0xFF1E3A8A),
              ),
              title: const Text('Kelola Data Siswa'),
              subtitle: const Text('Lihat data siswa berdasarkan kelas'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const ManageClassesScreen(),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.qr_code_2_rounded,
                color: Color(0xFF0D9488),
              ),
              title: const Text('Cetak QR Code Siswa'),
              subtitle: const Text('Tampilkan & Cetak QR per Siswa / Kelas'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const AdminStudentQrScreen(),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.assessment_rounded,
                color: Color(0xFF1E3A8A),
              ),
              title: const Text('Rekapitulasi Kehadiran'),
              subtitle: const Text('Mingguan & Bulanan per Kelas'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const AdminAttendanceRecapScreen(),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.calendar_month,
                color: Color(0xFF0F172A),
              ),
              title: const Text('Kelola & Tambah Jadwal KBM'),
              subtitle: const Text('CRUD Kelas 10, 11 & Jurusan'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const ManageScheduleListScreen(),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.post_add_rounded,
                color: Color(0xFF7C3AED),
              ),
              title: const Text('Jadwal Absen Mapel Guru'),
              subtitle: const Text(
                'Tambah, ubah, lihat, dan hapus jadwal guru',
              ),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        const ManageTeacherAttendanceSchedulesScreen(),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.mark_email_read_rounded,
                color: Colors.orange,
              ),
              title: const Text('Persetujuan Izin / Sakit'),
              subtitle: const Text('Verifikasi surat pengajuan siswa'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const AdminLeaveApprovalScreen(),
                  ),
                );
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text(
                'Keluar (Logout)',
                style: TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.bold,
                ),
              ),
              onTap: () => _logout(context),
            ),
          ],
        ),
      ),

      body: RefreshIndicator(
        onRefresh: _onRefresh,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Kartu Profil Admin Menggunakan Logo Sekolah
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    const CircleAvatar(
                      radius: 32,
                      backgroundColor: Colors.white,
                      backgroundImage: AssetImage('assets/logo.jpeg'),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.userData['name']?.toString() ??
                                'Administrator',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Hak Akses: Pengelolaan Sekolah & Jadwal KBM',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.white70,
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
                'Statistik Sistem',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 12),

              // Grid Statistik
              _isLoadingStats
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  : Row(
                      children: [
                        Expanded(
                          child: _StatCard(
                            title: 'Total Siswa',
                            count: '$_studentsCount',
                            color: Colors.blue,
                            icon: Icons.group_rounded,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _StatCard(
                            title: 'Total Kelas',
                            count: '$_classesCount',
                            color: Colors.purple,
                            icon: Icons.class_rounded,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _StatCard(
                            title: 'Jadwal KBM',
                            count: '$_schedulesCount',
                            color: Colors.green,
                            icon: Icons.schedule_rounded,
                          ),
                        ),
                      ],
                    ),

              const SizedBox(height: 24),
              const Text(
                'Menu Utama',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 12),

              // Menu Pengelolaan Admin di dalam 1 Card Box Besar
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 24,
                    horizontal: 16,
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _MenuBoxItem(
                            title: 'Tambah Siswa',
                            icon: Icons.person_add_rounded,
                            color: Colors.green,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const AdminAddStudentScreen(),
                                ),
                              );
                            },
                          ),
                          _MenuBoxItem(
                            title: 'Kelola Siswa',
                            icon: Icons.groups_rounded,
                            color: const Color(0xFF1E3A8A),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const ManageClassesScreen(),
                                ),
                              );
                            },
                          ),
                          _MenuBoxItem(
                            title: 'Rekap Absen',
                            icon: Icons.assessment_rounded,
                            color: Colors.blue,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const AdminAttendanceRecapScreen(),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _MenuBoxItem(
                            title: 'Jadwal KBM',
                            icon: Icons.edit_calendar_rounded,
                            color: Colors.purple,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const ManageScheduleListScreen(),
                                ),
                              );
                            },
                          ),
                          _MenuBoxItem(
                            title: 'Izin & Sakit',
                            icon: Icons.mark_email_read_rounded,
                            color: Colors.orange,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const AdminLeaveApprovalScreen(),
                                ),
                              );
                            },
                          ),
                          _MenuBoxItem(
                            title: 'QR Siswa',
                            icon: Icons.qr_code_2_rounded,
                            color: const Color(0xFF0D9488),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const AdminStudentQrScreen(),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _MenuBoxItem(
                            title: 'Tambah Guru',
                            icon: Icons.person_add_alt_1_rounded,
                            color: const Color(0xFF1E3A8A),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const AdminAddTeacherScreen(),
                                ),
                              );
                            },
                          ),
                          _MenuBoxItem(
                            title: 'Jadwal Absen',
                            icon: Icons.post_add_rounded,
                            color: const Color(0xFF7C3AED),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const ManageTeacherAttendanceSchedulesScreen(),
                                ),
                              );
                            },
                          ),
                          _MenuBoxItem(
                            title: 'Kelola Guru',
                            icon: Icons.badge_rounded,
                            color: Colors.indigo,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const AdminTeacherScreen(),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String count;
  final Color color;
  final IconData icon;

  const _StatCard({
    required this.title,
    required this.count,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 12),
          Text(
            count,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 2),
          Text(title, style: const TextStyle(fontSize: 11, color: Colors.grey)),
        ],
      ),
    );
  }
}

class _MenuBoxItem extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _MenuBoxItem({
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 75,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 26),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Color(0xFF0F172A),
              ),
            ),
          ],
        ),
      ),
    );
  }
}