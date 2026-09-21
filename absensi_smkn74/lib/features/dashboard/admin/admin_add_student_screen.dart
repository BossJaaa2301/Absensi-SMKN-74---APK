import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../core/network/api_service.dart';

class AdminAddStudentScreen extends StatefulWidget {
  const AdminAddStudentScreen({super.key});

  @override
  State<AdminAddStudentScreen> createState() => _AdminAddStudentScreenState();
}

class _AdminAddStudentScreenState extends State<AdminAddStudentScreen> {
  final ApiService _apiService = ApiService();
  final _formKey = GlobalKey<FormState>();

  bool _isLoadingClasses = true;
  bool _isSubmitting = false;
  List<dynamic> _classList = [];

  // Controllers
  final TextEditingController _nisController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  int? _selectedClassId;

  // Variabel untuk menyimpan data setelah berhasil disimpan (untuk ditampilkan QR Code-nya)
  bool _isSuccessCreated = false;
  String? _createdStudentName;
  String? _createdNis;

  @override
  void initState() {
    super.initState();
    _fetchClasses();
  }

  @override
  void dispose() {
    _nisController.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _fetchClasses() async {
    try {
      final classes = await _apiService.getAllClasses();
      if (mounted) {
        setState(() {
          _classList = classes;
          _isLoadingClasses = false;
          if (_classList.isNotEmpty) {
            _selectedClassId = _classList[0]['id'];
          }
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingClasses = false);
    }
  }

  Future<void> _submitStudent() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);

    final payload = {
      'nis_nip': _nisController.text.trim(),
      'name': _nameController.text.trim(),
      'email': _emailController.text.trim(),
      'password': _passwordController.text.trim(),
      'class_id': _selectedClassId,
    };

    final success = await _apiService.addStudent(payload);

    if (mounted) {
      setState(() => _isSubmitting = false);
      if (success) {
        setState(() {
          _isSuccessCreated = true;
          _createdStudentName = _nameController.text.trim();
          _createdNis = _nisController.text.trim();
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Siswa berhasil didaftarkan!'), backgroundColor: Colors.green),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal mendaftarkan siswa. NIS atau Email mungkin sudah ada.'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E3A8A),
        title: const Text('Tambah Siswa & QR Code', style: TextStyle(color: Colors.white, fontSize: 16)),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: _isLoadingClasses
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: _isSuccessCreated
                  ? _buildQrResultView() // Menampilkan QR Code setelah siswa berhasil dibuat
                  : _buildFormView(),    // Menampilkan form input data siswa
            ),
    );
  }

  // TAMPILAN 1: FORM INPUT SISWA
  Widget _buildFormView() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Formulir Pendaftaran Siswa Baru', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A))),
          const SizedBox(height: 16),
          TextFormField(
            controller: _nisController,
            decoration: InputDecoration(labelText: 'NIS Siswa', border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
            validator: (v) => v!.isEmpty ? 'NIS wajib diisi' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _nameController,
            decoration: InputDecoration(labelText: 'Nama Lengkap', border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
            validator: (v) => v!.isEmpty ? 'Nama wajib diisi' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _emailController,
            decoration: InputDecoration(labelText: 'Email (Opsional)', border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _passwordController,
            obscureText: true,
            decoration: InputDecoration(labelText: 'Password Akun', border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
            validator: (v) => v!.length < 6 ? 'Password minimal 6 karakter' : null,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            initialValue: _selectedClassId,
            decoration: InputDecoration(labelText: 'Pilih Kelas', border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
            items: _classList.map<DropdownMenuItem<int>>((cls) {
              return DropdownMenuItem<int>(
                value: cls['id'],
                child: Text(cls['name']),
              );
            }).toList(),
            onChanged: (val) => setState(() => _selectedClassId = val),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1E3A8A),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: _isSubmitting ? null : _submitStudent,
              child: _isSubmitting
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : const Text('Simpan & Buat QR Code', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white)),
            ),
          ),
        ],
      ),
    );
  }

  // TAMPILAN 2: HASIL QR CODE YANG TERINTEGRASI DENGAN DASHBOARD SISWA
  Widget _buildQrResultView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.check_circle, color: Colors.green, size: 64),
          const SizedBox(height: 16),
          const Text('Siswa Berhasil Didaftarkan!', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
          const SizedBox(height: 8),
          Text('Nama: $_createdStudentName\nNIS: $_createdNis', textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey)),
          const SizedBox(height: 24),
          
          // KOTAK QR CODE
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)],
            ),
            child: QrImageView(
              data: _createdNis ?? '', // Data di dalam QR code berisi NIS yang terikat ke dashboard siswa
              version: QrVersions.auto,
              size: 200.0,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'QR Code ini dapat langsung digunakan oleh siswa untuk melakukan check-in absensi melalui scanner.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () {
              setState(() {
                _isSuccessCreated = false;
                _nisController.clear();
                _nameController.clear();
                _emailController.clear();
                _passwordController.clear();
              });
            },
            child: const Text('Tambah Siswa Lainnya'),
          ),
        ],
      ),
    );
  }
}