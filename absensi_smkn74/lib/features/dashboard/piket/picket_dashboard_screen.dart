import 'package:flutter/material.dart';
import '../../../core/network/api_service.dart';
import '../../auth/login_screen.dart';
import 'picket_profile_card.dart';
import 'picket_stat_grid.dart';
import 'picket_attendance_table.dart';
import 'picket_pending_leave_card.dart';
import '../../../core/utils/picket_report_generator.dart';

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
  
  DateTime _selectedDate = DateTime.now();
  String _selectedPeriodType = 'harian'; // 'harian', 'mingguan', 'bulanan'

  late TabController _tabController;

  final List<Map<String, dynamic>> _classesList = [
    {'id': 1, 'name': 'X Seni Musik'},
    {'id': 2, 'name': 'X Seni Tari'},
    {'id': 3, 'name': 'X Seni Karawitan'},
    {'id': 4, 'name': 'X Seni Teater'},
    {'id': 5, 'name': 'XI Seni Musik'},
    {'id': 6, 'name': 'XI Seni Tari'},
    {'id': 7, 'name': 'XI Seni Karawitan'},
    {'id': 8, 'name': 'XI Seni Teater'},
  ];

  late Map<String, dynamic> _selectedClassFilter;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _selectedClassFilter = _classesList.first;
    _fetchData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _fetchData() async {
    setState(() => _isLoading = true);
    final formattedDate =
        "${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}";

    final data = await _apiService.getPicketDailyMonitoring(formattedDate);
    if (mounted) {
      setState(() {
        _picketData = data;
        _isLoading = false;
      });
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
    final success = await _apiService.updateLeavePermitStatus(parsedPermitId, status);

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
      final String className = _selectedClassFilter['name'];

      String periodIndo = 'harian';
      if (_selectedPeriodType == 'mingguan') {
        periodIndo = 'mingguan';
      } else if (_selectedPeriodType == 'bulanan') {
        periodIndo = 'bulanan';
      }

      PicketReportGenerator.showPdfActionModal(
        context,
        listByClass,
        className,
        _selectedDate,
        periodIndo,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memuat laporan PDF: $e'), backgroundColor: Colors.red),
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
              child: const Text('Batal')),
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
      '', 'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
    ];
    return months[month];
  }

  @override
  Widget build(BuildContext context) {
    final List attendanceList = _picketData['attendance_list'] ?? [];
    final List leavesList = _picketData['leaves_list'] ?? [];

    // 1. Tentukan rentang tanggal lokal berdasarkan periode
    DateTime startDate;
    DateTime endDate;

    if (_selectedPeriodType == 'harian') {
      startDate = _selectedDate;
      endDate = _selectedDate;
    } else if (_selectedPeriodType == 'mingguan') {
      int weekday = _selectedDate.weekday;
      startDate = _selectedDate.subtract(Duration(days: weekday - 1));
      endDate = startDate.add(const Duration(days: 6));
    } else {
      startDate = DateTime(_selectedDate.year, _selectedDate.month, 1);
      endDate = DateTime(_selectedDate.year, _selectedDate.month + 1, 0);
    }

    String startDateStr = "${startDate.year}-${startDate.month.toString().padLeft(2, '0')}-${startDate.day.toString().padLeft(2, '0')}";
    String endDateStr = "${endDate.year}-${endDate.month.toString().padLeft(2, '0')}-${endDate.day.toString().padLeft(2, '0')}";

    final String selectedClassNameStr = _selectedClassFilter['name'];

    // 2. Kumpulkan data mentah dengan konversi zona waktu lokal
    List<Map<String, dynamic>> filteredRawList = [];

    for (var item in attendanceList) {
      final nis = item['nis_nip']?.toString() ?? '-';
      final rawDateStr = item['date']?.toString() ?? '';
      
      String attendanceDate = '';
      if (rawDateStr.isNotEmpty) {
        try {
          final parsedDate = DateTime.parse(rawDateStr).toLocal();
          attendanceDate = "${parsedDate.year}-${parsedDate.month.toString().padLeft(2, '0')}-${parsedDate.day.toString().padLeft(2, '0')}";
        } catch (_) {
          attendanceDate = rawDateStr.split('T')[0];
        }
      }

      final className = (item['class_name']?.toString() ?? '').trim().toLowerCase();
      final selected = selectedClassNameStr.trim().toLowerCase();

      if (className == selected || selected.contains(className) || className.contains(selected)) {
        filteredRawList.add({
          'student_name': item['student_name'] ?? 'Siswa',
          'nis_nip': nis,
          'class_name': item['class_name'] ?? '-',
          'status': (item['status']?.toString().toLowerCase().trim() ?? 'hadir'),
          'attendance_date': attendanceDate,
        });
      }
    }

    for (var permit in leavesList) {
      final statusPermit = permit['status']?.toString().toLowerCase() ?? 'pending';
      if (statusPermit == 'approved') {
        final nis = permit['nis_nip']?.toString() ?? '-';
        final type = permit['type']?.toString().toLowerCase().trim() ?? 'izin';
        final rawDateStr = permit['date']?.toString() ?? '';
        
        String permitDate = '';
        if (rawDateStr.isNotEmpty) {
          try {
            final parsedDate = DateTime.parse(rawDateStr).toLocal();
            permitDate = "${parsedDate.year}-${parsedDate.month.toString().padLeft(2, '0')}-${parsedDate.day.toString().padLeft(2, '0')}";
          } catch (_) {
            permitDate = rawDateStr.split('T')[0];
          }
        }

        final className = (permit['class_name']?.toString() ?? '').trim().toLowerCase();
        final selected = selectedClassNameStr.trim().toLowerCase();

        if (className == selected || selected.contains(className) || className.contains(selected)) {
          filteredRawList.add({
            'student_name': permit['student_name'] ?? 'Siswa',
            'nis_nip': nis,
            'class_name': permit['class_name'] ?? '-',
            'status': type,
            'attendance_date': permitDate,
          });
        }
      }
    }

    // 3. Olah data berdasarkan mode periode (Harian vs Agregasi Mingguan/Bulanan)
    List<Map<String, dynamic>> listByClass = [];

    if (_selectedPeriodType == 'harian') {
      final targetDateStr = "${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}";
      final dailyMap = <String, Map<String, dynamic>>{};
      for (var item in filteredRawList) {
        if (item['attendance_date'] == targetDateStr || item['attendance_date'].isEmpty) {
          final nis = item['nis_nip'];
          dailyMap[nis] = item;
        }
      }
      listByClass = dailyMap.values.toList();
    } else {
      // Agregasi rentang tanggal untuk Mingguan & Bulanan secara akurat
      final Map<String, Map<String, dynamic>> aggregatedMap = {};

      for (var item in filteredRawList) {
        final attendanceDate = item['attendance_date'];
        
        if (attendanceDate.isNotEmpty) {
          if (attendanceDate.compareTo(startDateStr) < 0 || attendanceDate.compareTo(endDateStr) > 0) {
            continue;
          }
        }

        final nis = item['nis_nip'];
        final status = item['status'];

        if (!aggregatedMap.containsKey(nis)) {
          aggregatedMap[nis] = {
            'student_name': item['student_name'],
            'nis_nip': nis,
            'class_name': item['class_name'],
            'status': 'hadir', // Placeholder dasar
            'h': 0,
            'i': 0,
            's': 0,
            'a': 0,
          };
        }

        // Akumulasikan status kehadiran secara terpisah
        if (status == 'hadir') {
          aggregatedMap[nis]!['h'] = (aggregatedMap[nis]!['h'] as int) + 1;
        } else if (status == 'izin') {
          aggregatedMap[nis]!['i'] = (aggregatedMap[nis]!['i'] as int) + 1;
        } else if (status == 'sakit') {
          aggregatedMap[nis]!['s'] = (aggregatedMap[nis]!['s'] as int) + 1;
        } else if (status == 'alpha' || status == 'alfa') {
          aggregatedMap[nis]!['a'] = (aggregatedMap[nis]!['a'] as int) + 1;
        }
      }

      // Format ulang map agregat agar tabel rekap mendeteksi status mayoritas / terakumulasi dengan benar
      listByClass = aggregatedMap.values.map((student) {
        int h = student['h'];
        int i = student['i'];
        int s = student['s'];
        int a = student['a'];

        String dominantStatus = 'hadir';
        if (a >= h && a >= i && a >= s) {
          dominantStatus = 'alfa';
        } else if (s >= h && s >= i && s >= a) {
          dominantStatus = 'sakit';
        } else if (i >= h && i >= s && i >= a) {
          dominantStatus = 'izin';
        }

        return {
          ...student,
          'status': dominantStatus,
        };
      }).toList();
    }

    // 4. Validasi Statistik Grid & Tabel Berdasarkan Mode Periode
    final listHadir = listByClass.where((e) {
      if (_selectedPeriodType == 'harian') {
        final st = e['status']?.toString().toLowerCase().trim() ?? '';
        return st == 'hadir';
      } else {
        return (e['h'] as int) > 0;
      }
    }).toList();

    final listIzin = listByClass.where((e) {
      if (_selectedPeriodType == 'harian') {
        final st = e['status']?.toString().toLowerCase().trim() ?? '';
        return st == 'izin';
      } else {
        return (e['i'] as int) > 0;
      }
    }).toList();

    final listSakit = listByClass.where((e) {
      if (_selectedPeriodType == 'harian') {
        final st = e['status']?.toString().toLowerCase().trim() ?? '';
        return st == 'sakit';
      } else {
        return (e['s'] as int) > 0;
      }
    }).toList();

    final listAlfa = listByClass.where((e) {
      if (_selectedPeriodType == 'harian') {
        final st = e['status']?.toString().toLowerCase().trim() ?? '';
        return st == 'alfa' || st == 'alfa';
      } else {
        return (e['a'] as int) > 0;
      }
    }).toList();

    final pendingLeavesList = leavesList.where((item) {
      final status = item['status']?.toString().toLowerCase() ?? '';
      return status == 'pending';
    }).toList();

    final filteredLeaves = pendingLeavesList.where((item) {
      final className = (item['class_name']?.toString() ?? '').trim().toLowerCase();
      final selected = selectedClassNameStr.trim().toLowerCase();
      return className == selected || selected.contains(className) || className.contains(selected);
    }).toList();

    String formattedDateDisplay = '';
    if (_selectedPeriodType == 'harian') {
      formattedDateDisplay = "${_selectedDate.day}-${_selectedDate.month}-${_selectedDate.year}";
    } else if (_selectedPeriodType == 'mingguan') {
      formattedDateDisplay = "${startDate.day} ${_getMonthName(startDate.month)} - ${endDate.day} ${_getMonthName(endDate.month)} ${endDate.year}";
    } else {
      formattedDateDisplay = "${_getMonthName(_selectedDate.month)} ${_selectedDate.year}";
    }

    String periodLabelTitleIndo = 'HARIAN';
    if (_selectedPeriodType == 'mingguan') periodLabelTitleIndo = 'MINGGUAN';
    if (_selectedPeriodType == 'bulanan') periodLabelTitleIndo = 'BULANAN';

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        title: const Text('Dashboard Guru Piket',
            style: TextStyle(color: Colors.white, fontSize: 18)),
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
            Tab(icon: Icon(Icons.analytics_rounded), text: 'Monitoring Kehadiran'),
            Tab(icon: Icon(Icons.mark_email_unread_rounded), text: 'Periksa Izin/Sakit'),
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
                        PicketProfileCard(userData: widget.userData, formattedDate: "${_selectedDate.day}-${_selectedDate.month}-${_selectedDate.year}"),
                        const SizedBox(height: 20),
                        
                        const Text('Pilih Kelas & Periode Rekap',
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0F172A))),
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
                              items: _classesList.map((Map<String, dynamic> classItem) {
                                return DropdownMenuItem<Map<String, dynamic>>(
                                  value: classItem,
                                  child: Text(
                                    classItem['name'],
                                    style: const TextStyle(
                                        fontSize: 14, fontWeight: FontWeight.bold),
                                  ),
                                );
                              }).toList(),
                              onChanged: (Map<String, dynamic>? newValue) {
                                if (newValue != null) {
                                  setState(() {
                                    _selectedClassFilter = newValue;
                                  });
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
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: Colors.grey.shade300),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: _selectedPeriodType,
                                    isExpanded: true,
                                    items: const [
                                      DropdownMenuItem(value: 'harian', child: Text('Harian', style: TextStyle(fontSize: 13))),
                                      DropdownMenuItem(value: 'mingguan', child: Text('Mingguan', style: TextStyle(fontSize: 13))),
                                      DropdownMenuItem(value: 'bulanan', child: Text('Bulanan', style: TextStyle(fontSize: 13))),
                                    ],
                                    onChanged: (val) {
                                      if (val != null) {
                                        setState(() => _selectedPeriodType = val);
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
                                label: Text("${_selectedDate.day}-${_selectedDate.month}-${_selectedDate.year}", style: const TextStyle(fontSize: 12)),
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  side: BorderSide(color: Colors.grey.shade300),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),

                        PicketStatGrid(
                          selectedClass: selectedClassNameStr,
                          listHadir: listHadir,
                          listIzin: listIzin,
                          listSakit: listSakit,
                          listAlfa: listAlfa,
                          selectedDate: _selectedDate,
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
                                    color: Color(0xFF0F172A)),
                              ),
                            ),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0F172A),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 6),
                                textStyle: const TextStyle(fontSize: 11),
                              ),
                              onPressed: () => _handlePdfReport(listByClass),
                              icon: const Icon(Icons.picture_as_pdf, size: 14),
                              label: Text('PDF ${_selectedPeriodType[0].toUpperCase()}${_selectedPeriodType.substring(1)}'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        PicketAttendanceTable(
                          selectedClass: selectedClassNameStr,
                          formattedDate: formattedDateDisplay,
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
                            color: Color(0xFF0F172A)),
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
                                    style: TextStyle(color: Colors.grey, fontSize: 14),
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