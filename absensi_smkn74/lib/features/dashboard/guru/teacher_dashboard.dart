// lib/screens/teacher/teacher_dashboard_screen.dart
import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dio/dio.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/network/api_service.dart';
import '../../auth/login_screen.dart';
import '../../attendance/scan_qr_screen.dart';
import 'widgets/teacher_settings_screen.dart';
import '../../../core/utils/picket_report_generator.dart';
import 'teacher_subject_attendance_screen.dart';
import '../piket/picket_pending_leave_card.dart';

class TeacherDashboardScreen extends StatefulWidget {
  final Map<String, dynamic> teacherData;

  const TeacherDashboardScreen({super.key, required this.teacherData});

  @override
  State<TeacherDashboardScreen> createState() => _TeacherDashboardScreenState();
}

class _TeacherDashboardScreenState extends State<TeacherDashboardScreen>
    with SingleTickerProviderStateMixin {
  final ApiService _apiService = ApiService();
  String? _avatarUrl;
  bool _isLoadingClasses = true;
  bool _isLoadingList = false;

  List<dynamic> _classList = [];
  String? _selectedClassId;
  String? _selectedClassName;

  List<dynamic> _attendanceList = [];
  Map<String, dynamic> _dashboardData = {};
  String _errorMessage = '';

  DateTime _selectedDate = DateTime.now();
  String _selectedPeriodType = 'daily'; // 'daily', 'weekly', 'monthly'

  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _avatarUrl = widget.teacherData['avatar_url']?.toString();
    _fetchClasses();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _updateAvatar(String newAvatarUrl) {
    if (!mounted) return;
    setState(() {
      _avatarUrl = newAvatarUrl;
      widget.teacherData['avatar_url'] = newAvatarUrl;
    });
  }

  Future<void> _fetchClasses() async {
    try {
      final dio = DioClient().dio;
      final response = await dio.get('/teacher/classes'); 
      if (response.data['success'] == true) {
        final List<dynamic> classes = response.data['data'] ?? [];
        if (!mounted) return;
        setState(() {
          _classList = classes;
          if (_classList.isNotEmpty) {
            final defaultClass = _classList.firstWhere(
              (c) => c['id'].toString() == '6',
              orElse: () => _classList[0],
            );
            _selectedClassId = defaultClass['id'].toString();
            _selectedClassName = defaultClass['name'] ?? '-';
            _fetchAttendanceData();
          }
          _isLoadingClasses = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _classList = [
          {'id': 2, 'name': 'X Seni Musik'},
          {'id': 3, 'name': 'X Seni Tari'},
          {'id': 4, 'name': 'X Seni Karawitan'},
          {'id': 5, 'name': 'X Seni Teater'},
          {'id': 6, 'name': 'XI Seni Musik'},
          {'id': 7, 'name': 'XI Seni Tari'},
          {'id': 8, 'name': 'XI Seni Karawitan'},
          {'id': 9, 'name': 'XI Seni Teater'},
        ];
        _selectedClassId = '6';
        _selectedClassName = 'XI Seni Musik';
        _isLoadingClasses = false;
      });
      _fetchAttendanceData();
      debugPrint('Error fetch classes: $e');
    }
  }

  Future<void> _fetchAttendanceData() async {
    if (_selectedClassId == null) return;

    setState(() {
      _isLoadingList = true;
      _errorMessage = '';
    });

    try {
      final dio = DioClient().dio;
      final formattedDate =
          "${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}";

      final periodTypeApi = _selectedPeriodType == 'weekly' ? 'weekly' : (_selectedPeriodType == 'monthly' ? 'monthly' : 'daily');

      Response response;
      try {
        response = await dio.get(
          '/teacher/attendance-recap-by-class',
          queryParameters: {
            'class_id': _selectedClassId,
            'type': periodTypeApi,
            'date': formattedDate,
            '_t': DateTime.now().millisecondsSinceEpoch,
          },
        );
      } catch (_) {
        response = await dio.get(
          '/api/v1/teacher/attendance-recap-by-class',
          queryParameters: {
            'class_id': _selectedClassId,
            'type': periodTypeApi,
            'date': formattedDate,
            '_t': DateTime.now().millisecondsSinceEpoch,
          },
        );
      }

      final picketDataResult = await _apiService.getPicketDailyMonitoring(formattedDate);

      dynamic data = response.data;
      if (data is String) {
        try {
          data = jsonDecode(data);
        } catch (_) {}
      }

      if (data is Map && data['success'] == true) {
        final rawList = data['data'];
        if (!mounted) return;
        setState(() {
          _dashboardData = picketDataResult;
          if (rawList is List) {
            final List<Map<String, dynamic>> mappedList = rawList
                .map((e) => e is Map ? Map<String, dynamic>.from(e) : <String, dynamic>{})
                .toList();

            // 🔥 AGREGASI MUTLAK: Mencegah duplikat dengan mengelompokkan berdasarkan user_id/nisn
            final Map<String, Map<String, dynamic>> aggregatedMap = {};

            for (var item in mappedList) {
              final String userId = (item['user_id'] ?? item['student_id'] ?? '').toString();
              final String nisn = (item['nisn'] ?? item['nis_nip'] ?? '').toString().trim();
              final String name = (item['student_name'] ?? 'Siswa').toString().trim();

              final String uniqueKey = userId.isNotEmpty ? userId : (nisn.isNotEmpty ? nisn : name.toLowerCase());

              final int hadir = int.tryParse(item['total_hadir']?.toString() ?? '0') ?? 0;
              final int izin = int.tryParse(item['total_izin']?.toString() ?? '0') ?? 0;
              final int sakit = int.tryParse(item['total_sakit']?.toString() ?? '0') ?? 0;
              
              final int alfa = int.tryParse(
                (item['total_alfa'] ?? item['alfa'])?.toString() ?? '0'
              ) ?? 0;

              if (aggregatedMap.containsKey(uniqueKey)) {
                aggregatedMap[uniqueKey]!['total_hadir'] = (aggregatedMap[uniqueKey]!['total_hadir'] as int) + hadir;
                aggregatedMap[uniqueKey]!['total_izin'] = (aggregatedMap[uniqueKey]!['total_izin'] as int) + izin;
                aggregatedMap[uniqueKey]!['total_sakit'] = (aggregatedMap[uniqueKey]!['total_sakit'] as int) + sakit;
                aggregatedMap[uniqueKey]!['total_alfa'] = (aggregatedMap[uniqueKey]!['total_alfa'] as int) + alfa;
              } else {
                aggregatedMap[uniqueKey] = {
                  'user_id': userId,
                  'student_id': userId,
                  'nisn': nisn.isNotEmpty ? nisn : '-',
                  'student_name': name,
                  'status': item['status'] ?? 'belum absen',
                  'jam_masuk': item['jam_masuk'] ?? item['check_in_time'] ?? '-',
                  'jam_keluar': item['jam_keluar'] ?? item['check_out_time'] ?? '-',
                  'notes': item['notes'] ?? item['keterangan'] ?? '-',
                  'total_hadir': hadir,
                  'total_izin': izin,
                  'total_sakit': sakit,
                  'total_alfa': alfa,
                };
              }
            }

            _attendanceList = aggregatedMap.values.toList();

            // Urutkan abjad berdasarkan nama siswa
            _attendanceList.sort((a, b) {
              final nameA = (a['student_name'] ?? '').toString().toLowerCase();
              final nameB = (b['student_name'] ?? '').toString().toLowerCase();
              return nameA.compareTo(nameB);
            });

          } else {
            _attendanceList = [];
          }
          _isLoadingList = false;
        });
      } else {
        final msg = (data is Map)
            ? (data['message']?.toString() ?? 'Tidak ada data kehadiran.')
            : 'Tidak ada data kehadiran untuk kelas ini.';
        if (!mounted) return;
        setState(() {
          _attendanceList = [];
          _dashboardData = picketDataResult;
          _isLoadingList = false;
          _errorMessage = msg;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _attendanceList = [];
        _isLoadingList = false;
        _errorMessage = 'Gagal memuat data kehadiran ($e).';
      });
      debugPrint('Error fetch attendance recap: $e');
    }
  }

  Future<void> _updatePermitStatus(dynamic permitId, String status) async {
    final parsedPermitId = int.tryParse(permitId?.toString() ?? '');
    if (parsedPermitId == null) return;

    setState(() => _isLoadingList = true);
    await _apiService.updateLeavePermitStatus(parsedPermitId, status);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            status == 'approved'
                ? 'Pengajuan izin berhasil Disetujui!'
                : 'Pengajuan izin berhasil Ditolak!',
          ),
          backgroundColor: status == 'approved' ? Colors.green : Colors.red,
        ),
      );
      await _fetchAttendanceData();
    }
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2025),
      lastDate: DateTime(2030),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
      _fetchAttendanceData();
    }
  }

  Future<void> _openScanner({bool isCheckOut = false}) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ScanQrScreen(
          userData: widget.teacherData,
          isCheckOut: isCheckOut,
        ),
      ),
    );
    if (result == true || mounted) {
      _fetchAttendanceData();
    }
  }

  void _logout(BuildContext context) async {
    final navigator = Navigator.of(context);
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    if (!mounted) return;
    navigator.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final String teacherName = widget.teacherData['name'] ?? 'Bapak/Ibu Guru';
    final String teacherNip = widget.teacherData['nis_nip'] ?? widget.teacherData['nip'] ?? '-';
    final String teacherMajor = widget.teacherData['major'] ?? 'Dewan Guru / Pengajar';
    final formattedDateStr = "${_selectedDate.day}-${_selectedDate.month}-${_selectedDate.year}";

    final List leavesList = _dashboardData['leaves_list'] ?? [];
    final pendingLeavesList = leavesList.where((item) {
      final status = item['status']?.toString().toLowerCase() ?? '';
      return status == 'pending';
    }).toList();

    final filteredLeaves = pendingLeavesList.where((item) {
      final className = (item['class_name']?.toString() ?? '').trim().toLowerCase();
      final selected = (_selectedClassName ?? '').trim().toLowerCase();
      return className == selected || selected.contains(className) || className.contains(selected);
    }).toList();

    final List<Map<String, dynamic>> formattedListForPdf = _attendanceList.map((item) {
      final rawStatus = (item['status'] ?? '').toString().toLowerCase().trim();
      String resolvedStatus = 'belum absen';
      if (_selectedPeriodType == 'daily') {
        resolvedStatus = rawStatus.isNotEmpty ? rawStatus : 'belum absen';
      } else {
        final int hadirCount = int.tryParse(item['total_hadir']?.toString() ?? '0') ?? 0;
        final int izinCount = int.tryParse(item['total_izin']?.toString() ?? '0') ?? 0;
        final int sakitCount = int.tryParse(item['total_sakit']?.toString() ?? '0') ?? 0;
        final int alfaCount = int.tryParse(item['total_alfa']?.toString() ?? '0') ?? 0;

        if (hadirCount > 0) {
          resolvedStatus = 'hadir';
        } else if (izinCount > 0) {
          resolvedStatus = 'izin';
        } else if (sakitCount > 0) {
          resolvedStatus = 'sakit';
        } else if (alfaCount > 0) {
          resolvedStatus = 'alpha';
        } else {
          resolvedStatus = 'belum absen';
        }
      }

      return {
        'student_name': item['student_name'] ?? 'Siswa',
        'nis_nip': item['nisn'] ?? '-',
        'status': resolvedStatus,
        'jam_masuk': item['jam_masuk'] ?? item['check_in_time'] ?? '-',
        'jam_keluar': item['jam_keluar'] ?? item['check_out_time'] ?? '-',
        'notes': item['notes'] ?? item['keterangan'] ?? '-',
        'total_hadir': int.tryParse(item['total_hadir']?.toString() ?? '0') ?? 0,
        'total_izin': int.tryParse(item['total_izin']?.toString() ?? '0') ?? 0,
        'total_sakit': int.tryParse(item['total_sakit']?.toString() ?? '0') ?? 0,
        'total_alfa': int.tryParse(item['total_alfa']?.toString() ?? '0') ?? 0,
      };
    }).toList();

    String periodLabelIndo = 'Harian';
    if (_selectedPeriodType == 'weekly') periodLabelIndo = 'Mingguan';
    if (_selectedPeriodType == 'monthly') periodLabelIndo = 'Bulanan';

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text(
          'Dashboard Guru - SMKN 74',
          style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
        ),
        backgroundColor: const Color(0xFF1E3A8A),
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.cyanAccent,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.cyanAccent,
          tabs: const [
            Tab(
              icon: Icon(Icons.dashboard_rounded, size: 20),
              text: 'Monitoring Kehadiran',
            ),
            Tab(
              icon: Icon(Icons.mark_email_unread_rounded, size: 20),
              text: 'Periksa Izin/Sakit',
            ),
          ],
        ),
      ),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            UserAccountsDrawerHeader(
              decoration: const BoxDecoration(color: Color(0xFF1E3A8A)),
              accountName: Text(teacherName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              accountEmail: Text('NIP: $teacherNip'),
              currentAccountPicture: CircleAvatar(
                backgroundColor: Colors.white,
                backgroundImage: (_avatarUrl != null && _avatarUrl!.isNotEmpty)
                    ? (_avatarUrl!.startsWith('http')
                        ? NetworkImage(_avatarUrl!) as ImageProvider
                        : FileImage(File(_avatarUrl!)))
                    : null,
                child: (_avatarUrl == null || _avatarUrl!.isEmpty)
                    ? const Icon(Icons.person, size: 40, color: Color(0xFF1E3A8A))
                    : null,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.dashboard_rounded, color: Color(0xFF1E3A8A)),
              title: const Text('Dashboard Utama'),
              onTap: () => Navigator.pop(context),
            ),
            ListTile(
              leading: const Icon(Icons.menu_book_rounded, color: Color(0xFF7C3AED)),
              title: const Text('Absen Mapel (Presensi KBM)'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TeacherSubjectAttendanceScreen(teacherData: widget.teacherData),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.qr_code_scanner_rounded, color: Color(0xFF1E3A8A)),
              title: const Text('Scan Absen Masuk Siswa'),
              onTap: () {
                Navigator.pop(context);
                _openScanner(isCheckOut: false);
              },
            ),
            ListTile(
              leading: const Icon(Icons.logout_rounded, color: Colors.orange),
              title: const Text('Scan Absen Keluar Siswa'),
              onTap: () {
                Navigator.pop(context);
                _openScanner(isCheckOut: true);
              },
            ),
            ListTile(
              leading: const Icon(Icons.settings_rounded, color: Color(0xFF1E3A8A)),
              title: const Text('Pengaturan Akun'),
              onTap: () async {
                Navigator.pop(context);
                final updatedTeacherData = await Navigator.push<Map<String, dynamic>>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TeacherSettingsScreen(teacherData: widget.teacherData),
                  ),
                );
                if (updatedTeacherData != null && mounted) {
                  final newAvatar = updatedTeacherData['avatar_url']?.toString();
                  if (newAvatar != null && newAvatar.isNotEmpty) {
                    _updateAvatar(newAvatar);
                  }
                }
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout_rounded, color: Colors.red),
              title: const Text('Keluar / Logout', style: TextStyle(color: Colors.red)),
              onTap: () => _logout(context),
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // ================= TAB 1: MONITORING KEHADIRAN =================
          RefreshIndicator(
            onRefresh: () async {
              if (_selectedClassId != null) {
                await _fetchAttendanceData();
              }
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF2563EB), Color(0xFF1D4ED8), Color(0xFF1E40AF)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 75,
                          height: 75,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                            color: Colors.white,
                            image: (_avatarUrl != null && _avatarUrl!.isNotEmpty)
                                ? DecorationImage(
                                    image: _avatarUrl!.startsWith('http')
                                        ? NetworkImage(_avatarUrl!) as ImageProvider
                                        : FileImage(File(_avatarUrl!)),
                                    fit: BoxFit.cover,
                                  )
                                : null,
                          ),
                          child: (_avatarUrl == null || _avatarUrl!.isEmpty)
                              ? const Icon(Icons.person, size: 40, color: Color(0xFF1E3A8A))
                              : null,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                teacherName,
                                style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text('NIP: $teacherNip', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  teacherMajor,
                                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w500),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Aksi Absensi Siswa (Scan QR)',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => _openScanner(isCheckOut: false),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF1E3A8A), Color(0xFF2563EB)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF1E3A8A).withValues(alpha: 0.25),
                                  blurRadius: 8,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: const Column(
                              children: [
                                Icon(Icons.qr_code_scanner_rounded, size: 30, color: Colors.white),
                                SizedBox(height: 8),
                                Text(
                                  'Absen Masuk',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                                ),
                                SizedBox(height: 3),
                                Text(
                                  'Scan kehadiran siswa',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: Colors.white70, fontSize: 10.5),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => _openScanner(isCheckOut: true),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Colors.orange.shade800, Colors.deepOrange.shade600],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.orange.withValues(alpha: 0.25),
                                  blurRadius: 8,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: const Column(
                              children: [
                                Icon(Icons.logout_rounded, size: 30, color: Colors.white),
                                SizedBox(height: 8),
                                Text(
                                  'Absen Keluar',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                                ),
                                SizedBox(height: 3),
                                Text(
                                  'Pulang (15.00-17.00)',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: Colors.white70, fontSize: 10.5),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => TeacherSubjectAttendanceScreen(teacherData: widget.teacherData),
                        ),
                      );
                    },
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF7C3AED), Color(0xFF6D28D9)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF7C3AED).withValues(alpha: 0.25),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.menu_book_rounded, size: 22, color: Colors.white),
                          SizedBox(width: 10),
                          Text(
                            'Absen Mapel',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          SizedBox(width: 6),
                          Text(
                            '– Absen kehadiran per mata pelajaran',
                            style: TextStyle(color: Colors.white70, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'Pilih Kelas & Periode Rekap',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: _isLoadingClasses
                        ? const Padding(
                            padding: EdgeInsets.all(12.0),
                            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                          )
                        : DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _selectedClassId,
                              isExpanded: true,
                              hint: const Text('Pilih Kelas'),
                              items: _classList.map((cls) {
                                return DropdownMenuItem<String>(
                                  value: cls['id'].toString(),
                                  child: Text(cls['name'] ?? '-'),
                                );
                              }).toList(),
                              onChanged: (String? newId) {
                                if (newId != null) {
                                  setState(() {
                                    _selectedClassId = newId;
                                    final selectedObj = _classList.firstWhere(
                                      (cls) => cls['id'].toString() == newId,
                                      orElse: () => null,
                                    );
                                    if (selectedObj != null) {
                                      _selectedClassName = selectedObj['name'];
                                    }
                                  });
                                  _fetchAttendanceData();
                                }
                              },
                            ),
                          ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey.shade300),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _selectedPeriodType,
                              isExpanded: true,
                              items: const [
                                DropdownMenuItem(value: 'daily', child: Text('Harian', style: TextStyle(fontSize: 13))),
                                DropdownMenuItem(value: 'weekly', child: Text('Mingguan', style: TextStyle(fontSize: 13))),
                                DropdownMenuItem(value: 'monthly', child: Text('Bulanan', style: TextStyle(fontSize: 13))),
                              ],
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _selectedPeriodType = val);
                                  _fetchAttendanceData();
                                }
                              },
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _selectDate(context),
                          icon: const Icon(Icons.calendar_today, size: 16),
                          label: Text(formattedDateStr, style: const TextStyle(fontSize: 12)),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            side: BorderSide(color: Colors.grey.shade300),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Rekap ($periodLabelIndo): ${_selectedClassName ?? "-"}',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ElevatedButton.icon(
                        onPressed: () {
                          PicketReportGenerator.showPdfActionModal(
                            context,
                            formattedListForPdf,
                            _selectedClassName ?? 'Kelas',
                            _selectedDate,
                            periodLabelIndo,
                          );
                        },
                        icon: const Icon(Icons.picture_as_pdf, size: 14, color: Colors.white),
                        label: Text('PDF $periodLabelIndo', style: const TextStyle(color: Colors.white, fontSize: 11)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0F172A),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          decoration: const BoxDecoration(
                            color: Color(0xFF0F172A),
                            borderRadius: BorderRadius.only(
                              topLeft: Radius.circular(12),
                              topRight: Radius.circular(12),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('No', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                              const Expanded(
                                child: Padding(
                                  padding: EdgeInsets.only(left: 12.0),
                                  child: Text('Nama Siswa', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                ),
                              ),
                              Text(
                                _selectedPeriodType == 'daily' ? 'Status Kehadiran' : 'H / I / S / A',
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        _isLoadingList
                            ? const Padding(
                                padding: EdgeInsets.all(30.0),
                                child: Center(child: CircularProgressIndicator()),
                              )
                            : _attendanceList.isEmpty
                                ? Padding(
                                    padding: const EdgeInsets.all(30.0),
                                    child: Center(
                                      child: Text(
                                        _errorMessage.isNotEmpty ? _errorMessage : 'Tidak ada data siswa pada kelas ini.',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(color: Colors.grey),
                                      ),
                                    ),
                                  )
                                : ListView.builder(
                                    shrinkWrap: true,
                                    physics: const NeverScrollableScrollPhysics(),
                                    itemCount: _attendanceList.length,
                                    itemBuilder: (context, index) {
                                      final item = _attendanceList[index];
                                      final String name = item['student_name'] ?? 'Siswa';
                                      final String nis = (item['nisn'] ?? item['nis_nip'] ?? '-').toString();

                                      return Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                        decoration: BoxDecoration(
                                          border: Border(bottom: BorderSide(color: Colors.grey.shade100)),
                                        ),
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text('${index + 1}', style: const TextStyle(fontWeight: FontWeight.w500)),
                                            Expanded(
                                              child: Padding(
                                                padding: const EdgeInsets.symmetric(horizontal: 12.0),
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      name,
                                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                                    ),
                                                    Text(
                                                      'NIS: $nis',
                                                      style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                            _selectedPeriodType == 'daily'
                                                ? _buildDailyStatusBadge(item)
                                                : _buildPeriodicCountBadge(item),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ================= TAB 2: PERIKSA IZIN / SAKIT =================
          RefreshIndicator(
            onRefresh: _fetchAttendanceData,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Pemeriksaan Izin/Sakit: ${_selectedClassName ?? "-"}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Daftar pengajuan pending khusus hari ini:',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
                const SizedBox(height: 16),
                filteredLeaves.isEmpty
                    ? const Card(
                        elevation: 0,
                        child: Padding(
                          padding: EdgeInsets.all(30),
                          child: Center(
                            child: Text(
                              'Tidak ada pengajuan izin atau sakit yang pending untuk kelas ini.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.grey,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: filteredLeaves.length,
                        itemBuilder: (context, index) {
                          return PicketPendingLeaveCard(
                            permit: filteredLeaves[index],
                            selectedDate: _selectedDate,
                            onStatusUpdate: _updatePermitStatus,
                          );
                        },
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDailyStatusBadge(Map<String, dynamic> item) {
    final rawStatus = (item['status'] ?? 'belum absen').toString().toLowerCase().trim();
    final jamMasuk = (item['jam_masuk'] ?? item['check_in_time'] ?? '-').toString().trim();
    final jamKeluar = (item['jam_keluar'] ?? item['check_out_time'] ?? '-').toString().trim();
    final notes = (item['notes'] ?? item['keterangan'] ?? '').toString().trim();

    Color bgColor;
    Color textColor;
    String label;
    IconData icon;

    if (rawStatus == 'hadir') {
      bgColor = Colors.green.shade50;
      textColor = Colors.green.shade700;
      label = 'Hadir';
      icon = Icons.check_circle_rounded;
    } else if (rawStatus == 'alpha' || rawStatus == 'alfa') {
      bgColor = Colors.red.shade50;
      textColor = Colors.red.shade700;
      label = 'Alfa';
      icon = Icons.cancel_rounded;
    } else if (rawStatus == 'izin') {
      bgColor = Colors.blue.shade50;
      textColor = Colors.blue.shade700;
      label = 'Izin';
      icon = Icons.assignment_rounded;
    } else if (rawStatus == 'sakit') {
      bgColor = Colors.orange.shade50;
      textColor = Colors.orange.shade800;
      label = 'Sakit';
      icon = Icons.sick_rounded;
    } else {
      bgColor = Colors.grey.shade100;
      textColor = Colors.grey.shade600;
      label = 'Belum Absen';
      icon = Icons.schedule_rounded;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: textColor.withValues(alpha: 0.3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 12, color: textColor),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),
            ],
          ),
        ),
        if (jamMasuk != '-' && jamMasuk.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              jamKeluar != '-' && jamKeluar.isNotEmpty
                  ? 'In: $jamMasuk - Out: $jamKeluar'
                  : 'Masuk: $jamMasuk WIB',
              style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
            ),
          )
        else if (notes.isNotEmpty && notes != '-' && notes != 'Tanpa Keterangan')
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              notes,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
            ),
          ),
      ],
    );
  }

  Widget _buildPeriodicCountBadge(Map<String, dynamic> item) {
    final int hadir = int.tryParse(item['total_hadir']?.toString() ?? '0') ?? 0;
    final int izin = int.tryParse(item['total_izin']?.toString() ?? '0') ?? 0;
    final int sakit = int.tryParse(item['total_sakit']?.toString() ?? '0') ?? 0;
    final int alfa = int.tryParse(item['total_alfa']?.toString() ?? '0') ?? 0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Text(
        '$hadir H • $izin I • $sakit S • $alfa A',
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF1E293B)),
      ),
    );
  }
}