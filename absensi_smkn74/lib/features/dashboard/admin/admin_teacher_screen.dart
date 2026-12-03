import 'package:flutter/material.dart';
import '../../../core/network/api_service.dart';
import 'models/teacher_model.dart';

class AdminTeacherScreen extends StatefulWidget {
  const AdminTeacherScreen({super.key});

  @override
  State<AdminTeacherScreen> createState() => _AdminTeacherScreenState();
}

class _AdminTeacherScreenState extends State<AdminTeacherScreen> {
  final ApiService _apiService = ApiService();

  bool _isLoading = true;
  List<Teacher> _teachers = [];
  List<Teacher> _filteredTeachers = [];
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchTeachers();
    _searchController.addListener(_filterTeachers);
  }

  Future<void> _fetchTeachers() async {
    setState(() => _isLoading = true);
    try {
      final rawList = await _apiService.getAllTeachers();
      final teachers = rawList.map((item) {
        if (item is Map<String, dynamic>) {
          return Teacher.fromJson(item);
        } else if (item is Map) {
          return Teacher.fromJson(Map<String, dynamic>.from(item));
        }
        return Teacher(id: '', name: '', nip: '');
      }).where((t) => t.name.isNotEmpty).toList();

      if (mounted) {
        setState(() {
          _teachers = teachers;
          _isLoading = false;
        });
        _filterTeachers();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memuat data guru: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _filterTeachers() {
    final query = _searchController.text.trim().toLowerCase();
    setState(() {
      if (query.isEmpty) {
        _filteredTeachers = List.from(_teachers);
      } else {
        _filteredTeachers = _teachers.where((teacher) {
          return teacher.name.toLowerCase().contains(query) ||
              teacher.nip.toLowerCase().contains(query);
        }).toList();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // CREATE / UPDATE Dialog Form (Tanpa Email & Mata Pelajaran)
  void _showTeacherForm({Teacher? teacher}) {
    final isEditing = teacher != null;
    final nameController = TextEditingController(text: teacher?.name ?? '');
    final cleanNip = teacher != null ? teacher.nip.replaceAll('NIP: ', '').trim() : '';
    final nipController = TextEditingController(text: cleanNip);
    final passwordController = TextEditingController();
    String selectedGender = teacher?.gender ?? 'L';
    bool obscurePassword = true;
    bool isDialogSubmitting = false;

    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (formContext, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            isEditing ? 'Edit Data Guru' : 'Tambah Guru Baru',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          content: SizedBox(
            width: MediaQuery.of(context).size.width * 0.85,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: nameController,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: 'Nama Lengkap & Gelar',
                        hintText: 'Contoh: Drs. Radjiman Said, M.Pd',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        prefixIcon: const Icon(Icons.person_outline),
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty ? 'Nama tidak boleh kosong' : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: nipController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Nomor Induk / NIP',
                        hintText: 'Contoh: 19850101...',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        prefixIcon: const Icon(Icons.badge_outlined),
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty ? 'NIP tidak boleh kosong' : null,
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: selectedGender,
                      decoration: InputDecoration(
                        labelText: 'Jenis Kelamin',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        prefixIcon: const Icon(Icons.wc_outlined),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'L', child: Text('Laki-laki')),
                        DropdownMenuItem(value: 'P', child: Text('Perempuan')),
                      ],
                      onChanged: (val) {
                        if (val != null) setDialogState(() => selectedGender = val);
                      },
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: passwordController,
                      obscureText: obscurePassword,
                      decoration: InputDecoration(
                        labelText: isEditing ? 'Password Baru (Opsional)' : 'Password Akun',
                        hintText: isEditing ? 'Kosongkan jika tidak diubah' : 'Minimal 4 karakter',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(
                            obscurePassword ? Icons.visibility_off : Icons.visibility,
                            color: Colors.grey,
                            size: 20,
                          ),
                          onPressed: () =>
                              setDialogState(() => obscurePassword = !obscurePassword),
                        ),
                      ),
                      validator: (value) {
                        if (!isEditing && (value == null || value.trim().isEmpty)) {
                          return 'Password akun wajib diisi';
                        }
                        if (value != null && value.isNotEmpty && value.trim().length < 4) {
                          return 'Password minimal 4 karakter';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: isDialogSubmitting ? null : () => Navigator.pop(dialogContext),
              child: const Text('Batal', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1E3A8A),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: isDialogSubmitting
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;

                      setDialogState(() => isDialogSubmitting = true);

                      final payload = {
                        'name': nameController.text.trim(),
                        'nip': nipController.text.trim(),
                        'gender': selectedGender,
                        if (passwordController.text.trim().isNotEmpty)
                          'password': passwordController.text.trim(),
                      };

                      final messenger = ScaffoldMessenger.of(context);
                      final navigator = Navigator.of(dialogContext);

                      try {
                        bool success = false;
                        if (isEditing) {
                          success = await _apiService.updateTeacher(teacher.id, payload);
                        } else {
                          success = await _apiService.addTeacher(payload);
                        }

                        if (!mounted) return;

                        if (success) {
                          navigator.pop();
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(
                                isEditing
                                    ? 'Data guru berhasil diperbarui'
                                    : 'Guru baru berhasil ditambahkan',
                              ),
                              backgroundColor: Colors.green,
                            ),
                          );
                          _fetchTeachers();
                        } else {
                          setDialogState(() => isDialogSubmitting = false);
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(
                                isEditing
                                    ? 'Gagal memperbarui data guru.'
                                    : 'Gagal menambahkan guru. Pastikan NIP belum digunakan.',
                              ),
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
                      } catch (e) {
                        setDialogState(() => isDialogSubmitting = false);
                        if (!mounted) return;
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text('Terjadi kesalahan: $e'),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    },
              child: isDialogSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Text(isEditing ? 'Simpan' : 'Tambah', style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  // DELETE Confirmation Dialog
  void _confirmDelete(Teacher teacher) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Hapus Data Guru'),
        content: Text('Apakah Anda yakin ingin menghapus data "${teacher.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              Navigator.pop(dialogContext);
              try {
                final success = await _apiService.deleteTeacher(teacher.id);
                if (!mounted) return;
                if (success) {
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text('Data guru berhasil dihapus'),
                      backgroundColor: Colors.green,
                    ),
                  );
                  _fetchTeachers();
                } else {
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text('Gagal menghapus data guru.'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              } catch (e) {
                if (!mounted) return;
                messenger.showSnackBar(
                  SnackBar(
                    content: Text('Gagal menghapus data: $e'),
                    backgroundColor: Colors.red,
                  ),
                );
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
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text(
          'Kelola Data Guru',
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 16),
        ),
        backgroundColor: const Color(0xFF0F172A),
        elevation: 0.5,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Column(
        children: [
          // Search Bar Section
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Cari nama guru atau NIP...',
                prefixIcon: const Icon(Icons.search, color: Colors.grey),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () => _searchController.clear(),
                      )
                    : null,
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey.shade200),
                ),
              ),
            ),
          ),

          // Total Guru Info Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: Colors.blue.withValues(alpha: 0.05),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  children: [
                    Icon(Icons.badge_rounded, size: 16, color: Color(0xFF1E3A8A)),
                    SizedBox(width: 6),
                    Text(
                      'Daftar Guru Pengajar',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: Color(0xFF1E3A8A),
                      ),
                    ),
                  ],
                ),
                Text(
                  'Total: ${_filteredTeachers.length} Guru',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.blueGrey,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // List of Teachers Card View
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredTeachers.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.folder_open, size: 64, color: Colors.grey.shade400),
                            const SizedBox(height: 12),
                            Text(
                              _searchController.text.isNotEmpty
                                  ? 'Tidak ada data guru ditemukan untuk "${_searchController.text}"'
                                  : 'Belum ada data guru terdaftar.',
                              style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _fetchTeachers,
                        child: ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(16),
                          itemCount: _filteredTeachers.length,
                          itemBuilder: (context, index) {
                            final teacher = _filteredTeachers[index];
                            final displayNip = teacher.nip.startsWith('NIP:')
                                ? teacher.nip
                                : 'NIP: ${teacher.nip}';

                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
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
                              child: Padding(
                                padding: const EdgeInsets.all(16.0),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    // Avatar / Icon Inisial
                                    CircleAvatar(
                                      radius: 24,
                                      backgroundColor: const Color(0xFFEEF2FF),
                                      child: Text(
                                        teacher.name.isNotEmpty
                                            ? teacher.name[0].toUpperCase()
                                            : 'G',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF1E3A8A),
                                          fontSize: 18,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    // Informasi Detail Guru
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            teacher.name,
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF0F172A),
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            displayNip,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              color: Colors.grey.shade600,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF1E3A8A)
                                                  .withValues(alpha: 0.08),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              teacher.gender == 'P'
                                                  ? 'Perempuan'
                                                  : 'Laki-laki',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: Color(0xFF1E3A8A),
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    // Tombol Aksi (Edit & Delete)
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          constraints: const BoxConstraints(),
                                          padding: const EdgeInsets.all(8),
                                          icon: const Icon(Icons.edit, color: Colors.orange, size: 20),
                                          onPressed: () => _showTeacherForm(teacher: teacher),
                                        ),
                                        const SizedBox(width: 4),
                                        IconButton(
                                          constraints: const BoxConstraints(),
                                          padding: const EdgeInsets.all(8),
                                          icon: const Icon(Icons.delete, color: Colors.redAccent, size: 20),
                                          onPressed: () => _confirmDelete(teacher),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
      // Floating Action Button untuk Tambah Data Guru
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showTeacherForm(),
        backgroundColor: const Color(0xFF1E3A8A),
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('Tambah Guru', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
    );
  }
}