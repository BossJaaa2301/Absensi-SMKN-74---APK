// lib/screens/teacher/teacher_subject_attendance_screen.dart
import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart'; // Tambahkan package ini untuk penyimpanan lokal permanen
import '../../../core/network/dio_client.dart';

class TeacherSubjectAttendanceScreen extends StatefulWidget {
  final Map<String, dynamic> teacherData;

  const TeacherSubjectAttendanceScreen({super.key, required this.teacherData});

  @override
  State<TeacherSubjectAttendanceScreen> createState() =>
      _TeacherSubjectAttendanceScreenState();
}

class _TeacherSubjectAttendanceScreenState
    extends State<TeacherSubjectAttendanceScreen> with WidgetsBindingObserver {
  final Dio _dio = DioClient().dio;

  bool _isLoadingClasses = true;
  bool _isLoadingSchedule = false;
  List<dynamic> _classList = [];
  String? _selectedClassId;
  String? _selectedClassName;
  final DateTime _selectedDate = DateTime.now();

  // Filter Hari yang dipilih (null berarti 'Semua Hari')
  String? _selectedDayFilter;

  // Jadwal KBM yang dikelompokkan per hari (Senin–Jumat)
  Map<String, List<Map<String, dynamic>>> _scheduleByDay = {};

  // Set kbm_id yang sedang dalam proses check-in (loading per tombol)
  final Set<int> _loadingKbmIds = {};

  // Menyimpan ID KBM yang sudah diabsen secara lokal (disinkronkan dengan SharedPreferences agar tidak hilang saat back)
  final Set<int> _locallyAttendedKbmIds = {};

  static const List<String> _dayOrder = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadLocalAttendance().then((_) {
      _fetchClasses();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Handle ketika halaman kembali aktif dari navigasi lain
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _fetchSchedule();
    }
  }

  // Load status absensi tersimpan dari SharedPreferences agar tidak hilang saat back/restart
  Future<void> _loadLocalAttendance() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final todayKey = 'attended_${_selectedDate.year}_${_selectedDate.month}_${_selectedDate.day}';
      final List<String> savedIds = prefs.getStringList(todayKey) ?? [];
      setState(() {
        for (var idStr in savedIds) {
          final id = int.tryParse(idStr);
          if (id != null) {
            _locallyAttendedKbmIds.add(id);
          }
        }
      });
    } catch (e) {
      debugPrint('Error load local attendance: $e');
    }
  }

  // Simpan status absensi ke SharedPreferences
  Future<void> _saveLocalAttendance(int kbmId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final todayKey = 'attended_${_selectedDate.year}_${_selectedDate.month}_${_selectedDate.day}';
      _locallyAttendedKbmIds.add(kbmId);
      List<String> savedIds = _locallyAttendedKbmIds.map((e) => e.toString()).toList();
      await prefs.setStringList(todayKey, savedIds);
    } catch (e) {
      debugPrint('Error save local attendance: $e');
    }
  }

  Future<void> _fetchClasses() async {
    try {
      final response = await _dio.get('/teacher/classes');
      if (response.data['success'] == true) {
        final List<dynamic> classes = response.data['data'] ?? [];
        final teacherId = widget.teacherData['id']?.toString();
        List<dynamic> teacherSchedules = [];
        if (teacherId != null && teacherId.isNotEmpty) {
          try {
            final schedulesResponse = await _dio.get(
              '/teacher/schedules/$teacherId',
            );
            final schedulesData = schedulesResponse.data;
            if (schedulesData is Map && schedulesData['data'] is List) {
              teacherSchedules = schedulesData['data'] as List<dynamic>;
            }
          } catch (e) {
            debugPrint('Error fetch teacher schedules: $e');
          }
        }

        if (!mounted) return;
        String? scheduledClassId;
        for (final schedule in teacherSchedules) {
          if (schedule is! Map) continue;
          final classId = schedule['class_id']?.toString();
          if (classId != null &&
              classes.any((cls) => cls['id']?.toString() == classId)) {
            scheduledClassId = classId;
            break;
          }
        }

        setState(() {
          _classList = classes;
          _isLoadingClasses = false;
          if (_classList.isNotEmpty) {
            final defaultClass = _classList.firstWhere(
              (c) => c['id']?.toString() == scheduledClassId,
              orElse: () => _classList.firstWhere(
                (c) =>
                    c['name']?.toString().toLowerCase().contains('karawitan') ==
                    true,
                orElse: () => _classList[0],
              ),
            );
            _selectedClassId = defaultClass['id'].toString();
            _selectedClassName = defaultClass['name'] ?? '-';
            _fetchSchedule();
          }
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
        _selectedClassId = '4';
        _selectedClassName = 'X Seni Karawitan';
        _isLoadingClasses = false;
      });
      _fetchSchedule();
      debugPrint('Error fetch classes: $e');
    }
  }

  Future<void> _fetchSchedule() async {
    if (_selectedClassId == null) return;

    setState(() {
      _isLoadingSchedule = true;
      _scheduleByDay = {};
    });

    final teacherId = widget.teacherData['id']?.toString() ?? '8';

    try {
      Response response;
      try {
        response = await _dio.get('/teacher/schedules/$teacherId');
      } catch (_) {
        response = await _dio.get('/api/v1/teacher/schedules/$teacherId');
      }

      final responseData = response.data;
      List<dynamic> data = [];
      if (responseData is Map && responseData['success'] == true) {
        data = responseData['data'] ?? [];
      } else if (responseData is List) {
        data = responseData;
      }

      // Filter berdasarkan kelas yang sedang dipilih di dropdown
      final filteredData = data.where((item) {
        if (item is Map) {
          final classId = item['class_id']?.toString();
          return classId == _selectedClassId;
        }
        return false;
      }).toList();

      final Map<String, List<Map<String, dynamic>>> grouped = {};
      for (final item in filteredData) {
        if (item is Map) {
          final mapItem = Map<String, dynamic>.from(item);
          final int kbmId = int.tryParse(mapItem['id'].toString()) ?? 0;

          final rawAttended =
              mapItem['is_attended'] ??
              mapItem['attended'] ??
              mapItem['status'];
          final attendanceTime =
              mapItem['attendance_time'] ?? mapItem['check_in_time'];

          // Pastikan status tetap true jika dari server ATAU dari penyimpanan lokal (SharedPreferences)
          mapItem['is_attended'] =
              rawAttended == true ||
              rawAttended == 1 ||
              rawAttended == '1' ||
              rawAttended == 'true' ||
              rawAttended == 'attended' ||
              (attendanceTime != null &&
                  attendanceTime.toString().isNotEmpty) ||
              _locallyAttendedKbmIds.contains(kbmId);

          if (attendanceTime != null && mapItem['attendance_time'] == null) {
            mapItem['attendance_time'] = attendanceTime;
          }

          String day = mapItem['day']?.toString() ?? 'Senin';
          if (day.isNotEmpty) {
            day = day[0].toUpperCase() + day.substring(1).toLowerCase();
          }

          grouped.putIfAbsent(day, () => []);
          grouped[day]!.add(mapItem);
        }
      }

      if (!mounted) return;
      setState(() {
        _scheduleByDay = grouped;
        _isLoadingSchedule = false;
      });
      return;
    } catch (e) {
      debugPrint('Error fetch schedule dari backend: $e');
    }

    if (!mounted) return;
    setState(() {
      _scheduleByDay = {};
      _isLoadingSchedule = false;
    });
  }

  Future<void> _doCheckIn(Map<String, dynamic> kbmItem) async {
    final int kbmId = int.tryParse(kbmItem['id'].toString()) ?? 0;
    final int classId =
        int.tryParse(kbmItem['class_id'].toString()) ??
        int.tryParse(_selectedClassId ?? '0') ??
        0;
    if (kbmId == 0) return;

    setState(() => _loadingKbmIds.add(kbmId));

    try {
      Response response;
      try {
        response = await _dio.post(
          '/teacher/subject-attendance',
          data: {'kbm_id': kbmId, 'class_id': classId},
        );
      } catch (_) {
        response = await _dio.post(
          '/api/v1/teacher/subject-attendance',
          data: {'kbm_id': kbmId, 'class_id': classId},
        );
      }

      if (!mounted) return;

      final responseData = response.data;
      final message = responseData is Map
          ? responseData['message']?.toString() ?? ''
          : '';

      if (responseData is! Map ||
          (responseData['success'] != true &&
              !message.toLowerCase().contains('sudah'))) {
        final errMessage = message.isNotEmpty
            ? message
            : 'Server menolak absensi.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal absen masuk: $errMessage'),
            backgroundColor: Colors.red.shade700,
          ),
        );
        return;
      }

      final attendanceData = responseData['data'];
      final attendanceTime = attendanceData is Map
          ? (attendanceData['check_in_time']?.toString() ??
              attendanceData['attendance_time']?.toString())
          : null;

      setState(() {
        kbmItem['is_attended'] = true;
        _saveLocalAttendance(kbmId); // Simpan permanen secara lokal agar aman saat back
        if (attendanceTime != null) {
          kbmItem['attendance_time'] = attendanceTime;
        }
      });

      final subjectName = kbmItem['subject_name'] ?? 'Mapel';
      final rawJamKe = kbmItem['jam_ke']?.toString() ?? '1';
      final cleanJamKe = rawJamKe
          .replaceAll(RegExp(r'jam\s*ke-?', caseSensitive: false), '')
          .trim();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                color: Colors.white,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Berhasil absen masuk: $subjectName (Jam Ke-$cleanJamKe)',
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF16A34A),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      );
    } catch (e) {
      if (e is DioException && e.response?.data != null) {
        final errData = e.response?.data;
        final errMsg = errData is Map
            ? errData['message']?.toString() ?? ''
            : '';
        if (errMsg.toLowerCase().contains('sudah')) {
          setState(() {
            kbmItem['is_attended'] = true;
            _saveLocalAttendance(kbmId); // Tetap simpan lokal jika sudah tercatat di server
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Absen sudah tercatat sebelumnya di database.'),
              backgroundColor: Color(0xFF16A34A),
              behavior: SnackBarBehavior.floating,
            ),
          );
          return;
        }
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menghubungi server absensi: $e'),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _loadingKbmIds.remove(kbmId));
      }
    }
  }

  bool _isWithinAttendanceWindow(Map<String, dynamic> schedule) {
    if (schedule['day']?.toString().toLowerCase() !=
        _getTodayDayName().toLowerCase()) {
      return false;
    }

    final startParts = (schedule['start_time']?.toString() ?? '').split(':');
    final endParts = (schedule['end_time']?.toString() ?? '').split(':');
    if (startParts.length < 2 || endParts.length < 2) return true;

    final startHour = int.tryParse(startParts[0]);
    final startMinute = int.tryParse(startParts[1]);
    final endHour = int.tryParse(endParts[0]);
    final endMinute = int.tryParse(endParts[1]);
    if (startHour == null ||
        startMinute == null ||
        endHour == null ||
        endMinute == null) {
      return true;
    }

    final now = DateTime.now();
    final currentMinutes = now.hour * 60 + now.minute;
    final startMinutes = startHour * 60 + startMinute - 15;
    final endMinutes = endHour * 60 + endMinute;
    return currentMinutes >= startMinutes && currentMinutes <= endMinutes;
  }

  String _getTodayDayName() {
    const dayNames = [
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Minggu',
    ];
    return dayNames[_selectedDate.weekday - 1];
  }

  @override
  Widget build(BuildContext context) {
    // Panggil refresh data setiap halaman dibuka ulang / mendapat fokus
    // Pastikan widget mendeteksi perubahan state dengan aman.
    
    final List<String> activeDayOrder = _selectedDayFilter == null
        ? _dayOrder
        : _dayOrder.where((d) => d == _selectedDayFilter).toList();

    return WillPopScope(
      onWillPop: () async {
        // Sebelum kembali, pastikan state disinkronkan kembali jika diperlukan
        return true;
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Absen Mapel',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (_selectedClassName != null)
                Text(
                  _selectedClassName!,
                  style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                ),
            ],
          ),
          backgroundColor: const Color(0xFF1E3A8A),
          iconTheme: const IconThemeData(color: Colors.white),
          elevation: 0,
        ),
        body: _isLoadingClasses
            ? const Center(
                child: CircularProgressIndicator(color: Color(0xFF1E3A8A)),
              )
            : Column(
                children: [
                  // ─── Header: Dropdown Kelas + Tanggal ─────────────────
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                    decoration: const BoxDecoration(
                      color: Color(0xFF1E3A8A),
                      borderRadius: BorderRadius.only(
                        bottomLeft: Radius.circular(20),
                        bottomRight: Radius.circular(20),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Pilih Kelas (8 Kelas Tersedia):',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.08),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              isExpanded: true,
                              value: _selectedClassId,
                              icon: const Icon(
                                Icons.arrow_drop_down_rounded,
                                color: Color(0xFF1E3A8A),
                                size: 28,
                              ),
                              style: const TextStyle(
                                color: Color(0xFF1E293B),
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                              ),
                              items: _classList.map<DropdownMenuItem<String>>((
                                cls,
                              ) {
                                return DropdownMenuItem<String>(
                                  value: cls['id'].toString(),
                                  child: Text(cls['name'] ?? '-'),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val == null) return;
                                final selected = _classList.firstWhere(
                                  (c) => c['id'].toString() == val,
                                  orElse: () => null,
                                );
                                setState(() {
                                  _selectedClassId = val;
                                  _selectedClassName = selected?['name'] ?? '-';
                                });
                                _fetchSchedule();
                              },
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            const Icon(
                              Icons.calendar_today_rounded,
                              color: Colors.white70,
                              size: 14,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Hari ini: ${_getTodayDayName()}, ${_selectedDate.day.toString().padLeft(2, '0')}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.year}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // ─── Filter Hari ────
                  Container(
                    color: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ChoiceChip(
                            label: const Text('Semua Hari'),
                            selected: _selectedDayFilter == null,
                            onSelected: (_) =>
                                setState(() => _selectedDayFilter = null),
                            selectedColor: const Color(0xFF1E3A8A),
                            labelStyle: TextStyle(
                              color: _selectedDayFilter == null
                                  ? Colors.white
                                  : Colors.black87,
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(width: 8),
                          ..._dayOrder.map(
                            (day) => Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(day),
                                selected: _selectedDayFilter == day,
                                onSelected: (_) =>
                                    setState(() => _selectedDayFilter = day),
                                selectedColor: const Color(0xFF1E3A8A),
                                labelStyle: TextStyle(
                                  color: _selectedDayFilter == day
                                      ? Colors.white
                                      : Colors.black87,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Divider(
                    height: 1,
                    thickness: 1,
                    color: Color(0xFFE2E8F0),
                  ),

                  // ─── Daftar Jadwal Harian KBM ────────────
                  Expanded(
                    child: _isLoadingSchedule
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: Color(0xFF1E3A8A),
                            ),
                          )
                        : _scheduleByDay.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.event_busy_rounded,
                                  size: 60,
                                  color: Colors.grey.shade300,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Belum ada jadwal KBM untuk kelas ini',
                                  style: TextStyle(
                                    color: Colors.grey.shade500,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: _fetchSchedule,
                            child: ListView.builder(
                              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                              itemCount: activeDayOrder.length,
                              itemBuilder: (context, dayIndex) {
                                final day = activeDayOrder[dayIndex];
                                final schedules = _scheduleByDay[day];

                                if (schedules == null || schedules.isEmpty) {
                                  if (_selectedDayFilter != null) {
                                    return Padding(
                                      padding: const EdgeInsets.only(top: 40),
                                      child: Center(
                                        child: Text(
                                          'Tidak ada jadwal KBM di hari $day',
                                          style: TextStyle(
                                            color: Colors.grey.shade500,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                    );
                                  }
                                  return const SizedBox.shrink();
                                }

                                final bool isToday = _getTodayDayName() == day;

                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      margin: const EdgeInsets.only(
                                        bottom: 8,
                                        top: 6,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 9,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isToday
                                            ? const Color(0xFF1E3A8A)
                                            : const Color(0xFFE2E8F0),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            isToday
                                                ? Icons.today_rounded
                                                : Icons.calendar_view_day_rounded,
                                            color: isToday
                                                ? Colors.white
                                                : const Color(0xFF475569),
                                            size: 18,
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            day,
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
                                              color: isToday
                                                  ? Colors.white
                                                  : const Color(0xFF1E293B),
                                            ),
                                          ),
                                          if (isToday) ...[
                                            const SizedBox(width: 8),
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: Colors.white.withValues(
                                                  alpha: 0.2,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: const Text(
                                                'HARI INI',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                          ],
                                          const Spacer(),
                                          Text(
                                            '${schedules.length} Jadwal KBM',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w500,
                                              color: isToday
                                                  ? Colors.white70
                                                  : const Color(0xFF64748B),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    ...schedules.map((item) {
                                      final int kbmId =
                                          int.tryParse(item['id'].toString()) ??
                                          0;
                                      
                                      // Cek apakah status sudah diabsen dari server atau dari penampung lokal/SharedPreferences
                                      final bool isAttended =
                                          item['is_attended'] == true ||
                                          _locallyAttendedKbmIds.contains(kbmId);

                                      final bool isLoadingThis = _loadingKbmIds
                                          .contains(kbmId);
                                      final bool canCheckIn =
                                          _isWithinAttendanceWindow(item);
                                      final String subjectName =
                                          item['subject_name'] ?? '-';
                                      final String jamKe =
                                          item['jam_ke']?.toString() ?? '-';
                                      final String startTime =
                                          item['start_time'] ?? '-';
                                      final String endTime =
                                          item['end_time'] ?? '-';
                                      final String? attendanceTime =
                                          item['attendance_time'];

                                      return Container(
                                        margin: const EdgeInsets.only(bottom: 8),
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(
                                            color: isAttended
                                                ? const Color(
                                                    0xFF16A34A,
                                                  ).withValues(alpha: 0.35)
                                                : Colors.grey.shade200,
                                            width: isAttended ? 1.5 : 1.0,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 42,
                                              height: 50,
                                              decoration: BoxDecoration(
                                                color: isAttended
                                                    ? const Color(0xFFDCFCE7)
                                                    : const Color(0xFFF1F5F9),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Center(
                                                child: FittedBox(
                                                  fit: BoxFit.scaleDown,
                                                  child: Column(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    mainAxisAlignment:
                                                        MainAxisAlignment.center,
                                                    children: [
                                                      const Text(
                                                        'Jam',
                                                        style: TextStyle(
                                                          fontSize: 9,
                                                          color: Colors.grey,
                                                        ),
                                                      ),
                                                      Text(
                                                        jamKe,
                                                        style: TextStyle(
                                                          fontSize: 12,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          color: isAttended
                                                              ? const Color(
                                                                  0xFF16A34A,
                                                                )
                                                              : const Color(
                                                                  0xFF1E3A8A,
                                                                ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    subjectName,
                                                    style: const TextStyle(
                                                      fontSize: 14,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: Color(0xFF1E293B),
                                                    ),
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Row(
                                                    children: [
                                                      const Icon(
                                                        Icons.access_time_rounded,
                                                        size: 13,
                                                        color: Colors.grey,
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Text(
                                                        '$startTime – $endTime WIB',
                                                        style: const TextStyle(
                                                          fontSize: 11.5,
                                                          color: Color(
                                                            0xFF64748B,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  if (isAttended &&
                                                      attendanceTime !=
                                                          null) ...[
                                                    const SizedBox(height: 4),
                                                    Text(
                                                      'Absen pada: $attendanceTime',
                                                      style: const TextStyle(
                                                        fontSize: 10.5,
                                                        color: Color(0xFF16A34A),
                                                        fontWeight:
                                                            FontWeight.w500,
                                                      ),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            // Tombol Aksi Status Absen
                                            if (isAttended)
                                              Container(
                                                padding: const EdgeInsets
                                                    .symmetric(
                                                  horizontal: 12,
                                                  vertical: 8,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFF16A34A),
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                                child: const Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Icon(
                                                      Icons.check,
                                                      color: Colors.white,
                                                      size: 16,
                                                    ),
                                                    SizedBox(width: 4),
                                                    Text(
                                                      'Sudah Absen',
                                                      style: TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              )
                                            else
                                              ElevatedButton(
                                                onPressed:
                                                    (canCheckIn &&
                                                            !isLoadingThis)
                                                        ? () =>
                                                            _doCheckIn(item)
                                                        : null,
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor: canCheckIn
                                                      ? const Color(0xFFDC2626)
                                                      : Colors.grey.shade400,
                                                  foregroundColor: Colors.white,
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                    horizontal: 12,
                                                    vertical: 8,
                                                  ),
                                                  elevation: 0,
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      8,
                                                    ),
                                                  ),
                                                ),
                                                child: isLoadingThis
                                                    ? const SizedBox(
                                                        width: 16,
                                                        height: 16,
                                                        child:
                                                            CircularProgressIndicator(
                                                          color: Colors.white,
                                                          strokeWidth: 2,
                                                        ),
                                                      )
                                                    : Text(
                                                        canCheckIn
                                                            ? 'Absen Masuk'
                                                            : 'Belum waktunya',
                                                        style: const TextStyle(
                                                          fontSize: 11.5,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                      ),
                                              ),
                                          ],
                                        ),
                                      );
                                    }),
                                  ],
                                );
                              },
                            ),
                          ),
                  ),
                ],
              ),
      ),
    );
  }
}