// lib/screens/picket/picket_dashboard_screen.dart
import 'dart:async';

import 'package:flutter/material.dart';
import '../../../core/network/api_service.dart';
import '../../auth/login_screen.dart';
import 'picket_profile_card.dart';
import 'picket_stat_grid.dart';
import 'picket_attendance_table.dart';
import 'picket_pending_leave_card.dart';
import 'picket_pdf_helper.dart';

class PicketDashboardScreen extends StatefulWidget {
  final Map<String, dynamic> userData;

  const PicketDashboardScreen({super.key, required this.userData});

  @override
  State<PicketDashboardScreen> createState() => _PicketDashboardScreenState();
}

class _PicketDashboardScreenState extends State<PicketDashboardScreen>
    with SingleTickerProviderStateMixin {
  final ApiService _apiService = ApiService();
  bool _isLoading = true;
  Map<String, dynamic> _picketData = {};
  List<Map<String, dynamic>> _recapList = [];

  DateTime _selectedDate = DateTime.now();
  String _selectedPeriodType = 'harian'; // 'harian', 'mingguan', 'bulanan'

  late TabController _tabController;
  late Timer _refreshTimer;
  List<Map<String, dynamic>> _classesList = [];
  Map<String, dynamic>? _selectedClassFilter;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadClasses();
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _fetchData(showLoading: false),
    );
  }

  @override
  void dispose() {
    _refreshTimer.cancel();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadClasses() async {
    final classes = await _apiService.getAllClasses();
    if (!mounted) return;

    final loadedClasses = classes
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .where((item) => item['id'] != null && item['name'] != null)
        .toList();

    setState(() {
      _classesList = loadedClasses;
      _selectedClassFilter = loadedClasses.isEmpty ? null : loadedClasses.first;
    });
    await _fetchData();
  }

  int? get _selectedClassId =>
      int.tryParse(_selectedClassFilter?['id']?.toString() ?? '');

  Future<void> _fetchData({bool showLoading = true}) async {
    if (showLoading && mounted) {
      setState(() => _isLoading = true);
    }
    final formattedDate =
        "${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}";

    final periodType = switch (_selectedPeriodType) {
      'mingguan' => 'weekly',
      'bulanan' => 'monthly',
      _ => 'daily',
    };

    final results = await Future.wait([
      _apiService.getPicketDailyMonitoring(formattedDate),
      if (_selectedClassId != null)
        _apiService.getClassAttendanceReport(
          classId: _selectedClassId!,
          type: periodType,
          date: formattedDate,
        )
      else
        Future.value(<Map<String, dynamic>>[]),
    ]);

    if (mounted) {
      final rawList = (results[1] as List<Map<String, dynamic>>);
      
      // 🔥 Filter Unik Anti-Duplikat Berbasis user_id & NISN
      final seen = <String>{};
      final uniqueRawList = rawList.where((item) {
        final userId = item['student_id']?.toString() ?? item['user_id']?.toString() ?? '';
        final nisn = item['nisn']?.toString() ?? item['nis_nip']?.toString() ?? '';
        final uniqueKey = '${userId}_${nisn}';
        
        if (seen.contains(uniqueKey)) {
          return false; // Abaikan data duplikat
        } else {
          seen.add(uniqueKey);
          return true;
        }
      }).toList();

      final recapRows = uniqueRawList
          .map(_normalizeRecapRow)
          .toList()
        ..sort(
          (a, b) =>
              (a['student_name'] ?? '').toString().toLowerCase().compareTo(
                (b['student_name'] ?? '').toString().toLowerCase(),
              ),
        );
        
      setState(() {
        _picketData = results[0] as Map<String, dynamic>;
        _recapList = recapRows;
        _isLoading = false;
      });
    }
  }

  Map<String, dynamic> _normalizeRecapRow(Map<String, dynamic> row) {
    final normalized = Map<String, dynamic>.from(row);
    normalized['nis_nip'] = row['nis_nip'] ?? row['nisn'] ?? row['nis'] ?? '-';
    normalized['jam_masuk'] = row['jam_masuk'] ?? row['check_in_time'] ?? '-';
    normalized['check_in_time'] =
        row['check_in_time'] ?? row['jam_masuk'] ?? '-';
    normalized['jam_keluar'] =
        row['jam_keluar'] ?? row['check_out_time'] ?? '-';
    normalized['check_out_time'] =
        row['check_out_time'] ?? row['jam_keluar'] ?? '-';
    normalized['keterangan'] = row['keterangan'] ?? row['notes'] ?? '-';
    normalized['notes'] = row['notes'] ?? row['keterangan'] ?? '-';
    normalized['h'] = _toInt(row['total_hadir'] ?? row['hadir']);
    normalized['i'] = _toInt(row['total_izin'] ?? row['izin']);
    normalized['s'] = _toInt(row['total_sakit'] ?? row['sakit']);
    normalized['a'] = _toInt(
      row['total_alfa'] ?? row['total_alpha'] ?? row['alfa'],
    );
    return normalized;
  }

  int _toInt(dynamic value) =>
      value is num ? value.toInt() : int.tryParse(value?.toString() ?? '') ?? 0;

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
      _fetchData();
    }
  }

  Future<void> _updatePermitStatus(dynamic permitId, String status) async {
    final parsedPermitId = int.tryParse(permitId?.toString() ?? '');

    if (parsedPermitId == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ID izin tidak valid.'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    setState(() => _isLoading = true);
    final success = await _apiService.updateLeavePermitStatus(
      parsedPermitId,
      status,
    );

    if (mounted) {
      if (success) {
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
        await _fetchData();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal memperbarui status izin.'),
            backgroundColor: Colors.red,
          ),
        );
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handlePdfReport(List<Map<String, dynamic>> listByClass) async {
    try {
      final String className = _selectedClassFilter?['name']?.toString() ?? '';
      final periodType = switch (_selectedPeriodType) {
        'mingguan' => 'Mingguan',
        'bulanan' => 'Bulanan',
        _ => 'Harian',
      };

      PicketPdfHelper.showPdfActionModal(
        context,
        listByClass,
        className,
        _selectedDate,
        periodType: periodType,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memuat laporan PDF: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _logout(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Konfirmasi Logout'),
        content: const Text('Keluar dari Akun Guru Piket?'),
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
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (route) => false,
              );
            },
            child: const Text('Keluar', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  String _getMonthName(int month) {
    const months = [
      '',
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];
    return months[month];
  }

  @override
  Widget build(BuildContext context) {
    final List leavesList = _picketData['leaves_list'] ?? [];

    DateTime startDate;
    DateTime endDate;

    if (_selectedPeriodType == 'harian') {
      startDate = _selectedDate;
      endDate = _selectedDate;
    } else if (_selectedPeriodType == 'mingguan') {
      startDate = _selectedDate.subtract(
        Duration(days: _selectedDate.weekday - 1),
      );
      endDate = startDate.add(const Duration(days: 4));
    } else {
      startDate = DateTime(_selectedDate.year, _selectedDate.month, 1);
      endDate = DateTime(_selectedDate.year, _selectedDate.month + 1, 0);
    }

    final selectedClassNameStr =
        _selectedClassFilter?['name']?.toString() ?? 'Tidak ada kelas';
    final listByClass = _recapList;
    final isDaily = _selectedPeriodType == 'harian';
    final listHadir = listByClass
        .where(
          (item) => isDaily
              ? item['status']?.toString().toLowerCase() == 'hadir'
              : _toInt(item['h']) > 0,
        )
        .toList();
    final listIzin = listByClass
        .where(
          (item) => isDaily
              ? item['status']?.toString().toLowerCase() == 'izin'
              : _toInt(item['i']) > 0,
        )
        .toList();
    final listSakit = listByClass
        .where(
          (item) => isDaily
              ? item['status']?.toString().toLowerCase() == 'sakit'
              : _toInt(item['s']) > 0,
        )
        .toList();
    final listAlfa = listByClass
        .where(
          (item) => isDaily
              ? const [
                  'alfa',
                  'alpha',
                ].contains(item['status']?.toString().toLowerCase())
              : _toInt(item['a']) > 0,
        )
        .toList();

    final pendingLeavesList = leavesList.where((item) {
      final status = item['status']?.toString().toLowerCase() ?? '';
      return status == 'pending';
    }).toList();

    final filteredLeaves = pendingLeavesList.where((item) {
      final className = (item['class_name']?.toString() ?? '')
          .trim()
          .toLowerCase();
      final selected = selectedClassNameStr.trim().toLowerCase();
      return className == selected ||
          selected.contains(className) ||
          className.contains(selected);
    }).toList();

    String formattedDateDisplay = '';
    if (_selectedPeriodType == 'harian') {
      formattedDateDisplay =
          "${_selectedDate.day}-${_selectedDate.month}-${_selectedDate.year}";
    } else if (_selectedPeriodType == 'mingguan') {
      formattedDateDisplay =
          "${startDate.day} ${_getMonthName(startDate.month)} - ${endDate.day} ${_getMonthName(endDate.month)} ${endDate.year}";
    } else {
      formattedDateDisplay =
          "${_getMonthName(_selectedDate.month)} ${_selectedDate.year}";
    }

    String periodLabelTitleIndo = 'HARIAN';
    if (_selectedPeriodType == 'mingguan') periodLabelTitleIndo = 'MINGGUAN';
    if (_selectedPeriodType == 'bulanan') periodLabelTitleIndo = 'BULANAN';

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        title: const Text(
          'Dashboard Guru Piket',
          style: TextStyle(color: Colors.white, fontSize: 18),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.redAccent),
            tooltip: 'Logout',
            onPressed: () => _logout(context),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.cyanAccent,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.cyanAccent,
          tabs: const [
            Tab(
              icon: Icon(Icons.analytics_rounded),
              text: 'Monitoring Kehadiran',
            ),
            Tab(
              icon: Icon(Icons.mark_email_unread_rounded),
              text: 'Periksa Izin/Sakit',
            ),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                RefreshIndicator(
                  onRefresh: _fetchData,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        PicketProfileCard(
                          userData: widget.userData,
                          formattedDate:
                              "${_selectedDate.day}-${_selectedDate.month}-${_selectedDate.year}",
                        ),
                        const SizedBox(height: 20),

                        const Text(
                          'Pilih Kelas & Periode Rekap',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.grey.shade300),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<Map<String, dynamic>>(
                              value: _selectedClassFilter,
                              isExpanded: true,
                              hint: const Text('Tidak ada kelas tersedia'),
                              items: _classesList.map((
                                Map<String, dynamic> classItem,
                              ) {
                                return DropdownMenuItem<Map<String, dynamic>>(
                                  value: classItem,
                                  child: Text(
                                    classItem['name'],
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                );
                              }).toList(),
                              onChanged: (Map<String, dynamic>? newValue) {
                                if (newValue != null) {
                                  setState(() {
                                    _selectedClassFilter = newValue;
                                  });
                                  _fetchData();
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
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: Colors.grey.shade300,
                                  ),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: _selectedPeriodType,
                                    isExpanded: true,
                                    items: const [
                                      DropdownMenuItem(
                                        value: 'harian',
                                        child: Text(
                                          'Harian',
                                          style: TextStyle(fontSize: 13),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'mingguan',
                                        child: Text(
                                          'Mingguan',
                                          style: TextStyle(fontSize: 13),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'bulanan',
                                        child: Text(
                                          'Bulanan',
                                          style: TextStyle(fontSize: 13),
                                        ),
                                      ),
                                    ],
                                    onChanged: (val) {
                                      if (val != null) {
                                        setState(
                                          () => _selectedPeriodType = val,
                                        );
                                        _fetchData();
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
                                icon: const Icon(
                                  Icons.calendar_today,
                                  size: 16,
                                ),
                                label: Text(
                                  "${_selectedDate.day}-${_selectedDate.month}-${_selectedDate.year}",
                                  style: const TextStyle(fontSize: 12),
                                ),
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  side: BorderSide(color: Colors.grey.shade300),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),

                        PicketStatGrid(
                          selectedClass: selectedClassNameStr,
                          periodType: _selectedPeriodType,
                          listHadir: listHadir,
                          listIzin: listIzin,
                          listSakit: listSakit,
                          listAlfa: listAlfa,
                          formattedPeriod: formattedDateDisplay,
                        ),
                        const SizedBox(height: 24),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Rekap Absen ($periodLabelTitleIndo): $selectedClassNameStr',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            ),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0F172A),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                textStyle: const TextStyle(fontSize: 11),
                              ),
                              onPressed: () => _handlePdfReport(listByClass),
                              icon: const Icon(Icons.picture_as_pdf, size: 14),
                              label: Text(
                                'PDF ${_selectedPeriodType[0].toUpperCase()}${_selectedPeriodType.substring(1)}',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        PicketAttendanceTable(
                          selectedClass: selectedClassNameStr,
                          formattedDate: formattedDateDisplay,
                          periodType: _selectedPeriodType,
                          listByClass: listByClass,
                        ),
                      ],
                    ),
                  ),
                ),

                RefreshIndicator(
                  onRefresh: _fetchData,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(
                        'Pemeriksaan Izin/Sakit: $selectedClassNameStr',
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
}