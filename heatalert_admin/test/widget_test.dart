import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// NOTE: change "heatalert_admin" to the `name:` in your pubspec.yaml if it is different.
import 'package:heatalert_admin/screens/admin_login.dart';
import 'package:heatalert_admin/services/supabase_service.dart';
import 'package:heatalert_admin/utils/csv.dart';
import 'package:heatalert_admin/utils/validators.dart';
import 'package:heatalert_admin/widgets/app_ui.dart';
import 'package:heatalert_admin/widgets/sidebar.dart';

void _useDesktopSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(1400, 1000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  group('formatters', () {
    test('formatHeat drops .0 and keeps real decimals', () {
      expect(formatHeat(46), '46°C');
      expect(formatHeat(46.0), '46°C');
      expect(formatHeat('36.5'), '36.5°C');
      expect(formatHeat(null), 'N/A');
    });

    test('formatCount adds thousands separators', () {
      expect(formatCount(0), '0');
      expect(formatCount(216), '216');
      expect(formatCount(1250), '1,250');
      expect(formatCount(2567000), '2,567,000');
    });

    test('formatDate and formatTime handle bad input', () {
      expect(formatDate(null), 'N/A');
      expect(formatDate('not a date'), 'N/A');
      expect(formatTime(null), 'N/A');
      expect(formatDate('2026-01-02T12:00:00'), 'January 2, 2026');
    });
  });

  group('validators', () {
    test('area name: required, unique (case-insensitive)', () {
      expect(validateAreaName(''), isNotNull);
      expect(validateAreaName('  '), isNotNull);
      expect(validateAreaName('Valenzuela City'), isNull);
      expect(
        validateAreaName('valenzuela city', existingNames: ['Valenzuela City']),
        'An area with this name already exists.',
      );
    });

    test('latitude and longitude ranges', () {
      expect(validateLatitude('14.7011'), isNull);
      expect(validateLatitude('14,7011'), isNull);
      expect(validateLatitude('91'), isNotNull);
      expect(validateLatitude('abc'), isNotNull);
      expect(validateLatitude('14.1234567'), isNotNull);
      expect(validateLongitude('120.983'), isNull);
      expect(validateLongitude('-181'), isNotNull);
      expect(validateLongitude(''), isNotNull);
    });

    test('radius must be 0.1 to 999.9 with one decimal', () {
      expect(validateRadius('5'), isNull);
      expect(validateRadius('2.5'), isNull);
      expect(validateRadius('0'), isNotNull);
      expect(validateRadius('1000'), isNotNull);
      expect(validateRadius('2.55'), isNotNull);
    });

    test('hydration interval and advice', () {
      expect(validateHydrationInterval('30'), isNull);
      expect(validateHydrationInterval('0'), isNotNull);
      expect(validateHydrationInterval('1.5'), isNotNull);
      expect(validateHydrationInterval('2000'), isNotNull);
      expect(validateAdvice('Take shaded breaks.'), isNull);
      expect(validateAdvice(' '), isNotNull);
    });

    test('default PAGASA thresholds are valid', () {
      expect(
        validateThresholds(const [
          ThresholdDraft('Caution', '27', '32'),
          ThresholdDraft('Extreme Caution', '33', '41'),
          ThresholdDraft('Danger', '42', '51'),
          ThresholdDraft('Extreme Danger', '52', null),
        ]),
        isEmpty,
      );
    });

    test('overlapping or reversed thresholds are rejected', () {
      final overlap = validateThresholds(const [
        ThresholdDraft('Caution', '27', '34'),
        ThresholdDraft('Extreme Caution', '33', '41'),
        ThresholdDraft('Danger', '42', '51'),
        ThresholdDraft('Extreme Danger', '52', null),
      ]);
      expect(overlap.length, 1);
      expect(overlap.first, contains('Extreme Caution overlaps Caution'));

      final reversed = validateThresholds(const [
        ThresholdDraft('Caution', '32', '27'),
        ThresholdDraft('Extreme Caution', '33', '41'),
        ThresholdDraft('Danger', '42', '51'),
        ThresholdDraft('Extreme Danger', '52', null),
      ]);
      expect(reversed.any((p) => p.contains('maximum must be higher')), isTrue);

      final blank = validateThresholds(const [
        ThresholdDraft('Caution', '', '32'),
        ThresholdDraft('Extreme Caution', '33', '41'),
        ThresholdDraft('Danger', '42', '51'),
        ThresholdDraft('Extreme Danger', '52', null),
      ]);
      expect(blank.any((p) => p.startsWith('Caution: enter a valid minimum')), isTrue);
    });
  });

  group('alerts, reports and csv', () {
    test('alert message limits depend on the channel', () {
      expect(validateAlertMessage('', 'Push'), isNotNull);
      expect(validateAlertMessage('   ', 'SMS'), isNotNull);
      expect(validateAlertMessage('Stay indoors.', 'Push'), isNull);
      expect(validateAlertMessage('x' * 161, 'SMS'), isNotNull);
      expect(validateAlertMessage('x' * 161, 'Push'), isNull);
      expect(validateAlertMessage('x' * 301, 'Push'), isNotNull);
    });

    test('scheduled time must be in the future', () {
      final now = DateTime(2026, 1, 1, 12);
      expect(validateScheduledAt(null, now: now), isNotNull);
      expect(validateScheduledAt(DateTime(2026, 1, 1, 11), now: now), isNotNull);
      expect(validateScheduledAt(DateTime(2026, 1, 1, 12, 0, 30), now: now), isNotNull);
      expect(validateScheduledAt(DateTime(2026, 1, 1, 13), now: now), isNull);
    });

    test('report date range', () {
      expect(validateDateRange(null, null), isNull);
      expect(validateDateRange(DateTime(2026, 10, 5), null), isNull);
      expect(validateDateRange(DateTime(2026, 10, 5), DateTime(2026, 10, 5)), isNull);
      expect(validateDateRange(DateTime(2026, 10, 5), DateTime(2026, 10, 4)), isNotNull);
    });

    test('csv quotes commas, quotes and formulas', () {
      expect(
        buildCsv(
          ['a', 'b'],
          [
            ['x,y', 'say "hi"'],
            ['=1+1', null],
          ],
        ),
        'a,b\r\n"x,y","say ""hi"""\r\n\'=1+1,\r\n',
      );
      expect(csvTimestamp(DateTime(2026, 10, 10, 9, 5).toIso8601String()), '2026-10-10 09:05');
      expect(csvTimestamp(null), '');
    });

    test('formatDateTime', () {
      final text = formatDateTime(DateTime(2026, 10, 10, 10, 45).toIso8601String());
      expect(text, contains('October 10'));
      expect(text, contains('10:45 AM'));
      expect(formatDateTime(null), '-');
    });

    test('weather overview helpers', () {
      Map<String, dynamic> area(String name, Object? cache) =>
          {'name': name, 'weather_cache': cache};
      Map<String, dynamic> reading(String status, String at) =>
          {'status': status, 'last_update': at};

      expect(SupabaseService.overallWeatherStatus([]), 'No data');
      expect(SupabaseService.overallWeatherStatus([area('A', null)]), 'No data');
      expect(
        SupabaseService.overallWeatherStatus([
          area('A', reading('OK', '2026-10-10T02:00:00Z')),
          area('B', [reading('OK', '2026-10-10T02:00:00Z')]),
        ]),
        'Online',
      );
      expect(
        SupabaseService.overallWeatherStatus([
          area('A', reading('OK', '2026-10-10T02:00:00Z')),
          area('B', reading('Delayed', '2026-10-10T01:00:00Z')),
        ]),
        'Degraded',
      );
      expect(
        SupabaseService.overallWeatherStatus([
          area('A', reading('Error', '2026-10-10T02:00:00Z')),
        ]),
        'Offline',
      );
      expect(
        SupabaseService.lastSuccessfulFetch([
          area('A', reading('OK', '2026-10-10T02:00:00Z')),
          area('B', reading('OK', '2026-10-10T03:00:00Z')),
          area('C', reading('Delayed', '2026-10-10T05:00:00Z')),
          area('D', null),
        ]),
        '2026-10-10T03:00:00Z',
      );
      expect(SupabaseService.lastSuccessfulFetch([area('A', null)]), isNull);
    });
  });

  group('time helpers', () {
    test('SQL time round trip', () {
      final t = parseSqlTime('06:00:00');
      expect(t, const TimeOfDay(hour: 6, minute: 0));
      expect(formatTimeOfDay(t!), '06:00 AM');
      expect(formatSqlTime('15:30:00'), '03:30 PM');
      expect(formatSqlTime('00:05:00'), '12:05 AM');
      expect(toSqlTime(const TimeOfDay(hour: 13, minute: 5)), '13:05:00');
      expect(parseSqlTime('nope'), isNull);
    });

    test('number and coordinate text', () {
      expect(numText(27.0), '27');
      expect(numText('32.5'), '32.5');
      expect(numText(null), '');
      expect(formatCoord(14.7011), '14.7011');
      expect(formatCoord(14.7), '14.7000');
      expect(formatCoord(120.123456), '120.123456');
    });
  });

  group('widgets', () {
    testWidgets('RiskPill shows the risk level', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: Column(children: [
            RiskPill(level: 'Danger'),
            RiskPill(level: 'Extreme Caution'),
            RiskPill(level: null),
          ]),
        ),
      ));

      expect(find.text('Danger'), findsOneWidget);
      expect(find.text('Extreme Caution'), findsOneWidget);
      expect(find.text('No data'), findsOneWidget);
    });

    testWidgets('DeliveryPill shows the status text', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: Column(children: [
            DeliveryPill(status: 'Sent'),
            DeliveryPill(status: 'Scheduled'),
            DeliveryPill(status: 'Failed'),
            DeliveryPill(status: 'No data'),
          ]),
        ),
      ));

      for (final label in const ['Sent', 'Scheduled', 'Failed', 'No data']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
    });

    testWidgets('showAppSnack shows a success and an error message', (tester) async {
      _useDesktopSize(tester);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Column(children: [
              TextButton(
                onPressed: () => showAppSnack(context, 'Area added.'),
                child: const Text('ok'),
              ),
              TextButton(
                onPressed: () => showAppSnack(context, 'Could not save.', error: true),
                child: const Text('fail'),
              ),
            ]),
          ),
        ),
      ));

      await tester.tap(find.text('ok'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Area added.'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);

      await tester.tap(find.text('fail'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Could not save.'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
    });

    testWidgets('TableSkeleton and FadeIn render', (tester) async {
      _useDesktopSize(tester);
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: Column(children: [
            TableSkeleton(rows: 3),
            FadeIn(child: Text('Loaded')),
          ]),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.bySemanticsLabel('Loading'), findsOneWidget);
      expect(find.text('Loaded'), findsOneWidget);
    });

    testWidgets('Sidebar lists every admin page', (tester) async {
      _useDesktopSize(tester);
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: Row(children: [Sidebar(current: AdminPage.dashboard)]),
        ),
      ));

      for (final label in const [
        'Dashboard',
        'Users',
        'Areas',
        'Heat Thresholds',
        'Alerts',
        'Recommendation rules',
        'Weather API status',
        'Reports and logs',
        'Settings',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
    });

    testWidgets('Admin login shows the form and validates empty fields', (tester) async {
      _useDesktopSize(tester);
      await tester.pumpWidget(const MaterialApp(home: AdminLogin()));

      expect(find.text('HeatAlert Admin'), findsOneWidget);
      expect(find.text('For admins and moderators only'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Email'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Password'), findsOneWidget);

      await tester.tap(find.text('Login'));
      await tester.pump();

      expect(find.text('Enter your email.'), findsOneWidget);
      expect(find.text('Enter your password.'), findsOneWidget);
    });

    testWidgets('Admin login rejects a badly formatted email', (tester) async {
      _useDesktopSize(tester);
      await tester.pumpWidget(const MaterialApp(home: AdminLogin()));

      await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'not-an-email');
      await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'secret');
      await tester.tap(find.text('Login'));
      await tester.pump();

      expect(find.text('Enter a valid email address.'), findsOneWidget);
      expect(find.text('Enter your password.'), findsNothing);
    });

    testWidgets('Moderators do not see admin-only pages', (tester) async {
      _useDesktopSize(tester);
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: Row(children: [
            Sidebar(current: AdminPage.dashboard, role: 'Moderator'),
          ]),
        ),
      ));

      for (final label in const ['Dashboard', 'Users', 'Alerts', 'Weather API status', 'Reports and logs', 'Settings']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      for (final label in const ['Areas', 'Heat Thresholds', 'Recommendation rules']) {
        expect(find.text(label), findsNothing, reason: label);
      }
    });

    testWidgets('Sidebar shrinks to an icon rail on narrow windows', (tester) async {
      tester.view.physicalSize = const Size(900, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: Row(children: [Sidebar(current: AdminPage.dashboard)]),
        ),
      ));

      // Labels are hidden; every page is still reachable through its icon + tooltip.
      expect(find.text('Dashboard'), findsNothing);
      expect(find.byType(Tooltip), findsNWidgets(9));
      expect(find.byTooltip('Reports and logs'), findsOneWidget);
      expect(tester.getSize(find.byType(Sidebar)).width, 76);
    });

    testWidgets('Sidebar is full width on wide windows', (tester) async {
      _useDesktopSize(tester);
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: Row(children: [Sidebar(current: AdminPage.dashboard)]),
        ),
      ));

      expect(tester.getSize(find.byType(Sidebar)).width, 260);
      expect(find.byType(Tooltip), findsNothing);
    });

    test('isCompactWidth switches at the breakpoint', () {
      expect(isCompactWidth(1024), isTrue);
      expect(isCompactWidth(1099), isTrue);
      expect(isCompactWidth(1100), isFalse);
      expect(isCompactWidth(1920), isFalse);
    });
  });
}
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// NOTE: change "heatalert_admin" to the `name:` in your pubspec.yaml if it is different.
import 'package:heatalert_admin/screens/admin_login.dart';
import 'package:heatalert_admin/services/supabase_service.dart';
import 'package:heatalert_admin/utils/csv.dart';
import 'package:heatalert_admin/utils/validators.dart';
import 'package:heatalert_admin/widgets/app_ui.dart';
import 'package:heatalert_admin/widgets/sidebar.dart';

