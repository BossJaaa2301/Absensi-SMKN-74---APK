import 'package:flutter/material.dart';
import '../../../../core/network/api_service.dart';

// -------------------------------------------------------------------------
// HALAMAN FORM KELOLA, TAMBAH & EDIT JADWAL KBM OLEH ADMIN
// -------------------------------------------------------------------------
class ManageKbmScreen extends StatefulWidget {
  final Map<String, dynamic>? scheduleData; // Jika null = Mode Tambah, Jika ada isi = Mode Edit

  const ManageKbmScreen({super.key, this.scheduleData});

  @override
  State<ManageKbmScreen> createState() => _ManageKbmScreenState();
}

class _ManageKbmScreenState extends State<ManageKbmScreen> {
  final ApiService _apiService = ApiService();
  final _formKey = GlobalKey<FormState>();

  List<dynamic> _classList = [];
  bool _isLoadingClasses = true;
  bool _isSubmitting = false; // Pengaman untuk mencegah klik ganda/request paralel

  int? _selectedClassId;
  String _selectedDay = 'Senin';
  String _selectedJamKe = 'Jam Ke-0';

  final TextEditingController _subjectNameController = TextEditingController();
  final TextEditingController _subjectCodeController = TextEditingController();
  final TextEditingController _startTimeController = TextEditingController(text: '06:30');
  final TextEditingController _endTimeController = TextEditingController(text: '07:30');

