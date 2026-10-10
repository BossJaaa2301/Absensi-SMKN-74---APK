import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../core/network/api_service.dart';

class LeavePermitScreen extends StatefulWidget {
  final Map<String, dynamic> userData;

  const LeavePermitScreen({super.key, required this.userData});

  @override
  State<LeavePermitScreen> createState() => _LeavePermitScreenState();
}

class _LeavePermitScreenState extends State<LeavePermitScreen> {
  final _formKey = GlobalKey<FormState>();
  final _reasonController = TextEditingController();
  
  String _permitType = 'izin'; // 'izin' atau 'sakit'
  DateTime? _selectedDate;
  File? _attachmentFile;
  String? _attachmentFileName;
  bool _isLoading = false;

  final ApiService _apiService = ApiService();

  Future<void> _pickDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 3)),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Future<void> _pickAttachment() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
      );

      if (result.isEmpty) {
        return;
      }

      final selectedFile = result.first;
      final filePath = selectedFile.path;

      if (filePath == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('File yang dipilih tidak memiliki path yang valid. Coba file lain.'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      setState(() {
        _attachmentFile = File(filePath);
        _attachmentFileName = selectedFile.name;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memilih file: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _submitPermit() async {
    if (!_formKey.currentState!.validate()) return;
    
    if (_selectedDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mohon pilih tanggal terlebih dahulu!'), backgroundColor: Colors.orange),
      );
      return;
    }

    // VALIDASI WAJIB LAMPIRKAN FOTO / SURAT BUKTI
    if (_attachmentFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Wajib melampirkan foto / surat bukti untuk pengajuan Izin atau Sakit!'), 
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final userId = widget.userData['id'] ?? widget.userData['nis_nip'];
      
      // Mengambil respons Dio dari API service
      final response = await _apiService.submitLeavePermit(
        userId: userId.toString(),
        type: _permitType,
        date: _selectedDate!.toIso8601String().split('T')[0],
        reason: _reasonController.text.trim(),
        attachmentFile: _attachmentFile,
      );

      if (!mounted) return;

      final responseData = response.data;
      final message = (responseData != null && responseData['message'] != null)
          ? responseData['message'].toString()
          : 'Pengajuan izin/sakit berhasil dikirim! Menunggu konfirmasi.';

      // Deteksi jika pesan dari backend merupakan penolakan (misal karena Alfa)
      bool isRejected = message.toLowerCase().contains('alfa') || message.toLowerCase().contains('ditolak');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isRejected ? Colors.redAccent : Colors.green,
          duration: const Duration(seconds: 4),
        ),
      );

      // Hanya tutup halaman jika berhasil (bukan ditolak)
      if (!isRejected) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (!mounted) return;

      // Menangkap dan membersihkan teks error dari backend
      String errorMessage = e.toString().replaceAll('Exception: ', '');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMessage),
          backgroundColor: Colors.redAccent,
          duration: const Duration(seconds: 4),
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('Pengajuan Izin / Sakit', style: TextStyle(color: Colors.white, fontSize: 18)),
        backgroundColor: const Color(0xFF1E3A8A),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Form Ketidakhadiran',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Silakan isi detail pengajuan izin atau sakit Anda di bawah ini.',
                  style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 20),
                const Text('Kategori Ketidakhadiran', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment<String>(
                      value: 'izin',
                      label: Text('Izin'),
                    ),
                    ButtonSegment<String>(
                      value: 'sakit',
                      label: Text('Sakit'),
                    ),
                  ],
                  selected: {_permitType},
                  onSelectionChanged: (selection) {
                    setState(() {
                      _permitType = selection.first;
                    });
                  },
                  style: ButtonStyle(
                    backgroundColor: WidgetStateProperty.resolveWith((states) {
                      if (states.contains(WidgetState.selected)) {
                        return const Color(0xFF1E3A8A);
                      }
                      return Colors.white;
                    }),
                    foregroundColor: WidgetStateProperty.resolveWith((states) {
                      if (states.contains(WidgetState.selected)) {
                        return Colors.white;
                      }
                      return const Color(0xFF0F172A);
                    }),
                  ),
                ),
                const SizedBox(height: 16),
                const Text('Tanggal Pelaksanaan', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 8),
                InkWell(
                  onTap: () => _pickDate(context),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      border: Border.all(color: const Color(0xFFCBD5E1)),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _selectedDate == null
                              ? 'Pilih Tanggal'
                              : '${_selectedDate!.day}-${_selectedDate!.month}-${_selectedDate!.year}',
                          style: TextStyle(
                            color: _selectedDate == null ? const Color(0xFF94A3B8) : const Color(0xFF0F172A),
                          ),
                        ),
                        const Icon(Icons.calendar_today_rounded, size: 20, color: Color(0xFF64748B)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _reasonController,
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText: 'Alasan / Keterangan Lengkap',
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Mohon isi alasan pengajuan anda';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 20),
                const Text('Surat Bukti / Lampiran (Wajib)', 
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Colors.redAccent)),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _pickAttachment,
                  icon: const Icon(Icons.attach_file_rounded),
                  label: Text(_attachmentFileName ?? 'Pilih File (JPG, PNG, PDF max 5MB)'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                if (_attachmentFileName != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'File terpilih: $_attachmentFileName',
                    style: const TextStyle(fontSize: 12, color: Colors.green, fontWeight: FontWeight.w500),
                  ),
                ],
                const SizedBox(height: 30),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _submitPermit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1E3A8A),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: _isLoading
                        ? const CircularProgressIndicator(color: Colors.white, strokeWidth: 2)
                        : const Text(
                            'KIRIM PENGAJUAN',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}