
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';

/// Halaman interaktif untuk menampilkan Pratinjau (Preview) PDF di dalam aplikasi
class PdfPreviewScreen extends StatelessWidget {
  final Uint8List pdfBytes;
  final String title;
  final String fileName;

  const PdfPreviewScreen({
    super.key,
    required this.pdfBytes,
    required this.title,
    required this.fileName,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        title: Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: const Color(0xFF1E3A8A),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            tooltip: 'Simpan PDF',
            icon: const Icon(Icons.download_rounded, color: Colors.white),
            onPressed: () => PdfActionHelper.savePdf(
              context: context,
              pdfBytes: pdfBytes,
              fileName: fileName,
            ),
          ),
          IconButton(
            tooltip: 'Bagikan PDF',
            icon: const Icon(Icons.share_rounded, color: Colors.white),
            onPressed: () => PdfActionHelper.sharePdf(
              context: context,
              pdfBytes: pdfBytes,
              fileName: fileName,
            ),
          ),
        ],
      ),
      body: PdfPreview(
        build: (PdfPageFormat format) async => pdfBytes,
        canChangeOrientation: false,
        canChangePageFormat: false,
        canDebug: false,
        pdfFileName: fileName,
        previewPageMargin: const EdgeInsets.all(12),
        scrollViewDecoration: const BoxDecoration(color: Color(0xFFF1F5F9)),
        loadingWidget: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: Color(0xFF1E3A8A)),
              SizedBox(height: 12),
              Text(
                'Menyiapkan pratinjau PDF...',
                style: TextStyle(color: Colors.blueGrey, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Helper sentral untuk mengeksekusi 3 perintah PDF: Pratinjau, Unduh/Simpan, dan Bagikan
class PdfActionHelper {
  static const MethodChannel _downloadChannel = MethodChannel(
    'com.smkn74.MyPresensi74/pdf_downloads',
  );

  /// 1. PRATINJAU (PREVIEW) PDF
  static void previewPdf({
    required BuildContext context,
    required Uint8List pdfBytes,
    required String fileName,
    String title = 'Pratinjau Dokumen PDF',
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PdfPreviewScreen(
          pdfBytes: pdfBytes,
          title: title,
          fileName: fileName,
        ),
      ),
    );
  }

  /// 2. UNDUH / SIMPAN (DOWNLOAD/SAVE) PDF
  static Future<void> savePdf({
    required BuildContext context,
    required Uint8List pdfBytes,
    required String fileName,
  }) async {
    try {
      String savedPath;
      if (Platform.isAndroid) {
        savedPath =
            await _downloadChannel.invokeMethod<String>('savePdfToDownloads', {
              'bytes': pdfBytes,
              'fileName': fileName,
            }) ??
            'Unduhan/$fileName';
      } else {
        final docDir = await getApplicationDocumentsDirectory();
        final targetFile = File('${docDir.path}/$fileName');
        await targetFile.writeAsBytes(pdfBytes, flush: true);
        savedPath = targetFile.path;
      }

      if (context.mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF0F766E),
            duration: const Duration(seconds: 4),
            content: Row(
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  color: Colors.white,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'PDF Berhasil Disimpan!',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        Platform.isAndroid
                            ? 'Folder Unduhan: $fileName'
                            : savedPath.split(Platform.pathSeparator).last,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.white70,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            action: SnackBarAction(
              label: 'Buka',
              textColor: Colors.amberAccent,
              onPressed: () {
                previewPdf(
                  context: context,
                  pdfBytes: pdfBytes,
                  fileName: fileName,
                );
              },
            ),
          ),
        );
      }
    } catch (e) {
      debugPrint('❌ Gagal simpan PDF: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menyimpan file: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  /// 3. BAGIKAN (SHARE) PDF
  static Future<void> sharePdf({
    required BuildContext context,
    required Uint8List pdfBytes,
    required String fileName,
  }) async {
    try {
      await Printing.sharePdf(bytes: pdfBytes, filename: fileName);
    } catch (e) {
      debugPrint('❌ Gagal share PDF: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal membagikan file: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  /// Modal Bottom Sheet dengan 3 Pilihan Aksi PDF
  static void showActionModal({
    required BuildContext context,
    required Future<Uint8List> Function() onGenerateBytes,
    required String fileName,
    String sheetTitle = 'Aksi Dokumen PDF',
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                Text(
                  sheetTitle,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Pilih tindakan yang ingin dilakukan untuk dokumen ini:',
                  style: TextStyle(fontSize: 12, color: Colors.blueGrey),
                ),
                const SizedBox(height: 20),

                // 1. PRATINJAU PDF
                _buildActionTile(
                  icon: Icons.visibility_rounded,
                  iconColor: const Color(0xFF2563EB),
                  bgColor: const Color(0xFFEFF6FF),
                  title: 'Pratinjau (Preview) PDF',
                  subtitle: 'Buka dan lihat tampilan dokumen di dalam aplikasi',
                  onTap: () async {
                    Navigator.pop(sheetCtx);
                    _executeWithLoading(context, onGenerateBytes, (bytes) {
                      previewPdf(
                        context: context,
                        pdfBytes: bytes,
                        fileName: fileName,
                      );
                    });
                  },
                ),
                const SizedBox(height: 10),

                // 2. UNDUH / SIMPAN PDF
                _buildActionTile(
                  icon: Icons.download_rounded,
                  iconColor: const Color(0xFF16A34A),
                  bgColor: const Color(0xFFF0FDF4),
                  title: 'Unduh / Simpan PDF',
                  subtitle: 'Simpan PDF langsung ke folder Unduhan',
                  onTap: () async {
                    Navigator.pop(sheetCtx);
                    _executeWithLoading(context, onGenerateBytes, (bytes) {
                      savePdf(
                        context: context,
                        pdfBytes: bytes,
                        fileName: fileName,
                      );
                    });
                  },
                ),
                const SizedBox(height: 10),

                // 3. BAGIKAN PDF
                _buildActionTile(
                  icon: Icons.share_rounded,
                  iconColor: const Color(0xFFEA580C),
                  bgColor: const Color(0xFFFFF7ED),
                  title: 'Bagikan (Share) PDF',
                  subtitle: 'Kirim dokumen via WhatsApp, Email, Telegram, dll.',
                  onTap: () async {
                    Navigator.pop(sheetCtx);
                    _executeWithLoading(context, onGenerateBytes, (bytes) {
                      sharePdf(
                        context: context,
                        pdfBytes: bytes,
                        fileName: fileName,
                      );
                    });
                  },
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        );
      },
    );
  }

  static Widget _buildActionTile({
    required IconData icon,
    required Color iconColor,
    required Color bgColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1E293B),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.blueGrey.shade600,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios_rounded,
              size: 14,
              color: Colors.grey.shade400,
            ),
          ],
        ),
      ),
    );
  }

  static void _executeWithLoading(
    BuildContext context,
    Future<Uint8List> Function() onGenerateBytes,
    void Function(Uint8List bytes) onSuccess,
  ) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: Card(
          elevation: 6,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(16)),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: Color(0xFF1E3A8A)),
                SizedBox(width: 18),
                Text(
                  'Menyiapkan dokumen...',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      final bytes = await onGenerateBytes();
      if (context.mounted) Navigator.pop(context); // Dismiss loading dialog
      onSuccess(bytes);
    } catch (e) {
      if (context.mounted) Navigator.pop(context);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal membuat PDF: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }
}
