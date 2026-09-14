import 'package:flutter/material.dart';
import '../widgets/app_drawer.dart';
import '../widgets/profile_avatar.dart';

class AdminDashboard extends StatefulWidget {
  final Map<String, dynamic> userData;

  const AdminDashboard({super.key, required this.userData});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  String? _avatarUrl;

  @override
  void initState() {
    super.initState();
    _avatarUrl = widget.userData['avatar_url']?.toString();
  }

  void _updateAvatar(String newUrl) {
    if (!mounted) return;
    setState(() {
      _avatarUrl = newUrl;
      widget.userData['avatar_url'] = newUrl;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFFDC2626),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'Dashboard Admin',
          style: TextStyle(color: Colors.white, fontSize: 18),
        ),
      ),
      drawer: AppDrawer(
        userData: widget.userData,
        role: 'admin',
        onAvatarUpdated: _updateAvatar,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFFDC2626),
            borderRadius: BorderRadius.circular(16),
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
                      widget.userData['name']?.toString() ?? 'Admin SMKN 74',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'NIP: ${widget.userData['nis_nip'] ?? '-'}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xEEFFFFFF),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
