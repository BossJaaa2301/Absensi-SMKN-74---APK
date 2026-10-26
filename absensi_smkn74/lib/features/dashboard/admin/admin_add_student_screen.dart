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
  bool _isPasswordVisible = false; // Status untuk hide/show password
  List<dynamic> _classList = [];

  // Controllers (Field email sudah dihapus)
  final TextEditingController _nisController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  int? _selectedClassId;
  String _selectedGender = 'L'; // Default Laki-laki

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
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingClasses = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat kelas: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _submitStudent() async {
    if (!_formKey.currentState!.validate()) return;
    
    if (_selectedClassId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Silakan pilih kelas terlebih dahulu!'), backgroundColor: Colors.orange),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    final payload = {
      'nis': _nisController.text.trim(),
      'name': _nameController.text.trim(),
      'password': _passwordController.text.trim(),
      'class_id': _selectedClassId,
      'gender': _selectedGender,
    };

    try {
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
            const SnackBar(content: Text('Gagal mendaftarkan siswa. NIS mungkin sudah terdaftar.'), backgroundColor: Colors.red),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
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
                  ? _buildQrResultView() 
                  : _buildFormView(),  
            ),
    );
  }

  // TAMPILAN 1: FORM INPUT SISWA (Tanpa Email)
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
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'NIS Siswa',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
            validator: (v) => v == null || v.isEmpty ? 'NIS wajib diisi' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _nameController,
            decoration: InputDecoration(
              labelText: 'Nama Lengkap',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
            validator: (v) => v == null || v.isEmpty ? 'Nama wajib diisi' : null,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _selectedGender,
            decoration: InputDecoration(
              labelText: 'Jenis Kelamin',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
            items: const [
              DropdownMenuItem(value: 'L', child: Text('Laki-laki')),
              DropdownMenuItem(value: 'P', child: Text('Perempuan')),
            ],
            onChanged: (val) => setState(() => _selectedGender = val ?? 'L'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _passwordController,
            obscureText: !_isPasswordVisible, // Mengontrol visibilitas teks password
            decoration: InputDecoration(
              labelText: 'Password Akun',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              // Menambahkan ikon mata untuk hide/show password
              suffixIcon: IconButton(
                icon: Icon(
                  _isPasswordVisible ? Icons.visibility : Icons.visibility_off,
                  color: Colors.grey,
                ),
                onPressed: () {
                  setState(() {
                    _isPasswordVisible = !_isPasswordVisible;
                  });
                },
              ),
            ),
            validator: (v) => v == null || v.length < 6 ? 'Password minimal 6 karakter' : null,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            initialValue: _selectedClassId,
            decoration: InputDecoration(
              labelText: 'Pilih Kelas',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
            hint: const Text('Pilih Kelas Siswa'),
            items: _classList.map<DropdownMenuItem<int>>((cls) {
              final classId = int.tryParse(cls['id'].toString()) ?? 0;
              return DropdownMenuItem<int>(
                value: classId,
                child: Text(cls['name'].toString()),
              );
            }).toList(),
            onChanged: (val) => setState(() => _selectedClassId = val),
            validator: (v) => v == null ? 'Kelas wajib dipilih' : null,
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

  // TAMPILAN 2: HASIL QR CODE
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
          
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)],
            ),
            child: QrImageView(
              data: _createdNis ?? '',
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
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1E3A8A)),
            onPressed: () {
              setState(() {
                _isSuccessCreated = false;
                _nisController.clear();
                _nameController.clear();
                _passwordController.clear();
                _selectedClassId = null;
                _isPasswordVisible = false; // Reset status visibilitas password kembali tersembunyi
              });
            },
            child: const Text('Tambah Siswa Lainnya', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}