import 'dart:io';

import 'admin_api_service.dart';
import 'attendance_api_service.dart';
import 'auth_api_service.dart';
import 'kbm_api_service.dart';
import 'leave_permit_api_service.dart';
import 'profile_api_service.dart';
import 'teacher_api_service.dart';

class ApiService {
  final AuthApiService _authApiService = AuthApiService();
  final AttendanceApiService _attendanceApiService = AttendanceApiService();
  final AdminApiService _adminApiService = AdminApiService();
  final KbmApiService _kbmApiService = KbmApiService();
  final LeavePermitApiService _leavePermitApiService = LeavePermitApiService();
  final ProfileApiService _profileApiService = ProfileApiService();
  final TeacherApiService _teacherApiService = TeacherApiService();

  Future<dynamic> login({
    required String nisNip,
    required String password,
    required String deviceId,
  }) {
    return _authApiService.login(
      nisNip: nisNip,
      password: password,
      deviceId: deviceId,
    );
  }

  Future<dynamic> forgotPassword({
    required String nisNip,
    required String newPassword,
  }) {
    return _authApiService.forgotPassword(
      nisNip: nisNip,
      newPassword: newPassword,
    );
  }

  Future<dynamic> changePassword({
    required int userId,
    required String oldPassword,
    required String newPassword,
  }) {
    return _authApiService.changePassword(
      userId: userId,
      oldPassword: oldPassword,
      newPassword: newPassword,
    );
  }

  Future<dynamic> submitAttendance(Map<String, dynamic> payload) {
    return _attendanceApiService.submitAttendance(payload);
  }

  Future<dynamic> submitAttendanceOut(Map<String, dynamic> payload) {
    return _attendanceApiService.submitAttendanceOut(payload);
  }

  Future<dynamic> getAttendanceHistory(int userId) {
    return _attendanceApiService.getAttendanceHistory(userId);
  }

  Future<Map<String, dynamic>> getAttendanceSummary(String userId) {
    return _attendanceApiService.getAttendanceSummary(userId);
  }

  Future<Map<String, dynamic>> getPicketDailyMonitoring(String date) {
    return _attendanceApiService.getPicketDailyMonitoring(date);
  }

  // Rekap absensi kelas real-time
  Future<List<Map<String, dynamic>>> getClassAttendanceReport({
    required int classId,
    required String type,
    required String date,
  }) {
    return _teacherApiService.getClassAttendanceReport(
      classId: classId,
      type: type,
      date: date,
    );
  }

  Future<List<Map<String, dynamic>>> getTeacherSchedulesByTeacherId(
    String teacherId,
  ) {
    return _teacherApiService.getTeacherSchedulesByTeacherId(teacherId);
  }

  Future<Map<String, dynamic>> getAdminStats() {
    return _adminApiService.getAdminStats();
  }

  Future<dynamic> getAttendanceRecapByClass({
    required int classId,
    required String type,
    required DateTime date,
  }) {
    return _adminApiService.getAttendanceRecapByClass(
      classId: classId,
      type: type,
      date: date,
    );
  }

  Future<List<dynamic>> getPendingLeavePermits() {
    return _adminApiService.getPendingLeavePermits();
  }

  Future<bool> updateLeavePermitStatus(int permitId, String status) {
    return _adminApiService.updateLeavePermitStatus(permitId, status);
  }

  Future<List<dynamic>> getAllClasses() {
    return _adminApiService.getAllClasses();
  }

  Future<List<dynamic>> getStudentsByClass(int classId) {
    return _adminApiService.getStudentsByClass(classId);
  }

  Future<bool> addStudent(Map<String, dynamic> studentData) {
    return _adminApiService.addStudent(studentData);
  }

  Future<bool> updateStudent(
    dynamic studentId,
    Map<String, dynamic> studentData,
  ) {
    return _adminApiService.updateStudent(studentId, studentData);
  }

  Future<bool> deleteStudent(dynamic studentId) {
    return _adminApiService.deleteStudent(studentId);
  }

  Future<bool> addTeacher(Map<String, dynamic> teacherData) {
    return _adminApiService.addTeacher(teacherData);
  }

  Future<bool> updateTeacher(
    dynamic teacherId,
    Map<String, dynamic> teacherData,
  ) {
    return _adminApiService.updateTeacher(teacherId, teacherData);
  }

  Future<bool> deleteTeacher(dynamic teacherId) {
    return _adminApiService.deleteTeacher(teacherId);
  }

  Future<List<dynamic>> getAllTeachers() {
    return _adminApiService.getAllTeachers();
  }

  Future<List<dynamic>> getTeacherAttendanceSchedules() {
    return _adminApiService.getTeacherAttendanceSchedules();
  }

  Future<bool> saveTeacherAttendanceSchedule(
    dynamic scheduleId,
    Map<String, dynamic> scheduleData,
  ) {
    return _adminApiService.saveTeacherAttendanceSchedule(
      scheduleId,
      scheduleData,
    );
  }

  Future<bool> deleteTeacherAttendanceSchedule(dynamic scheduleId) {
    return _adminApiService.deleteTeacherAttendanceSchedule(scheduleId);
  }

  Future<List<dynamic>> getKbmByClass(int classId) {
    return _kbmApiService.getKbmByClass(classId);
  }

  Future<bool> createKbmSchedule(Map<String, dynamic> scheduleData) {
    return _kbmApiService.createKbmSchedule(scheduleData);
  }

  Future<bool> updateKbmSchedule(
    dynamic scheduleId,
    Map<String, dynamic> scheduleData,
  ) {
    return _kbmApiService.updateKbmSchedule(scheduleId, scheduleData);
  }

  Future<bool> deleteKbmSchedule(dynamic scheduleId) {
    return _kbmApiService.deleteKbmSchedule(scheduleId);
  }

  Future<dynamic> submitLeavePermit({
    required String userId,
    required String type,
    required String date,
    required String reason,
    File? attachmentFile,
  }) {
    return _leavePermitApiService.submitLeavePermit(
      userId: userId,
      type: type,
      date: date,
      reason: reason,
      attachmentFile: attachmentFile,
    );
  }

  Future<List<dynamic>> getStudentLeavePermits(String userId) {
    return _leavePermitApiService.getStudentLeavePermits(userId);
  }

  Future<dynamic> getUserProfile(int userId) {
    return _profileApiService.getUserProfile(userId);
  }

  Future<dynamic> updateProfilePicture({
    required int userId,
    required File imageFile,
  }) {
    return _profileApiService.updateProfilePicture(
      userId: userId,
      imageFile: imageFile,
    );
  }

  Future<dynamic> getTeacherDashboardStats() {
    return _teacherApiService.getTeacherDashboardStats();
  }

  Future<dynamic> getTodayAttendanceList() {
    return _teacherApiService.getTodayAttendanceList();
  }

  Future<dynamic> checkIn({
    required int userId,
    required double latitude,
    required double longitude,
    required double distanceMeters,
    required String deviceId,
    int? classId,
  }) {
    return _attendanceApiService.checkIn(
      userId: userId,
      latitude: latitude,
      longitude: longitude,
      distanceMeters: distanceMeters,
      deviceId: deviceId,
      classId: classId,
    );
  }
}
