import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../../../core/network/api_service.dart';

class ScheduleBottomSheet extends StatefulWidget {
  final int classId;
  final ApiService apiService;

  const ScheduleBottomSheet({
    super.key,
    required this.classId,
    required this.apiService,
  });

  @override
  State<ScheduleBottomSheet> createState() => _ScheduleBottomSheetState();
}

class _ScheduleBottomSheetState extends State<ScheduleBottomSheet> {
  String selectedDay = 'Senin';
  bool _isLoading = true;
  bool _isLoadingWeather = true;
  double? _currentTemperature;

  Map<String, List<dynamic>> _groupedSchedule = {
    'Senin': [],
    'Selasa': [],
    'Rabu': [],
    'Kamis': [],
    'Jumat': [],
  };

  String _sanitize(String? val) {
    if (val == null) return '';
    return val
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&#x27;')
        .replaceAll('/', '&#x2F;');
  }

  bool _isValidTimeFormat(String input) {
    final RegExp timeRegex = RegExp(r'^([0-1]?[0-9]|2[0-3])[\.:][0-5][0-9]$');
    return timeRegex.hasMatch(input.trim());
  }

  String _cleanTimeInput(String? rawInput, {String fallback = '00.00'}) {
    if (rawInput == null) return fallback;
    String cleaned = rawInput.trim();

    if (_isValidTimeFormat(cleaned)) {
      return cleaned.replaceAll(':', '.');
    }

    final RegExp extractRegex = RegExp(r'([0-1]?[0-9]|2[0-3])[\.:][0-5][0-9]');
    final match = extractRegex.firstMatch(cleaned);
    if (match != null) {
      return match.group(0)!.replaceAll(':', '.');
    }

    return fallback;
  }

  @override
  void initState() {
    super.initState();
    _setInitialDay();
    _fetchSchedules();
    _fetchRealtimeWeather();
  }

  Future<void> _fetchRealtimeWeather() async {
    try {
      final dio = Dio();
      final response = await dio.get(
        'https://api.open-meteo.com/v1/forecast?latitude=-6.2088&longitude=106.8456&current=temperature_2m',
      );
      if (response.statusCode == 200 && mounted) {
        final temp = response.data['current']?['temperature_2m'];
        if (temp != null) {
          setState(() {
            _currentTemperature = (temp as num).toDouble();
            _isLoadingWeather = false;
          });
        }
      }
    } catch (e) {
      debugPrint('⚠️ Gagal mengambil suhu realtime: $e');
      if (mounted) {
        setState(() {
          _isLoadingWeather = false;
        });
      }
    }
  }

  void _setInitialDay() {
    final now = DateTime.now();
    switch (now.weekday) {
      case 1:
        selectedDay = 'Senin';
        break;
      case 2:
        selectedDay = 'Selasa';
        break;
      case 3:
        selectedDay = 'Rabu';
        break;
      case 4:
        selectedDay = 'Kamis';
        break;
      case 5:
        selectedDay = 'Jumat';
        break;
      default:
        selectedDay = 'Senin';
    }
  }

