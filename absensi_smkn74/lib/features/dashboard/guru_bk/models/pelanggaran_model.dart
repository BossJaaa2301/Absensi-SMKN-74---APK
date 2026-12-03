import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';

// ==========================================
// 1. MODEL & DATA PELANGGARAN
// ==========================================
class PelanggaranItem {
  final int id;
  final String kategori;
  final String judul;
  final String detail;
  final DateTime tanggal;

  PelanggaranItem({
    required this.id,
    required this.kategori,
    required this.judul,
    required this.detail,
    DateTime? tanggal,
  }) : tanggal = tanggal ?? DateTime.now();

  String get deskripsi => detail;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PelanggaranItem && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}

// Data Lengkap Kategori 1 (Ringan) sampai Kategori 4 (Sangat Berat)
final List<PelanggaranItem> daftarSemuaPelanggaran = [
  // --- KATEGORI 1 (RINGAN) ---
  PelanggaranItem(id: 1, kategori: 'Kategori I (Ringan)', judul: 'Pelanggaran Seragam Sekolah', detail: 'Memakai pakaian seragam yang tidak sesuai ketentuan / kemeja atau celana ketat'),
  PelanggaranItem(id: 2, kategori: 'Kategori I (Ringan)', judul: 'Sepatu / Kaos Kaki Tidak Sesuai', detail: 'Memakai sandal atau sepatu dan kaos kaki yang tidak sesuai ketentuan sekolah'),
  PelanggaranItem(id: 3, kategori: 'Kategori I (Ringan)', judul: 'Atribut & Penampilan (Laki-laki)', detail: 'Rambut panjang, dicat/potongan tidak pantas, make-up, berkuku panjang, aksesoris/perhiasan, piercing, cukur alis'),
  PelanggaranItem(id: 4, kategori: 'Kategori I (Ringan)', judul: 'Atribut & Penampilan (Perempuan)', detail: 'Make-up, aksesoris berlebihan, kemeja ketat/transparan, mewarnai rambut, kutek/kuku palsu, piercing, kuku panjang, rambut tidak diikat'),
  PelanggaranItem(id: 5, kategori: 'Kategori I (Ringan)', judul: 'Tidak Melaksanakan Tugas SK', detail: 'Tidak melaksanakan tugas berdasarkan SK Kepala Sekolah tanpa alasan yang jelas'),
  PelanggaranItem(id: 6, kategori: 'Kategori I (Ringan)', judul: 'Penggunaan Gadget / Elektronik', detail: 'Menggunakan alat komunikasi/elektronik/benda lain tanpa izin selama pembelajaran'),
  PelanggaranItem(id: 7, kategori: 'Kategori I (Ringan)', judul: 'Pelanggaran Saat Upacara', detail: 'Tidak mengikuti upacara tanpa izin / mengganggu / meninggalkan upacara'),
  PelanggaranItem(id: 8, kategori: 'Kategori I (Ringan)', judul: 'Sepatu / Topi / Pakaian Lain', detail: 'Memakai sepatu/topi/pakaian lainnya yang tidak sesuai ketentuan'),
  PelanggaranItem(id: 9, kategori: 'Kategori I (Ringan)', judul: 'Memakai Jaket / Sweater', detail: 'Menggunakan jaket/sweater di lingkungan sekolah, kecuali sakit'),
  PelanggaranItem(id: 10, kategori: 'Kategori I (Ringan)', judul: 'Membawa Kendaraan Bermotor', detail: 'Membawa kendaraan bermotor roda 2 dan atau roda 4 di dalam lingkungan sekolah'),
  PelanggaranItem(id: 11, kategori: 'Kategori I (Ringan)', judul: 'Terlambat / Absen Pembiasaan Pagi', detail: 'Terlambat / tidak mengikuti kegiatan pembiasaan pagi'),
  PelanggaranItem(id: 12, kategori: 'Kategori I (Ringan)', judul: 'Terlambat Datang ke Sekolah', detail: 'Terlambat datang ke sekolah sesuai jadwal yang telah ditetapkan'),
  PelanggaranItem(id: 13, kategori: 'Kategori I (Ringan)', judul: 'Alpha 3 Hari dalam Seminggu', detail: 'Tidak masuk sekolah tanpa keterangan selama 3 hari dalam 1 minggu'),
  PelanggaranItem(id: 14, kategori: 'Kategori I (Ringan)', judul: 'Tidur / Ngobrol / Mencontek saat KBM', detail: 'Tidur / ngobrol pada saat kegiatan KBM dan mencontek pekerjaan teman'),
  PelanggaranItem(id: 15, kategori: 'Kategori I (Ringan)', judul: 'Makan / Minum / Buang Sampah di Laci', detail: 'Makan dan minum pada jam pelajaran berlangsung / membuang sampah sembarangan di laci kelas'),
  PelanggaranItem(id: 16, kategori: 'Kategori I (Ringan)', judul: 'Membuang Sampah Sembarangan', detail: 'Merusak keindahan sekolah dan lingkungan dengan membuang sampah sembarangan'),
  PelanggaranItem(id: 17, kategori: 'Kategori I (Ringan)', judul: 'Bersikap Tidak Sopan', detail: 'Bersikap tidak sopan terhadap sesama murid / orang lain'),
  PelanggaranItem(id: 18, kategori: 'Kategori I (Ringan)', judul: 'Pesan Makanan Online saat KBM', detail: 'Memesan makanan/minuman via aplikasi online pada jam belajar tanpa izin guru'),
  PelanggaranItem(id: 19, kategori: 'Kategori I (Ringan)', judul: 'Terlambat 3 Kali dalam sebulan', detail: 'Datang terlambat di sekolah berturut-turut atau tidak berturut-turut sebanyak 3 kali dalam 1 bulan'),

  // --- KATEGORI 2 (SEDANG) ---
  PelanggaranItem(id: 1, kategori: 'Kategori II (Sedang)', judul: 'Melompat / Menerobos Pagar Sekolah', detail: 'Masuk atau keluar lingkungan sekolah dengan cara melompat, menerobos pagar, atau tanpa izin petugas keamanan/piket.'),
  PelanggaranItem(id: 2, kategori: 'Kategori II (Sedang)', judul: 'Menongkrong di Fasilitas Umum', detail: 'Menongkrong di lingkungan sekitar sekolah dan fasilitas umum sehingga mengganggu ketertiban umum.'),
  PelanggaranItem(id: 3, kategori: 'Kategori II (Sedang)', judul: 'Mengunggah Konten Negatif Sekolah', detail: 'Mengunggah tulisan atau kegiatan negatif yang dapat merusak nama baik sekolah.'),
  PelanggaranItem(id: 4, kategori: 'Kategori II (Sedang)', judul: 'Kecurangan Ulangan / Ujian', detail: 'Melakukan kecurangan ketika ulangan atau ujian.'),
  PelanggaranItem(id: 5, kategori: 'Kategori II (Sedang)', judul: 'Menjadi Saksi Pasif Kekerasan / Tawuran', detail: 'Mengetahui adanya tindak kekerasan, penganiayaan, perkelahian, atau tawuran, tetapi tidak mencegah atau memberitahukan kepada pihak sekolah.'),
  PelanggaranItem(id: 6, kategori: 'Kategori II (Sedang)', judul: 'Organisasi Terlarang / Tidak Dilegalkan', detail: 'Membentuk atau menjadi anggota organisasi yang tidak dilegalkan oleh sekolah atau pemerintah.'),
  PelanggaranItem(id: 7, kategori: 'Kategori II (Sedang)', judul: 'Alpha 3 Hari Berturut-turut', detail: 'Tidak hadir selama 3 hari berturut-turut tanpa keterangan.'),
  PelanggaranItem(id: 8, kategori: 'Kategori II (Sedang)', judul: 'Membawa Alat Tidak Terkait KBM', detail: 'Membawa, menyimpan, atau bermain kartu dan alat lain yang tidak berkaitan dengan Kegiatan Belajar Mengajar (KBM).'),
  PelanggaranItem(id: 9, kategori: 'Kategori II (Sedang)', judul: 'Perayaan Ulang Tahun Berlebihan', detail: 'Merayakan ulang tahun secara berlebihan tanpa izin pihak sekolah.'),
  PelanggaranItem(id: 10, kategori: 'Kategori II (Sedang)', judul: 'Ulang Tahun Menimbulkan Keributan', detail: 'Merayakan ulang tahun di sekolah dengan cara berlebihan seperti diceburkan ke kolam, dikeramas telur mentah/tepung, dll.'),
  PelanggaranItem(id: 11, kategori: 'Kategori II (Sedang)', judul: 'Masuk Kelas Tanpa Izin Piket', detail: 'Masuk ke kelas tanpa izin guru piket saat datang terlambat.'),
  PelanggaranItem(id: 12, kategori: 'Kategori II (Sedang)', judul: 'Meninggalkan Pelajaran Tanpa Izin', detail: 'Tidak mengikuti atau meninggalkan pelajaran tanpa izin guru.'),
  PelanggaranItem(id: 13, kategori: 'Kategori II (Sedang)', judul: 'Menerima Tamu Tanpa Izin Piket', detail: 'Menerima tamu tanpa izin guru piket.'),
  PelanggaranItem(id: 14, kategori: 'Kategori II (Sedang)', judul: 'Meninggalkan Sekolah Sebelum Waktunya', detail: 'Meninggalkan sekolah sebelum waktunya tanpa izin guru piket dan wali kelas.'),

  // --- KATEGORI 3 (BERAT) ---
  PelanggaranItem(id: 1, kategori: 'Kategori III (Berat)', judul: 'Merusak Barang Inventaris Sekolah', detail: 'Membuat coretan, merusak, atau menyalahgunakan barang-barang inventaris, sarana, dan prasarana sekolah.'),
  PelanggaranItem(id: 2, kategori: 'Kategori III (Berat)', judul: 'Konten Pornografi', detail: 'Merekam, memperlihatkan, menyimpan, membuat, memperbanyak, atau memublikasikan sesuatu yang bersifat pornografi.'),
  PelanggaranItem(id: 3, kategori: 'Kategori III (Berat)', judul: 'Berbohong Melindungi Kejahatan / Penipuan', detail: 'Berbohong untuk melindungi tindakan kejahatan atau terlibat dalam penipuan.'),
  PelanggaranItem(id: 4, kategori: 'Kategori III (Berat)', judul: 'Memicu Keributan / Kegaduhan KBM', detail: 'Memicu atau menimbulkan keributan, kegaduhan, dan keonaran di lingkungan sekolah, baik pribadi maupun kelompok.'),
  PelanggaranItem(id: 5, kategori: 'Kategori III (Berat)', judul: 'Merusak Milik Orang Lain / Sekolah', detail: 'Melakukan tindakan yang mengakibatkan kerugian atau kerusakan, baik materi maupun nonmateri.'),
  PelanggaranItem(id: 6, kategori: 'Kategori III (Berat)', judul: 'Membawa Barang Terlarang (Rokok/Vape/Pornografi)', detail: 'Membawa atau menyimpan buku/video porno, rokok, alat kontrasepsi, gesper berkepala besi, vape, dll.'),
  PelanggaranItem(id: 7, kategori: 'Kategori III (Berat)', judul: 'Menghisap Rokok / Vape di Sekolah', detail: 'Menghisap rokok atau menggunakan rokok elektrik (vape) di lingkungan sekolah.'),
  PelanggaranItem(id: 8, kategori: 'Kategori III (Berat)', judul: 'Tindakan Pencurian', detail: 'Terlibat dalam tindakan pencurian, baik di dalam maupun di luar lingkungan sekolah dengan bukti kuat.'),
  PelanggaranItem(id: 9, kategori: 'Kategori III (Berat)', judul: 'Memaksa Ibadah Tidak Sesuai Keyakinan', detail: 'Memaksa orang lain untuk menjalankan ibadah agama yang tidak sesuai dengan ajaran agama murid tersebut.'),
  PelanggaranItem(id: 10, kategori: 'Kategori III (Berat)', judul: 'Memicu Perkelahian / Tawuran', detail: 'Memicu terjadinya perkelahian, baik perorangan maupun massal (tawuran), di luar lingkungan sekolah.'),
  PelanggaranItem(id: 11, kategori: 'Kategori III (Berat)', judul: 'Memalsukan Identitas / Tanda Tangan', detail: 'Melakukan kecurangan dengan memalsukan identitas atau tanda tangan orang lain untuk kepentingan pribadi/kelompok.'),
  PelanggaranItem(id: 12, kategori: 'Kategori III (Berat)', judul: 'Mengikuti Kegiatan Tanpa Izin Sekolah', detail: 'Merencanakan atau mengikuti kegiatan yang tidak mendapatkan persetujuan dari pihak sekolah.'),
  PelanggaranItem(id: 13, kategori: 'Kategori III (Berat)', judul: 'Membawa / Membakar Petasan', detail: 'Membawa, menyimpan, atau membakar petasan maupun benda sejenisnya.'),
  PelanggaranItem(id: 14, kategori: 'Kategori III (Berat)', judul: 'Menyontek Secara Massal', detail: 'Terlibat dalam tindakan menyontek secara massal.'),
  PelanggaranItem(id: 15, kategori: 'Kategori III (Berat)', judul: 'Membawa Senjata Tajam / Tumpul', detail: 'Menyimpan atau membawa senjata tajam, senjata tumpul, maupun alat lain yang dapat membahayakan.'),
  PelanggaranItem(id: 16, kategori: 'Kategori III (Berat)', judul: 'Memfasilitasi Tempat untuk Kegiatan Negatif', detail: 'Memberikan, mengizinkan, atau memfasilitasi tempat/rumah untuk kegiatan negatif (pacaran, miras, narkoba).'),
  PelanggaranItem(id: 17, kategori: 'Kategori III (Berat)', judul: 'Pemerasan / Pengambilan Paksa Barang', detail: 'Menyalahgunakan, merusak, mengambil, meminta, atau mengumpulkan uang/barang milik orang lain secara paksa.'),
  PelanggaranItem(id: 18, kategori: 'Kategori III (Berat)', judul: 'Bermesraan di Lingkungan Sekolah', detail: 'Bermesraan dengan lawan jenis maupun sesama jenis di area lingkungan sekolah.'),

  // --- KATEGORI 4 (SANGAT BERAT) ---
  PelanggaranItem(id: 1, kategori: 'Kategori IV (Sangat Berat)', judul: 'Miras dan Narkoba', detail: 'Membawa, menggunakan, atau mengedarkan minuman keras (miras) dan narkoba dengan bukti yang kuat.'),
  PelanggaranItem(id: 2, kategori: 'Kategori IV (Sangat Berat)', judul: 'Memukul / Melukai Orang Lain & Premanisme', detail: 'Memukul atau melukai orang lain dengan sengaja, tawuran, serta terlibat geng sekolah, geng motor, atau premanisme.'),
  PelanggaranItem(id: 3, kategori: 'Kategori IV (Sangat Berat)', judul: 'Memalsukan Rapor / Stempel Sekolah', detail: 'Memalsukan rapor, tanda tangan kepala sekolah, guru, atau stempel sekolah.'),
  PelanggaranItem(id: 4, kategori: 'Kategori IV (Sangat Berat)', judul: 'Melawan / Menghina Kepala Sekolah & Guru', detail: 'Berlaku tidak sopan, menghina, membangkang, atau melawan kepala sekolah, guru, dan karyawan secara fisik/tulisan.'),
  PelanggaranItem(id: 5, kategori: 'Kategori IV (Sangat Berat)', judul: 'Tindakan Kriminal Kepolisian', detail: 'Melakukan tindakan kriminal yang berhubungan dengan pihak kepolisian, baik di dalam maupun di luar sekolah.'),
  PelanggaranItem(id: 6, kategori: 'Kategori IV (Sangat Berat)', judul: 'Perjudian', detail: 'Melakukan perjudian dengan taruhan uang, barang, atau dalam bentuk apa pun.'),
  PelanggaranItem(id: 7, kategori: 'Kategori IV (Sangat Berat)', judul: 'Perbuatan Asusila', detail: 'Melakukan perbuatan asusila.'),
  PelanggaranItem(id: 8, kategori: 'Kategori IV (Sangat Berat)', judul: 'Perundungan (Bullying) & Pemerasan Berat', detail: 'Melakukan tindakan perundungan (bullying) fisik/verbal, pemalakan, pemerasan, atau penjambretan.'),
];

