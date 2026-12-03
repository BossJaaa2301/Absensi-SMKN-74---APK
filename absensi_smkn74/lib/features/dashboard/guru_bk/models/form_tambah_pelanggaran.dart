import 'package:flutter/material.dart';
import 'pelanggaran_model.dart'; // Sesuaikan path import foldernya jika berbeda

class FormTambahPelanggaran extends StatefulWidget {
  const FormTambahPelanggaran({super.key});

  @override
  FormTambahPelanggaranState createState() => FormTambahPelanggaranState();
}

class FormTambahPelanggaranState extends State<FormTambahPelanggaran> {
  PelanggaranItem? _selectedPelanggaran;
  final _formKey = GlobalKey<FormState>();

  final List<PelanggaranItem> daftarPelanggaranRingan = daftarSemuaPelanggaran
      .where((item) => item.kategori.toLowerCase().contains('ringan'))
      .toList();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Input Catatan Pelanggaran Siswa",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            
            // Dropdown Pelanggaran Kategori I (Ringan)
            DropdownButtonFormField<PelanggaranItem>(
              isExpanded: true,
              decoration: InputDecoration(
                labelText: "Pilih Pelanggaran Ringan",
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8.0),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              hint: const Text("-- Pilih Jenis Pelanggaran --"),
              initialValue: _selectedPelanggaran,
              items: daftarPelanggaranRingan.map((PelanggaranItem item) {
                return DropdownMenuItem<PelanggaranItem>(
                  value: item,
                  child: Text(
                    "${item.id}. ${item.deskripsi}",
                    overflow: TextOverflow.ellipsis,
                    maxLines: 2,
                  ),
                );
              }).toList(),
              onChanged: (PelanggaranItem? newValue) {
                setState(() {
                  _selectedPelanggaran = newValue;
                });
              },
              validator: (value) => value == null ? 'Silakan pilih jenis pelanggaran terlebih dahulu' : null,
            ),
            
            const SizedBox(height: 24),
            
            // Tombol Simpan
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue[800],
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8.0),
                  ),
                ),
                onPressed: () {
                  if (_formKey.currentState!.validate()) {
                    // Aksi ketika data siap dikirim ke backend Node.js
                    // Anda bisa mengambil ID atau deskripsinya lewat: _selectedPelanggaran?.id
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text("Berhasil memilih: ${_selectedPelanggaran?.deskripsi}"),
                      ),
                    );
                  }
                },
                child: const Text(
                  "Simpan Pelanggaran",
                  style: TextStyle(color: Colors.white, fontSize: 16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}