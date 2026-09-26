import 'package:flutter/material.dart';
import '../../../core/network/api_service.dart';

class ManageStudentScreen extends StatefulWidget {
  final Map<String, dynamic>? studentData; // Jika null = Tambah, Jika ada = Edit

  const ManageStudentScreen({super.key, this.studentData});

  @override
  State<ManageStudentScreen> createState() => _ManageStudentScreenState();
}

class _ManageStudentScreenState extends State<ManageStudentScreen> {
  final ApiService _apiService = ApiService();
  final _formKey = GlobalKey<FormState>();

  List<dynamic> _classList = [];
  bool _isLoadingClasses = true;
  bool _isSubmitting = false;

  int? _selectedClassId;
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _nisController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadClassesAndInitForm();
  }

  Future<void> _loadClassesAndInitForm() async {
    setState(() => _isLoadingClasses = true);
    try {
      final classes = await _apiService.getAllClasses();
      if (mounted) {
        setState(() {
          _classList = classes;
          if (_classList.isNotEmpty) {
            if (widget.studentData != null) {
              final data = widget.studentData!;
              _nameController.text = data['name']?.toString() ?? '';
              _nisController.text = data['nis_nip']?.toString() ?? data['nis']?.toString() ?? '';
              _selectedClassId = int.tryParse(data['class_id']?.toString() ?? _classList[0]['id'].toString());
            } else {
              _selectedClassId = int.tryParse(_classList[0]['id'].toString());
            }
          }
          _isLoadingClasses = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingClasses = false);
    }
  }

  Future<void> _submitData() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedClassId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih kelas terlebih dahulu!'), backgroundColor: Colors.orange),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      // Payload bersih tanpa field email
      final payload = {
        'name': _nameController.text.trim(),
        'nis_nip': _nisController.text.trim(),
        'class_id': _selectedClassId,
        if (_passwordController.text.trim().isNotEmpty) 'password': _passwordController.text.trim(),
      };

      bool success = false;
      if (widget.studentData != null) {
        final studentId = widget.studentData!['id'];
        success = await _apiService.updateStudent(studentId, payload);
      } else {
        // Menggunakan method addStudent yang sudah ada di ApiService
        success = await _apiService.addStudent(payload);
      }

      if (mounted) {
        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(widget.studentData != null ? 'Berhasil memperbarui data siswa!' : 'Berhasil menambahkan siswa!'),
              backgroundColor: Colors.green,
            ),
          );
          Navigator.pop(context, true);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Gagal menyimpan data ke database. Periksa NISN duplikat.'), backgroundColor: Colors.red),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Terjadi kesalahan: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditMode = widget.studentData != null;
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
    );
    final focusedBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xFF1E3A8A), width: 1.5),
    );

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(isEditMode ? 'Edit Data Siswa' : 'Tambah Siswa Baru', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
      ),
      body: _isLoadingClasses
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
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
                          const Text('Informasi Siswa', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                          const SizedBox(height: 14),
                          DropdownButtonFormField<int>(
                            initialValue: _selectedClassId,
                            decoration: InputDecoration(
                              labelText: 'Pilih Kelas',
                              prefixIcon: const Icon(Icons.class_rounded, color: Color(0xFF1E3A8A), size: 20),
                              border: inputBorder,
                              enabledBorder: inputBorder,
                              focusedBorder: focusedBorder,
                              filled: true,
                              fillColor: const Color(0xFFF8FAFC),
                            ),
                            items: _classList.map<DropdownMenuItem<int>>((cls) {
                              return DropdownMenuItem<int>(
                                value: int.tryParse(cls['id'].toString()) ?? 0,
                                child: Text('${cls['name']} ${cls['major'] != null && cls['major'].toString().isNotEmpty ? '(${cls['major']})' : ''}'),
                              );
                            }).toList(),
                            onChanged: (val) => setState(() => _selectedClassId = val),
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _nameController,
                            decoration: InputDecoration(
                              labelText: 'Nama Lengkap Siswa',
                              prefixIcon: const Icon(Icons.person_rounded, color: Color(0xFF1E3A8A), size: 20),
                              border: inputBorder,
                              enabledBorder: inputBorder,
                              focusedBorder: focusedBorder,
                              filled: true,
                              fillColor: const Color(0xFFF8FAFC),
                            ),
                            validator: (val) => val!.isEmpty ? 'Nama wajib diisi' : null,
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _nisController,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: 'NISN / NIS',
                              prefixIcon: const Icon(Icons.badge_rounded, color: Color(0xFF1E3A8A), size: 20),
                              border: inputBorder,
                              enabledBorder: inputBorder,
                              focusedBorder: focusedBorder,
                              filled: true,
                              fillColor: const Color(0xFFF8FAFC),
                            ),
                            validator: (val) => val!.isEmpty ? 'NISN wajib diisi' : null,
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _passwordController,
                            obscureText: true,
                            decoration: InputDecoration(
                              labelText: isEditMode ? 'Password Baru (Kosongkan jika tetap)' : 'Password',
                              prefixIcon: const Icon(Icons.lock_rounded, color: Color(0xFF1E3A8A), size: 20),
                              border: inputBorder,
                              enabledBorder: inputBorder,
                              focusedBorder: focusedBorder,
                              filled: true,
                              fillColor: const Color(0xFFF8FAFC),
                            ),
                            validator: (val) {
                              if (!isEditMode && (val == null || val.isEmpty)) {
                                return 'Password wajib diisi untuk siswa baru';
                              }
                              return null;
                            },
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
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          elevation: 2,
                        ),
                        onPressed: _isSubmitting ? null : _submitData,
                        child: _isSubmitting
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                              )
                            : Text(
                                isEditMode ? 'Simpan Perubahan Siswa' : 'Tambah Siswa ke Sistem',
                                style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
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