  // Daftar opsi Jam Ke disesuaikan dari Jam Ke-0 sampai Jam Ke-8
  final List<String> _jamOptions = [
    'Jam Ke-0',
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

  Future<void> _loadClasses() async {
    setState(() => _isLoadingClasses = true);
    try {
      final classes = await _apiService.getAllClasses();
      if (mounted) {
        setState(() {
          _classList = classes;
          if (_classList.isNotEmpty) {
            // Jika dalam mode Edit, petakan data awal dari widget.scheduleData
            if (widget.scheduleData != null) {
              final data = widget.scheduleData!;
              _selectedClassId = int.tryParse(data['class_id']?.toString() ?? _classList[0]['id'].toString());
              _selectedDay = data['day']?.toString() ?? 'Senin';
              _subjectNameController.text = data['subject_name']?.toString() ?? '';
              _subjectCodeController.text = data['subject_code']?.toString() ?? '-';
              
              final rawStartTime = data['start_time']?.toString() ?? '06:30:00';
              _startTimeController.text = rawStartTime.length >= 5 ? rawStartTime.substring(0, 5) : rawStartTime;

              final rawEndTime = data['end_time']?.toString() ?? '07:30:00';
              _endTimeController.text = rawEndTime.length >= 5 ? rawEndTime.substring(0, 5) : rawEndTime;

              // Tentukan dropdown Jam Ke berdasarkan data database jika ada
              final rawJamKe = data['jam_ke']?.toString() ?? '0';
              if (rawJamKe == '0') {
                _selectedJamKe = 'Jam Ke-0';
              } else {
                _selectedJamKe = 'Jam Ke-$rawJamKe';
                if (!_jamOptions.contains(_selectedJamKe)) {
                  _selectedJamKe = 'Jam Ke-0';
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

  // Fungsi validasi regex ketat format jam (HH:MM)
  bool _isValidTimeFormat(String input) {
    final RegExp timeRegex = RegExp(r'^([0-1]?[0-9]|2[0-3]):[0-5][0-9]$');
    return timeRegex.hasMatch(input.trim());
  }

  // Fungsi helper untuk memanggil TimePicker bawaan Flutter
  Future<void> _selectTime(BuildContext context, TextEditingController controller) async {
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
        const SnackBar(content: Text('Pilih kelas terlebih dahulu! Data kelas kosong.')),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    String finalJamKe = _selectedJamKe;
    if (_selectedJamKe == 'Upacara Pengibaran Bendera' || 
        _selectedJamKe == 'Kegiatan Rutin Pembiasaan Pagi' || 
        _selectedJamKe == 'Jam Ke-0') {
      finalJamKe = '0';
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
        'start_time': '${_startTimeController.text.trim()}:00',
        'end_time': '${_endTimeController.text.trim()}:00',
        'academic_year': '2026/2027',
      };

      bool success = false;
      if (widget.scheduleData != null) {
        // Mode EDIT (Update)
        final scheduleId = widget.scheduleData!['id'];
        success = await _apiService.updateKbmSchedule(scheduleId, payload);
      } else {
        // Mode TAMBAH (Create)
        success = await _apiService.createKbmSchedule(payload);
      }

      if (mounted) {
        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(widget.scheduleData != null ? 'Berhasil memperbarui jadwal KBM!' : 'Berhasil menambahkan jadwal KBM!')),
          );
          Navigator.pop(context);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Gagal menyimpan perubahan ke database.')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Terjadi kesalahan: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditMode = widget.scheduleData != null;
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
    );
    final focusedBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xFF64748B), width: 1.5),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditMode ? 'Edit Jadwal KBM (Admin)' : 'Tambah Jadwal KBM (Admin)'),
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
      ),
      body: _isLoadingClasses
          ? const Center(child: CircularProgressIndicator())
          : _classList.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('Daftar kelas kosong atau gagal dimuat dari server.'),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: _loadClasses,
                        child: const Text('Muat Ulang Kelas'),
                      ),
                    ],
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        DropdownButtonFormField<int>(
                          initialValue: _selectedClassId,
                          decoration: InputDecoration(
                            labelText: 'Pilih Kelas',
                            border: inputBorder,
                            enabledBorder: inputBorder,
                            focusedBorder: focusedBorder,
                          ),
                          items: _classList.map<DropdownMenuItem<int>>((cls) {
                            return DropdownMenuItem<int>(
                              value: int.tryParse(cls['id'].toString()) ?? 0,
                              child: Text('${cls['name']}'),
                            );
                          }).toList(),
                          onChanged: (val) => setState(() => _selectedClassId = val),
                        ),
                        const SizedBox(height: 16),
                        DropdownButtonFormField<String>(
                          initialValue: _selectedDay,
                          decoration: InputDecoration(
                            labelText: 'Hari',
                            border: inputBorder,
                            enabledBorder: inputBorder,
                            focusedBorder: focusedBorder,
                          ),
                          items: ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat'].map((day) {
                            return DropdownMenuItem(value: day, child: Text(day));
                          }).toList(),
                          onChanged: (val) => setState(() => _selectedDay = val!),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _subjectNameController,
                          decoration: InputDecoration(
                            labelText: 'Nama Mata Pelajaran',
                            border: inputBorder,
                            enabledBorder: inputBorder,
                            focusedBorder: focusedBorder,
                          ),
                          validator: (val) => val!.isEmpty ? 'Wajib diisi' : null,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _subjectCodeController,
                          decoration: InputDecoration(
                            labelText: 'Kode / Keterangan (Cth: X Musik - Teori)',
                            border: inputBorder,
                            enabledBorder: inputBorder,
                            focusedBorder: focusedBorder,
                          ),
                        ),
                        const SizedBox(height: 16),
                        DropdownButtonFormField<String>(
                          initialValue: _selectedJamKe,
                          decoration: InputDecoration(
                            labelText: 'Jam Ke / Sesi',
                            border: inputBorder,
                            enabledBorder: inputBorder,
                            focusedBorder: focusedBorder,
                          ),
                          items: _jamOptions.map((jam) {
                            return DropdownMenuItem<String>(
                              value: jam,
                              child: Text(jam),
                            );
                          }).toList(),
                          onChanged: (val) {
                            setState(() {
                              _selectedJamKe = val!;
                              if (val == 'ISTIRAHAT') {
                                _subjectNameController.text = 'ISTIRAHAT';
                                _subjectCodeController.text = '-';
                                _startTimeController.text = '09:45';
                                _endTimeController.text = '10:00';
                              } else if (val == 'ISHOMA') {
                                _subjectNameController.text = 'ISHOMA';
                                _subjectCodeController.text = '-';
                                _startTimeController.text = '12:15';
                                _endTimeController.text = '13:30';
                              } else if (val == 'Upacara Pengibaran Bendera') {
                                _subjectNameController.text = 'UPACARA PENGIBARAN BENDERA';
                                _subjectCodeController.text = '-';
                                _startTimeController.text = '06:30';
                                _endTimeController.text = '07:30';
                              } else if (val == 'Kegiatan Rutin Pembiasaan Pagi') {
                                _subjectNameController.text = 'KEGIATAN RUTIN PEMBIASAAN PAGI';
                                _subjectCodeController.text = '-';
                                _startTimeController.text = '06:30';
                                _endTimeController.text = '07:30';
                              } else if (val == 'Jam Ke-0') {
                                _subjectNameController.text = '';
                                _subjectCodeController.text = '-';
                                _startTimeController.text = '06:30';
                                _endTimeController.text = '07:30';
                              } else if (val == 'PRAMUKA / RAPAT GURU') {
                                _subjectNameController.text = 'PRAMUKA / RAPAT GURU';
                                _subjectCodeController.text = '-';
                                _startTimeController.text = '13:45';
                                _endTimeController.text = '15:00';
                              }
                            });
                          },
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _startTimeController,
                                keyboardType: TextInputType.datetime,
                                decoration: InputDecoration(
                                  labelText: 'Jam Mulai (HH:MM)',
                                  border: inputBorder,
                                  enabledBorder: inputBorder,
                                  focusedBorder: focusedBorder,
                                  suffixIcon: IconButton(
                                    icon: const Icon(Icons.access_time),
                                    onPressed: () => _selectTime(context, _startTimeController),
                                  ),
                                ),
                                validator: (value) {
                                  if (value == null || value.isEmpty) return 'Wajib diisi';
                                  if (!_isValidTimeFormat(value)) return 'Format harus HH:MM';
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
                                  labelText: 'Jam Selesai (HH:MM)',
                                  border: inputBorder,
                                  enabledBorder: inputBorder,
                                  focusedBorder: focusedBorder,
                                  suffixIcon: IconButton(
                                    icon: const Icon(Icons.access_time),
                                    onPressed: () => _selectTime(context, _endTimeController),
                                  ),
                                ),
                                validator: (value) {
                                  if (value == null || value.isEmpty) return 'Wajib diisi';
                                  if (!_isValidTimeFormat(value)) return 'Format harus HH:MM';
                                  return null;
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF1E3A8A),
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
                                    isEditMode ? 'Simpan Perubahan Jadwal' : 'Simpan Jadwal ke Database',
                                    style: const TextStyle(
                                      color: Colors.white,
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