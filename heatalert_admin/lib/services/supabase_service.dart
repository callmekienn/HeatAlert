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

class LogsPage {
  final List<Map<String, dynamic>> rows;
  final int total;

  const LogsPage({required this.rows, required this.total});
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

  // ---------- Settings (own account) ----------

  /// Updates the signed-in admin's own display name (allowed by profiles_update;
  /// role, status and email stay admin-controlled by the database trigger).
  Future<AdminProfile> updateMyName(String name) async {
    final uid = currentUserId;
    if (uid == null) throw Exception('You are signed out.');
    final rows = await _db
        .from('profiles')
        .update({'name': name.trim()})
        .eq('user_id', uid)
        .select('user_id, name, email, role, status');
    if (rows.isEmpty) throw Exception('Could not save your changes.');
    final profile = AdminProfile.fromMap(rows.first);
    cachedProfile = profile;
    return profile;
  }

  Future<void> changeMyPassword(String newPassword) async {
    await _db.auth.updateUser(UserAttributes(password: newPassword));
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

  // ---------- Areas ----------

  Future<List<Map<String, dynamic>>> getAreas() async {
    final rows = await _db
        .from('areas')
        .select('area_id, name, latitude, longitude, radius_km, weather_cache(last_update)')
        .order('name');
    return List<Map<String, dynamic>>.from(rows);
  }

  /// weather_cache comes back as a map (1:1) or a list depending on the schema cache.
  static String? lastWeatherUpdate(Map<String, dynamic> area) {
    final w = area['weather_cache'];
    if (w is Map) return w['last_update']?.toString();
    if (w is List && w.isNotEmpty && w.first is Map) {
      return (w.first as Map)['last_update']?.toString();
    }
    return null;
  }

  /// Adds an area, or updates it when [areaId] is given.
  Future<void> saveArea({
    int? areaId,
    required String name,
    required double latitude,
    required double longitude,
    required double radiusKm,
  }) async {
    final data = {
      'name': name,
      'latitude': latitude,
      'longitude': longitude,
      'radius_km': radiusKm,
    };
    try {
      if (areaId == null) {
        await _db.from('areas').insert(data);
      } else {
        final res = await _db
            .from('areas')
            .update(data)
            .eq('area_id', areaId)
            .select('area_id');
        if (res.isEmpty) throw Exception('Not allowed, or the area no longer exists.');
      }
    } on PostgrestException catch (e) {
      if (e.code == '23505') throw Exception('An area with this name already exists.');
      rethrow;
    }
  }

  /// Also removes this area's weather cache and heat index logs (ON DELETE CASCADE).
  Future<void> deleteArea(int areaId) async {
    final res = await _db
        .from('areas')
        .delete()
        .eq('area_id', areaId)
        .select('area_id');
    if (res.isEmpty) throw Exception('Not allowed, or the area no longer exists.');
  }

  // ---------- Heat thresholds ----------

  Future<List<Map<String, dynamic>>> getThresholds() async {
    final rows = await _db
        .from('thresholds')
        .select('risk_level, min_heat_index, max_heat_index, description, updated_at, profiles(email)')
        .order('min_heat_index');
    return List<Map<String, dynamic>>.from(rows);
  }

  /// Saves all four levels in one request so the ranges never end up half-updated.
  Future<void> saveThresholds(List<Map<String, dynamic>> rows) async {
    final uid = currentUserId;
    final now = DateTime.now().toUtc().toIso8601String();
    await _db.from('thresholds').upsert([
      for (final r in rows)
        {
          'risk_level': r['risk_level'],
          'min_heat_index': r['min_heat_index'],
          'max_heat_index': r['max_heat_index'],
          'description': r['description'],
          'updated_by': uid,
          'updated_at': now,
        },
    ]);
  }

  static String? embeddedEmail(Map<String, dynamic> row) {
    final p = row['profiles'];
    if (p is Map) return p['email']?.toString();
    if (p is List && p.isNotEmpty && p.first is Map) {
      return (p.first as Map)['email']?.toString();
    }
    return null;
  }

  // ---------- Recommendation rules ----------

  Future<List<Map<String, dynamic>>> getRecommendations() async {
    final rows = await _db.from('recommendations').select(
          'recommend_id, user_type, risk_level, hydration_interval_minutes, '
          'safe_start_time, safe_end_time, default_advice',
        );
    final list = List<Map<String, dynamic>>.from(rows);
    const levels = ['Caution', 'Extreme Caution', 'Danger', 'Extreme Danger'];
    list.sort((a, b) {
      final byRisk = levels.indexOf(a['risk_level'].toString())
          .compareTo(levels.indexOf(b['risk_level'].toString()));
      if (byRisk != 0) return byRisk;
      return userTypes.indexOf(a['user_type'].toString())
          .compareTo(userTypes.indexOf(b['user_type'].toString()));
    });
    return list;
  }

  Future<void> updateRecommendation({
    required int id,
    required int hydrationMinutes,
    required String safeStart,
    required String safeEnd,
    required String advice,
  }) async {
    final res = await _db
        .from('recommendations')
        .update({
          'hydration_interval_minutes': hydrationMinutes,
          'safe_start_time': safeStart,
          'safe_end_time': safeEnd,
          'default_advice': advice,
        })
        .eq('recommend_id', id)
        .select('recommend_id');
    if (res.isEmpty) throw Exception('Not allowed, or the rule no longer exists.');
  }

  // ---------- Alerts ----------

  /// Newest first (alert_id grows with every new alert).
  Future<List<Map<String, dynamic>>> getAlerts() async {
    final rows = await _db
        .from('alerts')
        .select('alert_id, alert_type, channel, risk_level, message, status, '
            'target_user_type, scheduled_at, sent_at, areas(name)')
        .order('alert_id', ascending: false)
        .limit(200);
    return List<Map<String, dynamic>>.from(rows);
  }

  /// [status] is 'Draft', 'Scheduled' or 'Sent'. [areaId] / [targetUserType]
  /// null means every area / every user group.
  Future<void> refreshLiveWeather() async {
    await _db.functions.invoke('weather-check', body: {});
  }

  Future<void> createManualAlert({
    int? areaId,
    String? targetUserType,
    required String channel,
    required String message,
    required String status,
    DateTime? scheduledAt,
  }) async {
    if (status == 'Sent') {
      try {
        await _db.functions.invoke(
          'send-alerts',
          body: {
            'alert_type': 'Manual',
            'area_id': areaId,
            'risk_level': 'Danger',
            'target_user_type': targetUserType,
            'custom_message': message,
          },
        );
        return;
      } catch (_) {}
    }

    await _db.from('alerts').insert({
      'alert_type': 'Manual',
      'channel': channel,
      'area_id': areaId,
      'target_user_type': targetUserType,
      'message': message,
      'status': status,
      'scheduled_at': scheduledAt?.toUtc().toIso8601String(),
      'sent_at': status == 'Sent' ? DateTime.now().toUtc().toIso8601String() : null,
    });
  }

  /// Sends a saved draft or a scheduled manual alert right away.
  Future<void> sendAlertNow(int alertId) async {
    final res = await _db
        .from('alerts')
        .update({
          'status': 'Sent',
          'sent_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('alert_id', alertId)
        .eq('alert_type', 'Manual')
        .inFilter('status', ['Draft', 'Scheduled'])
        .select('alert_id');
    if (res.isEmpty) throw Exception('This alert can no longer be sent.');
  }

  /// Only drafts and scheduled alerts can be deleted; sent alerts stay as history.
  Future<void> deleteUnsentAlert(int alertId) async {
    final res = await _db
        .from('alerts')
        .delete()
        .eq('alert_id', alertId)
        .eq('alert_type', 'Manual')
        .inFilter('status', ['Draft', 'Scheduled'])
        .select('alert_id');
    if (res.isEmpty) throw Exception('This alert can no longer be deleted.');
  }

  // ---------- Weather API status ----------

  /// Every area with its cached reading (null when nothing is cached yet).
  Future<List<Map<String, dynamic>>> getWeatherOverview() async {
    final rows = await _db
        .from('areas')
        .select('area_id, name, weather_cache(temperature, humidity, heat_index, '
            'risk_level, last_update, status, error_message)')
        .order('name');
    return List<Map<String, dynamic>>.from(rows);
  }

  /// The embedded weather_cache comes back as a map (1:1) or a list.
  static Map<String, dynamic>? weatherOf(Map<String, dynamic> area) {
    final w = area['weather_cache'];
    if (w is Map) return Map<String, dynamic>.from(w);
    if (w is List && w.isNotEmpty && w.first is Map) {
      return Map<String, dynamic>.from(w.first as Map);
    }
    return null;
  }

  /// Online / Degraded / Offline / No data, from the cached statuses.
  static String overallWeatherStatus(List<Map<String, dynamic>> areas) {
    final statuses = [
      for (final a in areas)
        if (weatherOf(a) != null) weatherOf(a)!['status']?.toString(),
    ];
    if (statuses.isEmpty) return 'No data';
    if (statuses.every((s) => s == 'Error')) return 'Offline';
    if (statuses.any((s) => s == 'Error' || s == 'Delayed')) return 'Degraded';
    return 'Online';
  }

  /// Newest last_update among readings whose status is OK, or null.
  static String? lastSuccessfulFetch(List<Map<String, dynamic>> areas) {
    DateTime? best;
    String? bestText;
    for (final a in areas) {
      final w = weatherOf(a);
      if (w == null || w['status'] != 'OK') continue;
      final t = DateTime.tryParse(w['last_update']?.toString() ?? '');
      if (t != null && (best == null || t.isAfter(best))) {
        best = t;
        bestText = w['last_update'].toString();
      }
    }
    return bestText;
  }

  // ---------- Heat index logs and activity logs ----------

  PostgrestFilterBuilder<T> _applyLogFilters<T>(
    PostgrestFilterBuilder<T> q,
    DateTime? from,
    DateTime? to,
    int? areaId,
  ) {
    var r = q;
    if (areaId != null) r = r.eq('area_id', areaId);
    if (from != null) {
      r = r.gte('recorded_at', DateTime(from.year, from.month, from.day).toUtc().toIso8601String());
    }
    if (to != null) {
      // "To" is a whole day, so stop at the start of the next one.
      r = r.lt('recorded_at', DateTime(to.year, to.month, to.day + 1).toUtc().toIso8601String());
    }
    return r;
  }

  /// Newest first, up to [maxRows] (the server returns at most 1000 per request).
  Future<List<Map<String, dynamic>>> getHeatLogs({
    DateTime? from,
    DateTime? to,
    int? areaId,
    int maxRows = 5000,
  }) async {
    const chunk = 1000;
    final out = <Map<String, dynamic>>[];
    var start = 0;
    while (out.length < maxRows) {
      final rows = await _applyLogFilters(
        _db
            .from('heat_index_logs')
            .select('heat_idx_id, temperature, humidity, heat_index, risk_level, recorded_at, areas(name)'),
        from,
        to,
        areaId,
      ).order('recorded_at', ascending: false).order('heat_idx_id', ascending: false).range(start, start + chunk - 1);
      out.addAll(List<Map<String, dynamic>>.from(rows));
      if (rows.length < chunk) break;
      start += chunk;
    }
    return out.length > maxRows ? out.sublist(0, maxRows) : out;
  }

  /// Admins only (row level security hides activity logs from moderators).
  Future<LogsPage> getActivityLogs({int page = 0, int pageSize = 8}) async {
    final from = page * pageSize;
    final count = await _db.from('activity_logs').select('act_logs_id').count(CountOption.exact);
    final rows = await _db
        .from('activity_logs')
        .select('act_logs_id, action, target, created_at, profiles(email)')
        .order('created_at', ascending: false)
        .range(from, from + pageSize - 1);
    return LogsPage(rows: List<Map<String, dynamic>>.from(rows), total: count.count);
  }

  // ---------- Errors ----------

  /// Short, readable text for a SnackBar.
  static String errorMessage(Object e) {
    if (e is PostgrestException) return e.message;
    if (e is AuthException) return e.message;
    if (e is UnsupportedError) return e.message ?? 'Not supported here.';
    return e.toString().replaceFirst('Exception: ', '');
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

