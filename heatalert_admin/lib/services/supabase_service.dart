import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AdminProfile {
  final String userId;
  final String name;
  final String email;
  final String role;
  final String status;

  const AdminProfile({
    required this.userId,
    required this.name,
    required this.email,
    required this.role,
    required this.status,
  });

  factory AdminProfile.fromMap(Map<String, dynamic> m) => AdminProfile(
        userId: m['user_id'].toString(),
        name: (m['name'] ?? '').toString(),
        email: (m['email'] ?? '').toString(),
        role: (m['role'] ?? 'User').toString(),
        status: (m['status'] ?? 'Inactive').toString(),
      );

  bool get isActive => status == 'Active';
  bool get isAdmin => isActive && role == 'Admin';
  bool get isStaff => isActive && (role == 'Admin' || role == 'Moderator');
}

class UsersPage {
  final List<Map<String, dynamic>> rows;
  final int total;

  const UsersPage({required this.rows, required this.total});
}

class SupabaseService {
  // Read lazily so widgets can be built in tests before Supabase is initialized.
  SupabaseClient get _db => Supabase.instance.client;

  static const dangerLevels = ['Danger', 'Extreme Danger'];
  static const userTypes = ['Student', 'Driver', 'Vendor', 'Construction worker'];

  // ---------- Auth ----------

  String? get currentUserId => _db.auth.currentUser?.id;

  Future<void> signIn(String email, String password) async {
    await _db.auth.signInWithPassword(email: email, password: password);
  }

  /// Last profile loaded for the signed-in account, so the sidebar can pick the
  /// right menu items before the next fetch finishes.
  static AdminProfile? cachedProfile;

  Future<void> signOut() async {
    cachedProfile = null;
    await _db.auth.signOut();
  }

  Future<AdminProfile?> getMyProfile() async {
    final uid = currentUserId;
    if (uid == null) return null;
    final row = await _db
        .from('profiles')
        .select('user_id, name, email, role, status')
        .eq('user_id', uid)
        .maybeSingle();
    if (row == null) return null;
    final profile = AdminProfile.fromMap(row);
    cachedProfile = profile;
    return profile;
  }

  // ---------- Dashboard ----------

  /// Active app users (admins and moderators are not counted).
  Future<int> getActiveUsersCount() async {
    final res = await _db
        .from('profiles')
        .select('user_id')
        .eq('role', 'User')
        .eq('status', 'Active')
        .count(CountOption.exact);
    return res.count;
  }

  Future<int> getAlertsSentTodayCount() async {
    final now = DateTime.now();
    return _alertsSentBetween(
      DateTime(now.year, now.month, now.day),
      DateTime(now.year, now.month, now.day + 1),
    );
  }

  Future<int> _alertsSentBetween(DateTime start, DateTime end) async {
    final res = await _db
        .from('alerts')
        .select('alert_id')
        .eq('status', 'Sent')
        .gte('sent_at', start.toUtc().toIso8601String())
        .lt('sent_at', end.toUtc().toIso8601String())
        .count(CountOption.exact);
    return res.count;
  }

  /// Alerts sent per day for the last 7 days, oldest first (last item = today).
  Future<List<int>> getAlertsLast7Days() {
    final now = DateTime.now();
    return Future.wait(List.generate(7, (i) {
      final day = DateTime(now.year, now.month, now.day - (6 - i));
      return _alertsSentBetween(day, DateTime(day.year, day.month, day.day + 1));
    }));
  }

  /// Areas whose latest cached reading is Danger or Extreme Danger.
  Future<int> getDangerAreasCount() async {
    final res = await _db
        .from('weather_cache')
        .select('cache_id')
        .inFilter('risk_level', dangerLevels)
        .count(CountOption.exact);
    return res.count;
  }

