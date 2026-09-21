import 'package:flutter/material.dart';
import '../auth/login_screen.dart'; // Sesuaikan path menuju halaman login Anda

class AdminDrawer extends StatelessWidget {
  const AdminDrawer({super.key});

  // Fungsi untuk menangani proses Logout
  void _logout(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Konfirmasi Logout'),
          content: const Text('Apakah Anda yakin ingin keluar dari Akun Admin?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context), // Batal
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () {
                // Tutup dialog
                Navigator.pop(context);
                
                // Navigasi kembali ke Login dan hapus seluruh history route sebelumnya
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
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          // Header Drawer dengan Profil Admin
          const UserAccountsDrawerHeader(
            accountName: Text(
              'Administrator Utama',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            accountEmail: Text('admin@smkn74.sch.id'),
            currentAccountPicture: CircleAvatar(
              backgroundColor: Colors.white,
              child: Icon(Icons.admin_panel_settings, size: 40, color: Color(0xFF0F172A)),
            ),
            decoration: BoxDecoration(
              color: Color(0xFF0F172A), // Warna tema gelap admin
            ),
          ),

          // Menu Navigasi Dashboard
          ListTile(
            leading: const Icon(Icons.dashboard, color: Color(0xFF0F172A)),
            title: const Text('Dashboard Admin'),
            onTap: () {
              Navigator.pop(context); // Tutup drawer
              // Tambahkan navigasi ke dashboard jika diperlukan
            },
          ),

          // Menu Pengelolaan KBM / Jadwal
          ListTile(
            leading: const Icon(Icons.calendar_month, color: Color(0xFF0F172A)),
            title: const Text('Kelola & Tambah Jadwal KBM'),
            subtitle: const Text('Kelas 10, 11 & Jurusan'),
            onTap: () {
              Navigator.pop(context);
              // Navigasi ke Form Kbm Screen yang sudah dibuat sebelumnya
              // Contoh: Navigator.push(context, MaterialPageRoute(builder: (context) => const ManageKbmScreen()));
            },
          ),

          // Menu Masa Depan / Fitur Tambahan Lainnya
          ListTile(
            leading: const Icon(Icons.people_alt, color: Color(0xFF0F172A)),
            title: const Text('Manajemen Data Siswa'),
            onTap: () {
              Navigator.pop(context);
              // Arahkan ke fitur manajemen siswa
            },
          ),

          ListTile(
            leading: const Icon(Icons.school, color: Color(0xFF0F172A)),
            title: const Text('Daftar Kelas & Jurusan'),
            onTap: () {
              Navigator.pop(context);
              // Arahkan ke fitur daftar kelas
            },
          ),

          const Divider(),

          // Menu Pengaturan Akun
          ListTile(
            leading: const Icon(Icons.settings, color: Colors.grey),
            title: const Text('Pengaturan Akun'),
            onTap: () {
              Navigator.pop(context);
              // Navigasi ke setting
            },
          ),

          // Tombol Logout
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
    );
  }
}