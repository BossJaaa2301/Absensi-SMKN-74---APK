import 'dart:io';
import 'package:flutter/material.dart';
import '../../features/attendance/attendance_history_screen.dart';
import '../../features/attendance/scan_qr_screen.dart';
import '../../features/profile/account_settings_screen.dart';
import '../../features/profile/student_qr_card_screen.dart';
import '../../features/leave_permit/leave_permit_screen.dart';
import '../../features/auth/login_screen.dart';
// Impor halaman TeacherBkScreen yang baru dibuat
// (Sesuaikan path impor di bawah ini jika foldernya berbeda)
import '../dashboard/guru_bk/views/teacher_bk_screen.dart';
import 'profile_avatar.dart';

class AppDrawer extends StatelessWidget {
  final Map<String, dynamic> userData;
  final String role;
  final File? profileImage;
  final Function(String newAvatarUrl)? onAvatarUpdated;

  const AppDrawer({
    super.key,
    required this.userData,
    required this.role,
    this.profileImage,
    this.onAvatarUpdated,
  });

  @override
  Widget build(BuildContext context) {
    Color headerColor;

    if (role == 'guru') {
      headerColor = const Color(0xFF059669);
    } else if (role == 'admin') {
      headerColor = const Color(0xFFDC2626);
    } else {
      headerColor = const Color(0xFF1E3A8A);
    }

    final String className = userData['class_name']?.toString() ?? 'XII RPL 1';
    final String? avatarUrl = userData['avatar_url']?.toString();

    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            // ====================================================
            // 1. HEADER PROFIL MENETAP (FIXED) - TIDAK IKUT TERSCROLL
            // ====================================================
            UserAccountsDrawerHeader(
              margin: EdgeInsets.zero,
              decoration: BoxDecoration(color: headerColor),
              currentAccountPicture: ProfileAvatar(
                imageUrl: avatarUrl,
                localFile: profileImage,
                radius: 32,
                backgroundColor: Colors.white24,
                iconColor: Colors.white70,
              ),
              accountName: Text(
                userData['name']?.toString() ?? 'Pengguna',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              accountEmail: Text(
                role == 'siswa'
                    ? 'NIS: ${userData['nis_nip'] ?? '-'}\n$className'
                    : 'NIP: ${userData['nis_nip'] ?? '-'}\n${role.toUpperCase()}',
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.white70,
                ),
              ),
            ),

            // ====================================================
            // 2. DAFTAR FITUR YANG BISA DIGULIR (SCROLLABLE)
            // ====================================================
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ListTile(
                      leading: const Icon(Icons.dashboard_rounded),
                      title: const Text('Beranda / Dashboard'),
                      onTap: () => Navigator.pop(context),
                    ),
                    if (role == 'siswa') ...[
                      ListTile(
                        leading: const Icon(Icons.qr_code_rounded),
                        title: const Text('Kartu QR Digital Saya'),
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => StudentQrCardScreen(userData: userData),
                            ),
                          );
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.history_rounded),
                        title: const Text('Riwayat Absensi Saya'),
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => AttendanceScreen(userData: userData),
                            ),
                          );
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.note_add_rounded),
                        title: const Text('Pengajuan Izin / Sakit'),
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => LeavePermitScreen(userData: userData),
                            ),
                          );
                        },
                      ),
                    ],
                    if (role == 'guru') ...[
                      ListTile(
                        leading: const Icon(Icons.qr_code_scanner_rounded, color: Color(0xFF1E3A8A)),
                        title: const Text('Scan Absen Masuk Siswa'),
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ScanQrScreen(userData: userData, isCheckOut: false),
                            ),
                          );
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.logout_rounded, color: Colors.orange),
                        title: const Text('Scan Absen Keluar Siswa'),
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ScanQrScreen(userData: userData, isCheckOut: true),
                            ),
                          );
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.fact_check_rounded),
                        title: const Text('Rekap Absensi Siswa'),
                        onTap: () => Navigator.pop(context),
                      ),
                      // Menu Tambahan untuk Guru Akses BK
                      ListTile(
                        leading: const Icon(Icons.school_rounded, color: Colors.teal),
                        title: const Text('Dashboard Guru BK'),
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const TeacherBkScreen(),
                            ),
                          );
                        },
                      ),
                    ],
                    if (role == 'admin') ...[
                      ListTile(
                        leading: const Icon(Icons.people_alt_rounded),
                        title: const Text('Kelola Data Users'),
                        onTap: () => Navigator.pop(context),
                      ),
                      ListTile(
                        leading: const Icon(Icons.class_rounded),
                        title: const Text('Kelola Data Kelas'),
                        onTap: () => Navigator.pop(context),
                      ),
                      // Admin juga bisa mengakses Dashboard Guru BK
                      ListTile(
                        leading: const Icon(Icons.school_rounded, color: Colors.teal),
                        title: const Text('Dashboard Guru BK'),
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const TeacherBkScreen(),
                            ),
                          );
                        },
                      ),
                    ],
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.settings_rounded),
                      title: const Text('Pengaturan Akun'),
                      onTap: () async {
                        Navigator.pop(context);
                        final result = await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => AccountSettingsScreen(
                              userData: userData,
                              onAvatarUpdated: (newAvatarUrl) {
                                userData['avatar_url'] = newAvatarUrl;
                                onAvatarUpdated?.call(newAvatarUrl);
                              },
                            ),
                          ),
                        );
                        if (result is String && result.isNotEmpty) {
                          userData['avatar_url'] = result;
                          onAvatarUpdated?.call(result);
                        }
                      },
                    ),
                    // Ruang kosong agar item terbawah bisa digulir naik dengan leluasa
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),

            // ====================================================
            // 3. TOMBOL LOGOUT TETAP DI BAWAH & AMAN DARI TOMBOL HP
            // ====================================================
            const Divider(height: 1),
            Container(
              color: Colors.white,
              child: ListTile(
                leading: const Icon(Icons.logout_rounded, color: Colors.redAccent),
                title: const Text(
                  'Keluar (Logout)',
                  style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
                ),
                onTap: () {
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                    (route) => false,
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