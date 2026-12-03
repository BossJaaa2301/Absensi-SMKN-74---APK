import 'package:flutter/material.dart';
import '../../../../core/network/api_service.dart';
import 'tambah_jadwal_absen_mapel_guru.dart';

class ManageTeacherAttendanceSchedulesScreen extends StatefulWidget {
  const ManageTeacherAttendanceSchedulesScreen({super.key});

  @override
  State<ManageTeacherAttendanceSchedulesScreen> createState() =>
      _ManageTeacherAttendanceSchedulesScreenState();
}

class _ManageTeacherAttendanceSchedulesScreenState
    extends State<ManageTeacherAttendanceSchedulesScreen> {
  final ApiService _apiService = ApiService();
  bool _isLoading = true;
  List<dynamic> _schedulesList = [];
  List<dynamic> _classesList = [];
  List<dynamic> _teachersList = [];
  String _searchQuery = '';
  String? _selectedDayFilter;

  final List<String> _daysList = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat'];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      // Mengambil data jadwal, daftar kelas, dan daftar guru secara bersamaan
      final responses = await Future.wait<List<dynamic>>([
        _apiService.getTeacherAttendanceSchedules(),
        _apiService.getAllClasses(),
        _apiService.getAllTeachers(),
      ]);

      if (mounted) {
        setState(() {
          _schedulesList = responses[0];
          _classesList = responses[1];
          _teachersList = responses[2];
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memuat data jadwal: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // 1. CREATE: Navigasi ke halaman Tambah Jadwal
  Future<void> _navigateToAddSchedule() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const TambahJadwalAbsenMapelScreen()),
    );
    if (saved == true) {
      _loadData();
    }
  }

  // 2. UPDATE: Dialog Form Edit Jadwal
  void _showEditScheduleDialog(Map<String, dynamic> schedule) {
    dynamic selectedTeacherId = schedule['teacher_id']?.toString();
    dynamic selectedClassId = schedule['class_id']?.toString();
    String selectedDay = _daysList.contains(schedule['day'])
        ? schedule['day']
        : _daysList.first;

    final teacherIds = _teachersList
        .map((teacher) => (teacher['user_id'] ?? teacher['id']).toString())
        .toSet();
    final classIds = _classesList.map((item) => item['id'].toString()).toSet();
    if (!teacherIds.contains(selectedTeacherId)) selectedTeacherId = null;
    if (!classIds.contains(selectedClassId)) selectedClassId = null;

    final subjectController = TextEditingController(
      text: schedule['subject_name'] ?? '',
    );
    final jamKeController = TextEditingController(
      text:
          schedule['jam_ke']?.toString().replaceAll(RegExp(r'[^0-9]'), '') ??
          '1',
    );
    final startTimeController = TextEditingController(
      text: schedule['start_time'] ?? '07:30',
    );
    final endTimeController = TextEditingController(
      text: schedule['end_time'] ?? '08:15',
    );

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: const Text(
                'Edit Jadwal KBM Guru',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
              content: SingleChildScrollView(
                child: SizedBox(
                  width: MediaQuery.of(context).size.width * 0.85,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Dropdown Guru
                      const Text(
                        'Guru Pengampu',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        initialValue: selectedTeacherId,
                        isExpanded: true,
                        decoration: InputDecoration(
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                        ),
                        items: _teachersList.map<DropdownMenuItem<String>>((t) {
                          final id = (t['user_id'] ?? t['id']).toString();
                          return DropdownMenuItem<String>(
                            value: id,
                            child: Text(t['name'] ?? '-'),
                          );
                        }).toList(),
                        onChanged: (val) =>
                            setDialogState(() => selectedTeacherId = val),
                      ),
                      const SizedBox(height: 14),

                      // Dropdown Kelas
                      const Text(
                        'Kelas',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        initialValue: selectedClassId,
                        isExpanded: true,
                        decoration: InputDecoration(
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                        ),
                        items: _classesList.map<DropdownMenuItem<String>>((c) {
                          final id = c['id'].toString();
                          return DropdownMenuItem<String>(
                            value: id,
                            child: Text(c['name'] ?? '-'),
                          );
                        }).toList(),
                        onChanged: (val) =>
                            setDialogState(() => selectedClassId = val),
                      ),
                      const SizedBox(height: 14),

                      // Dropdown Hari
                      const Text(
                        'Hari',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        initialValue: selectedDay,
                        decoration: InputDecoration(
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                        ),
                        items: _daysList
                            .map(
                              (d) => DropdownMenuItem(value: d, child: Text(d)),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setDialogState(() => selectedDay = val);
                          }
                        },
                      ),
                      const SizedBox(height: 14),

                      // Nama Mata Pelajaran
                      const Text(
                        'Mata Pelajaran',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: subjectController,
                        decoration: InputDecoration(
                          hintText: 'Contoh: Matematika',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Jam Ke-
                      const Text(
                        'Jam Ke- (1 - 8)',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: jamKeController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          hintText: '1',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Jam Mulai & Selesai
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Jam Mulai',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                TextField(
                                  controller: startTimeController,
                                  decoration: InputDecoration(
                                    hintText: '07:30',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Jam Selesai',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                TextField(
                                  controller: endTimeController,
                                  decoration: InputDecoration(
                                    hintText: '08:15',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text(
                    'Batal',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E3A8A),
                  ),
                  onPressed: () async {
                    if (selectedTeacherId == null ||
                        selectedClassId == null ||
                        subjectController.text.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Lengkapi form terlebih dahulu.'),
                          backgroundColor: Colors.red,
                        ),
                      );
                      return;
                    }

                    final data = {
                      'teacher_id': int.parse(selectedTeacherId.toString()),
                      'class_id': int.parse(selectedClassId.toString()),
                      'day': selectedDay,
                      'subject_name': subjectController.text.trim(),
                      'jam_ke': int.tryParse(jamKeController.text.trim()) ?? 1,
                      'start_time': startTimeController.text.trim(),
                      'end_time': endTimeController.text.trim(),
                    };

                    final messenger = ScaffoldMessenger.of(this.context);
                    Navigator.pop(context);
                    setState(() => _isLoading = true);

                    try {
                      final success = await _apiService
                          .saveTeacherAttendanceSchedule(schedule['id'], data);
                      if (!mounted) return;

                      if (success) {
                        _loadData();
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text('Jadwal berhasil diperbarui.'),
                            backgroundColor: Colors.green,
                          ),
                        );
                      } else {
                        setState(() => _isLoading = false);
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Gagal memperbarui jadwal (Cek bentrok jadwal).',
                            ),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    } catch (e) {
                      if (!mounted) return;
                      setState(() => _isLoading = false);
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(e.toString().replaceAll('Bad state: ', '')),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  },
                  child: const Text(
                    'Simpan',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // 3. DELETE: Konfirmasi Hapus Jadwal (Dilengkapi try-catch-finally agar aman dari infinite loading)
  void _confirmDelete(dynamic scheduleId, String subjectName) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Hapus Jadwal KBM'),
        content: Text(
          'Apakah Anda yakin ingin menghapus jadwal "$subjectName"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(this.context);
              Navigator.pop(context);
              setState(() => _isLoading = true);

              try {
                await _apiService.deleteTeacherAttendanceSchedule(scheduleId);
                
                if (!mounted) return;
                _loadData();
                messenger.showSnackBar(
                  const SnackBar(
                    content: Text('Jadwal berhasil dihapus.'),
                    backgroundColor: Colors.green,
                  ),
                );
              } catch (e) {
                if (!mounted) return;
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(e.toString().replaceAll('Bad state: ', '')),
                    backgroundColor: Colors.red,
                  ),
                );
              } finally {
                if (mounted) {
                  setState(() => _isLoading = false);
                }
              }
            },
            child: const Text('Hapus', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Filter pencarian berdasarkan nama mapel, guru, atau kelas, serta filter hari
    final filteredSchedules = _schedulesList.where((item) {
      final subject = item['subject_name']?.toString().toLowerCase() ?? '';
      final teacher = item['teacher_name']?.toString().toLowerCase() ?? '';
      final className = item['class_name']?.toString().toLowerCase() ?? '';
      final day = item['day']?.toString().toLowerCase() ?? '';

      final matchesSearch =
          subject.contains(_searchQuery.toLowerCase()) ||
          teacher.contains(_searchQuery.toLowerCase()) ||
          className.contains(_searchQuery.toLowerCase());

      final matchesDay =
          _selectedDayFilter == null ||
          day == _selectedDayFilter!.toLowerCase();

      return matchesSearch && matchesDay;
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text(
          'Kelola Jadwal Guru',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          // Header / Search Bar & Filter Hari
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: Column(
              children: [
                TextField(
                  onChanged: (value) => setState(() => _searchQuery = value),
                  decoration: InputDecoration(
                    hintText: 'Cari mapel, guru, atau kelas...',
                    prefixIcon: const Icon(
                      Icons.search,
                      color: Color(0xFF1E3A8A),
                    ),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: Color(0xFF1E3A8A),
                        width: 1.5,
                      ),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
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
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(width: 8),
                      ..._daysList.map(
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
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1, color: Color(0xFFE2E8F0)),

          // List Data Jadwal KBM (Read, Update, Delete)
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : filteredSchedules.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Icon(
                          Icons.event_busy_rounded,
                          size: 50,
                          color: Colors.grey,
                        ),
                        SizedBox(height: 12),
                        Text(
                          'Tidak ada jadwal ditemukan.',
                          style: TextStyle(color: Colors.grey, fontSize: 14),
                        ),
                      ],
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _loadData,
                    child: ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: filteredSchedules.length,
                      itemBuilder: (context, index) {
                        final item = filteredSchedules[index];
                        final scheduleId = item['id'];
                        final subjectName = item['subject_name'] ?? '-';
                        final teacherName = item['teacher_name'] ?? '-';
                        final className = item['class_name'] ?? '-';
                        final day = item['day'] ?? '-';
                        final jamKe = item['jam_ke'] ?? '-';
                        final startTime = item['start_time'] ?? '-';
                        final endTime = item['end_time'] ?? '-';

                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.03),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFF1E3A8A,
                                  ).withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  day,
                                  style: const TextStyle(
                                    color: Color(0xFF1E3A8A),
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      subjectName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Guru: $teacherName',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: Color(0xFF475569),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Kelas: $className | $jamKe',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Waktu: $startTime - $endTime WIB',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF1E3A8A),
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              // Tombol Aksi Update & Delete
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(
                                      Icons.edit_rounded,
                                      color: Colors.blue,
                                      size: 20,
                                    ),
                                    onPressed: () =>
                                        _showEditScheduleDialog(item),
                                    tooltip: 'Edit Jadwal',
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.delete_rounded,
                                      color: Colors.red,
                                      size: 20,
                                    ),
                                    onPressed: () =>
                                        _confirmDelete(scheduleId, subjectName),
                                    tooltip: 'Hapus Jadwal',
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
      // Tombol Aksi Create
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _navigateToAddSchedule,
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Tambah Jadwal'),
      ),
    );
  }
}