import 'dart:io';
import 'package:flutter/material.dart';

class ImageHelper {
  static ImageProvider? getSafeImageProvider(String? url, File? localFile) {
    // 1. Jika ada file lokal baru yang dipilih, utamakan itu
    if (localFile != null && localFile.existsSync()) {
      return FileImage(localFile);
    }
    
    // 2. Jika ada URL dari server
    if (url != null && url.isNotEmpty) {
      // BLOKIR TOTAL URL yang mengandung IP lokal lama
      if (url.contains('10.10.10.31') || url.contains('localhost') || url.contains('127.0.0.1')) {
        return null; 
      }
      
      // Jika berupa path file lokal sistem
      if (url.startsWith('/data/') || url.startsWith('file://')) {
        final filePath = url.replaceFirst('file://', '');
        final file = File(filePath);
        if (file.existsSync()) {
          return FileImage(file);
        }
      } 
      // Jika berupa URL internet yang valid (Ngrok/Public)
      else if (url.startsWith('http://') || url.startsWith('https://')) {
        return NetworkImage(url);
      }
    }
    
    return null;
  }
}