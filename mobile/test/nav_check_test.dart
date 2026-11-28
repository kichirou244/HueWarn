import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:huewarn/models/alert_notification.dart';
import 'package:huewarn/models/camera.dart';
import 'package:huewarn/models/dashboard_data.dart';
import 'package:huewarn/models/hydro_dam.dart';
import 'package:huewarn/models/rain_data.dart';
import 'package:huewarn/models/water_station.dart';
import 'package:huewarn/providers/monitoring_providers.dart';
import 'package:huewarn/repositories/monitoring_repository.dart';
import 'package:huewarn/ui/screens/camera_list_screen.dart';
import 'package:huewarn/ui/screens/dashboard_screen.dart';

class FakeRepo implements MonitoringRepository {
  @override
  Future<DashboardData> getDashboard({String? date}) async => const DashboardData(
        waterLevels: WaterLevelSummary(
          updatedAt: '12:00 28/11/2026',
          highestAlertLevel: 0,
          rapidIncreaseDetected: false,
          maxDepth: 1.0,
          stations: [],
          history: {},
        ),
        rainfall: RainSummary(
          updatedAt: '12:00 28/11/2026',
          cityId: 31,
          stations: [],
          hasSignificantChanges: false,
          summaryText: '',
        ),
        hydroDams: HydroSummary(
          updatedAt: '12:00 28/11/2026',
          queryDate: '28/11/2026',
          dams: [],
        ),
        recentAlerts: [],
        timestamp: '12:00 28/11/2026',
      );

  @override
  Future<WaterLevelSummary> getWaterLevels() async => throw UnimplementedError();
  @override
  Future<RainSummary> getRainfall() async => throw UnimplementedError();
  @override
  Future<HydroSummary> getHydroDams({String? date}) async => throw UnimplementedError();
  @override
  Future<List<AlertNotification>> getAlerts({int limit = 20}) async => [];
  @override
  Future<List<CameraInfo>> getCameras() async => [];
  @override
  Future<void> registerDeviceToken(String token, String platform) async {}
}

class LoadingRepo extends FakeRepo {
  LoadingRepo(this.completer);

  final Completer<DashboardData> completer;

  @override
  Future<DashboardData> getDashboard({String? date}) => completer.future;
}

void main() {
  testWidgets('bottom nav is hidden while loading', (tester) async {
    final completer = Completer<DashboardData>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [monitoringRepositoryProvider.overrideWithValue(LoadingRepo(completer))],
        child: const MaterialApp(home: DashboardScreen()),
      ),
    );
    await tester.pump();

    expect(find.text('Trang chủ'), findsNothing,
        reason: 'no navbar on the loading screen');

    completer.complete(FakeRepo().getDashboard());
    await tester.pumpAndSettle();

    expect(find.text('Trang chủ'), findsOneWidget,
        reason: 'navbar returns once data is ready');
  });

  testWidgets('each nav tab opens the expected screen', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [monitoringRepositoryProvider.overrideWithValue(FakeRepo())],
        child: const MaterialApp(home: DashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    const homeText = '1. MỰC NƯỚC SÔNG HƯƠNG & SÔNG BỒ';
    const rainText = '2. LƯỢNG MƯA';
    const hydroText = '3. HỒ CHỨA';
    final rainFinder = find.textContaining(rainText);
    final hydroFinder = find.textContaining(hydroText);
    final homeFinder = find.text(homeText);

    // Starts on Home.
    expect(homeFinder, findsOneWidget, reason: 'initial screen should be Home');
    expect(find.text('Trang chủ'), findsOneWidget);

    await tester.tap(find.text('Mưa'));
    await tester.pumpAndSettle();
    expect(rainFinder, findsOneWidget, reason: 'Mưa -> rain screen');
    expect(homeFinder, findsNothing);

    await tester.tap(find.text('Thủy điện'));
    await tester.pumpAndSettle();
    expect(hydroFinder, findsOneWidget, reason: 'Thủy điện -> hydro screen');

    await tester.tap(find.text('Sông'));
    await tester.pumpAndSettle();
    expect(homeFinder, findsOneWidget, reason: 'Sông -> water screen');
    expect(rainFinder, findsNothing);

    await tester.tap(find.text('Camera'));
    await tester.pumpAndSettle();
    expect(find.byType(CameraListScreen), findsOneWidget, reason: 'Camera -> camera screen');

    await tester.tap(find.text('Trang chủ'));
    await tester.pumpAndSettle();
    expect(homeFinder, findsOneWidget, reason: 'Home -> home screen');
    expect(find.byType(CameraListScreen), findsNothing);
  });
}
