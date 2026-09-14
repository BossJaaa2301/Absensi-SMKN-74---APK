import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/network/api_service.dart';
import '../../core/utils/image_helper.dart';

class AccountSettingsScreen extends StatefulWidget {
  final dynamic userData;

  /// Dipanggil setelah foto berhasil di-upload.
  /// URL baru akan dikirim ke Dashboard/Parent.
  final Function(String newAvatarUrl)? onAvatarUpdated;

  const AccountSettingsScreen({
    super.key,
    required this.userData,
    this.onAvatarUpdated,
  });

  @override
  State<AccountSettingsScreen> createState() =>
      _AccountSettingsScreenState();
}

class _AccountSettingsScreenState
    extends State<AccountSettingsScreen> {
  final ApiService _apiService = ApiService();
  final ImagePicker _picker = ImagePicker();

  final GlobalKey<FormState> _formKey =
      GlobalKey<FormState>();

  final TextEditingController _oldPasswordController =
      TextEditingController();

  final TextEditingController _newPasswordController =
      TextEditingController();

  final TextEditingController _confirmPasswordController =
      TextEditingController();

  bool _isObscureOld = true;
  bool _isObscureNew = true;
  bool _isObscureConfirm = true;

  bool _isSavingPassword = false;
  bool _isUploadingPhoto = false;

  File? _localProfileImage;

  String? _currentAvatarUrl;

  String _deviceId = 'Memuat...';

  // ============================================================
  // USER DATA HELPER
  // ============================================================

  Map<String, dynamic> get _user {
    if (widget.userData is Map<String, dynamic>) {
      return widget.userData as Map<String, dynamic>;
    }

    if (widget.userData is Map) {
      return Map<String, dynamic>.from(
        widget.userData as Map,
      );
    }

    if (widget.userData is List &&
        (widget.userData as List).isNotEmpty) {
      final first = (widget.userData as List).first;

      if (first is Map<String, dynamic>) {
        return first;
      }

      if (first is Map) {
        return Map<String, dynamic>.from(first);
      }
    }

    return {};
  }

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    _currentAvatarUrl =
        _getAvatarUrlFromUser();

    _loadDeviceId();
  }

  String? _getAvatarUrlFromUser() {
    final value =
        _user['avatar_url'] ??
        _user['url'] ??
        _user['file_url'];

    if (value == null) {
      return null;
    }

    final url = value.toString().trim();

    if (url.isEmpty) {
      return null;
    }

    return url;
  }

  // ============================================================
  // DEVICE ID
  // ============================================================

  Future<void> _loadDeviceId() async {
    final DeviceInfoPlugin deviceInfo =
        DeviceInfoPlugin();

    try {
      if (Platform.isAndroid) {
        final androidInfo =
            await deviceInfo.androidInfo;

        if (!mounted) return;

        setState(() {
          _deviceId = androidInfo.id;
        });

        return;
      }

      if (Platform.isIOS) {
        final iosInfo =
            await deviceInfo.iosInfo;

        if (!mounted) return;

        setState(() {
          _deviceId =
              iosInfo.identifierForVendor ??
              'IOS_DEVICE';
        });

        return;
      }

      if (!mounted) return;

      setState(() {
        _deviceId = 'DESKTOP_DEVICE';
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _deviceId = 'UNKNOWN_DEVICE';
      });
    }
  }

  // ============================================================
  // USER ID
  // ============================================================

  int _getUserId() {
    final rawId =
        _user['id'] ??
        _user['user_id'] ??
        _user['id_user'];

    if (rawId == null) {
      throw Exception(
        'ID pengguna tidak ditemukan pada data akun.',
      );
    }

    if (rawId is int) {
      return rawId;
    }

    final parsed =
        int.tryParse(rawId.toString());

    if (parsed == null) {
      throw Exception(
        'ID pengguna tidak valid.',
      );
    }

    return parsed;
  }

  // ============================================================
  // PICK PHOTO
  // ============================================================

  Future<void> _pickAndUploadPhoto() async {
    if (_isUploadingPhoto) return;

    await showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(20),
        ),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding:
                const EdgeInsets.symmetric(
              vertical: 12,
            ),
            child: Wrap(
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    8,
                    20,
                    12,
                  ),
                  child: Text(
                    'Ganti Foto Profil',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),

                ListTile(
                  leading: Container(
                    padding:
                        const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(
                        0xFF1E3A8A,
                      ).withValues(
                        alpha: 0.1,
                      ),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.photo_library_rounded,
                      color: Color(0xFF1E3A8A),
                    ),
                  ),
                  title: const Text(
                    'Pilih dari Galeri',
                  ),
                  subtitle: const Text(
                    'Pilih foto dari penyimpanan perangkat',
                  ),
                  onTap: () {
                    Navigator.pop(
                      sheetContext,
                    );

                    _processImageSelection(
                      ImageSource.gallery,
                    );
                  },
                ),

                ListTile(
                  leading: Container(
                    padding:
                        const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.amber
                          .withValues(
                        alpha: 0.15,
                      ),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.camera_alt_rounded,
                      color: Colors.orange,
                    ),
                  ),
                  title: const Text(
                    'Ambil Foto Kamera',
                  ),
                  subtitle: const Text(
                    'Gunakan kamera perangkat',
                  ),
                  onTap: () {
                    Navigator.pop(
                      sheetContext,
                    );

                    _processImageSelection(
                      ImageSource.camera,
                    );
                  },
                ),

                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  // ============================================================
  // PROCESS PHOTO
  // ============================================================

  Future<void> _processImageSelection(
    ImageSource source,
  ) async {
    try {
      final XFile? pickedFile =
          await _picker.pickImage(
        source: source,
        imageQuality: 75,
        maxWidth: 800,
        maxHeight: 800,
      );

      if (pickedFile == null) {
        return;
      }

      final File imageFile =
          File(pickedFile.path);

      if (!await imageFile.exists()) {
        throw Exception(
          'File foto tidak ditemukan.',
        );
      }

      // Preview lokal langsung
      if (!mounted) return;

      setState(() {
        _localProfileImage = imageFile;
        _isUploadingPhoto = true;
      });

      final int userId = _getUserId();

      debugPrint(
        '================================',
      );
      debugPrint(
        'UPLOAD FOTO PROFIL',
      );
      debugPrint(
        'User ID: $userId',
      );
      debugPrint(
        'File: ${imageFile.path}',
      );
      debugPrint(
        '================================',
      );

      final response =
          await _apiService.updateProfilePicture(
        userId: userId,
        imageFile: imageFile,
      );

      debugPrint(
        '===== RESPONSE UPLOAD FOTO =====',
      );
      debugPrint(
        response.data.toString(),
      );
      debugPrint(
        '================================',
      );

      final responseData =
          response.data is Map
              ? Map<String, dynamic>.from(
                  response.data,
                )
              : <String, dynamic>{};

      final bool isSuccess =
          responseData['success'] == true ||
          responseData['status'] == 'success';

      if (!isSuccess) {
        throw Exception(
          responseData['message'] ??
              'Gagal memperbarui foto profil.',
        );
      }

      final String rawAvatarUrl =
          _extractAvatarUrl(responseData);

      if (rawAvatarUrl.isEmpty) {
        throw Exception(
          'URL foto tidak ditemukan dari response server.',
        );
      }

      /*
       * Cache-buster hanya dibuat SEKALI setelah upload.
       * Jangan membuat timestamp setiap build().
       */
      final String newAvatarUrl =
          _addCacheBuster(rawAvatarUrl);

      // ========================================================
      // UPDATE DATA USER
      // ========================================================

      _user['avatar_url'] =
          newAvatarUrl;

      if (_user.containsKey('url')) {
        _user['url'] = newAvatarUrl;
      }

      if (_user.containsKey('file_url')) {
        _user['file_url'] =
            newAvatarUrl;
      }

      if (!mounted) return;

      setState(() {
        _currentAvatarUrl =
            newAvatarUrl;

        _localProfileImage = null;

        _isUploadingPhoto = false;
      });

      // ========================================================
      // KIRIM URL BARU KE DASHBOARD
      // ========================================================

      widget.onAvatarUpdated?.call(
        newAvatarUrl,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              Icon(
                Icons.check_circle,
                color: Colors.white,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Foto profil berhasil diperbarui.',
                ),
              ),
            ],
          ),
          backgroundColor:
              Colors.green,
          duration:
              Duration(seconds: 2),
        ),
      );
    } catch (e) {
      debugPrint(
        'ERROR UPLOAD FOTO: $e',
      );

      if (!mounted) return;

      setState(() {
        _isUploadingPhoto = false;
        _localProfileImage = null;
      });

      _showErrorDialog(
        'Gagal Unggah Foto',
        e
            .toString()
            .replaceFirst(
              'Exception: ',
              '',
            ),
      );
    }
  }

  // ============================================================
  // EXTRACT AVATAR URL
  // ============================================================

  String _extractAvatarUrl(
    Map<String, dynamic> responseData,
  ) {
    String? findUrl(dynamic data) {
      if (data is! Map) {
        return null;
      }

      final map =
          Map<String, dynamic>.from(data);

      final possibleKeys = [
        'avatar_url',
        'url',
        'file_url',
        'path',
        'image_url',
        'photo_url',
      ];

      for (final key in possibleKeys) {
        final value = map[key];

        if (value != null &&
            value.toString().trim().isNotEmpty) {
          return value.toString().trim();
        }
      }

      return null;
    }

    String? url =
        findUrl(responseData);

    if (url != null) {
      return url;
    }

    url = findUrl(
      responseData['data'],
    );

    if (url != null) {
      return url;
    }

    url = findUrl(
      responseData['user'],
    );

    if (url != null) {
      return url;
    }

    return '';
  }

  String _addCacheBuster(
    String url,
  ) {
    final separator =
        url.contains('?') ? '&' : '?';

    return '$url${separator}t=${DateTime.now().millisecondsSinceEpoch}';
  }

  // ============================================================
  // CHANGE PASSWORD
  // ============================================================

  Future<void> _handleChangePassword() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    FocusScope.of(context).unfocus();

    if (!mounted) return;

    setState(() {
      _isSavingPassword = true;
    });

    try {
      final int userId = _getUserId();

      final response =
          await _apiService.changePassword(
        userId: userId,
        oldPassword:
            _oldPasswordController.text.trim(),
        newPassword:
            _newPasswordController.text.trim(),
      );

      final responseData =
          response.data is Map
              ? Map<String, dynamic>.from(
                  response.data,
                )
              : <String, dynamic>{};

      final bool success =
          responseData['success'] == true ||
          responseData['status'] == 'success';

      if (!success) {
        throw Exception(
          responseData['message'] ??
              'Gagal mengubah password.',
        );
      }

      _oldPasswordController.clear();
      _newPasswordController.clear();
      _confirmPasswordController.clear();

      if (!mounted) return;

      await showDialog(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius:
                  BorderRadius.circular(18),
            ),
            title: const Row(
              children: [
                Icon(
                  Icons.check_circle_rounded,
                  color: Colors.green,
                ),
                SizedBox(width: 10),
                Text('Berhasil'),
              ],
            ),
            content: const Text(
              'Password akun Anda berhasil diperbarui.',
            ),
            actions: [
              TextButton(
                onPressed: () =>
                    Navigator.pop(
                  dialogContext,
                ),
                child: const Text('OK'),
              ),
            ],
          );
        },
      );
    } catch (e) {
      if (!mounted) return;

      _showErrorDialog(
        'Gagal Ubah Password',
        e
            .toString()
            .replaceFirst(
              'Exception: ',
              '',
            ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSavingPassword = false;
        });
      }
    }
  }

  // ============================================================
  // ERROR DIALOG
  // ============================================================

  void _showErrorDialog(
    String title,
    String message,
  ) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius:
                BorderRadius.circular(18),
          ),
          title: Row(
            children: [
              const Icon(
                Icons.error_outline_rounded,
                color: Colors.red,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(title),
              ),
            ],
          ),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(
                dialogContext,
              ),
              child: const Text('OK'),
            ),
          ],
        );
      },
    );
  }

  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void dispose() {
    _oldPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();

    super.dispose();
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final String name =
        _user['name']?.toString() ??
            'Pengguna';

    final String nisNip =
        _user['nis_nip']?.toString() ??
            '-';

    final String role =
        _user['role']?.toString() ??
            'siswa';

    final String className =
        _user['class_name']?.toString() ??
            'XII RPL 1';

    final ImageProvider? avatarProvider =
        ImageHelper.getSafeImageProvider(
      _currentAvatarUrl,
      _localProfileImage,
    );

    return Scaffold(
      backgroundColor:
          const Color(0xFFF8FAFC),

      appBar: AppBar(
        backgroundColor:
            const Color(0xFF1E3A8A),
        elevation: 0,
        iconTheme:
            const IconThemeData(
          color: Colors.white,
        ),
        title: const Text(
          'Pengaturan Akun',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_rounded,
          ),
          onPressed: () {
            Navigator.pop(
              context,
              _currentAvatarUrl,
            );
          },
        ),
      ),

      body: SingleChildScrollView(
        padding:
            const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.stretch,
          children: [
            // ====================================================
            // PROFILE CARD
            // ====================================================

            Center(
              child: Container(
                width: 280,
                decoration:
                    BoxDecoration(
                  borderRadius:
                      BorderRadius.circular(
                    22,
                  ),
                  gradient:
                      const LinearGradient(
                    begin:
                        Alignment.topLeft,
                    end:
                        Alignment.bottomRight,
                    colors: [
                      Colors.white,
                      Color(
                        0xFFF1F5F9,
                      ),
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color:
                          const Color(
                        0xFF1E3A8A,
                      ).withValues(
                        alpha: 0.15,
                      ),
                      blurRadius: 20,
                      spreadRadius: 2,
                      offset:
                          const Offset(
                        0,
                        8,
                      ),
                    ),
                  ],
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(
                    vertical: 24,
                    horizontal: 16,
                  ),
                  child: Column(
                    children: [
                      Stack(
                        alignment:
                            Alignment.center,
                        children: [
                          Container(
                            padding:
                                const EdgeInsets.all(
                              4,
                            ),
                            decoration:
                                BoxDecoration(
                              shape:
                                  BoxShape.circle,
                              color:
                                  Colors.white,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors
                                      .black
                                      .withValues(
                                    alpha: 0.12,
                                  ),
                                  blurRadius:
                                      12,
                                  offset:
                                      const Offset(
                                    0,
                                    4,
                                  ),
                                ),
                              ],
                            ),
                            child:
                                CircleAvatar(
                              radius: 48,
                              backgroundColor:
                                  const Color(
                                0xFFDBEAFE,
                              ),
                              backgroundImage:
                                  avatarProvider,
                              child:
                                  avatarProvider ==
                                          null
                                      ? const Icon(
                                          Icons
                                              .person_rounded,
                                          size:
                                              52,
                                          color:
                                              Color(
                                            0xFF1E3A8A,
                                          ),
                                        )
                                      : null,
                            ),
                          ),

                          if (_isUploadingPhoto)
                            Container(
                              width: 104,
                              height: 104,
                              decoration:
                                  const BoxDecoration(
                                shape:
                                    BoxShape.circle,
                                color:
                                    Colors.black54,
                              ),
                              child:
                                  const Center(
                                child:
                                    CircularProgressIndicator(
                                  color:
                                      Colors.white,
                                  strokeWidth:
                                      3,
                                ),
                              ),
                            ),

                          Positioned(
                            bottom: 0,
                            right: 0,
                            child:
                                Material(
                              color: Colors
                                  .amber,
                              shape:
                                  const CircleBorder(),
                              elevation: 4,
                              child:
                                  InkWell(
                                customBorder:
                                    const CircleBorder(),
                                onTap:
                                    _isUploadingPhoto
                                        ? null
                                        : _pickAndUploadPhoto,
                                child:
                                    const Padding(
                                  padding:
                                      EdgeInsets.all(
                                    9,
                                  ),
                                  child:
                                      Icon(
                                    Icons
                                        .camera_alt_rounded,
                                    size: 18,
                                    color:
                                        Colors.black,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(
                        height: 16,
                      ),

                      Text(
                        name,
                        textAlign:
                            TextAlign.center,
                        style:
                            const TextStyle(
                          fontSize: 18,
                          fontWeight:
                              FontWeight.bold,
                          color:
                              Color(
                            0xFF0F172A,
                          ),
                        ),
                      ),

                      const SizedBox(
                        height: 5,
                      ),

                      Text(
                        role == 'siswa'
                            ? 'NIS: $nisNip • $className'
                            : 'NIP: $nisNip • ${role.toUpperCase()}',
                        textAlign:
                            TextAlign.center,
                        style:
                            const TextStyle(
                          fontSize: 12,
                          color:
                              Color(
                            0xFF64748B,
                          ),
                        ),
                      ),

                      const SizedBox(
                        height: 12,
                      ),

                      TextButton.icon(
                        onPressed:
                            _isUploadingPhoto
                                ? null
                                : _pickAndUploadPhoto,
                        icon: const Icon(
                          Icons
                              .photo_camera_rounded,
                          size: 18,
                        ),
                        label:
                            const Text(
                          'Ganti Foto Profil',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(
              height: 24,
            ),

            // ====================================================
            // DEVICE CARD
            // ====================================================

            Card(
              elevation: 1,
              shape:
                  RoundedRectangleBorder(
                borderRadius:
                    BorderRadius.circular(
                  16,
                ),
              ),
              child: Padding(
                padding:
                    const EdgeInsets.all(
                  16,
                ),
                child: Row(
                  children: [
                    Container(
                      padding:
                          const EdgeInsets.all(
                        10,
                      ),
                      decoration:
                          BoxDecoration(
                        color:
                            const Color(
                          0xFFDBEAFE,
                        ),
                        borderRadius:
                            BorderRadius.circular(
                          10,
                        ),
                      ),
                      child:
                          const Icon(
                        Icons
                            .phone_android_rounded,
                        color:
                            Color(
                          0xFF1E3A8A,
                        ),
                      ),
                    ),

                    const SizedBox(
                      width: 14,
                    ),

                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment
                                .start,
                        children: [
                          const Text(
                            'ID Perangkat Terdaftar',
                            style:
                                TextStyle(
                              fontSize:
                                  12,
                              color:
                                  Colors.grey,
                            ),
                          ),
                          const SizedBox(
                            height: 4,
                          ),
                          Text(
                            _deviceId,
                            maxLines: 2,
                            overflow:
                                TextOverflow
                                    .ellipsis,
                            style:
                                const TextStyle(
                              fontSize:
                                  13,
                              fontWeight:
                                  FontWeight.bold,
                              color:
                                  Color(
                                0xFF0F172A,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(
              height: 24,
            ),

            // ====================================================
            // PASSWORD
            // ====================================================

            const Text(
              'Keamanan & Ubah Password',
              style: TextStyle(
                fontSize: 16,
                fontWeight:
                    FontWeight.bold,
                color:
                    Color(0xFF0F172A),
              ),
            ),

            const SizedBox(
              height: 12,
            ),

            Container(
              padding:
                  const EdgeInsets.all(
                20,
              ),
              decoration:
                  BoxDecoration(
                color: Colors.white,
                borderRadius:
                    BorderRadius.circular(
                  16,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black
                        .withValues(
                      alpha: 0.04,
                    ),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    TextFormField(
                      controller:
                          _oldPasswordController,
                      obscureText:
                          _isObscureOld,
                      decoration:
                          InputDecoration(
                        labelText:
                            'Password Saat Ini',
                        prefixIcon:
                            const Icon(
                          Icons
                              .lock_outline_rounded,
                        ),
                        suffixIcon:
                            IconButton(
                          icon: Icon(
                            _isObscureOld
                                ? Icons
                                    .visibility_off
                                : Icons
                                    .visibility,
                          ),
                          onPressed: () {
                            setState(() {
                              _isObscureOld =
                                  !_isObscureOld;
                            });
                          },
                        ),
                        border:
                            OutlineInputBorder(
                          borderRadius:
                              BorderRadius.circular(
                            12,
                          ),
                        ),
                      ),
                      validator: (value) {
                        if (value == null ||
                            value
                                .trim()
                                .isEmpty) {
                          return 'Masukkan password saat ini';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(
                      height: 14,
                    ),

                    TextFormField(
                      controller:
                          _newPasswordController,
                      obscureText:
                          _isObscureNew,
                      decoration:
                          InputDecoration(
                        labelText:
                            'Password Baru',
                        prefixIcon:
                            const Icon(
                          Icons
                              .lock_reset_rounded,
                        ),
                        suffixIcon:
                            IconButton(
                          icon: Icon(
                            _isObscureNew
                                ? Icons
                                    .visibility_off
                                : Icons
                                    .visibility,
                          ),
                          onPressed: () {
                            setState(() {
                              _isObscureNew =
                                  !_isObscureNew;
                            });
                          },
                        ),
                        border:
                            OutlineInputBorder(
                          borderRadius:
                              BorderRadius.circular(
                            12,
                          ),
                        ),
                      ),
                      validator: (value) {
                        if (value == null ||
                            value
                                .trim()
                                .isEmpty) {
                          return 'Masukkan password baru';
                        }

                        if (value.length <
                            6) {
                          return 'Password minimal 6 karakter';
                        }

                        if (value ==
                            _oldPasswordController
                                .text) {
                          return 'Password baru harus berbeda';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(
                      height: 14,
                    ),

                    TextFormField(
                      controller:
                          _confirmPasswordController,
                      obscureText:
                          _isObscureConfirm,
                      decoration:
                          InputDecoration(
                        labelText:
                            'Konfirmasi Password Baru',
                        prefixIcon:
                            const Icon(
                          Icons
                              .check_circle_outline_rounded,
                        ),
                        suffixIcon:
                            IconButton(
                          icon: Icon(
                            _isObscureConfirm
                                ? Icons
                                    .visibility_off
                                : Icons
                                    .visibility,
                          ),
                          onPressed: () {
                            setState(() {
                              _isObscureConfirm =
                                  !_isObscureConfirm;
                            });
                          },
                        ),
                        border:
                            OutlineInputBorder(
                          borderRadius:
                              BorderRadius.circular(
                            12,
                          ),
                        ),
                      ),
                      validator: (value) {
                        if (value == null ||
                            value.isEmpty) {
                          return 'Konfirmasi password baru';
                        }

                        if (value !=
                            _newPasswordController
                                .text) {
                          return 'Konfirmasi password tidak cocok';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(
                      height: 20,
                    ),

                    SizedBox(
                      width:
                          double.infinity,
                      height: 50,
                      child:
                          ElevatedButton(
                        onPressed:
                            _isSavingPassword
                                ? null
                                : _handleChangePassword,
                        style:
                            ElevatedButton.styleFrom(
                          backgroundColor:
                              const Color(
                            0xFF1E3A8A,
                          ),
                          foregroundColor:
                              Colors.white,
                          shape:
                              RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(
                              12,
                            ),
                          ),
                        ),
                        child:
                            _isSavingPassword
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child:
                                        CircularProgressIndicator(
                                      color:
                                          Colors.white,
                                      strokeWidth:
                                          2,
                                    ),
                                  )
                                : const Text(
                                    'SIMPAN PASSWORD BARU',
                                    style:
                                        TextStyle(
                                      fontWeight:
                                          FontWeight.bold,
                                    ),
                                  ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(
              height: 30,
            ),
          ],
        ),
      ),
    );
  }
}