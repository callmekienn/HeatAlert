import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key});

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  static const Color creamBg = Color(0xFFFBF8F2);
  static const Color primaryRust = Color(0xFFC04000);
  static const Color textDark = Color(0xFF1E1E1E);
  static const Color textMuted = Color(0xFF6B6661);
  static const Color borderSubtle = Color(0xFFEAE3D6);

  final SupabaseClient _supabase = Supabase.instance.client;
  bool _isLoading = true;
  String? _selectedRiskFilter;
  List _alerts = [];

  @override
  void initState() {
    super.initState();
    _fetchAuthorizedAlerts();
  }

  Future<void> _fetchAuthorizedAlerts() async {
    setState(() => _isLoading = true);
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) {
        if (mounted) setState(() { _alerts = []; _isLoading = false; });
        return;
      }
      String? userType;
      int? userAreaId;

      final profile = await _supabase
          .from('profiles')
          .select('user_type, area_id')
          .eq('user_id', user.id)
          .maybeSingle();
      if (profile != null) {
        userType = profile['user_type'] as String?;
        userAreaId = profile['area_id'] as int?;
      }

      // Kunin lamang ang mga 'Sent' alerts (hindi Draft o Scheduled)
      final rows = await _supabase
          .from('alerts')
          .select()
          .eq('status', 'Sent')
          .order('sent_at', ascending: false)
          .limit(50);

      final allSent = List.from(rows);
      final normalizedUserType = (userType ?? '').trim().toLowerCase();

      // Client-side authorization guard dagdag sa Supabase RLS
      final authorized = allSent.where((alert) {
        final targetUid = alert['user_id']?.toString().trim();
        final targetTypeRaw = alert['target_user_type']?.toString().trim();
        final targetAreaRaw = alert['area_id'];
        final targetArea = targetAreaRaw is int
            ? targetAreaRaw
            : int.tryParse(targetAreaRaw?.toString() ?? '');

        if (targetUid != null && targetUid.isNotEmpty && targetUid != user.id) {
          return false;
        }
        if (targetTypeRaw != null &&
            targetTypeRaw.isNotEmpty &&
            targetTypeRaw.toLowerCase() != 'all' &&
            targetTypeRaw.toLowerCase() != 'all user groups' &&
            targetTypeRaw.toLowerCase() != normalizedUserType) {
          return false;
        }
        if (targetArea != null && userAreaId != null && targetArea != userAreaId) {
          return false;
        }
        return true;
      }).toList();

      if (!mounted) return;
      setState(() {
        _alerts = authorized;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() { _alerts = []; _isLoading = false; });
    }
  }

  String _formatAlertTime(DateTime localDt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final dateOnly = DateTime(localDt.year, localDt.month, localDt.day);

    final minuteStr = localDt.minute.toString().padLeft(2, '0');
    final period = localDt.hour >= 12 ? 'PM' : 'AM';
    final hour12 = localDt.hour > 12 ? localDt.hour - 12 : (localDt.hour == 0 ? 12 : localDt.hour);
    final timePart = '$hour12:$minuteStr $period';

    if (dateOnly == today) return 'Today, $timePart';
    if (dateOnly == yesterday) return 'Yesterday, $timePart';
    return '${localDt.month}/${localDt.day}/${localDt.year}, $timePart';
  }

  Map _styleForRisk(String? riskLevel) {
    switch (riskLevel) {
      case 'Caution':
        return {
          'icon': Icons.thermostat_outlined,
          'iconColor': const Color(0xFF8C7100),
          'iconBg': const Color(0xFFFEF8DD),
          'badgeBg': const Color(0xFFFEF8DD),
          'badgeColor': const Color(0xFF6C5200),
        };
      case 'Extreme Caution':
        return {
          'icon': Icons.thermostat_outlined,
          'iconColor': const Color(0xFFD35400),
          'iconBg': const Color(0xFFFDECDA),
          'badgeBg': const Color(0xFFFDECDA),
          'badgeColor': const Color(0xFF783900),
        };
      case 'Extreme Danger':
        return {
          'icon': Icons.dangerous_outlined,
          'iconColor': const Color(0xFF5E1324),
          'iconBg': const Color(0xFFF5DEE3),
          'badgeBg': const Color(0xFFF5DEE3),
          'badgeColor': const Color(0xFF420B17),
        };
      case 'Danger':
      default:
        return {
          'icon': Icons.warning_amber_rounded,
          'iconColor': const Color(0xFFD62828),
          'iconBg': const Color(0xFFFDE8E8),
          'badgeBg': const Color(0xFFFCDDDC),
          'badgeColor': const Color(0xFF781111),
        };
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _selectedRiskFilter == null
        ? _alerts
        : _alerts.where((a) => a['risk_level'] == _selectedRiskFilter).toList();

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    final List todayAlerts = [];
    final List yesterdayAlerts = [];
    final List earlierAlerts = [];

    for (final alert in filtered) {
      final rawSent = alert['sent_at']?.toString();
      final parsed = rawSent != null ? DateTime.tryParse(rawSent)?.toLocal() : null;
      if (parsed == null) {
        todayAlerts.add(alert);
        continue;
      }
      final d = DateTime(parsed.year, parsed.month, parsed.day);
      if (d == today) {
        todayAlerts.add(alert);
      } else if (d == yesterday) {
        yesterdayAlerts.add(alert);
      } else {
        earlierAlerts.add(alert);
      }
    }

    return Scaffold(
      backgroundColor: creamBg,
      body: SafeArea(
        child: RefreshIndicator(
          color: primaryRust,
          onRefresh: _fetchAuthorizedAlerts,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 8),
                const Text(
                  'Heat alerts',
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    color: textDark,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 18),

                // Interactive Filter Chips Container
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: borderSubtle),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'RISK LEVELS',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: textMuted),
                          ),
                          if (_selectedRiskFilter != null)
                            GestureDetector(
                              onTap: () => setState(() => _selectedRiskFilter = null),
                              child: const Text(
                                'Clear filter',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: primaryRust),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 10,
                        children: [
                          _buildFilterPill('Caution', const Color(0xFFF4C414), const Color(0xFFFEF8DD), const Color(0xFF6C5200)),
                          _buildFilterPill('Extreme Caution', const Color(0xFFF39237), const Color(0xFFFDECDA), const Color(0xFF783900)),
                          _buildFilterPill('Danger', const Color(0xFFD62828), const Color(0xFFFCDDDC), const Color(0xFF781111)),
                          _buildFilterPill('Extreme Danger', const Color(0xFF5E1324), const Color(0xFFF5DEE3), const Color(0xFF420B17)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                if (_isLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(child: CircularProgressIndicator(color: primaryRust)),
                  )
                else if (filtered.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: borderSubtle),
                    ),
                    child: const Column(
                      children: [
                        Icon(Icons.notifications_off_outlined, size: 36, color: textMuted),
                        SizedBox(height: 10),
                        Text(
                          'No heat alerts yet',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: textDark),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Pull down to refresh when new advisories are issued.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: textMuted),
                        ),
                      ],
                    ),
                  )
                else ...[
                  if (todayAlerts.isNotEmpty) ...[
                    const Text('Today', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: textDark)),
                    const SizedBox(height: 12),
                    ...todayAlerts.map(_buildAlertFromRow),
                    const SizedBox(height: 12),
                  ],
                  if (yesterdayAlerts.isNotEmpty) ...[
                    const Text('Yesterday', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: textDark)),
                    const SizedBox(height: 12),
                    ...yesterdayAlerts.map(_buildAlertFromRow),
                    const SizedBox(height: 12),
                  ],
                  if (earlierAlerts.isNotEmpty) ...[
                    const Text('Earlier', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: textDark)),
                    const SizedBox(height: 12),
                    ...earlierAlerts.map(_buildAlertFromRow),
                  ],
                ],
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAlertFromRow(dynamic row) {
    final riskLevel = (row['risk_level'] as String?) ?? 'Danger';
    final style = _styleForRisk(riskLevel);
    final rawSent = row['sent_at']?.toString();
    final parsed = rawSent != null ? DateTime.tryParse(rawSent)?.toLocal() : null;
    final timeText = parsed != null ? _formatAlertTime(parsed) : 'Just now';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: _buildAlertCard(
        icon: style['icon'] as IconData,
        iconColor: style['iconColor'] as Color,
        iconBg: style['iconBg'] as Color,
        badgeText: riskLevel,
        badgeBg: style['badgeBg'] as Color,
        badgeColor: style['badgeColor'] as Color,
        timeText: timeText,
        description: (row['message'] as String?) ?? 'Heat advisory issued for your area.',
      ),
    );
  }

  Widget _buildFilterPill(String label, Color dotColor, Color pillBg, Color textColor) {
    final isSelected = _selectedRiskFilter == label;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedRiskFilter = isSelected ? null : label;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: pillBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? dotColor : Colors.transparent,
            width: 2,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _buildAlertCard({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String badgeText,
    required Color badgeBg,
    required Color badgeColor,
    required String timeText,
    required String description,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: borderSubtle),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: iconColor, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        badgeText,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: badgeColor,
                        ),
                      ),
                    ),
                    Text(
                      timeText,
                      style: const TextStyle(fontSize: 12, color: textMuted, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  description,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: textDark, height: 1.35),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}