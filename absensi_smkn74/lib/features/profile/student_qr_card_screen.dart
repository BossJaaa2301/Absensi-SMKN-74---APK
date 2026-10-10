import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:widgets_to_image/widgets_to_image.dart';

class StudentQrCardScreen extends StatefulWidget {
  final Map<String, dynamic> userData;

  const StudentQrCardScreen({super.key, required this.userData});

  @override
  State<StudentQrCardScreen> createState() => _StudentQrCardScreenState();
}

class _StudentQrCardScreenState extends State<StudentQrCardScreen> {
  // Controller untuk menangkap (capture) widget kartu menjadi gambar
  final WidgetsToImageController _imageController = WidgetsToImageController();

  // 1. FUNGSI SIMPAN GAMBAR LANGSUNG KE GALERI HP
  Future<void> _saveToGallery() async {
    try {
      final Uint8List? bytes = await _imageController.capture();
      if (bytes != null) {
        await Gal.putImageBytes(bytes);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('✅ Kartu QR berhasil disimpan ke Galeri HP!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menyimpan gambar: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  // 2. FUNGSI PRINT / CETAK KARTU JADI PDF
  Future<void> _printToPdf() async {
    try {
      final Uint8List? imageBytes = await _imageController.capture();
      if (imageBytes == null) return;

      final pdf = pw.Document();
      final image = pw.MemoryImage(imageBytes);

      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (pw.Context context) {
            return pw.Center(
              child: pw.SizedBox(
                width: 320,
                child: pw.Image(image),
              ),
            );
          },
        ),
      );

      await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => pdf.save(),
        name: 'Kartu_QR_Absensi_${widget.userData['name'] ?? 'Siswa'}',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memproses PDF: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  // 3. DIALOG POPUP PILIHAN (GALERI vs CETAK PDF)
  void _showDownloadOptionsModal() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
            child: Wrap(
              children: [
                const Center(
                  child: Text(
                    'Pilih Format Simpan',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 20),
                const Divider(),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.photo_library_rounded, color: Color(0xFF1E3A8A)),
                  ),
                  title: const Text('Simpan ke Galeri (PNG)', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('Simpan sebagai file gambar di HP kamu'),
                  onTap: () {
                    Navigator.pop(context);
                    _saveToGallery();
                  },
                ),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.picture_as_pdf_rounded, color: Colors.redAccent),
                  ),
                  title: const Text('Cetak / Simpan PDF', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('Format standar dokumen siap langsung dicetak'),
                  onTap: () {
                    Navigator.pop(context);
                    _printToPdf();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Mengambil data murni dari database secara dinamis (tanpa hardcode jurusan lain)
    final String className = widget.userData['class_name'] ?? 'Kelas Siswa';

    // Format Data JSON unik milik siswa untuk QR Code
    final String qrData = jsonEncode({
      'user_id': widget.userData['id'],
      'nis_nip': widget.userData['nis_nip'],
      'name': widget.userData['name'],
      'role': widget.userData['role'],
      'class_name': className,
      'class_id': widget.userData['class_id'] ?? widget.userData['id_kelas'],
    });

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('Kartu QR Absensi Siswa', style: TextStyle(color: Colors.white, fontSize: 18)),
        backgroundColor: const Color(0xFF1E3A8A),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // WIDGET KARTU YANG AKAN DI-CAPTURE
              WidgetsToImage(
                controller: _imageController,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                    border: Border.all(color: const Color(0xFF1E3A8A).withValues(alpha: 0.1)),
                  ),
                  child: Column(
                    children: [
                      // Header Kartu
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.school_rounded, color: Color(0xFF1E3A8A), size: 28),
                          SizedBox(width: 8),
                          Text(
                            'SMKN 74 JAKARTA',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1E3A8A),
                              letterSpacing: 1,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 24),

                      // Gambar QR Code
                      QrImageView(
                        data: qrData,
                        version: QrVersions.auto,
                        size: 220.0,
                        backgroundColor: Colors.white,
                      ),

                      const SizedBox(height: 20),

                      // Detail Nama & NIS
                      Text(
                        widget.userData['name'] ?? 'Rija Ardiansyah',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'NIS: ${widget.userData['nis_nip'] ?? '17230096'}',
                        style: const TextStyle(
                          fontSize: 14,
                          color: Color(0xFF64748B),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Badge Kelas Dinamis Murni dari Database (Tanpa "Rekayasa Perangkat Lunak")
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E3A8A).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          className, // Contoh hasil: "X Seni Karawitan"
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E3A8A),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // TOMBOL UTAMA CETAK / DOWNLOAD
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: _showDownloadOptionsModal,
                  icon: const Icon(Icons.download_rounded, color: Colors.white),
                  label: const Text(
                    'Cetak / Download QR Saya',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E3A8A),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 2,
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