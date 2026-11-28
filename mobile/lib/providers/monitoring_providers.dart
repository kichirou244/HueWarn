import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/network/api_client.dart';
import '../models/dashboard_data.dart';
import '../models/camera.dart';
import '../models/hydro_dam.dart';
import '../repositories/monitoring_repository.dart';

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient();
});

final monitoringRepositoryProvider = Provider<MonitoringRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return ApiMonitoringRepository(client);
});

/// True while a pull-to-refresh is in flight. The previous data stays in
/// [dashboardNotifierProvider], so the UI can show section skeletons instead
/// of falling back to the first-load spinner.
final isRefreshingProvider = NotifierProvider<IsRefreshingNotifier, bool>(() {
  return IsRefreshingNotifier();
});

class IsRefreshingNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}

class DashboardNotifier extends AsyncNotifier<DashboardData> {
  @override
  Future<DashboardData> build() async {
    final repository = ref.watch(monitoringRepositoryProvider);
    return repository.getDashboard();
  }

  Future<void> refresh() async {
    final refreshing = ref.read(isRefreshingProvider.notifier);
    final previous = state.value;
    refreshing.set(true);
    try {
      final repository = ref.read(monitoringRepositoryProvider);
      final fresh = await repository.getDashboard();
      // A category without new data must never be replaced by zeros just
      // because another category refreshed at the same time.
      state = AsyncValue.data(
        previous == null ? fresh : preserveLastKnown(fresh, previous),
      );
    } catch (error, stackTrace) {
      // Keep the last good data on screen if a refresh fails.
      if (previous != null) {
        state = AsyncValue.data(previous);
      } else {
        state = AsyncValue.error(error, stackTrace);
      }
    } finally {
      refreshing.set(false);
    }
  }
}

final dashboardNotifierProvider =
    AsyncNotifierProvider<DashboardNotifier, DashboardData>(() {
  return DashboardNotifier();
});

class CamerasNotifier extends AsyncNotifier<List<CameraInfo>> {
  @override
  Future<List<CameraInfo>> build() async {
    final repository = ref.watch(monitoringRepositoryProvider);
    return repository.getCameras();
  }

  Future<void> refresh() async {
    final repository = ref.read(monitoringRepositoryProvider);
    state = AsyncValue.data(await repository.getCameras());
  }
}

final camerasNotifierProvider =
    AsyncNotifierProvider<CamerasNotifier, List<CameraInfo>>(() {
  return CamerasNotifier();
});

class SelectedTabNotifier extends Notifier<int> {
  // Home is the centre tab (index 2) and the app must start there.
  @override
  int build() => 2;

  void selectTab(int index) {
    state = index;
  }
}

final selectedTabProvider = NotifierProvider<SelectedTabNotifier, int>(() {
  return SelectedTabNotifier();
});

class SelectedWaterStationNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void selectStation(String? id) {
    state = id;
  }
}

final selectedWaterStationIdProvider =
    NotifierProvider<SelectedWaterStationNotifier, String?>(() {
  return SelectedWaterStationNotifier();
});

class SelectedHydroDateNotifier extends Notifier<DateTime> {
  @override
  DateTime build() => DateTime.now();

  void setDate(DateTime date) {
    state = date;
  }

  void previousDay() {
    state = state.subtract(const Duration(days: 1));
  }

  void nextDay() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final current = DateTime(state.year, state.month, state.day);
    if (current.isBefore(today)) {
      state = state.add(const Duration(days: 1));
    }
  }

  void resetToday() {
    state = DateTime.now();
  }
}

final selectedHydroDateProvider =
    NotifierProvider<SelectedHydroDateNotifier, DateTime>(() {
  return SelectedHydroDateNotifier();
});

class HydroDamsNotifier extends AsyncNotifier<HydroSummary> {
  @override
  Future<HydroSummary> build() async {
    final date = ref.watch(selectedHydroDateProvider);
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year;
    final dateStr = '$day/$month/$year';
    final repository = ref.watch(monitoringRepositoryProvider);
    return repository.getHydroDams(date: dateStr);
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
  }
}

final hydroDamsNotifierProvider =
    AsyncNotifierProvider<HydroDamsNotifier, HydroSummary>(() {
  return HydroDamsNotifier();
});

/// Keep the previous snapshot of a category when the new one is empty or was
/// zeroed out while other categories moved forward.
DashboardData preserveLastKnown(DashboardData fresh, DashboardData previous) {
  var water = fresh.waterLevels;
  var rain = fresh.rainfall;
  var hydro = fresh.hydroDams;

  if (_isZeroed(
    fresh.waterLevels.stations.map((s) => s.depth).toList(),
    previous.waterLevels.stations.map((s) => s.depth).toList(),
  )) {
    water = previous.waterLevels;
  }
  if (_isZeroed(
    fresh.rainfall.stations.map((s) => s.sumDepth).toList(),
    previous.rainfall.stations.map((s) => s.sumDepth).toList(),
  )) {
    rain = previous.rainfall;
  }
  if (_isZeroed(
    fresh.hydroDams.dams.map((d) => d.outFlow).toList(),
    previous.hydroDams.dams.map((d) => d.outFlow).toList(),
  )) {
    hydro = previous.hydroDams;
  }

  return fresh.copyWith(
    waterLevels: water,
    rainfall: rain,
    hydroDams: hydro,
  );
}

bool _isZeroed(List<double> fresh, List<double> previous) {
  if (fresh.isNotEmpty && previous.any((v) => v > 0)) {
    return fresh.every((v) => v == 0);
  }
  return false;
}
