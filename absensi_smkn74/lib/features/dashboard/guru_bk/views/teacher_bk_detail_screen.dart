import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/constants/app_constants.dart';

class TeacherBkDetailScreen extends StatefulWidget {
  final dynamic studentId;
  final String studentName;

  const TeacherBkDetailScreen({
    super.key,
    required this.studentId,
    required this.studentName,
  });

  @override
  State<TeacherBkDetailScreen> createState() => _TeacherBkDetailScreenState();
}

class _TeacherBkDetailScreenState extends State<TeacherBkDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = true;
  List<dynamic> _attendances = [];
  List<dynamic> _lates = [];
  List<dynamic> _violations = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _fetchStudentDetails();
  }

  Future<void> _fetchStudentDetails() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';

      final response = await http.get(
        Uri.parse('${AppConstants.baseUrl}/teacher-bk/student/${widget.studentId}/details'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          setState(() {
            _attendances = data['data']['attendances'] ?? [];
            _lates = data['data']['lates'] ?? [];
            _violations = data['data']['violations'] ?? [];
            _isLoading = false;
          });
        }
      } else {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      setState(() => _isLoading = false);
      debugPrint('Error fetch student details: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // LATAR BELAKANG PUTIH BERSIH, TIDAK GELAP LAGI
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        elevation: 0,
        title: Text(
          widget.studentName,
          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFF38BDF8),
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          tabs: const [
            Tab(text: 'Kehadiran'),
            Tab(text: 'Keterlambatan'),
            Tab(text: 'Pelanggaran'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildRecordList(_attendances, 'Kehadiran'),
                _buildRecordList(_lates, 'Keterlambatan'),
                _buildRecordList(_violations, 'Pelanggaran'),
              ],
            ),
    );
  }

  Widget _buildRecordList(List<dynamic> items, String categoryName) {
    if (items.isEmpty) {
      return Center(
        child: Text(
          'Belum ada catatan $categoryName.',
          style: const TextStyle(color: Colors.grey, fontSize: 14),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 5,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    item['title'] ?? categoryName,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF1E293B)),
                  ),
                  Text(
                    item['date'] ?? '-',
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (item['notes'] != null && item['notes'].toString().isNotEmpty)
                Text(
                  'Catatan: ${item['notes']}',
                  style: const TextStyle(fontSize: 13, color: Colors.black87),
                ),
            ],
          ),
        );
      },
    );
  }
}