  Future<void> _fetchSchedules() async {
    try {
      final rawList = await widget.apiService.getKbmByClass(widget.classId);

      rawList.sort((a, b) {
        final timeA = (a['start_time'] ?? '').toString();
        final timeB = (b['start_time'] ?? '').toString();
        return timeA.compareTo(timeB);
      });

      final Map<String, List<dynamic>> tempMap = {
        'Senin': [],
        'Selasa': [],
        'Rabu': [],
        'Kamis': [],
        'Jumat': [],
      };

      for (var item in rawList) {
        String rawDay = (item['day'] ?? 'Senin').toString().trim();
        String formattedDay = rawDay.isNotEmpty
            ? rawDay[0].toUpperCase() + rawDay.substring(1).toLowerCase()
            : 'Senin';

        if (formattedDay == "Jum'at") {
          formattedDay = "Jumat";
        }

        if (tempMap.containsKey(formattedDay)) {
          tempMap[formattedDay]!.add(item);
        }
      }

      if (mounted) {
        setState(() {
          _groupedSchedule = tempMap;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('❌ Error mengambil jadwal: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentList = _groupedSchedule[selectedDay] ?? [];

    return Container(
      height: MediaQuery.of(context).size.height * 0.82,
      decoration: const BoxDecoration(
        color: Color(0xFF1E3A8A),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white54,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 45,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: _groupedSchedule.keys.map((day) {
                final isSelected = day == selectedDay;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: InkWell(
                    onTap: () => setState(() => selectedDay = day),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Center(
                        child: Text(
                          day,
                          style: TextStyle(
                            color: isSelected ? const Color(0xFF1E3A8A) : Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Jadwal Hari $selectedDay',
                style: const TextStyle(
                  fontSize: 16,
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Row(
                children: [
                  const Icon(Icons.wb_sunny_rounded, color: Colors.amber, size: 20),
                  const SizedBox(width: 6),
                  _isLoadingWeather
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          '${_currentTemperature?.toStringAsFixed(1) ?? '27.0'} °C',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : currentList.isEmpty
                      ? const Center(child: Text('Tidak ada jadwal KBM untuk hari ini.'))
                      : ListView.builder(
                          itemCount: currentList.length,
                          itemBuilder: (context, index) {
                            final item = currentList[index];
                            final rawStart = (item['start_time'] ?? '').toString();
                            final rawEnd = (item['end_time'] ?? '').toString();

                            final startTime = _sanitize(
                              _cleanTimeInput(
                                rawStart.length >= 5 ? rawStart.substring(0, 5) : rawStart,
                                fallback: '07.00',
                              ),
                            );

                            final endTime = _sanitize(
                              _cleanTimeInput(
                                rawEnd.length >= 5 ? rawEnd.substring(0, 5) : rawEnd,
                                fallback: '08.00',
                              ),
                            );

                            final timeStr = '$startTime - $endTime';
                            final subjectName = _sanitize(
                              item['subject_name']?.toString() ?? '',
                            ).toUpperCase();

                            final bool isBreakTime = subjectName == 'ISTIRAHAT' ||
                                                     subjectName == 'ISHOMA' ||
                                                     startTime == "09.45" ||
                                                     startTime == "12.15";

                            // ================= ISTIRAHAT / ISHOMA =================
                            if (isBreakTime) {
                              final breakLabel = subjectName.contains('ISHOMA') ? 'ISHOMA' : 'ISTIRAHAT';
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    width: 90,
                                    child: Text(
                                      timeStr,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF1E3A8A),
                                      ),
                                    ),
                                  ),
                                  Column(
                                    children: [
                                      Container(
                                        width: 12,
                                        height: 12,
                                        decoration: BoxDecoration(
                                          color: Colors.amber.shade700,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      if (index < currentList.length - 1)
                                        Container(
                                          width: 2,
                                          height: 52, // Tinggi pas agar garis menyambung ke titik berikutnya
                                          color: Colors.amber.shade200,
                                        ),
                                    ],
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.only(bottom: 12),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            breakLabel,
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.amber.shade900,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            }

                            final bool isMondayCeremony = selectedDay == 'Senin' && subjectName.contains('UPACARA');
                            final bool isWeekdayHabit = subjectName.contains('PEMBIASAN PAGI');
                            final bool isGelarKarya = subjectName.contains('GELAR KARYA');
                            final bool isWednesdaySpecial = selectedDay == 'Rabu' && (subjectName.contains('PRAMUKA') || subjectName.contains('RAPAT GURU'));
                            final bool isSpecialActivity = isMondayCeremony || isWeekdayHabit || isGelarKarya || isWednesdaySpecial;

                            final jamKeRaw = _sanitize(item['jam_ke']?.toString() ?? 'Jam Ke-1');
                            final subjectCode = _sanitize(item['subject_code']?.toString() ?? '-');

                            // ================= AKTIVITAS / PELAJARAN BIASA =================
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  width: 90,
                                  child: Text(
                                    timeStr,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF1E3A8A),
                                    ),
                                  ),
                                ),
                                Column(
                                  children: [
                                    Container(
                                      width: 12,
                                      height: 12,
                                      decoration: BoxDecoration(
                                        color: isSpecialActivity ? Colors.amber.shade700 : const Color(0xFF2563EB),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    if (index < currentList.length - 1)
                                      Container(
                                        width: 2,
                                        height: 52, // Tinggi garis disesuaikan agar terhubung pas dengan titik bawahnya
                                        color: isSpecialActivity ? Colors.amber.shade200 : Colors.blue.shade200,
                                      ),
                                  ],
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.only(bottom: 12), // Mengurangi padding bawah agar jarak antar item rapat dan garis tersambung
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          subjectName,
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.bold,
                                            color: isSpecialActivity ? Colors.amber.shade900 : const Color(0xFF0F172A),
                                          ),
                                        ),
                                        if (!isSpecialActivity) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            subjectCode,
                                            style: const TextStyle(fontSize: 11, color: Colors.grey),
                                          ),
                                        ],
                                        const SizedBox(height: 2),
                                        if (jamKeRaw != '0' && jamKeRaw != 'Jam Ke-0') ...[
                                          Text(
                                            jamKeRaw,
                                          style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.blue,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
            ),
          ),
        ],
      ),
    );
  }
}