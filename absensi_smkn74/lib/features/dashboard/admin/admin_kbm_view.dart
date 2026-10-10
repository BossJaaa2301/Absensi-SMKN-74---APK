import 'package:flutter/material.dart';
import '../../../../core/network/api_service.dart';

// -------------------------------------------------------------------------
// HALAMAN FORM KELOLA, TAMBAH & EDIT JADWAL KBM OLEH ADMIN
// -------------------------------------------------------------------------
class ManageKbmScreen extends StatefulWidget {
  final Map<String, dynamic>?
      scheduleData; // Jika null = Mode Tambah, Jika ada isi = Mode Edit

  const ManageKbmScreen({super.key, this.scheduleData});

  @override
  State<ManageKbmScreen> createState() => _ManageKbmScreenState();
}

class _ManageKbmScreenState extends State<ManageKbmScreen> {
  final ApiService _apiService = ApiService();
  final _formKey = GlobalKey<FormState>();

  List<dynamic> _classList = [];
  bool _isLoadingClasses = true;
  bool _isSubmitting = false;

  int? _selectedClassId;
  String _selectedDay = 'Senin';
  String _selectedJamKe = 'Jam Ke-1';

  final TextEditingController _subjectNameController = TextEditingController();
  final TextEditingController _subjectCodeController = TextEditingController();
  final TextEditingController _startTimeController = TextEditingController(
    text: '07:30',
  );
  final TextEditingController _endTimeController = TextEditingController(
    text: '08:15',
  );

  // Daftar opsi Jam Ke / Sesi yang menampung semua variasi dari database
  final List<String> _jamOptions = [
    'Jam Ke-1',
    'Jam Ke-2',
    'Jam Ke-3',
    'ISTIRAHAT',
    'Jam Ke-4',
    'Jam Ke-5',
    'Jam Ke-6',
    'ISHOMA',
    'Jam Ke-7',
    'Jam Ke-8',
    'Upacara Pengibaran Bendera',
    'Kegiatan Rutin Pembiasaan Pagi',
    'PRAMUKA / RAPAT GURU',
  ];

  @override
  void initState() {
    super.initState();
    _loadClasses();
  }

  // Fungsi pembersih karakter khusus / HTML entity dari database agar kembali normal
  String _cleanString(String? text) {
    if (text == null) return '';
    return text
        .replaceAll('&amp;', '&')
        .replaceAll(RegExp(r'&#x2F;', caseSensitive: false), '/')
        .replaceAll(RegExp(r'&#X2F;', caseSensitive: false), '/')
        .replaceAll('&#x27;', "'")
        .replaceAll('&quot;', '"')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>');
  }

