import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import '../../../core/network/dio_client.dart';

class TeacherSubjectAttendanceScreen extends StatefulWidget {
  final Map<String, dynamic> teacherData;

  const TeacherSubjectAttendanceScreen({super.key, required this.teacherData});

  @override
  State<TeacherSubjectAttendanceScreen> createState() =>
      _TeacherSubjectAttendanceScreenState();
}

class _TeacherSubjectAttendanceScreenState
    extends State<TeacherSubjectAttendanceScreen> {
  final Dio _dio = DioClient().dio;

  bool _isLoadingClasses = true;
  bool _isLoadingSchedule = false;
  List<dynamic> _classList = [];
  String? _selectedClassId;
  String? _selectedClassName;
  final DateTime _selectedDate = DateTime.now();

  // Jadwal KBM yang dikelompokkan per hari (Senin–Jumat)
  Map<String, List<Map<String, dynamic>>> _scheduleByDay = {};

  // Set kbm_id yang sedang dalam proses check-in (loading per tombol)
  final Set<int> _loadingKbmIds = {};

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
    _fetchClasses();
  }

  Future<void> _fetchClasses() async {
    try {
      final response = await _dio.get('/teacher/classes');
      if (response.data['success'] == true) {
        final List<dynamic> classes = response.data['data'] ?? [];
        if (!mounted) return;
        setState(() {
          _classList = classes;
          _isLoadingClasses = false;
          if (_classList.isNotEmpty) {
            // Prioritaskan kelas X Karawitan jika ada, atau kelas pertama
            final defaultClass = _classList.firstWhere(
              (c) =>
                  c['name']?.toString().toLowerCase().contains('karawitan') ==
                  true,
              orElse: () => _classList[0],
            );
            _selectedClassId = defaultClass['id'].toString();
            _selectedClassName = defaultClass['name'] ?? '-';
            _fetchSchedule();
          }
        });
      }
    } catch (e) {
      if (!mounted) return;
      // 8 Kelas resmi SMKN 74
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

    final formattedDate =
        "${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}";

    final queryParams = <String, dynamic>{
      'class_id': _selectedClassId,
      'date': formattedDate,
    };
    final teacherId = widget.teacherData['id']?.toString();
    if (teacherId != null && teacherId.isNotEmpty) {
      queryParams['teacher_id'] = teacherId;
    }

    try {
      final response = await _dio.get(
        '/teacher/subject-attendance',
        queryParameters: queryParams,
      );

      if (response.data['success'] == true) {
        final List<dynamic> data = response.data['data'] ?? [];

        // Status kehadiran hanya berasal dari catatan backend/database.
        final Map<String, List<Map<String, dynamic>>> grouped = {};
        for (final item in data) {
          final mapItem = Map<String, dynamic>.from(item);
          final day = mapItem['day']?.toString() ?? 'Senin';
          grouped.putIfAbsent(day, () => []);
          grouped[day]!.add(mapItem);
        }

        if (!mounted) return;
        setState(() {
          _scheduleByDay = grouped;
          _isLoadingSchedule = false;
        });
        return;
      }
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
    if (kbmId == 0) return;

    setState(() => _loadingKbmIds.add(kbmId));

    try {
      final response = await _dio.post(
        '/teacher/subject-attendance',
        data: {
          'kbm_id': kbmId,
          'class_id': int.tryParse(_selectedClassId ?? '0') ?? 0,
        },
      );

      if (!mounted) return;

      final responseData = response.data;
      if (responseData is! Map || responseData['success'] != true) {
        final message = responseData is Map
            ? responseData['message']?.toString() ?? 'Server menolak absensi.'
            : 'Server mengembalikan respons absensi yang tidak valid.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal absen masuk: $message'),
            backgroundColor: Colors.red.shade700,
          ),
        );
        return;
      }

      final attendanceData = responseData['data'];
      final attendanceTime = attendanceData is Map
          ? attendanceData['check_in_time']?.toString()
          : null;
      setState(() {
        kbmItem['is_attended'] = true;
        kbmItem['attendance_time'] = attendanceTime;
      });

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
                  responseData['message']?.toString() ??
                      'Absen masuk berhasil disimpan ke database.',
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
    if (schedule['day']?.toString() != _getTodayDayName()) return false;

    final startParts = (schedule['start_time']?.toString() ?? '').split(':');
    final endParts = (schedule['end_time']?.toString() ?? '').split(':');
    if (startParts.length < 2 || endParts.length < 2) return false;

    final startHour = int.tryParse(startParts[0]);
    final startMinute = int.tryParse(startParts[1]);
    final endHour = int.tryParse(endParts[0]);
    final endMinute = int.tryParse(endParts[1]);
    if (startHour == null ||
        startMinute == null ||
        endHour == null ||
        endMinute == null) {
      return false;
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
    return Scaffold(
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
                // ─── Header: Dropdown 8 Kelas + Tanggal ─────────────────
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
                      // Info tanggal & petunjuk tombol warna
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
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'Senin – Jumat',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // ─── Daftar Jadwal Harian KBM (Senin - Jumat) ────────────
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
                            itemCount: _dayOrder.length,
                            itemBuilder: (context, dayIndex) {
                              final day = _dayOrder[dayIndex];
                              final schedules = _scheduleByDay[day];

                              if (schedules == null || schedules.isEmpty)
                                return const SizedBox.shrink();

                              final bool isToday = _getTodayDayName() == day;

                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Header Hari (Senin, Selasa, dll)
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

                                  // Kartu per Mapel dengan Tombol "Absen Masuk"
                                  ...schedules.map((item) {
                                    final bool isAttended =
                                        item['is_attended'] == true;
                                    final int kbmId =
                                        int.tryParse(item['id'].toString()) ??
                                        0;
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
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withValues(
                                              alpha: 0.03,
                                            ),
                                            blurRadius: 4,
                                            offset: const Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                      child: Row(
                                        children: [
                                          // Jam Ke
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
                                                    Text(
                                                      'Jam',
                                                      style: TextStyle(
                                                        fontSize: 9,
                                                        color: isAttended
                                                            ? const Color(
                                                                0xFF16A34A,
                                                              )
                                                            : const Color(
                                                                0xFF94A3B8,
                                                              ),
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                    ),
                                                    Text(
                                                      jamKe,
                                                      style: TextStyle(
                                                        fontSize: 14,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        color: isAttended
                                                            ? const Color(
                                                                0xFF16A34A,
                                                              )
                                                            : const Color(
                                                                0xFF475569,
                                                              ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 12),

                                          // Info Mapel & Waktu
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  subjectName,
                                                  style: const TextStyle(
                                                    fontSize: 13.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: Color(0xFF1E293B),
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  '$startTime – $endTime WIB',
                                                  style: const TextStyle(
                                                    fontSize: 11.5,
                                                    color: Color(0xFF64748B),
                                                  ),
                                                ),
                                                if (isAttended &&
                                                    attendanceTime != null) ...[
                                                  const SizedBox(height: 3),
                                                  Row(
                                                    children: [
                                                      const Icon(
                                                        Icons
                                                            .check_circle_rounded,
                                                        size: 12,
                                                        color: Color(
                                                          0xFF16A34A,
                                                        ),
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Text(
                                                        'Absen: $attendanceTime WIB',
                                                        style: const TextStyle(
                                                          fontSize: 10.5,
                                                          color: Color(
                                                            0xFF16A34A,
                                                          ),
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 8),

                                          // Tombol "Absen Masuk": Merah sebelum diklik, Hijau setelah diklik
                                          SizedBox(
                                            height: 36,
                                            child: isLoadingThis
                                                ? const SizedBox(
                                                    width: 36,
                                                    child: Center(
                                                      child: SizedBox(
                                                        width: 20,
                                                        height: 20,
                                                        child:
                                                            CircularProgressIndicator(
                                                              strokeWidth: 2,
                                                              color: Color(
                                                                0xFF1E3A8A,
                                                              ),
                                                            ),
                                                      ),
                                                    ),
                                                  )
                                                : ElevatedButton(
                                                    onPressed:
                                                        isAttended ||
                                                            !canCheckIn
                                                        ? null
                                                        : () =>
                                                              _doCheckIn(item),
                                                    style: ElevatedButton.styleFrom(
                                                      backgroundColor:
                                                          isAttended
                                                          ? const Color(
                                                              0xFF16A34A,
                                                            )
                                                          : canCheckIn
                                                          ? const Color(
                                                              0xFFDC2626,
                                                            )
                                                          : Colors
                                                                .grey
                                                                .shade500,
                                                      foregroundColor:
                                                          Colors.white,
                                                      disabledBackgroundColor:
                                                          isAttended
                                                          ? const Color(
                                                              0xFF16A34A,
                                                            )
                                                          : Colors
                                                                .grey
                                                                .shade500,
                                                      disabledForegroundColor:
                                                          Colors.white,
                                                      elevation: isAttended
                                                          ? 0
                                                          : 2,
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 12,
                                                          ),
                                                      shape: RoundedRectangleBorder(
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              8,
                                                            ),
                                                      ),
                                                    ),
                                                    child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Icon(
                                                          isAttended
                                                              ? Icons
                                                                    .check_circle_rounded
                                                              : Icons
                                                                    .login_rounded,
                                                          size: 15,
                                                          color: Colors.white,
                                                        ),
                                                        const SizedBox(
                                                          width: 5,
                                                        ),
                                                        Text(
                                                          isAttended
                                                              ? 'Sudah Absen'
                                                              : canCheckIn
                                                              ? 'Absen Masuk'
                                                              : 'Belum waktunya',
                                                          style:
                                                              const TextStyle(
                                                                fontSize: 12,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .bold,
                                                                color: Colors
                                                                    .white,
                                                              ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }),
                                  const SizedBox(height: 6),
                                ],
                              );
                            },
                          ),
                        ),
                ),
              ],
            ),
    );
  }
}