// ==========================================
// 2. MAIN APP & UI SCREEN
// ==========================================
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID', null);
  runApp(const GuruBKApp());
}

class GuruBKApp extends StatelessWidget {
  const GuruBKApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Aplikasi Guru BK',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blue,
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF0D1B2A),
        useMaterial3: true,
      ),
      home: const PelanggaranScreen(),
    );
  }
}

class PelanggaranScreen extends StatefulWidget {
  const PelanggaranScreen({super.key});

  @override
  State<PelanggaranScreen> createState() => _PelanggaranScreenState();
}

class _PelanggaranScreenState extends State<PelanggaranScreen> {
  final List<PelanggaranItem> _listPelanggaran = [];

  String _formatWaktuLokal(DateTime dateTime) {
    final String formattedDate = DateFormat('dd-MM-yyyy', 'id_ID').format(dateTime);
    final String formattedTime = DateFormat('HH:mm', 'id_ID').format(dateTime);
    return "$formattedDate | Pukul: $formattedTime WIB";
  }

  // Fungsi Modal Dialog Bertingkat untuk Menambah Pelanggaran Baru
  void _showTambahPelanggaranModal(BuildContext context) {
    String? selectedKategori;
    PelanggaranItem? selectedPelanggaran;
    String? selectedPembinaan;

    // Daftar Kategori Pelanggaran utama untuk dropdown tahap 1
    final List<String> listKategoriPelanggaran = [
      'Kategori I (Ringan)',
      'Kategori II (Sedang)',
      'Kategori III (Berat)',
      'Kategori IV (Sangat Berat)',
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1B263B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            // Filter daftar pelanggaran spesifik berdasarkan kategori yang dipilih di tahap 1
            List<PelanggaranItem> filteredPelanggaranList = selectedKategori == null
                ? []
                : daftarSemuaPelanggaran.where((item) => item.kategori == selectedKategori).toList();

            // Tentukan pilihan tingkat pembinaan otomatis berdasarkan kategori pelanggaran
            List<String> getPembinaanOptions() {
              if (selectedKategori == 'Kategori II (Sedang)') {
                return [
                  '1 kali Surat Peringatan & pembinaan edukatif Guru Wali, Wali Kelas, BK',
                  '2 kali Surat Peringatan kedua Guru Wali, Wali Kelas, BK, dan Kesiswaan',
                ];
              } else if (selectedKategori == 'Kategori III (Berat)') {
                return [
                  '1-2 kali Penugasan edukatif, Peringatan dan Surat Perjanjian Terakhir (Wali Kelas, BK, Kesiswaan)',
                  'Diserahkan kepada orangtua/pihak berwenang (Hasil Keputusan Dewan Guru)',
                ];
              } else if (selectedKategori == 'Kategori IV (Sangat Berat)') {
                return [
                  'Keterangan 1 kali - Diserahkan kepada orangtua/pihak berwenang (Hasil Keputusan Dewan Guru)',
                ];
              }
              // Default untuk Kategori Ringan atau lainnya
              return [
                'Pembinaan secara lisan / edukatif',
                'Surat Peringatan Pertama (SP 1)',
              ];
            }

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom + 20,
                left: 20,
                right: 20,
                top: 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Tambah Catatan Pelanggaran",
                      style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 16),

                    // DROPDOWN TAHAP 1: PILIH KATEGORI PELANGGARAN
                    DropdownButtonFormField<String>(
                      dropdownColor: const Color(0xFF1B263B),
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: "Pilih Kategori Pelanggaran",
                        labelStyle: const TextStyle(color: Colors.grey),
                        filled: true,
                        fillColor: const Color(0xFF0D1B2A),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      initialValue: selectedKategori,
                      items: listKategoriPelanggaran.map((kat) {
                        return DropdownMenuItem(
                          value: kat,
                          child: Text(kat, style: const TextStyle(color: Colors.white)),
                        );
                      }).toList(),
                      onChanged: (val) {
                        setModalState(() {
                          selectedKategori = val;
                          selectedPelanggaran = null; // Reset pilihan detail pelanggaran saat kategori berubah
                          selectedPembinaan = null;  // Reset tingkat pembinaan
                        });
                      },
                    ),
                    const SizedBox(height: 14),

                    // DROPDOWN TAHAP 2: PILIH SPESIFIK PELANGGARAN (MENYESUAIKAN KATEGORI)
                    DropdownButtonFormField<PelanggaranItem>(
                      dropdownColor: const Color(0xFF1B263B),
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: selectedKategori == null ? "Pilih Kategori Terlebih Dahulu" : "Pilih Spesifik Pelanggaran",
                        labelStyle: const TextStyle(color: Colors.grey),
                        filled: true,
                        fillColor: const Color(0xFF0D1B2A),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      initialValue: selectedPelanggaran,
                      items: filteredPelanggaranList.map((item) {
                        return DropdownMenuItem(
                          value: item,
                          child: Text(
                            item.judul,
                            style: const TextStyle(color: Colors.white),
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: selectedKategori == null
                          ? null
                          : (val) {
                              setModalState(() {
                                selectedPelanggaran = val;
                              });
                            },
                    ),
                    const SizedBox(height: 14),

                    // DROPDOWN TAHAP 3: PILIH TINGKAT PEMBINAAN
                    DropdownButtonFormField<String>(
                      dropdownColor: const Color(0xFF1B263B),
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: "Pilih Tingkat Pembinaan",
                        labelStyle: const TextStyle(color: Colors.grey),
                        filled: true,
                        fillColor: const Color(0xFF0D1B2A),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      initialValue: selectedPembinaan,
                      items: getPembinaanOptions().map((pembinaan) {
                        return DropdownMenuItem(
                          value: pembinaan,
                          child: Text(
                            pembinaan,
                            style: const TextStyle(color: Colors.white, fontSize: 13),
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: (val) {
                        setModalState(() {
                          selectedPembinaan = val;
                        });
                      },
                    ),
                    const SizedBox(height: 24),

                    // TOMBOL SIMPAN
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blueAccent,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () {
                          if (selectedPelanggaran != null && selectedPembinaan != null) {
                            setState(() {
                              _listPelanggaran.insert(
                                0,
                                PelanggaranItem(
                                  id: DateTime.now().millisecondsSinceEpoch,
                                  kategori: selectedPelanggaran!.kategori,
                                  judul: selectedPelanggaran!.judul,
                                  detail: "${selectedPelanggaran!.detail} | Tindakan: $selectedPembinaan",
                                  tanggal: DateTime.now(),
                                ),
                              );
                            });
                            Navigator.pop(context);
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text("Harap lengkapi pilihan pelanggaran dan pembinaan!")),
                            );
                          }
                        },
                        child: const Text("Simpan Catatan Pelanggaran", style: TextStyle(color: Colors.white, fontSize: 16)),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF1B263B),
        title: const Text('Adelia Nalita Putri', style: TextStyle(color: Colors.white)),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Column(
        children: [
          Container(
            color: const Color(0xFF1B263B),
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                Text("Kehadiran", style: TextStyle(color: Colors.grey)),
                Text("Keterlambatan", style: TextStyle(color: Colors.grey)),
                Text("Pelanggaran", style: TextStyle(color: Colors.lightBlueAccent, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          
          Expanded(
            child: Container(
              color: Colors.white,
              child: _listPelanggaran.isEmpty
                  ? const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.folder_open, size: 64, color: Colors.grey),
                          SizedBox(height: 12),
                          Text(
                            "Belum ada catatan Pelanggaran.",
                            style: TextStyle(color: Colors.grey, fontSize: 16),
                          ),
                          SizedBox(height: 4),
                          Text(
                            "Tekan tombol (+) di bawah untuk menambah data",
                            style: TextStyle(color: Colors.grey, fontSize: 12),
                          ),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: () async {
                        await Future.delayed(const Duration(seconds: 1));
                        setState(() {});
                      },
                      child: ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: _listPelanggaran.length,
                        itemBuilder: (context, index) {
                          final item = _listPelanggaran[index];
                          return Card(
                            elevation: 2,
                            margin: const EdgeInsets.symmetric(vertical: 6),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(12.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          item.judul,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16,
                                            color: Colors.black87,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.grey.shade200,
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          DateFormat('dd-MM-yyyy').format(item.tanggal),
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey.shade800,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.blue.shade50,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      item.kategori,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.blue.shade700,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    "Keterangan: ${item.deskripsi}",
                                    style: const TextStyle(
                                      color: Colors.black87,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    "Waktu: ${_formatWaktuLokal(item.tanggal)}",
                                    style: TextStyle(
                                      color: Colors.grey.shade600,
                                      fontSize: 12,
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: const Color(0xFF0D1B2A),
        onPressed: () => _showTambahPelanggaranModal(context),
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }
}