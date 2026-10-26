import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/network/api_service.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/admin_qr_print_helper.dart';

class AdminStudentQrScreen extends StatefulWidget {
  final int? initialClassId;
  final String? initialClassName;

  const AdminStudentQrScreen({
    super.key,
    this.initialClassId,
    this.initialClassName,
  });

  @override
  State<AdminStudentQrScreen> createState() => _AdminStudentQrScreenState();
}

class _AdminStudentQrScreenState extends State<AdminStudentQrScreen> {
  final ApiService _apiService = ApiService();

  bool _isLoadingClasses = true;
  bool _isLoadingStudents = false;

  List<dynamic> _classList = [];
  int _selectedClassId = 0; // 0 = Semua Kelas
  String _selectedClassName = 'Semua Kelas';

  List<dynamic> _studentList = [];
  List<dynamic> _filteredStudentList = [];
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchClasses();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // 1. Ambil Seluruh Daftar Kelas untuk Dropdown
  Future<void> _fetchClasses() async {
    try {
      final classes = await _apiService.getAllClasses();
      if (mounted) {
        setState(() {
          _classList = classes;
          _isLoadingClasses = false;

          if (widget.initialClassId != null && widget.initialClassId! > 0) {
            _selectedClassId = widget.initialClassId!;
            _selectedClassName = widget.initialClassName ??
                _findClassName(widget.initialClassId!) ??
                'Kelas';
          } else {
            _selectedClassId = 0;
            _selectedClassName = 'Semua Kelas';
          }
        });

        // Memanggil fetch students setelah kelas berhasil dimuat
        await _fetchStudents();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingClasses = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat daftar kelas: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  String? _findClassName(int classId) {
    for (final c in _classList) {
      final id = int.tryParse(c['id']?.toString() ?? '') ?? 0;
      if (id == classId) {
        return c['name']?.toString();
      }
    }
    return null;
  }

  // 2. Ambil Daftar Siswa Langsung dari Endpoint Admin QR (/api/admin/students-qr)
  Future<void> _fetchStudents() async {
    setState(() {
      _isLoadingStudents = true;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';
      final baseUrl = AppConstants.baseUrl;

      final url = Uri.parse('$baseUrl/admin/students-qr');
      debugPrint('Fetching students from: $url');

      final response = await http.get(
        url,
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
          'ngrok-skip-browser-warning': 'true',
        },
      );

      debugPrint('Response Status: ${response.statusCode}');
      debugPrint('Response Body: ${response.body}');

      List<dynamic> allStudents = [];
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map && decoded['success'] == true) {
          allStudents = decoded['data'] ?? [];
        } else if (decoded is List) {
          allStudents = decoded;
        }
      }

      // Filter berdasarkan kelas jika _selectedClassId > 0
      List<dynamic> targetStudents = allStudents;
      if (_selectedClassId > 0) {
        targetStudents = allStudents.where((s) {
          final cId = int.tryParse(s['class_id']?.toString() ?? '0') ?? 0;
          return cId == _selectedClassId;
        }).toList();
      }

      // Urutkan siswa A-Z berdasarkan nama
      targetStudents.sort((a, b) {
        final nameA = (a['name'] ?? '').toString().toLowerCase();
        final nameB = (b['name'] ?? '').toString().toLowerCase();
        return nameA.compareTo(nameB);
      });

      if (mounted) {
        setState(() {
          _studentList = targetStudents;
          _filteredStudentList = targetStudents;
          _isLoadingStudents = false;
        });
        _onSearchChanged();
      }
    } catch (e) {
      debugPrint('Error fetching students: $e');
      if (mounted) {
        setState(() => _isLoadingStudents = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat data QR siswa: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  // 3. Filter Pencarian Real-Time (Nama, NIS, atau Kelas)
  void _onSearchChanged() {
    final query = _searchController.text.trim().toLowerCase();
    setState(() {
      if (query.isEmpty) {
        _filteredStudentList = _studentList;
      } else {
        _filteredStudentList = _studentList.where((s) {
          final name = (s['name'] ?? '').toString().toLowerCase();
          final nis = (s['nis'] ?? s['nis_nip'] ?? '').toString().toLowerCase();
          final cls = (s['class_name'] ?? '').toString().toLowerCase();
          return name.contains(query) || nis.contains(query) || cls.contains(query);
        }).toList();
      }
    });
  }

  // 4. CETAK SELURUH QR CODE 1 KELAS / SEMUA SISWA (BATCH PRINT)
  Future<void> _printWholeClassQr() async {
    final studentsToPrint = _filteredStudentList.isNotEmpty ? _filteredStudentList : _studentList;

    if (studentsToPrint.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak ada data siswa untuk dicetak.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      await AdminQrPrintHelper.printClassQrs(
        context: context,
        students: studentsToPrint,
        className: _selectedClassName,
      );
    } finally {
      if (mounted) Navigator.pop(context);
    }
  }

  // 5. CETAK QR CODE TUNGGAL PER SISWA
  Future<void> _printSingleStudent(Map<String, dynamic> student) async {
    final sClassName = student['class_name']?.toString() ?? _selectedClassName;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      await AdminQrPrintHelper.printSingleStudentQr(
        context: context,
        student: student,
        className: sClassName,
      );
    } finally {
      if (mounted) Navigator.pop(context);
    }
  }

  // 6. POPUP PREVIEW KARTU QR BESAR (DIAMANKAN DENGAN SINGLECHILDSCROLLVIEW)
  void _showStudentQrModal(Map<String, dynamic> student) {
    final sName = student['name']?.toString() ?? 'Siswa';
    final sNis = student['nis']?.toString() ?? student['nis_nip']?.toString() ?? '-';
    final sId = student['id'] ?? student['user_id'] ?? sNis;
    final sClassName = student['class_name']?.toString() ?? _selectedClassName;
    final sClassId = student['class_id'] ?? _selectedClassId;

    final qrData = AdminQrPrintHelper.buildQrPayload(
      studentId: sId,
      nis: sNis,
      name: sName,
      className: sClassName,
      classId: sClassId,
    );

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          contentPadding: const EdgeInsets.all(20),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.school_rounded, color: Color(0xFF1E3A8A), size: 24),
                      const SizedBox(width: 8),
                      const Text(
                        'SMKN 74 JAKARTA',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E3A8A),
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Divider(height: 1),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.grey.shade300),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: QrImageView(
                      data: qrData,
                      version: QrVersions.auto,
                      size: 210.0,
                      backgroundColor: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    sName,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                  ),
                  const SizedBox(height: 4),
                  Text('NIS: $sNis', style: const TextStyle(fontSize: 13, color: Colors.blueGrey)),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E3A8A).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      sClassName,
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Tutup', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton.icon(
              icon: const Icon(Icons.print_rounded, size: 16, color: Colors.white),
              label: const Text('Cetak PDF', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1E3A8A),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () {
                Navigator.pop(context);
                _printSingleStudent(student);
              },
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        title: const Text('QR Code Absensi Siswa', style: TextStyle(color: Colors.white, fontSize: 16)),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.print_rounded, color: Colors.white),
            tooltip: 'Cetak Seluruh QR ($_selectedClassName)',
            onPressed: _studentList.isEmpty ? null : _printWholeClassQr,
          ),
        ],
      ),
      body: _isLoadingClasses
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  color: Colors.white,
                  child: Column(
                    children: [
                      InputDecorator(
                        decoration: InputDecoration(
                          labelText: 'Filter Kelas',
                          prefixIcon: const Icon(Icons.class_rounded, color: Color(0xFF1E3A8A)),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int>(
                            value: _selectedClassId,
                            isExpanded: true,
                            icon: const Icon(Icons.arrow_drop_down, color: Color(0xFF1E3A8A)),
                            items: [
                              const DropdownMenuItem<int>(
                                value: 0,
                                child: Text(
                                  '🌟 Semua Kelas (Seluruh Siswa)',
                                  style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A)),
                                ),
                              ),
                              ..._classList.map<DropdownMenuItem<int>>((cls) {
                                final classId = int.tryParse(cls['id']?.toString() ?? '0') ?? 0;
                                return DropdownMenuItem<int>(
                                  value: classId,
                                  child: Text(cls['name']?.toString() ?? '-'),
                                );
                              }),
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                setState(() {
                                  _selectedClassId = val;
                                  if (val == 0) {
                                    _selectedClassName = 'Semua Kelas';
                                  } else {
                                    _selectedClassName = _findClassName(val) ?? 'Kelas';
                                  }
                                });
                                _fetchStudents();
                              }
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _searchController,
                              decoration: InputDecoration(
                                hintText: 'Ketik nama, NIS, atau kelas...',
                                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                                suffixIcon: _searchController.text.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(Icons.clear_rounded, size: 18),
                                        onPressed: () {
                                          _searchController.clear();
                                        },
                                      )
                                    : null,
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF1E3A8A),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            icon: const Icon(Icons.print_rounded, size: 18, color: Colors.white),
                            label: Text(
                              _selectedClassId == 0 ? 'Cetak Semua' : 'Cetak 1 Kelas',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                            onPressed: _studentList.isEmpty ? null : _printWholeClassQr,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  color: Colors.blue.withValues(alpha: 0.05),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.people_alt_rounded, size: 16, color: Color(0xFF1E3A8A)),
                          const SizedBox(width: 6),
                          Text(
                            _selectedClassId == 0 ? 'Menampilkan: Seluruh Siswa' : 'Kelas: $_selectedClassName',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF1E3A8A)),
                          ),
                        ],
                      ),
                      Text(
                        'Total: ${_filteredStudentList.length} Siswa',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.blueGrey),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: _isLoadingStudents
                      ? const Center(child: CircularProgressIndicator())
                      : _filteredStudentList.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24.0),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.qr_code_2_rounded, size: 64, color: Colors.grey.shade400),
                                    const SizedBox(height: 12),
                                    Text(
                                      _studentList.isEmpty
                                          ? 'Belum ada data siswa di kelas ini.'
                                          : 'Tidak ditemukan siswa dengan kata kunci "${_searchController.text}".',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
                                    ),
                                    const SizedBox(height: 14),
                                    if (_selectedClassId != 0)
                                      OutlinedButton.icon(
                                        icon: const Icon(Icons.people_alt_rounded, size: 16),
                                        label: const Text('Lihat di Semua Kelas'),
                                        onPressed: () {
                                          setState(() {
                                            _selectedClassId = 0;
                                            _selectedClassName = 'Semua Kelas';
                                          });
                                          _fetchStudents();
                                        },
                                      ),
                                  ],
                                ),
                              ),
                            )
                          : LayoutBuilder(
                              builder: (context, constraints) {
                                final isWide = constraints.maxWidth >= 600;
                                final crossAxisCount = isWide ? 2 : 1;

                                return GridView.builder(
                                  padding: const EdgeInsets.all(16),
                                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: crossAxisCount,
                                    crossAxisSpacing: 16,
                                    mainAxisSpacing: 16,
                                    childAspectRatio: isWide ? 1.6 : 1.45,
                                  ),
                                  itemCount: _filteredStudentList.length,
                                  itemBuilder: (context, index) {
                                    final student = _filteredStudentList[index];
                                    return _buildStudentQrCard(student);
                                  },
                                );
                              },
                            ),
                ),
              ],
            ),
    );
  }

  Widget _buildStudentQrCard(Map<String, dynamic> student) {
    final sName = student['name']?.toString() ?? 'Siswa';
    final sNis = student['nis']?.toString() ?? student['nis_nip']?.toString() ?? '-';
    final sId = student['id'] ?? student['user_id'] ?? sNis;
    final sClassName = student['class_name']?.toString() ?? _selectedClassName;
    final sClassId = student['class_id'] ?? _selectedClassId;

    final qrData = AdminQrPrintHelper.buildQrPayload(
      studentId: sId,
      nis: sNis,
      name: sName,
      className: sClassName,
      classId: sClassId,
    );

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _showStudentQrModal(student),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 110,
                height: 110,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.blue.withValues(alpha: 0.2)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: QrImageView(
                  data: qrData,
                  version: QrVersions.auto,
                  size: 100.0,
                  backgroundColor: Colors.white,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E3A8A).withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        sClassName,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E3A8A),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      sName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'NIS: $sNis',
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 36,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1E3A8A),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          elevation: 1,
                        ),
                        icon: const Icon(Icons.print_rounded, size: 15),
                        label: const Text(
                          'Cetak QR Siswa',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                        onPressed: () => _printSingleStudent(student),
                      ),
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