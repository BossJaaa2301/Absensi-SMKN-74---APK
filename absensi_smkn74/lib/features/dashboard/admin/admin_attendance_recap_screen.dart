import 'package:flutter/material.dart';
import '../../../core/network/api_service.dart';

class AdminAttendanceRecapScreen extends StatefulWidget {
  const AdminAttendanceRecapScreen({super.key});

  @override
  State<AdminAttendanceRecapScreen> createState() => _AdminAttendanceRecapScreenState();
}

class _AdminAttendanceRecapScreenState extends State<AdminAttendanceRecapScreen> {
  final ApiService _apiService = ApiService();

  bool _isLoadingClasses = true;
  bool _isLoadingRecap = false;
  
  List<dynamic> _classList = [];
  List<dynamic> _recapList = [];

  // Filter State
  int? _selectedClassId;
  String _selectedPeriodType = 'monthly'; // 'monthly' atau 'weekly'
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _fetchClasses();
  }

  // Helper sanitasi teks ringan untuk Flutter (XSS Prevention)
  String _sanitize(String? val) {
    if (val == null) return '';
    return val
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&#x27;')
        .replaceAll('/', '&#x2F;');
  }

  // 1. Ambil Daftar Kelas untuk Dropdown
  Future<void> _fetchClasses() async {
    try {
      final classes = await _apiService.getAllClasses();
      if (mounted) {
        setState(() {
          _classList = classes;
          _isLoadingClasses = false;
          if (_classList.isNotEmpty) {
            _selectedClassId = _classList[0]['id'];
            _fetchRecapData(); // Otomatis ambil data rekap kelas pertama
          }
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingClasses = false);
      print('Gagal memuat kelas: $e');
    }
  }

  // 2. Ambil Data Rekapitulasi Berdasarkan Kelas & Periode
  Future<void> _fetchRecapData() async {
    if (_selectedClassId == null) return;

    setState(() => _isLoadingRecap = true);

    try {
      final response = await _apiService.getAttendanceRecapByClass(
        classId: _selectedClassId!,
        type: _selectedPeriodType,
        date: _selectedDate,
      );

      if (response.statusCode == 200 && response.data['success'] == true) {
        if (mounted) {
          setState(() {
            _recapList = response.data['data'] ?? [];
            _isLoadingRecap = false;
          });
        }
      } else {
        if (mounted) setState(() => _isLoadingRecap = false);
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingRecap = false);
      print('Gagal mengambil rekap: $e');
    }
  }

  // Pilih Tanggal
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
      _fetchRecapData();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E3A8A),
        title: const Text('Rekapitulasi Kehadiran Siswa', style: TextStyle(color: Colors.white, fontSize: 16)),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: _isLoadingClasses
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Bagian Filter Panel (Pilih Kelas, Periode, & Tanggal)
                Container(
                  padding: const EdgeInsets.all(16),
                  color: Colors.white,
                  child: Column(
                    children: [
                      // Dropdown Kelas
                      DropdownButtonFormField<int>(
                        value: _selectedClassId,
                        decoration: InputDecoration(
                          labelText: 'Pilih Kelas',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        ),
                        items: _classList.map<DropdownMenuItem<int>>((cls) {
                          return DropdownMenuItem<int>(
                            value: cls['id'],
                            child: Text(_sanitize(cls['name'])),
                          );
                        }).toList(),
                        onChanged: (val) {
                          setState(() => _selectedClassId = val);
                          _fetchRecapData();
                        },
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          // Dropdown Tipe Periode (Mingguan / Bulanan)
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _selectedPeriodType,
                              decoration: InputDecoration(
                                labelText: 'Periode',
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              ),
                              items: const [
                                DropdownMenuItem(value: 'monthly', child: Text('Bulanan')),
                                DropdownMenuItem(value: 'weekly', child: Text('Mingguan')),
                              ],
                              onChanged: (val) {
                                setState(() => _selectedPeriodType = val!);
                                _fetchRecapData();
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          // Tombol Pilih Tanggal Acuan
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _selectDate(context),
                              icon: const Icon(Icons.calendar_today, size: 16),
                              label: Text("${_selectedDate.day}-${_selectedDate.month}-${_selectedDate.year}"),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),

                // Bagian Tabel / Daftar Rekapitulasi Siswa
                Expanded(
                  child: _isLoadingRecap
                      ? const Center(child: CircularProgressIndicator())
                      : _recapList.isEmpty
                          ? const Center(child: Text('Tidak ada data rekap untuk kelas ini.'))
                          : ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: _recapList.length,
                              itemBuilder: (context, index) {
                                final student = _recapList[index];
                                final name = _sanitize(student['student_name']);
                                final nisn = _sanitize(student['nisn']);
                                final hadir = student['total_hadir'] ?? 0;
                                final izin = student['total_izin'] ?? 0;
                                final sakit = student['total_sakit'] ?? 0;
                                final alpha = student['total_alpha'] ?? 0;

                                return Card(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  elevation: 2,
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          name,
                                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A)),
                                        ),
                                        const SizedBox(height: 2),
                                        Text('NISN: $nisn', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                                        const Divider(height: 16),
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                                          children: [
                                            _buildBadge('Hadir', '$hadir', Colors.green),
                                            _buildBadge('Izin', '$izin', Colors.blue),
                                            _buildBadge('Sakit', '$sakit', Colors.orange),
                                            _buildBadge('Alpha', '$alpha', Colors.red),
                                          ],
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
    );
  }

  Widget _buildBadge(String label, String count, Color color) {
    return Column(
      children: [
        Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Text(
            count,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: color),
          ),
        ),
      ],
    );
  }
}