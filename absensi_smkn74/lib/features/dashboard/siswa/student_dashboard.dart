import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/profile_avatar.dart';
import '../../profile/student_qr_card_screen.dart';
import '../../attendance/attendance_history_screen.dart';
import '../../../core/network/api_service.dart';

// Import widget yang sudah dipisah
import 'widgets/summary_card.dart';
import 'widgets/menu_icon_item.dart';
import 'widgets/schedule_bottom_sheet.dart';

class StudentDashboard extends StatefulWidget {
  final Map<String, dynamic> userData;

  const StudentDashboard({
    super.key,
    required this.userData,
  });

  @override
  State<StudentDashboard> createState() => _StudentDashboardState();
}

class _StudentDashboardState extends State<StudentDashboard>
    with WidgetsBindingObserver {
  String? _avatarUrl;

  bool _isLoadingSummary = true;
  bool _isRefreshingSummary = false;

  int _hadirCount = 0;
  int _izinCount = 0;
  int _sakitCount = 0;
  int _alfaCount = 0;

  List<dynamic> _historyList = [];
  List<dynamic> _leaveHistoryList = [];

  bool _isLoadingTodayStatus = true;
  bool _hasCheckedInToday = false;
  String _todayCheckInTime = '';
  String _todayClassName = '';

  final ApiService _apiService = ApiService();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _avatarUrl = widget.userData['avatar_url']?.toString();
    _fetchAttendanceSummary();
    _fetchTodayAttendanceStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      debugPrint('🔄 Aplikasi resumed → refresh dashboard');
      _fetchAttendanceSummary();
      _fetchTodayAttendanceStatus();
    }
  }

  // Fungsi untuk mendekode atau membersihkan karakter HTML entities (seperti &amp;, &#x2F;, dll)
  String _sanitizeInput(String input) {
    return input
        .replaceAll('&amp;', '&')
        .replaceAll('&#x2F;', '/')
        .replaceAll('&#x27;', "'")
        .replaceAll('&quot;', '"')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>');
  }

  // Helper untuk mengubah string status mentah menjadi format tulisan yang rapi (Misal: Alpha -> Alfa)
  String _formatStatusDisplay(String rawStatus) {
    final lower = rawStatus.toLowerCase();
    if (lower.contains('alpha') || lower.contains('alfa')) {
      return 'Alfa';
    }
    if (lower == 'hadir') return 'Hadir';
    if (lower == 'izin') return 'Izin';
    if (lower == 'sakit') return 'Sakit';
    if (lower == 'approved') return 'Disetujui';
    if (lower == 'pending') return 'Menunggu';
    if (lower == 'rejected') return 'Ditolak';
    if (lower.isEmpty) return '-';
    return lower[0].toUpperCase() + lower.substring(1);
  }

  bool _isValidTimeFormat(String input) {
    final RegExp timeRegex = RegExp(r'^([0-1]?[0-9]|2[0-3])[\.:][0-5][0-9]$');
    return timeRegex.hasMatch(input.trim());
  }

  String _cleanTimeInput(String? rawInput, {String fallback = '00.00'}) {
    if (rawInput == null) return fallback;
    String cleaned = rawInput.trim();

    if (_isValidTimeFormat(cleaned)) {
      return cleaned.replaceAll(':', '.');
    }

    final RegExp extractRegex = RegExp(r'([0-1]?[0-9]|2[0-3])[\.:][0-5][0-9]');
    final match = extractRegex.firstMatch(cleaned);
    if (match != null) {
      return match.group(0)!.replaceAll(':', '.');
    }

    return fallback;
  }

  int _parseInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is double) return value.toInt();
    return int.tryParse(value.toString()) ?? 0;
  }

  Map<String, dynamic>? _extractSummaryMap(dynamic result) {
    dynamic rawData = result;
    if (rawData.runtimeType.toString() == 'Response') {
      rawData = rawData.data;
    }

    if (rawData is Map) {
      if (rawData.containsKey('hadir') || rawData.containsKey('alpha') || rawData.containsKey('alfa') || rawData.containsKey('total_alpha')) {
        return Map<String, dynamic>.from(rawData);
      }
      final nestedData = rawData['data'];
      if (nestedData is Map) {
        return Map<String, dynamic>.from(nestedData);
      }
    }
    return null;
  }

  Future<void> _fetchAttendanceSummary({bool showLoading = false}) async {
    if (!mounted) return;

    if (showLoading) {
      setState(() => _isRefreshingSummary = true);
    }

    try {
      final userIdDynamic = widget.userData['id'] ?? widget.userData['nis_nip'];
      if (userIdDynamic == null) {
        if (mounted) {
          setState(() {
            _isLoadingSummary = false;
            _isRefreshingSummary = false;
          });
        }
        return;
      }

      final userIdStr = userIdDynamic.toString();
      final userIdInt = int.tryParse(userIdStr) ?? 0;

      final results = await Future.wait([
        _apiService.getAttendanceSummary(userIdStr),
        _apiService.getAttendanceHistory(userIdInt),
      ]);

      if (!mounted) return;

      final summaryResult = results[0];
      final historyResponse = results[1] as Response;

      if (historyResponse.statusCode == 200 && historyResponse.data != null) {
        final historyData = historyResponse.data['data'];
        if (historyData is List) {
          _historyList = historyData;
        }
      }

      try {
        final dynamic leaveData = await _apiService.getStudentLeavePermits(userIdStr);
        if (leaveData is List) {
          _leaveHistoryList = leaveData;
        } else if (leaveData is Map) {
          final nested = leaveData['data'] ?? leaveData['result'] ?? leaveData['permits'];
          if (nested is List) {
            _leaveHistoryList = nested;
          }
        }
      } catch (e) {
        debugPrint('⚠️ Gagal mengambil riwayat izin/sakit: $e');
      }

      final summary = _extractSummaryMap(summaryResult);
      if (summary != null) {
        setState(() {
          _hadirCount = _parseInt(summary['hadir'] ?? summary['total_hadir']);
          _izinCount = _parseInt(summary['izin'] ?? summary['total_izin']);
          _sakitCount = _parseInt(summary['sakit'] ?? summary['total_sakit']);
          _alfaCount = _parseInt(
            summary['alfa'] ?? 
            summary['alpha'] ?? 
            summary['alfa_count'] ?? 
            summary['alpha_count'] ?? 
            summary['total_alpha']
          );
        });
      }
    } catch (e) {
      debugPrint('❌ Error mengambil summary: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingSummary = false;
          _isRefreshingSummary = false;
        });
      }
    }
  }

  Future<void> _fetchTodayAttendanceStatus() async {
    try {
      final userIdDynamic = widget.userData['id'] ?? widget.userData['nis_nip'];
      if (userIdDynamic == null) {
        if (mounted) {
          setState(() {
            _hasCheckedInToday = false;
            _isLoadingTodayStatus = false;
          });
        }
        return;
      }

      final userIdInt = int.tryParse(userIdDynamic.toString()) ?? 0;
      final response = await _apiService.getAttendanceHistory(userIdInt);

      if (response.statusCode == 200 && response.data != null) {
        final data = response.data['data'];
        if (data is List && data.isNotEmpty) {
          final now = DateTime.now();
          final todayDate = '${now.year.toString().padLeft(4, '0')}-'
              '${now.month.toString().padLeft(2, '0')}-'
              '${now.day.toString().padLeft(2, '0')}';

          dynamic todayRecord;
          for (final item in data) {
            if (item is! Map) continue;
            final rawDate = item['date']?.toString() ?? '';
            final recordDate = rawDate.length >= 10 ? rawDate.substring(0, 10) : rawDate;

            if (recordDate == todayDate) {
              todayRecord = item;
              break;
            }

            final todayFormatted = '${now.day.toString().padLeft(2, '0')}-'
                '${now.month.toString().padLeft(2, '0')}-'
                '${now.year}';

            if (item['formatted_date']?.toString() == todayFormatted) {
              todayRecord = item;
              break;
            }
          }

          if (todayRecord != null && mounted) {
            final rawTime = todayRecord['time']?.toString() ??
                todayRecord['check_in_time']?.toString() ??
                '07.00';

            setState(() {
              _hasCheckedInToday = true;
              _todayCheckInTime = _sanitizeInput(
                _cleanTimeInput(
                  rawTime.length >= 5 ? rawTime.substring(0, 5) : rawTime,
                  fallback: '07.00',
                ),
              );
              _todayClassName = _sanitizeInput(
                widget.userData['class_name']?.toString() ?? 'XII RPL 1',
              );
              _isLoadingTodayStatus = false;
            });
            return;
          }
        }
      }

      if (mounted) {
        setState(() {
          _hasCheckedInToday = false;
          _isLoadingTodayStatus = false;
        });
      }
    } catch (e) {
      debugPrint('❌ Error mengambil status hari ini: $e');
      if (mounted) {
        setState(() {
          _hasCheckedInToday = false;
          _isLoadingTodayStatus = false;
        });
      }
    }
  }

  void _showDetailDialog(BuildContext context, String title, List<dynamic> details) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('Detail Riwayat $title (${details.length})'),
          content: SizedBox(
            width: double.maxFinite,
            child: details.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Text(
                      'Tidak ada rujukan data untuk status $title.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.grey),
                    ),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: details.length,
                    itemBuilder: (context, index) {
                      final item = details[index];
                      final dateStr = item['formatted_date'] ??
                          item['date']?.toString().substring(0, 10) ??
                          item['tanggal'] ??
                          '-';
                      final notes = _sanitizeInput(
                        item['notes'] ??
                            item['reason'] ??
                            item['keterangan'] ??
                            item['alasan'] ??
                            'Tidak ada keterangan',
                      );
                      
                      final rawStatus = item['status']?.toString() ?? item['type']?.toString() ?? '';
                      final displayStatusText = _formatStatusDisplay(rawStatus);
                      final permitStatus = rawStatus.toLowerCase();
                      final rawCheckIn = item['check_in_time']?.toString();
                      final checkIn = rawCheckIn != null ? 'Masuk: ${_cleanTimeInput(rawCheckIn)}' : '';

                      Color statusColor = Colors.blueGrey;
                      if (displayStatusText == 'Alfa') {
                        statusColor = Colors.red;
                      } else if (permitStatus == 'approved' || displayStatusText == 'Hadir') {
                        statusColor = Colors.green;
                      } else if (permitStatus == 'pending') {
                        statusColor = Colors.orange;
                      } else if (permitStatus == 'rejected') {
                        statusColor = Colors.red;
                      }

                      return Card(
                        elevation: 0,
                        color: Colors.grey.shade50,
                        margin: const EdgeInsets.only(bottom: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: BorderSide(color: Colors.grey.shade200),
                        ),
                        child: ListTile(
                          dense: true,
                          leading: Icon(
                            title == 'Hadir'
                                ? Icons.check_circle_rounded
                                : title == 'Sakit'
                                    ? Icons.sick_rounded
                                    : title == 'Izin'
                                        ? Icons.assignment_rounded
                                        : Icons.cancel_rounded,
                            color: title == 'Hadir'
                                ? Colors.green
                                : title == 'Sakit'
                                    ? Colors.orange
                                    : title == 'Izin'
                                        ? Colors.blue
                                        : Colors.red,
                          ),
                          title: Text(
                            'Tanggal: $dateStr',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (rawStatus.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2, bottom: 2),
                                  child: Text(
                                    'Status: $displayStatusText',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: statusColor,
                                    ),
                                  ),
                                ),
                              if (checkIn.isNotEmpty) Text(checkIn, style: const TextStyle(fontSize: 11)),
                              Text('Keterangan: $notes', style: const TextStyle(fontSize: 11, color: Colors.black87)),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Tutup', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  void _updateAvatar(String newAvatarUrl) {
    if (!mounted) return;
    setState(() {
      _avatarUrl = newAvatarUrl;
      widget.userData['avatar_url'] = newAvatarUrl;
    });
  }

  Future<void> _refreshDashboard() async {
    await Future.wait([
      _fetchAttendanceSummary(showLoading: true),
      _fetchTodayAttendanceStatus(),
    ]);
  }

  void _showSchoolSchedule(BuildContext context) {
    final classIdDynamic = widget.userData['class_id'] ?? widget.userData['id_kelas'] ?? 1;
    final int classId = int.tryParse(classIdDynamic.toString()) ?? 1;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return ScheduleBottomSheet(
          classId: classId,
          apiService: _apiService,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final String className = _sanitizeInput(widget.userData['class_name']?.toString() ?? '');
    final String major = _sanitizeInput(widget.userData['major']?.toString() ?? '');
    final String displaySubtext = (major.isNotEmpty && major.trim().toLowerCase() != className.trim().toLowerCase())
        ? '$className\n$major'
        : className;

    final String studentName = _sanitizeInput(widget.userData['name']?.toString() ?? 'Siswa SMKN 74');
    final String nis = _sanitizeInput(widget.userData['nis_nip']?.toString() ?? '-');

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E3A8A),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'Dashboard Siswa',
          style: TextStyle(color: Colors.white, fontSize: 18),
        ),
      ),
      drawer: AppDrawer(
        userData: widget.userData,
        role: 'siswa',
        onAvatarUpdated: _updateAvatar,
      ),
      body: RefreshIndicator(
        onRefresh: _refreshDashboard,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF1E3A8A), Color(0xFF2563EB)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF1E3A8A).withValues(alpha: 0.3),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                  ],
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
                            studentName,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'NIS: $nis',
                            style: const TextStyle(fontSize: 13, color: Color(0xEEFFFFFF)),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              displaySubtext,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _isLoadingTodayStatus
                  ? const SizedBox.shrink()
                  : Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: _hasCheckedInToday ? Colors.green.shade50 : Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: _hasCheckedInToday ? Colors.green.shade200 : Colors.orange.shade300,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: _hasCheckedInToday ? Colors.green : Colors.orange,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              _hasCheckedInToday ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _hasCheckedInToday ? 'Status Kehadiran Hari Ini' : 'Perhatian Absensi',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: _hasCheckedInToday ? Colors.green.shade800 : Colors.orange.shade900,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  _hasCheckedInToday
                                      ? 'Anda sudah melakukan absen masuk pada pukul $_todayCheckInTime WIB (Kelas $_todayClassName)'
                                      : 'Anda belum melakukan absen hari ini! Silakan tunjukkan Kartu QR Anda kepada Guru untuk dicatat kehadirannya.',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: _hasCheckedInToday ? Colors.green.shade900 : Colors.orange.shade900,
                                    height: 1.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
              const SizedBox(height: 20),
              const Text(
                'Ringkasan Kehadiran Bulan Ini',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
              ),
              const SizedBox(height: 12),
              _isLoadingSummary
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(16.0),
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : Row(
                      children: [
                        Expanded(
                          child: SummaryCard(
                            title: 'Hadir',
                            count: '$_hadirCount',
                            color: Colors.green,
                            icon: Icons.check_circle_rounded,
                            onTap: () {
                              Future.microtask(() {
                                final list = _historyList.where((e) {
                                  if (e is! Map) return false;
                                  return e['status']?.toString().toLowerCase() == 'hadir';
                                }).toList();
                                if (context.mounted) {
                                  _showDetailDialog(context, 'Hadir', list);
                                }
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SummaryCard(
                            title: 'Izin',
                            count: '$_izinCount',
                            color: Colors.blue,
                            icon: Icons.assignment_rounded,
                            onTap: () {
                              Future.microtask(() {
                                final list = _historyList.where((e) {
                                  if (e is! Map) return false;
                                  final status = e['status']?.toString().toLowerCase() ?? '';
                                  final type = e['type']?.toString().toLowerCase() ?? '';
                                  final category = e['category']?.toString().toLowerCase() ?? '';
                                  return status.contains('izin') || type.contains('izin') || category.contains('izin');
                                }).toList();

                                final finalData = list.isNotEmpty
                                    ? list
                                    : _leaveHistoryList.where((e) {
                                        if (e is! Map) return false;
                                        final status = e['status']?.toString().toLowerCase() ?? '';
                                        final type = e['type']?.toString().toLowerCase() ?? '';
                                        final category = e['category']?.toString().toLowerCase() ?? '';
                                        return status.contains('izin') || type.contains('izin') || category.contains('izin');
                                      }).toList();

                                if (context.mounted) {
                                  _showDetailDialog(context, 'Izin', finalData.isNotEmpty ? finalData : _leaveHistoryList);
                                }
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SummaryCard(
                            title: 'Sakit',
                            count: '$_sakitCount',
                            color: Colors.orange,
                            icon: Icons.sick_rounded,
                            onTap: () {
                              Future.microtask(() {
                                final list = _historyList.where((e) {
                                  if (e is! Map) return false;
                                  final status = e['status']?.toString().toLowerCase() ?? '';
                                  final type = e['type']?.toString().toLowerCase() ?? '';
                                  final category = e['category']?.toString().toLowerCase() ?? '';
                                  return status.contains('sakit') || type.contains('sakit') || category.contains('sakit');
                                }).toList();

                                final finalData = list.isNotEmpty
                                    ? list
                                    : _leaveHistoryList.where((e) {
                                        if (e is! Map) return false;
                                        final status = e['status']?.toString().toLowerCase() ?? '';
                                        final type = e['type']?.toString().toLowerCase() ?? '';
                                        final category = e['category']?.toString().toLowerCase() ?? '';
                                        return status.contains('sakit') || type.contains('sakit') || category.contains('sakit');
                                      }).toList();

                                if (context.mounted) {
                                  _showDetailDialog(context, 'Sakit', finalData.isNotEmpty ? finalData : _leaveHistoryList);
                                }
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SummaryCard(
                            title: 'Alfa',
                            count: '$_alfaCount',
                            color: Colors.red,
                            icon: Icons.cancel_rounded,
                            onTap: () {
                              Future.microtask(() {
                                final list = _historyList.where((e) {
                                  if (e is! Map) return false;
                                  final s = e['status']?.toString().toLowerCase() ?? '';
                                  return s == 'alfa' || s == 'alpa' || s.contains('alpha');
                                }).toList();
                                if (context.mounted) {
                                  _showDetailDialog(context, 'Alfa', list);
                                }
                              });
                            },
                          ),
                        ),
                      ],
                    ),
              if (_isRefreshingSummary)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Center(
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                ),
              const SizedBox(height: 24),
              const Text(
                'Menu Utama',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 16,
                  crossAxisSpacing: 8,
                  childAspectRatio: 0.80,
                  children: [
                    MenuIconItem(
                      icon: Icons.qr_code_rounded,
                      color: const Color(0xFF1E3A8A),
                      label: 'Kartu QR Saya',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => StudentQrCardScreen(userData: widget.userData),
                          ),
                        );
                      },
                    ),
                    MenuIconItem(
                      icon: Icons.history_rounded,
                      color: Colors.teal.shade700,
                      label: 'Riwayat Absen',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => AttendanceScreen(userData: widget.userData),
                          ),
                        );
                      },
                    ),
                    MenuIconItem(
                      icon: Icons.calendar_month_rounded,
                      color: Colors.purple,
                      label: 'Jadwal Sekolah',
                      onTap: () => _showSchoolSchedule(context),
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