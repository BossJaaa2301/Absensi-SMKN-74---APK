import 'package:flutter/material.dart';
import '../../../../core/network/api_service.dart';
import 'admin_kbm_view.dart';

class ManageScheduleListScreen extends StatefulWidget {
  const ManageScheduleListScreen({super.key});

  @override
  State<ManageScheduleListScreen> createState() =>
      _ManageScheduleListScreenState();
}

class _ManageScheduleListScreenState extends State<ManageScheduleListScreen> {
  final ApiService _apiService = ApiService();

  List<dynamic> _classList = [];
  List<dynamic> _scheduleList = [];
  bool _isLoading = true;

  int? _selectedClassId;
  String _selectedDay = 'Senin';

  final List<String> _days = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat'];

  @override
  void initState() {
    super.initState();
    _loadClassesAndSchedules();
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

  // Memuat data kelas terlebih dahulu, lalu ambil jadwal berdasarkan kelas & hari default
  Future<void> _loadClassesAndSchedules() async {
    setState(() => _isLoading = true);
    try {
      final classes = await _apiService.getAllClasses();
      if (classes.isNotEmpty) {
        _classList = classes;
        _selectedClassId = int.tryParse(_classList[0]['id'].toString());
        await _fetchSchedules();
      }
    } catch (e) {
      debugPrint('❌ Error memuat kelas: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // Mengambil data jadwal KBM berdasarkan kelas yang dipilih
  Future<void> _fetchSchedules() async {
    if (_selectedClassId == null) return;
    setState(() => _isLoading = true);
    try {
      final rawList = await _apiService.getKbmByClass(_selectedClassId!);

      // Filter jadwal berdasarkan hari yang dipilih oleh admin
      setState(() {
        _scheduleList = rawList.where((item) {
          final itemDay = (item['day'] ?? '').toString().trim().toLowerCase();
          return itemDay == _selectedDay.toLowerCase();
        }).toList();

        // Urutkan berdasarkan jam mulai (start_time)
        _scheduleList.sort((a, b) {
          final timeA = (a['start_time'] ?? '').toString();
          final timeB = (b['start_time'] ?? '').toString();
          return timeA.compareTo(timeB);
        });

        _isLoading = false;
      });
    } catch (e) {
      debugPrint('❌ Error mengambil jadwal KBM: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // Fungsi untuk Menghapus Jadwal (Delete)
  Future<void> _deleteSchedule(dynamic scheduleId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus Jadwal'),
        content: const Text(
          'Apakah Anda yakin ingin menghapus jadwal KBM ini dari sistem?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        final success = await _apiService.deleteKbmSchedule(scheduleId);
        if (!mounted) return;
        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Jadwal KBM berhasil dihapus!')),
          );
          _fetchSchedules(); // Refresh list
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Gagal menghapus jadwal dari server.'),
            ),
          );
        }
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Terjadi kesalahan: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(
          'Kelola Jadwal KBM (CRUD)',
        ),
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // Bagian Filter Kelas dan Hari untuk Admin
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: Column(
              children: [
                // Dropdown Pilih Kelas
                DropdownButtonFormField<int>(
                  initialValue: _selectedClassId,
                  decoration: InputDecoration(
                    labelText: 'Pilih Kelas',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                  items: _classList.map<DropdownMenuItem<int>>((cls) {
                    return DropdownMenuItem<int>(
                      value: int.tryParse(cls['id'].toString()),
                      child: Text('${cls['name']}'),
                    );
                  }).toList(),
                  onChanged: (val) {
                    setState(() => _selectedClassId = val);
                    _fetchSchedules();
                  },
                ),
                const SizedBox(height: 12),
                // Pilihan Hari (Horizontal ListView / Chips)
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: _days.map((day) {
                      final isSelected = day == _selectedDay;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(day),
                          selected: isSelected,
                          selectedColor: const Color(0xFF1E3A8A),
                          labelStyle: TextStyle(
                            color: isSelected ? Colors.white : Colors.black87,
                            fontWeight: FontWeight.bold,
                          ),
                          onSelected: (selected) {
                            if (selected) {
                              setState(() => _selectedDay = day);
                              _fetchSchedules();
                            }
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // List Data Jadwal KBM
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _scheduleList.isEmpty
                ? Center(
                    child: Text(
                      'Belum ada jadwal KBM untuk kelas & hari ini.',
                      style: TextStyle(color: Colors.grey),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _scheduleList.length,
                    itemBuilder: (context, index) {
                      final item = _scheduleList[index];

                      // Bersihkan teks menggunakan _cleanString agar entity HTML teratasi
                      final subjectName = _cleanString(
                        item['subject_name']?.toString() ?? '-',
                      );
                      final subjectCode = _cleanString(
                        item['subject_code']?.toString() ?? '-',
                      );

                      final startTime =
                          item['start_time']?.toString().substring(0, 5) ??
                          '00:00';
                      final endTime =
                          item['end_time']?.toString().substring(0, 5) ??
                          '00:00';
                      final jamKe = (item['jam_ke'] ?? '').toString().trim();

                      // Cek apakah aktivitas khusus yang tidak perlu menampilkan teks Sesi / Jam Ke-
                      final upperSubject = subjectName.toUpperCase();
                      final bool isHapusSesi =
                          upperSubject.contains('UPACARA') ||
                          upperSubject.contains('ISTIRAHAT') ||
                          upperSubject.contains('ISHOMA') ||
                          upperSubject.contains('PEMBIASAAN') ||
                          upperSubject.contains('PRAMUKA') ||
                          upperSubject.contains('RAPAT GURU') ||
                          jamKe == '0' ||
                          jamKe.isEmpty;

                      return Card(
                        elevation: 0,
                        margin: const EdgeInsets.only(bottom: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: Colors.grey.shade200),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(16),
                          title: Text(
                            subjectName.toUpperCase(),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 4),
                              Text(
                                'Waktu: $startTime - $endTime WIB',
                                style: const TextStyle(fontSize: 12),
                              ),
                              Text(
                                'Keterangan: $subjectCode',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey,
                                ),
                              ),
                              if (item['teacher_name'] != null &&
                                  item['teacher_name']
                                      .toString()
                                      .trim()
                                      .isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.person_pin_rounded,
                                      size: 14,
                                      color: Color(0xFF1E3A8A),
                                    ),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        'Guru: ${_cleanString(item['teacher_name'].toString())}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF1E3A8A),
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ],

                              // Label Sesi hanya dirender jika BUKAN aktivitas khusus
                              if (!isHapusSesi) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'Sesi: Jam Ke-$jamKe',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.blue,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Tombol Update / Edit
                              IconButton(
                                icon: const Icon(
                                  Icons.edit,
                                  color: Colors.orange,
                                ),
                                onPressed: () async {
                                  await Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => ManageKbmScreen(
                                        scheduleData: item,
                                      ),
                                    ),
                                  );
                                  _fetchSchedules(); // Refresh setelah kembali
                                },
                              ),
                              // Tombol Delete
                              IconButton(
                                icon: const Icon(
                                  Icons.delete,
                                  color: Colors.red,
                                ),
                                onPressed: () => _deleteSchedule(item['id']),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      // Tombol Tambah Jadwal Baru (Create)
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF1E3A8A),
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const ManageKbmScreen(),
            ),
          );
          _fetchSchedules(); // Refresh list setelah menambah jadwal baru
        },
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text(
          'Tambah Jadwal',
          style: TextStyle(color: Colors.white),
        ),
      ),
    );
  }
}
