import 'dart:io';
import 'package:flutter/material.dart';

ImageProvider? getSafeImageProvider(String? url, File? localFile) {
  if (localFile != null && localFile.existsSync()) {
    return FileImage(localFile);
  }

  if (url == null || url.trim().isEmpty) {
    return null;
  }

  final String parsedUrl = url.trim();

  if (parsedUrl.startsWith('file://')) {
    final String filePath = parsedUrl.replaceFirst('file://', '');
    final File file = File(filePath);
    if (file.existsSync()) return FileImage(file);
    return null;
  }

  if (parsedUrl.startsWith('/data/')) {
    final File file = File(parsedUrl);
    if (file.existsSync()) return FileImage(file);
    return null;
  }

  if (parsedUrl.startsWith('http://') || parsedUrl.startsWith('https://')) {
    return NetworkImage(parsedUrl);
  }

  return null;
}

class ProfileAvatar extends StatelessWidget {
  final String? imageUrl;
  final File? localFile;
  final double radius;
  final Color backgroundColor;
  final Color iconColor;

  const ProfileAvatar({
    super.key,
    this.imageUrl,
    this.localFile,
    this.radius = 32,
    this.backgroundColor = Colors.white24,
    this.iconColor = Colors.white70,
  });

  @override
  Widget build(BuildContext context) {
    final ImageProvider? provider = getSafeImageProvider(imageUrl, localFile);

    if (provider == null) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: backgroundColor,
        child: Icon(
          Icons.person_rounded,
          size: radius,
          color: iconColor,
        ),
      );
    }

    return CircleAvatar(
      radius: radius,
      backgroundColor: backgroundColor,
      backgroundImage: provider,
      onBackgroundImageError: (_, __) {},
    );
  }
}