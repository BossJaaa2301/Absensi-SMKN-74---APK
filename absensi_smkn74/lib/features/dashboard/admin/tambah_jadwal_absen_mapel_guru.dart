import 'package:flutter/material.dart';
import '../../../core/network/api_service.dart';

class TambahJadwalAbsenMapelScreen extends StatefulWidget {
  final Map<String, dynamic>? scheduleData;

  const TambahJadwalAbsenMapelScreen({super.key, this.scheduleData});

  @override
  State<TambahJadwalAbsenMapelScreen> createState() =>
      _TambahJadwalAbsenMapelScreenState();
}

class _TambahJadwalAbsenMapelScreenState
    extends State<TambahJadwalAbsenMapelScreen> {
  final ApiService _apiService = ApiService();

  // State & Loading untuk data real dari database
  bool _isLoadingData = true;
  bool _isSubmitting = false;

  List<dynamic> _listKelas = [];
  List<dynamic> _listGuru = [];

  // Controller & State untuk form (Disamakan tipenya menjadi String agar aman dengan Dropdown)
  String? selectedKelasId;
  String? selectedHari;
  String? selectedGuruId;
  int? selectedJamKe; // Hanya 1 - 8

  final TextEditingController _mapelController = TextEditingController();
  final TextEditingController _jamMulaiController = TextEditingController();
  final TextEditingController _jamSelesaiController = TextEditingController();

  // Hari dibatasi hanya Senin sampai Jumat saja
  final List<String> listHari = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat'];

  // Jam Ke-1 sampai Jam Ke-8 Murni
  final List<int> listJamKe = [1, 2, 3, 4, 5, 6, 7, 8];

  @override
  void initState() {
    super.initState();
    _fetchRealDatabaseData();
  }

  // Mengambil data real kelas dan guru dari API backend
  Future<void> _fetchRealDatabaseData() async {
    try {
      final responses = await Future.wait<List<dynamic>>([
        _apiService.getAllClasses(),
        _apiService.getAllTeachers(),
      ]);

      if (mounted) {
        setState(() {
          _listKelas = responses[0];
          _listGuru = responses[1];

          final schedule = widget.scheduleData;
          if (schedule != null) {
            final classId =
                (schedule['class_id'] ?? schedule['kelas_id'])?.toString();
            final teacherId =
                (schedule['teacher_id'] ?? schedule['guru_id'] ?? schedule['user_id'])?.toString();

            // Pastikan pencocokan tipe data konsisten (String)
            selectedKelasId = _listKelas
                .map((item) => (item['id'] ?? item['kelas_id']).toString())
                .firstWhere(
                  (id) => id == classId,
                  orElse: () => '',
                );
            if (selectedKelasId == '') selectedKelasId = null;

            selectedGuruId = _listGuru
                .map((item) => (item['user_id'] ?? item['id']).toString())
                .firstWhere(
                  (id) => id == teacherId,
                  orElse: () => '',
                );
            if (selectedGuruId == '') selectedGuruId = null;

            final day =
                schedule['day']?.toString() ?? schedule['hari']?.toString();
            selectedHari = listHari.contains(day) ? day : null;

            final rawJamKe = schedule['jam_ke'];
            if (rawJamKe is int) {
              selectedJamKe = listJamKe.contains(rawJamKe) ? rawJamKe : null;
            } else {
              final jamKeMatch = RegExp(
                r'\d+',
              ).firstMatch(rawJamKe?.toString() ?? '');
              selectedJamKe = jamKeMatch == null
                  ? null
                  : int.tryParse(jamKeMatch.group(0) ?? '');
            }

            _mapelController.text =
                schedule['subject_name']?.toString() ??
                schedule['nama_mapel']?.toString() ??
                '';

            final startTime =
                schedule['start_time']?.toString() ??
                schedule['jam_mulai']?.toString() ??
                '';
            _jamMulaiController.text = startTime.length >= 5
                ? startTime.substring(0, 5)
                : startTime;

            final endTime =
                schedule['end_time']?.toString() ??
                schedule['jam_selesai']?.toString() ??
                '';
            _jamSelesaiController.text = endTime.length >= 5
                ? endTime.substring(0, 5)
                : endTime;
          }

          _isLoadingData = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingData = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memuat data dari database: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // Fungsi Time Picker untuk Jam Mulai & Selesai
  Future<void> _selectTime(
    BuildContext context,
    TextEditingController controller,
  ) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
    if (picked != null && mounted) {
      setState(() {
        controller.text =
            '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
      });
    }
  }

  Future<void> _submitData() async {
    if (selectedKelasId == null ||
        selectedHari == null ||
        selectedGuruId == null ||
        selectedJamKe == null ||
        _mapelController.text.trim().isEmpty ||
        _jamMulaiController.text.isEmpty ||
        _jamSelesaiController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Harap lengkapi semua kolom form secara lengkap!'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_jamSelesaiController.text.compareTo(_jamMulaiController.text) <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Jam selesai harus setelah jam mulai.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (selectedHari == 'Sabtu' || selectedHari == 'Minggu') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Jadwal hanya diperbolehkan pada hari Senin sampai Jumat!',
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final scheduleId =
          widget.scheduleData?['id'] ?? widget.scheduleData?['jadwal_id'];

      final data = {
        'class_id': int.tryParse(selectedKelasId.toString()) ?? selectedKelasId,
        'day': selectedHari,
        'teacher_id': int.tryParse(selectedGuruId.toString()) ?? selectedGuruId,
        'jam_ke': selectedJamKe,
        'subject_name': _mapelController.text.trim(),
        'start_time': _jamMulaiController.text,
        'end_time': _jamSelesaiController.text,
      };

      final success = await _apiService.saveTeacherAttendanceSchedule(
        scheduleId,
        data,
      );

      if (!mounted) return;

      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.scheduleData == null
                  ? 'Jadwal absen guru berhasil ditambahkan.'
                  : 'Jadwal absen guru berhasil diperbarui.',
            ),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal menyimpan jadwal (Cek bentrok jadwal).'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll('Bad state: ', '')),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false); // Mencegah infinite loading
      }
    }
  }

  @override
  void dispose() {
    _mapelController.dispose();
    _jamMulaiController.dispose();
    _jamSelesaiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.scheduleData != null;
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E3A8A),
        elevation: 0,
        title: Text(
          isEditing ? 'Edit Jadwal Absen Guru' : 'Tambah Jadwal Absen Guru',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: _isLoadingData
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Info Banner
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFDBEAFE)),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.info_outline, color: Color(0xFF1E3A8A)),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Lengkapi formulir di bawah untuk mengatur jadwal absensi mata pelajaran guru (Senin s.d. Jumat).',
                            style: TextStyle(
                              color: Color(0xFF1E3A8A),
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Card Form Utama
                  Container(
                    padding: const EdgeInsets.all(20),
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Informasi Kelas & Waktu',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Pilih Kelas (Konsisten menggunakan String ID)
                        DropdownButtonFormField<String>(
                          initialValue: selectedKelasId,
                          decoration: InputDecoration(
                            labelText: 'Pilih Kelas',
                            prefixIcon: const Icon(
                              Icons.book,
                              color: Color(0xFF1E3A8A),
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                          ),
                          items: _listKelas.map((kelas) {
                            final id = (kelas['id'] ?? kelas['kelas_id']).toString();
                            final name =
                                kelas['name'] ?? kelas['nama_kelas'] ?? '';
                            return DropdownMenuItem<String>(
                              value: id,
                              child: Text(name.toString()),
                            );
                          }).toList(),
                          onChanged: (val) =>
                              setState(() => selectedKelasId = val),
                        ),
                        const SizedBox(height: 16),

                        // Hari (Hanya Senin s.d. Jumat)
                        DropdownButtonFormField<String>(
                          initialValue: selectedHari,
                          decoration: InputDecoration(
                            labelText: 'Hari (Senin - Jumat)',
                            prefixIcon: const Icon(
                              Icons.calendar_today,
                              color: Color(0xFF1E3A8A),
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                          ),
                          items: listHari.map((hari) {
                            return DropdownMenuItem<String>(
                              value: hari,
                              child: Text(hari),
                            );
                          }).toList(),
                          onChanged: (val) =>
                              setState(() => selectedHari = val),
                        ),
                        const SizedBox(height: 16),

                        // Guru Pengajar (Konsisten menggunakan String ID)
                        DropdownButtonFormField<String>(
                          initialValue: selectedGuruId,
                          decoration: InputDecoration(
                            labelText: 'Guru Pengajar (Untuk Absen Mapel)',
                            prefixIcon: const Icon(
                              Icons.person,
                              color: Color(0xFF1E3A8A),
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                          ),
                          items: _listGuru.map((guru) {
                            final id = (guru['user_id'] ?? guru['id']).toString();
                            final name = guru['name'] ?? guru['nama'] ?? '';
                            return DropdownMenuItem<String>(
                              value: id,
                              child: Text(name.toString()),
                            );
                          }).toList(),
                          onChanged: (val) =>
                              setState(() => selectedGuruId = val),
                        ),
                        const SizedBox(height: 24),

                        const Text(
                          'Detail Mata Pelajaran',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Jam Ke
                        DropdownButtonFormField<int>(
                          initialValue: selectedJamKe,
                          decoration: InputDecoration(
                            labelText: 'Jam Ke',
                            prefixIcon: const Icon(
                              Icons.access_time,
                              color: Color(0xFF1E3A8A),
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                          ),
                          items: listJamKe.map((jam) {
                            return DropdownMenuItem<int>(
                              value: jam,
                              child: Text('Jam Ke-$jam'),
                            );
                          }).toList(),
                          onChanged: (val) =>
                              setState(() => selectedJamKe = val),
                        ),
                        const SizedBox(height: 16),

                        // Nama Mata Pelajaran
                        TextField(
                          controller: _mapelController,
                          decoration: InputDecoration(
                            labelText: 'Nama Mata Pelajaran',
                            prefixIcon: const Icon(
                              Icons.menu_book,
                              color: Color(0xFF1E3A8A),
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                          ),
                        ),

                        const SizedBox(height: 16),

                        // Tumpuk field waktu pada layar sempit agar tidak overflow.
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final mulaiField = TextField(
                              controller: _jamMulaiController,
                              readOnly: true,
                              onTap: () =>
                                  _selectTime(context, _jamMulaiController),
                              decoration: InputDecoration(
                                labelText: 'Mulai',
                                prefixIcon: const Icon(
                                  Icons.timer,
                                  color: Color(0xFF1E3A8A),
                                ),
                                suffixIcon: const Icon(Icons.arrow_drop_down),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 14,
                                ),
                              ),
                            );
                            final selesaiField = TextField(
                              controller: _jamSelesaiController,
                              readOnly: true,
                              onTap: () =>
                                  _selectTime(context, _jamSelesaiController),
                              decoration: InputDecoration(
                                labelText: 'Selesai',
                                prefixIcon: const Icon(
                                  Icons.timer_off,
                                  color: Color(0xFF1E3A8A),
                                ),
                                suffixIcon: const Icon(Icons.arrow_drop_down),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 14,
                                ),
                              ),
                            );

                            if (constraints.maxWidth < 400) {
                              return Column(
                                children: [
                                  mulaiField,
                                  const SizedBox(height: 12),
                                  selesaiField,
                                ],
                              );
                            }

                            return Row(
                              children: [
                                Expanded(child: mulaiField),
                                const SizedBox(width: 12),
                                Expanded(child: selesaiField),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),

                  // Tombol Simpan / Update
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
                      onPressed: _isSubmitting ? null : _submitData,
                      child: _isSubmitting
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : Text(
                              isEditing ? 'Simpan Perubahan' : 'Simpan Jadwal',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}