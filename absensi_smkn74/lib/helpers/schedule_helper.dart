// lib/helpers/schedule_helper.dart

class ScheduleHelper {
  static String? getSpecialBreakStatus(String jamMulai, String jamSelesai) {
    if (jamMulai == "09:45" && jamSelesai == "10:00") {
      return "Waktu Istirahat";
    }
    if (jamMulai == "12:15" && jamSelesai == "13:30") {
      return "Waktu ISHOMA (Istirahat, Sholat, Makan)";
    }
    return null;
  }
}