void _useDesktopSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(1400, 1000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  group('formatters', () {
    test('formatHeat drops .0 and keeps real decimals', () {
      expect(formatHeat(46), '46°C');
      expect(formatHeat(46.0), '46°C');
      expect(formatHeat('36.5'), '36.5°C');
      expect(formatHeat(null), 'N/A');
    });

    test('formatCount adds thousands separators', () {
      expect(formatCount(0), '0');
      expect(formatCount(216), '216');
      expect(formatCount(1250), '1,250');
      expect(formatCount(2567000), '2,567,000');
    });

    test('formatDate and formatTime handle bad input', () {
      expect(formatDate(null), 'N/A');
      expect(formatDate('not a date'), 'N/A');
      expect(formatTime(null), 'N/A');
      expect(formatDate('2026-01-02T12:00:00'), 'January 2, 2026');
    });
  });

  group('validators', () {
    test('area name: required, unique (case-insensitive)', () {
      expect(validateAreaName(''), isNotNull);
      expect(validateAreaName('  '), isNotNull);
      expect(validateAreaName('Valenzuela City'), isNull);
      expect(
        validateAreaName('valenzuela city', existingNames: ['Valenzuela City']),
        'An area with this name already exists.',
      );
    });

    test('latitude and longitude ranges', () {
      expect(validateLatitude('14.7011'), isNull);
      expect(validateLatitude('14,7011'), isNull);
      expect(validateLatitude('91'), isNotNull);
      expect(validateLatitude('abc'), isNotNull);
      expect(validateLatitude('14.1234567'), isNotNull);
      expect(validateLongitude('120.983'), isNull);
      expect(validateLongitude('-181'), isNotNull);
      expect(validateLongitude(''), isNotNull);
    });

    test('radius must be 0.1 to 999.9 with one decimal', () {
      expect(validateRadius('5'), isNull);
      expect(validateRadius('2.5'), isNull);
      expect(validateRadius('0'), isNotNull);
      expect(validateRadius('1000'), isNotNull);
      expect(validateRadius('2.55'), isNotNull);
    });

    test('hydration interval and advice', () {
      expect(validateHydrationInterval('30'), isNull);
      expect(validateHydrationInterval('0'), isNotNull);
      expect(validateHydrationInterval('1.5'), isNotNull);
      expect(validateHydrationInterval('2000'), isNotNull);
      expect(validateAdvice('Take shaded breaks.'), isNull);
      expect(validateAdvice(' '), isNotNull);
    });

    test('default PAGASA thresholds are valid', () {
      expect(
        validateThresholds(const [
          ThresholdDraft('Caution', '27', '32'),
          ThresholdDraft('Extreme Caution', '33', '41'),
          ThresholdDraft('Danger', '42', '51'),
          ThresholdDraft('Extreme Danger', '52', null),
        ]),
        isEmpty,
      );
    });

    test('overlapping or reversed thresholds are rejected', () {
      final overlap = validateThresholds(const [
        ThresholdDraft('Caution', '27', '34'),
        ThresholdDraft('Extreme Caution', '33', '41'),
        ThresholdDraft('Danger', '42', '51'),
        ThresholdDraft('Extreme Danger', '52', null),
      ]);
      expect(overlap.length, 1);
      expect(overlap.first, contains('Extreme Caution overlaps Caution'));

      final reversed = validateThresholds(const [
        ThresholdDraft('Caution', '32', '27'),
        ThresholdDraft('Extreme Caution', '33', '41'),
        ThresholdDraft('Danger', '42', '51'),
        ThresholdDraft('Extreme Danger', '52', null),
      ]);
      expect(reversed.any((p) => p.contains('maximum must be higher')), isTrue);

      final blank = validateThresholds(const [
        ThresholdDraft('Caution', '', '32'),
        ThresholdDraft('Extreme Caution', '33', '41'),
        ThresholdDraft('Danger', '42', '51'),
        ThresholdDraft('Extreme Danger', '52', null),
      ]);
      expect(blank.any((p) => p.startsWith('Caution: enter a valid minimum')), isTrue);
    });
  });

  group('alerts, reports and csv', () {
    test('alert message limits depend on the channel', () {
      expect(validateAlertMessage('', 'Push'), isNotNull);
      expect(validateAlertMessage('   ', 'SMS'), isNotNull);
      expect(validateAlertMessage('Stay indoors.', 'Push'), isNull);
      expect(validateAlertMessage('x' * 161, 'SMS'), isNotNull);
      expect(validateAlertMessage('x' * 161, 'Push'), isNull);
      expect(validateAlertMessage('x' * 301, 'Push'), isNotNull);
    });

    test('scheduled time must be in the future', () {
      final now = DateTime(2026, 1, 1, 12);
      expect(validateScheduledAt(null, now: now), isNotNull);
      expect(validateScheduledAt(DateTime(2026, 1, 1, 11), now: now), isNotNull);
      expect(validateScheduledAt(DateTime(2026, 1, 1, 12, 0, 30), now: now), isNotNull);
      expect(validateScheduledAt(DateTime(2026, 1, 1, 13), now: now), isNull);
    });

    test('report date range', () {
      expect(validateDateRange(null, null), isNull);
      expect(validateDateRange(DateTime(2026, 10, 5), null), isNull);
      expect(validateDateRange(DateTime(2026, 10, 5), DateTime(2026, 10, 5)), isNull);
      expect(validateDateRange(DateTime(2026, 10, 5), DateTime(2026, 10, 4)), isNotNull);
    });

    test('csv quotes commas, quotes and formulas', () {
      expect(
        buildCsv(
          ['a', 'b'],
          [
            ['x,y', 'say "hi"'],
            ['=1+1', null],
          ],
        ),
        'a,b\r\n"x,y","say ""hi"""\r\n\'=1+1,\r\n',
      );
      expect(csvTimestamp(DateTime(2026, 10, 10, 9, 5).toIso8601String()), '2026-10-10 09:05');
      expect(csvTimestamp(null), '');
    });

    test('formatDateTime', () {
      final text = formatDateTime(DateTime(2026, 10, 10, 10, 45).toIso8601String());
      expect(text, contains('October 10'));
      expect(text, contains('10:45 AM'));
      expect(formatDateTime(null), '-');
    });

    test('weather overview helpers', () {
      Map<String, dynamic> area(String name, Object? cache) =>
          {'name': name, 'weather_cache': cache};
      Map<String, dynamic> reading(String status, String at) =>
          {'status': status, 'last_update': at};

      expect(SupabaseService.overallWeatherStatus([]), 'No data');
      expect(SupabaseService.overallWeatherStatus([area('A', null)]), 'No data');
      expect(
        SupabaseService.overallWeatherStatus([
          area('A', reading('OK', '2026-10-10T02:00:00Z')),
          area('B', [reading('OK', '2026-10-10T02:00:00Z')]),
        ]),
        'Online',
      );
      expect(
        SupabaseService.overallWeatherStatus([
          area('A', reading('OK', '2026-10-10T02:00:00Z')),
          area('B', reading('Delayed', '2026-10-10T01:00:00Z')),
        ]),
        'Degraded',
      );
      expect(
        SupabaseService.overallWeatherStatus([
          area('A', reading('Error', '2026-10-10T02:00:00Z')),
        ]),
        'Offline',
      );
      expect(
        SupabaseService.lastSuccessfulFetch([
          area('A', reading('OK', '2026-10-10T02:00:00Z')),
          area('B', reading('OK', '2026-10-10T03:00:00Z')),
          area('C', reading('Delayed', '2026-10-10T05:00:00Z')),
          area('D', null),
        ]),
        '2026-10-10T03:00:00Z',
      );
      expect(SupabaseService.lastSuccessfulFetch([area('A', null)]), isNull);
    });
  });

  group('time helpers', () {
    test('SQL time round trip', () {
      final t = parseSqlTime('06:00:00');
      expect(t, const TimeOfDay(hour: 6, minute: 0));
      expect(formatTimeOfDay(t!), '06:00 AM');
      expect(formatSqlTime('15:30:00'), '03:30 PM');
      expect(formatSqlTime('00:05:00'), '12:05 AM');
      expect(toSqlTime(const TimeOfDay(hour: 13, minute: 5)), '13:05:00');
      expect(parseSqlTime('nope'), isNull);
    });

    test('number and coordinate text', () {
      expect(numText(27.0), '27');
      expect(numText('32.5'), '32.5');
      expect(numText(null), '');
      expect(formatCoord(14.7011), '14.7011');
      expect(formatCoord(14.7), '14.7000');
      expect(formatCoord(120.123456), '120.123456');
    });
  });

  group('widgets', () {
    testWidgets('RiskPill shows the risk level', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: Column(children: [
            RiskPill(level: 'Danger'),
            RiskPill(level: 'Extreme Caution'),
            RiskPill(level: null),
          ]),
        ),
      ));

      expect(find.text('Danger'), findsOneWidget);
      expect(find.text('Extreme Caution'), findsOneWidget);
      expect(find.text('No data'), findsOneWidget);
    });

    testWidgets('DeliveryPill shows the status text', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: Column(children: [
            DeliveryPill(status: 'Sent'),
            DeliveryPill(status: 'Scheduled'),
            DeliveryPill(status: 'Failed'),
            DeliveryPill(status: 'No data'),
          ]),
        ),
      ));

      for (final label in const ['Sent', 'Scheduled', 'Failed', 'No data']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
    });

    testWidgets('showAppSnack shows a success and an error message', (tester) async {
      _useDesktopSize(tester);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Column(children: [
              TextButton(
                onPressed: () => showAppSnack(context, 'Area added.'),
                child: const Text('ok'),
              ),
              TextButton(
                onPressed: () => showAppSnack(context, 'Could not save.', error: true),
                child: const Text('fail'),
              ),
            ]),
          ),
        ),
      ));

      await tester.tap(find.text('ok'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Area added.'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);

      await tester.tap(find.text('fail'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Could not save.'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
    });

    testWidgets('TableSkeleton and FadeIn render', (tester) async {
      _useDesktopSize(tester);
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: Column(children: [
            TableSkeleton(rows: 3),
            FadeIn(child: Text('Loaded')),
          ]),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.bySemanticsLabel('Loading'), findsOneWidget);
      expect(find.text('Loaded'), findsOneWidget);
    });

    testWidgets('Sidebar lists every admin page', (tester) async {
      _useDesktopSize(tester);
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: Row(children: [Sidebar(current: AdminPage.dashboard)]),
        ),
      ));

      for (final label in const [
        'Dashboard',
        'Users',
        'Areas',
        'Heat Thresholds',
        'Alerts',
        'Recommendation rules',
        'Weather API status',
        'Reports and logs',
        'Settings',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
    });

    testWidgets('Admin login shows the form and validates empty fields', (tester) async {
      _useDesktopSize(tester);
      await tester.pumpWidget(const MaterialApp(home: AdminLogin()));

      expect(find.text('HeatAlert Admin'), findsOneWidget);
      expect(find.text('For admins and moderators only'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Email'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Password'), findsOneWidget);

      await tester.tap(find.text('Login'));
      await tester.pump();

      expect(find.text('Enter your email.'), findsOneWidget);
      expect(find.text('Enter your password.'), findsOneWidget);
    });

    testWidgets('Admin login rejects a badly formatted email', (tester) async {
      _useDesktopSize(tester);
      await tester.pumpWidget(const MaterialApp(home: AdminLogin()));

      await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'not-an-email');
      await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'secret');
      await tester.tap(find.text('Login'));
      await tester.pump();

      expect(find.text('Enter a valid email address.'), findsOneWidget);
      expect(find.text('Enter your password.'), findsNothing);
    });

    testWidgets('Moderators do not see admin-only pages', (tester) async {
      _useDesktopSize(tester);
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: Row(children: [
            Sidebar(current: AdminPage.dashboard, role: 'Moderator'),
          ]),
        ),
      ));

      for (final label in const ['Dashboard', 'Users', 'Alerts', 'Weather API status', 'Reports and logs', 'Settings']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      for (final label in const ['Areas', 'Heat Thresholds', 'Recommendation rules']) {
        expect(find.text(label), findsNothing, reason: label);
      }
    });

    testWidgets('Sidebar shrinks to an icon rail on narrow windows', (tester) async {
      tester.view.physicalSize = const Size(900, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: Row(children: [Sidebar(current: AdminPage.dashboard)]),
        ),
      ));

      // Labels are hidden; every page is still reachable through its icon + tooltip.
      expect(find.text('Dashboard'), findsNothing);
      expect(find.byType(Tooltip), findsNWidgets(9));
      expect(find.byTooltip('Reports and logs'), findsOneWidget);
      expect(tester.getSize(find.byType(Sidebar)).width, 76);
    });

    testWidgets('Sidebar is full width on wide windows', (tester) async {
      _useDesktopSize(tester);
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: Row(children: [Sidebar(current: AdminPage.dashboard)]),
        ),
      ));

      expect(tester.getSize(find.byType(Sidebar)).width, 260);
      expect(find.byType(Tooltip), findsNothing);
    });

    test('isCompactWidth switches at the breakpoint', () {
      expect(isCompactWidth(1024), isTrue);
      expect(isCompactWidth(1099), isTrue);
      expect(isCompactWidth(1100), isFalse);
      expect(isCompactWidth(1920), isFalse);
    });
  });
}
