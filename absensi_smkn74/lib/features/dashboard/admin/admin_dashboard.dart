import 'package:flutter/material.dart';
import '../../../core/network/api_service.dart';
import '../../widgets/profile_avatar.dart';
import '../../auth/login_screen.dart';
import 'admin_attendance_recap_screen.dart';
import 'manage_schedule_list_screen.dart'; // <-- Halaman CRUD List Jadwal KBM Admin
import 'admin_leave_approval_screen.dart';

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
  String? _avatarUrl;

  @override
  void initState() {
    super.initState();
    _avatarUrl = widget.userData['avatar_url']?.toString();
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

  // Fungsi untuk menangani proses Logout dengan Konfirmasi Dialog
  void _logout(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Konfirmasi Logout'),
          content: const Text('Apakah Anda yakin ingin keluar dari Akun Admin?'),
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
              child: const Text('Keluar', style: TextStyle(color: Colors.white)),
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
      
      // ADMIN DRAWER DENGAN INTEGRASI MENU LENGKAP
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            UserAccountsDrawerHeader(
              accountName: Text(
                widget.userData['name']?.toString() ?? 'Administrator Utama',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              accountEmail: Text(widget.userData['nis_nip']?.toString() ?? 'admin@smkn74.sch.id'),
              currentAccountPicture: const CircleAvatar(
                backgroundColor: Colors.white,
                child: Icon(Icons.admin_panel_settings, size: 40, color: Color(0xFF0F172A)),
              ),
              decoration: const BoxDecoration(
                color: Color(0xFF0F172A),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.dashboard, color: Color(0xFF0F172A)),
              title: const Text('Dashboard Admin'),
              onTap: () => Navigator.pop(context),
            ),
            ListTile(
              leading: const Icon(Icons.assessment_rounded, color: Color(0xFF1E3A8A)),
              title: const Text('Rekapitulasi Kehadiran'),
              subtitle: const Text('Mingguan & Bulanan per Kelas'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AdminAttendanceRecapScreen()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.calendar_month, color: Color(0xFF0F172A)),
              title: const Text('Kelola & Tambah Jadwal KBM'),
              subtitle: const Text('CRUD Kelas 10, 11 & Jurusan'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ManageScheduleListScreen()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.mark_email_read_rounded, color: Colors.orange),
              title: const Text('Persetujuan Izin / Sakit'),
              subtitle: const Text('Verifikasi surat pengajuan siswa'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AdminLeaveApprovalScreen()),
                );
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text(
                'Keluar (Logout)',
                style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
              ),
              onTap: () => _logout(context),
            ),
          ],
        ),
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Kartu Profil Admin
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
                  ProfileAvatar(
                    imageUrl: _avatarUrl,
                    radius: 32,
                    backgroundColor: Colors.white24,
                    iconColor: Colors.white70,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.userData['name']?.toString() ?? 'Administrator',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Hak Akses: Pengelolaan Sekolah & Jadwal KBM',
                          style: TextStyle(fontSize: 12, color: Colors.white70),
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
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
            ),
            const SizedBox(height: 12),

            // Grid Statistik
            _isLoadingStats
                ? const Center(child: CircularProgressIndicator())
                : Row(
                    children: [
                      Expanded(child: _StatCard(title: 'Total Siswa', count: '$_studentsCount', color: Colors.blue, icon: Icons.group_rounded)),
                      const SizedBox(width: 12),
                      Expanded(child: _StatCard(title: 'Total Kelas', count: '$_classesCount', color: Colors.purple, icon: Icons.class_rounded)),
                      const SizedBox(width: 12),
                      Expanded(child: _StatCard(title: 'Jadwal KBM', count: '$_schedulesCount', color: Colors.green, icon: Icons.schedule_rounded)),
                    ],
                  ),

            const SizedBox(height: 24),
            const Text(
              'Menu Pengelolaan Admin',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
            ),
            const SizedBox(height: 12),

            // 1. Tombol Menu Akses Rekapitulasi Kehadiran
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Colors.blue.shade50, shape: BoxShape.circle),
                  child: const Icon(Icons.assessment_rounded, color: Colors.blue),
                ),
                title: const Text('Rekapitulasi Kehadiran Siswa', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('Lihat rekapitulasi kehadiran mingguan & bulanan per kelas'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AdminAttendanceRecapScreen()),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),

            // 2. Tombol Menu Akses Kelola & Tambah Jadwal KBM (Mengarah ke CRUD List)
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Colors.purple.shade50, shape: BoxShape.circle),
                  child: const Icon(Icons.edit_calendar_rounded, color: Colors.purple),
                ),
                title: const Text('Kelola & Tambah Jadwal KBM', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('Tambah, ubah, atau hapus mata pelajaran lintas jurusan'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ManageScheduleListScreen()),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),

            // 3. Tombol Menu Akses Persetujuan Izin / Sakit
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Colors.orange.shade50, shape: BoxShape.circle),
                  child: const Icon(Icons.mark_email_read_rounded, color: Colors.orange),
                ),
                title: const Text('Persetujuan Izin & Sakit', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('Verifikasi pengajuan surat izin atau sakit dari siswa'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AdminLeaveApprovalScreen()),
                  );
                },
              ),
            ),
          ],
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

  const _StatCard({required this.title, required this.count, required this.color, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 6, offset: const Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 12),
          Text(count, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
          const SizedBox(height: 2),
          Text(title, style: const TextStyle(fontSize: 11, color: Colors.grey)),
        ],
      ),
    );
  }
}