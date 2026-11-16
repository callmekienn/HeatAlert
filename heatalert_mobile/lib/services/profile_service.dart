import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ProfileService {
  static final ProfileService _instance = ProfileService._internal();
  factory ProfileService() => _instance;
  ProfileService._internal();

  final SupabaseClient _supabase = Supabase.instance.client;

  Future<Map<String, dynamic>?> fetchUserProfile() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return null;

    return await _supabase
        .from('profiles')
        .select()
        .eq('user_id', user.id)
        .maybeSingle();
  }

  Future<void> savePreferences({
    required bool locationEnabled,
    required bool pushEnabled,
    required bool smsEnabled,
    required String userType,
    required String mobileNumber,
    required TimeOfDay scheduleStart,
    required TimeOfDay scheduleEnd,
    required int hydrationIntervalMinutes,
  }) async {
    final user = _supabase.auth.currentUser;
    if (user == null) throw Exception('Walang naka-login na account.');

    final cleanedMobile = mobileNumber.replaceAll(' ', '').trim();
    if (cleanedMobile.isNotEmpty && !RegExp(r'^09[0-9]{9}$').hasMatch(cleanedMobile)) {
      throw Exception('Ang mobile number ay dapat 11 digits at nagsisimula sa 09 (hal. 09171234567).');
    }

    String formatSqlTime(TimeOfDay t) =>
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:00';

    final nextReminder = DateTime.now().add(Duration(minutes: hydrationIntervalMinutes));
    final reminderTimeSql =
        '${nextReminder.hour.toString().padLeft(2, '0')}:${nextReminder.minute.toString().padLeft(2, '0')}:00';

    final existing = await fetchUserProfile();

    final updateData = {
      'location_enabled': locationEnabled,
      'push_enabled': pushEnabled,
      'sms_enabled': smsEnabled,
      'user_type': userType,
      'mobile_number': cleanedMobile.isEmpty ? null : cleanedMobile,
      'schedule_start': formatSqlTime(scheduleStart),
      'schedule_end': formatSqlTime(scheduleEnd),
      'hydration_reminder_time': reminderTimeSql,
    };

    if (existing == null) {
      await _supabase.from('profiles').insert({
        'user_id': user.id,
        'email': user.email ?? '',
        'name': user.userMetadata?['full_name'] ?? user.userMetadata?['name'] ?? user.email?.split('@').first ?? 'HeatAlert User',
        'role': 'User',
        'status': 'Active',
        ...updateData,
      });
    } else {
      await _supabase
          .from('profiles')
          .update(updateData)
          .eq('user_id', user.id);
    }
  }
}