  /// Online / Degraded / Offline / No data, based on weather_cache.status.
  Future<String> getWeatherApiStatus() async {
    final rows = await _db.from('weather_cache').select('status');
    if (rows.isEmpty) return 'No data';
    final statuses = rows.map((r) => r['status']?.toString()).toList();
    if (statuses.every((s) => s == 'Error')) return 'Offline';
    if (statuses.any((s) => s == 'Error' || s == 'Delayed')) return 'Degraded';
    return 'Online';
  }

  Future<List<Map<String, dynamic>>> getHeatIndexByArea() async {
    final rows = await _db
        .from('weather_cache')
        .select('heat_index, risk_level, last_update, areas(name)')
        .order('last_update', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<Map<String, dynamic>?> getRecentHighRiskEvent() async {
    final rows = await _db
        .from('heat_index_logs')
        .select('risk_level, heat_index, recorded_at, areas(name)')
        .inFilter('risk_level', dangerLevels)
        .order('recorded_at', ascending: false)
        .limit(1);
    return rows.isEmpty ? null : Map<String, dynamic>.from(rows.first);
  }

  /// Handles the joined `areas` value coming back as a map or a list.
  static String areaName(Map<String, dynamic> row) {
    final a = row['areas'];
    if (a is Map && a['name'] != null) return a['name'].toString();
    if (a is List && a.isNotEmpty && a.first is Map) {
      return (a.first as Map)['name']?.toString() ?? 'N/A';
    }
    return 'N/A';
  }

  // ---------- Users ----------

  PostgrestFilterBuilder<T> _applyUserFilters<T>(
    PostgrestFilterBuilder<T> q,
    String search,
    String? userType,
    String? status,
  ) {
    var r = q.eq('role', 'User');
    if (search.isNotEmpty) {
      r = r.or('name.ilike.*$search*,email.ilike.*$search*');
    }
    if (userType != null) r = r.eq('user_type', userType);
    if (status != null) r = r.eq('status', status);
    return r;
  }

  Future<UsersPage> getUsers({
    String search = '',
    String? userType,
    String? status,
    int page = 0,
    int pageSize = 9,
  }) async {
    // Characters that would break the PostgREST or() filter string.
    final s = search.trim().replaceAll(RegExp(r'[,()*%\\]'), ' ').trim();
    final from = page * pageSize;

    final count = await _applyUserFilters(
      _db.from('profiles').select('user_id'),
      s,
      userType,
      status,
    ).count(CountOption.exact);

    final rows = await _applyUserFilters(
      _db
          .from('profiles')
          .select('user_id, name, email, user_type, role, status, created_at'),
      s,
      userType,
      status,
    ).order('created_at', ascending: false).range(from, from + pageSize - 1);

    return UsersPage(
      rows: List<Map<String, dynamic>>.from(rows),
      total: count.count,
    );
  }

  Future<void> updateUserType(String userId, String type) async {
    final res = await _db
        .from('profiles')
        .update({'user_type': type})
        .eq('user_id', userId)
        .select('user_id');
    if (res.isEmpty) throw Exception('Not allowed, or the user no longer exists.');
  }

  Future<void> setUserStatus(String userId, String status) async {
    final res = await _db
        .from('profiles')
        .update({'status': status})
        .eq('user_id', userId)
        .select('user_id');
    if (res.isEmpty) throw Exception('Not allowed, or the user no longer exists.');
  }

  /// Deletes the profile row. The Supabase Auth account itself can only be
  /// removed from the dashboard or with a service-role key (never from the client).
  Future<void> deleteUser(String userId) async {
    final res = await _db
        .from('profiles')
        .delete()
        .eq('user_id', userId)
        .select('user_id');
    if (res.isEmpty) throw Exception('Not allowed, or the user no longer exists.');
  }

  // ---------- Activity log ----------

  /// Best-effort audit entry; a logging failure never undoes the action itself.
  Future<void> logActivity(String action, String? target) async {
    final uid = currentUserId;
    if (uid == null) return;
    try {
      await _db.from('activity_logs').insert({
        'admin_id': uid,
        'action': action,
        'target': target,
      });
    } catch (e) {
      debugPrint('Could not write activity log: $e');
    }
  }
}