  Future<void> _loadClasses() async {
    setState(() => _isLoadingClasses = true);
    try {
      final classes = await _apiService.getAllClasses();
      if (mounted) {
        setState(() {
          _classList = classes;
          if (_classList.isNotEmpty) {
            if (widget.scheduleData != null) {
              final data = widget.scheduleData!;
              _selectedClassId = int.tryParse(
                data['class_id']?.toString() ?? _classList[0]['id'].toString(),
              );
              _selectedDay = data['day']?.toString() ?? 'Senin';

              // Bersihkan teks subject_name dan subject_code dari HTML entities
              _subjectNameController.text = _cleanString(
                data['subject_name']?.toString(),
              );
              _subjectCodeController.text = _cleanString(
                data['subject_code']?.toString() ?? '-',
              );

              final rawStartTime = data['start_time']?.toString() ?? '07:30:00';
              _startTimeController.text = rawStartTime.length >= 5
                  ? rawStartTime.substring(0, 5)
                  : rawStartTime;

              final rawEndTime = data['end_time']?.toString() ?? '08:15:00';
              _endTimeController.text = rawEndTime.length >= 5
                  ? rawEndTime.substring(0, 5)
                  : rawEndTime;

              // Parsing jam_ke secara aman dan akurat dengan mendekode HTML terlebih dahulu
              final rawJamKe = _cleanString(
                data['jam_ke']?.toString(),
              ).trim().toLowerCase();

              if (rawJamKe.contains('istirahat')) {
                _selectedJamKe = 'ISTIRAHAT';
              } else if (rawJamKe.contains('ishoma')) {
                _selectedJamKe = 'ISHOMA';
              } else if (rawJamKe.contains('pramuka') ||
                  rawJamKe.contains('rapat')) {
                _selectedJamKe = 'PRAMUKA / RAPAT GURU';
              } else if (rawJamKe.contains('upacara')) {
                _selectedJamKe = 'Upacara Pengibaran Bendera';
              } else if (rawJamKe.contains('pembiasaan')) {
                _selectedJamKe = 'Kegiatan Rutin Pembiasaan Pagi';
              } else {
                // Jika berupa angka (misal: '1', '2', dst)
                final numberOnly = rawJamKe.replaceAll(RegExp(r'[^0-9]'), '');
                if (numberOnly.isNotEmpty) {
                  final mappedOption = 'Jam Ke-$numberOnly';
                  _selectedJamKe = _jamOptions.contains(mappedOption)
                      ? mappedOption
                      : 'Jam Ke-1';
                } else {
                  _selectedJamKe = 'Jam Ke-1';
                }
              }
            } else {
              _selectedClassId = int.tryParse(_classList[0]['id'].toString());
            }
          }
          _isLoadingClasses = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingClasses = false);
      }
    }
  }

  bool _isValidTimeFormat(String input) {
    final RegExp timeRegex = RegExp(r'^([0-1]?[0-9]|2[0-3]):[0-5][0-9]$');
    return timeRegex.hasMatch(input.trim());
  }

  Future<void> _selectTime(
    BuildContext context,
    TextEditingController controller,
  ) async {
    TimeOfDay initial = TimeOfDay.now();
    final parts = controller.text.split(':');
    if (parts.length == 2) {
      final h = int.tryParse(parts[0]) ?? initial.hour;
      final m = int.tryParse(parts[1]) ?? initial.minute;
      initial = TimeOfDay(hour: h, minute: m);
    }

    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: initial,
      initialEntryMode: TimePickerEntryMode.dialOnly,
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        );
      },
    );

    if (picked != null) {
      final String hour = picked.hour.toString().padLeft(2, '0');
      final String minute = picked.minute.toString().padLeft(2, '0');
      setState(() {
        controller.text = '$hour:$minute';
      });
    }
  }

  Future<void> _submitSchedule() async {
    if (_isSubmitting) return;
    if (!_formKey.currentState!.validate()) return;

    if (_selectedClassId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pilih kelas terlebih dahulu! Data kelas kosong.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    String finalJamKe = _selectedJamKe;
    if (_selectedJamKe == 'Upacara Pengibaran Bendera') {
      finalJamKe = 'Upacara';
    } else if (_selectedJamKe == 'Kegiatan Rutin Pembiasaan Pagi') {
      finalJamKe = 'Pembiasaan Pagi';
    } else if (_selectedJamKe.startsWith('Jam Ke-')) {
      finalJamKe = _selectedJamKe.replaceAll('Jam Ke-', '');
    }

    try {
      final payload = {
        'class_id': _selectedClassId,
        'subject_name': _subjectNameController.text.trim(),
        'subject_code': _subjectCodeController.text.trim(),
        'jam_ke': finalJamKe,
        'day': _selectedDay,
        'start_time': _startTimeController.text.trim(),
        'end_time': _endTimeController.text.trim(),
        'academic_year': '2026/2027',
      };

      bool success = false;
      if (widget.scheduleData != null) {
        final scheduleId = widget.scheduleData!['id'];
        success = await _apiService.updateKbmSchedule(scheduleId, payload);
      } else {
        success = await _apiService.createKbmSchedule(payload);
      }

      if (mounted) {
        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                widget.scheduleData != null
                    ? 'Berhasil memperbarui jadwal KBM!'
                    : 'Berhasil menambahkan jadwal KBM!',
              ),
              backgroundColor: Colors.green,
            ),
          );
          Navigator.pop(context, true);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Gagal menyimpan ke database. Periksa duplikasi atau bentrok jam.',
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Terjadi kesalahan: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditMode = widget.scheduleData != null;
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
    );
    final focusedBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xFF1E3A8A), width: 1.5),
    );

    final availableJamOptions = _jamOptions;
    final safeDropdownValue = availableJamOptions.contains(_selectedJamKe)
        ? _selectedJamKe
        : availableJamOptions.first;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(
          isEditMode ? 'Edit Jadwal KBM' : 'Tambah Jadwal KBM',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: _isLoadingClasses
          ? const Center(child: CircularProgressIndicator())
          : _classList.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        size: 48,
                        color: Colors.orange,
                      ),
                      const SizedBox(height: 12),
                      const Text('Daftar kelas kosong atau gagal dimuat.'),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1E3A8A),
                        ),
                        onPressed: _loadClasses,
                        child: const Text(
                          'Muat Ulang Kelas',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E3A8A).withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFF1E3A8A).withValues(alpha: 0.1),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.info_outline_rounded,
                                color: Color(0xFF1E3A8A),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  isEditMode
                                      ? 'Silakan ubah formulir di bawah untuk memperbarui jadwal KBM.'
                                      : 'Lengkapi formulir di bawah untuk menambahkan mata pelajaran baru.',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF334155),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.03),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Informasi Kelas & Waktu',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(height: 14),
                              DropdownButtonFormField<int>(
                                initialValue: _selectedClassId,
                                decoration: InputDecoration(
                                  labelText: 'Pilih Kelas',
                                  prefixIcon: const Icon(
                                    Icons.class_rounded,
                                    color: Color(0xFF1E3A8A),
                                    size: 20,
                                  ),
                                  border: inputBorder,
                                  enabledBorder: inputBorder,
                                  focusedBorder: focusedBorder,
                                  filled: true,
                                  fillColor: const Color(0xFFF8FAFC),
                                ),
                                items: _classList.map<DropdownMenuItem<int>>((cls) {
                                  return DropdownMenuItem<int>(
                                    value: int.tryParse(cls['id'].toString()) ?? 0,
                                    child: Text('${cls['name']}'),
                                  );
                                }).toList(),
                                onChanged: (val) =>
                                    setState(() => _selectedClassId = val),
                              ),
                              const SizedBox(height: 16),
                              DropdownButtonFormField<String>(
                                initialValue: _selectedDay,
                                decoration: InputDecoration(
                                  labelText: 'Hari',
                                  prefixIcon: const Icon(
                                    Icons.calendar_today_rounded,
                                    color: Color(0xFF1E3A8A),
                                    size: 20,
                                  ),
                                  border: inputBorder,
                                  enabledBorder: inputBorder,
                                  focusedBorder: focusedBorder,
                                  filled: true,
                                  fillColor: const Color(0xFFF8FAFC),
                                ),
                                items: ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat']
                                    .map((day) {
                                      return DropdownMenuItem(
                                        value: day,
                                        child: Text(day),
                                      );
                                    })
                                    .toList(),
                                onChanged: (val) =>
                                    setState(() => _selectedDay = val!),
                              ),
                              const SizedBox(height: 24),
                              const Text(
                                'Detail Mata Pelajaran',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(height: 14),
                              DropdownButtonFormField<String>(
                                initialValue: safeDropdownValue,
                                decoration: InputDecoration(
                                  labelText: 'Jam Ke / Sesi Khusus',
                                  prefixIcon: const Icon(
                                    Icons.schedule_rounded,
                                    color: Color(0xFF1E3A8A),
                                    size: 20,
                                  ),
                                  border: inputBorder,
                                  enabledBorder: inputBorder,
                                  focusedBorder: focusedBorder,
                                  filled: true,
                                  fillColor: const Color(0xFFF8FAFC),
                                ),
                                items: availableJamOptions.map((jam) {
                                  return DropdownMenuItem<String>(
                                    value: jam,
                                    child: Text(
                                      jam,
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  );
                                }).toList(),
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(() {
                                      _selectedJamKe = val;
                                      if (val == 'ISTIRAHAT') {
                                        _subjectNameController.text = 'ISTIRAHAT';
                                        _subjectCodeController.text = '-';
                                        _startTimeController.text = '09:45';
                                        _endTimeController.text = '10:05';
                                      } else if (val == 'ISHOMA') {
                                        _subjectNameController.text = 'ISHOMA';
                                        _subjectCodeController.text = '-';
                                        _startTimeController.text = '12:20';
                                        _endTimeController.text = '13:30';
                                      } else if (val ==
                                          'Upacara Pengibaran Bendera') {
                                        _subjectNameController.text =
                                            'UPACARA PENGIBARAN BENDERA';
                                        _subjectCodeController.text = '-';
                                        _startTimeController.text = '06:30';
                                        _endTimeController.text = '07:30';
                                      } else if (val ==
                                          'Kegiatan Rutin Pembiasaan Pagi') {
                                        _subjectNameController.text =
                                            'KEGIATAN RUTIN PEMBIASAAN PAGI';
                                        _subjectCodeController.text = '-';
                                        _startTimeController.text = '06:30';
                                        _endTimeController.text = '07:30';
                                      } else if (val == 'PRAMUKA / RAPAT GURU') {
                                        _subjectNameController.text =
                                            'PRAMUKA / RAPAT GURU';
                                        _subjectCodeController.text = '-';
                                        _startTimeController.text = '13:45';
                                        _endTimeController.text = '15:00';
                                      }
                                    });
                                  }
                                },
                              ),
                              const SizedBox(height: 16),
                              TextFormField(
                                controller: _subjectNameController,
                                decoration: InputDecoration(
                                  labelText: 'Nama Mata Pelajaran',
                                  prefixIcon: const Icon(
                                    Icons.book_rounded,
                                    color: Color(0xFF1E3A8A),
                                    size: 20,
                                  ),
                                  border: inputBorder,
                                  enabledBorder: inputBorder,
                                  focusedBorder: focusedBorder,
                                  filled: true,
                                  fillColor: const Color(0xFFF8FAFC),
                                ),
                                validator: (val) =>
                                    val!.isEmpty ? 'Wajib diisi' : null,
                              ),
                              const SizedBox(height: 16),
                              TextFormField(
                                controller: _subjectCodeController,
                                decoration: InputDecoration(
                                  labelText:
                                      'Kode / Keterangan (Cth: X Musik - Teori)',
                                  prefixIcon: const Icon(
                                    Icons.code_rounded,
                                    color: Color(0xFF1E3A8A),
                                    size: 20,
                                  ),
                                  border: inputBorder,
                                  enabledBorder: inputBorder,
                                  focusedBorder: focusedBorder,
                                  filled: true,
                                  fillColor: const Color(0xFFF8FAFC),
                                ),
                              ),
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: _startTimeController,
                                      keyboardType: TextInputType.datetime,
                                      decoration: InputDecoration(
                                        labelText: 'Mulai',
                                        prefixIcon: const Icon(
                                          Icons.access_time_filled_rounded,
                                          color: Color(0xFF1E3A8A),
                                          size: 18,
                                        ),
                                        border: inputBorder,
                                        enabledBorder: inputBorder,
                                        focusedBorder: focusedBorder,
                                        filled: true,
                                        fillColor: const Color(0xFFF8FAFC),
                                        suffixIcon: IconButton(
                                          icon: const Icon(Icons.timer, size: 18),
                                          onPressed: () => _selectTime(
                                            context,
                                            _startTimeController,
                                          ),
                                        ),
                                      ),
                                      validator: (value) {
                                        if (value == null || value.isEmpty) {
                                          return 'Wajib diisi';
                                        }
                                        if (!_isValidTimeFormat(value)) {
                                          return 'Format HH:MM';
                                        }
                                        return null;
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: TextFormField(
                                      controller: _endTimeController,
                                      keyboardType: TextInputType.datetime,
                                      decoration: InputDecoration(
                                        labelText: 'Selesai',
                                        prefixIcon: const Icon(
                                          Icons.access_time_filled_rounded,
                                          color: Color(0xFF1E3A8A),
                                          size: 18,
                                        ),
                                        border: inputBorder,
                                        enabledBorder: inputBorder,
                                        focusedBorder: focusedBorder,
                                        filled: true,
                                        fillColor: const Color(0xFFF8FAFC),
                                        suffixIcon: IconButton(
                                          icon: const Icon(Icons.timer, size: 18),
                                          onPressed: () => _selectTime(
                                            context,
                                            _endTimeController,
                                          ),
                                        ),
                                      ),
                                      validator: (value) {
                                        if (value == null || value.isEmpty) {
                                          return 'Wajib diisi';
                                        }
                                        if (!_isValidTimeFormat(value)) {
                                          return 'Format HH:MM';
                                        }
                                        return null;
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF1E3A8A),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              elevation: 2,
                            ),
                            onPressed: _isSubmitting ? null : _submitSchedule,
                            child: _isSubmitting
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2.5,
                                    ),
                                  )
                                : Text(
                                    isEditMode
                                        ? 'Simpan Perubahan Jadwal'
                                        : 'Simpan Jadwal ke Database',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
    );
  }
}