import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../models/dashboard_data.dart';
import '../../providers/monitoring_providers.dart';
import '../widgets/dashboard_splash.dart';
import '../widgets/header_bar.dart';
import '../widgets/river_water_charts.dart';
import '../widgets/section_skeleton.dart';
import '../widgets/water_level_card.dart';
import '../widgets/rain_chart.dart';
import '../widgets/rain_card.dart';
import '../widgets/single_dam_history_chart.dart';
import 'camera_list_screen.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  // Home (index 2) sits in the middle: two tabs on the left, two on the right.
  // `index` is the tab value used by selectedTabProvider — keep it explicit so
  // the highlight and the tap target never drift apart.
  static const _homeTab = 2;
  static const _tabs = [
    {'title': 'Mưa', 'icon': Icons.cloud_outlined, 'index': 0},
    {'title': 'Thủy điện', 'icon': Icons.power_outlined, 'index': 1},
    {'title': 'Sông', 'icon': Icons.water, 'index': 3},
    {'title': 'Camera', 'icon': Icons.videocam_outlined, 'index': 4},
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboardAsync = ref.watch(dashboardNotifierProvider);
    final camerasAsync = ref.watch(camerasNotifierProvider);
    final selectedTab = ref.watch(selectedTabProvider);
    final isRefreshing = ref.watch(isRefreshingProvider);

    // Full-screen loading states should not expose the bottom navigation.
    final isInitialLoading = selectedTab == 4
        ? camerasAsync.isLoading
        : dashboardAsync.isLoading;

    return Scaffold(
      backgroundColor: AppColors.background,
      bottomNavigationBar:
          isInitialLoading ? null : _buildBottomNav(ref, selectedTab),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: selectedTab == 4
                ? const CameraListScreen()
                : dashboardAsync.when(
              loading: () => const DashboardSplash(),
              error: (error, stack) => _buildErrorView(ref, error.toString()),
              data: (dashboard) {
                final songHuongHistory =
                    dashboard.waterLevels.history['841699255114'] ?? [];
                final songBoHistory =
                    dashboard.waterLevels.history['841699255097'] ?? [];

                final huongStation = dashboard.waterLevels.stations
                    .where((s) => s.id == '841699255114')
                    .firstOrNull;
                final boStation = dashboard.waterLevels.stations
                    .where((s) => s.id == '841699255097')
                    .firstOrNull;

                final huongDepth = huongStation?.depth ??
                    (songHuongHistory.isNotEmpty
                        ? songHuongHistory.last.depth
                        : 0.0);
                final boDepth = boStation?.depth ??
                    (songBoHistory.isNotEmpty
                        ? songBoHistory.last.depth
                        : 0.0);

                final hydroAsync = ref.watch(hydroDamsNotifierProvider);
                final currentDams =
                    hydroAsync.value?.dams ?? dashboard.hydroDams.dams;

                final boDams = currentDams
                    .where((d) =>
                        d.river.contains('Bồ') ||
                        d.name.contains('Hương Điền'))
                    .toList();
                final huongDams =
                    currentDams.where((d) => !boDams.contains(d)).toList();

                final String updateLabel;
                final String updateTime;
                switch (selectedTab) {
                  case 0:
                    updateLabel = 'Lượng mưa';
                    updateTime = dashboard.rainfall.updatedAt;
                    break;
                  case 1:
                    updateLabel = 'Thủy điện';
                    updateTime = hydroAsync.value?.updatedAt ??
                        dashboard.hydroDams.updatedAt;
                    break;
                  case 3:
                    updateLabel = 'Mực nước';
                    updateTime = dashboard.waterLevels.updatedAt;
                    break;
                  case 4:
                    updateLabel = 'Camera';
                    updateTime = dashboard.timestamp;
                    break;
                  default:
                    updateLabel = 'Tổng hợp';
                    updateTime = dashboard.timestamp;
                }

                return RefreshIndicator(
                  color: AppColors.primary,
                  backgroundColor: AppColors.surface,
                  onRefresh: () =>
                      ref.read(dashboardNotifierProvider.notifier).refresh(),
                  child: Column(
                    children: [
                      const HeaderBar(),
                      Expanded(
                        child: SingleChildScrollView(
                          // Recreate on tab change so each screen starts at the top.
                          key: ValueKey<int>(selectedTab),
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          child: isRefreshing
                              ? _buildSkeletonForTab(selectedTab)
                              : Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _buildUpdateTag(updateLabel, updateTime),
                                    if (selectedTab == 2) ...[
                                      _buildQuickSummary(dashboard, huongDepth,
                                          boDepth, boDams, huongDams),
                                      const SizedBox(height: 12),
                                    ],
                                    if (selectedTab == 2 || selectedTab == 3) ...[
                                      _buildSectionHeader(
                                        '1. MỰC NƯỚC SÔNG HƯƠNG & SÔNG BỒ',
                                        Icons.water,
                                      ),
                                      const SizedBox(height: 10),
                                      SongHuongChart(
                                        history: songHuongHistory,
                                        currentDepth: huongDepth,
                                      ),
                                      SongBoChart(
                                        history: songBoHistory,
                                        currentDepth: boDepth,
                                      ),
                                      const SizedBox(height: 6),
                                      const Text(
                                        'DANH SÁCH CÁC TRẠM ĐO MỰC NƯỚC',
                                        style: TextStyle(
                                          color: AppColors.textSecondary,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      ...dashboard.waterLevels.stations
                                          .take(selectedTab == 2
                                              ? 3
                                              : dashboard
                                                  .waterLevels.stations.length)
                                          .map((s) => WaterLevelCard(station: s)),
                                      const SizedBox(height: 16),
                                    ],
                                    if (selectedTab == 2 || selectedTab == 0) ...[
                                      _buildSectionHeader(
                                        '2. LƯỢNG MƯA (${dashboard.rainfall.stations.length} TRẠM HUẾ)',
                                        Icons.cloud_outlined,
                                      ),
                                      const SizedBox(height: 10),
                                      RainChart(
                                          stations: dashboard.rainfall.stations),
                                      const SizedBox(height: 14),
                                      ...dashboard.rainfall.stations
                                          .take(selectedTab == 2
                                              ? 6
                                              : dashboard
                                                  .rainfall.stations.length)
                                          .map((s) => RainCard(station: s)),
                                      if (selectedTab == 2 &&
                                          dashboard.rainfall.stations.length > 6)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                              top: 4, bottom: 8),
                                          child: OutlinedButton(
                                            onPressed: () => ref
                                                .read(selectedTabProvider
                                                    .notifier)
                                                .selectTab(0),
                                            style: OutlinedButton.styleFrom(
                                              side: const BorderSide(
                                                  color: AppColors.primary),
                                              foregroundColor:
                                                  AppColors.primary,
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                            ),
                                            child: Text(
                                              'Xem toàn bộ ${dashboard.rainfall.stations.length} trạm đo mưa',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                      const SizedBox(height: 16),
                                    ],
                                    if (selectedTab == 2 || selectedTab == 1) ...[
                                      _buildSectionHeader(
                                        '3. HỒ CHỨA & THỦY ĐIỆN THEO LƯU VỰC',
                                        Icons.power_outlined,
                                      ),
                                      const SizedBox(height: 10),
                                      HydroDateBar(
                                        dataDate: hydroAsync.value?.queryDate ??
                                            dashboard.hydroDams.queryDate,
                                      ),
                                      const SizedBox(height: 6),
                                      if (hydroAsync.isLoading)
                                        const Column(
                                          children: [
                                            ShimmerBox(height: 180),
                                            SizedBox(height: 10),
                                            ShimmerBox(height: 180),
                                          ],
                                        )
                                      else if (currentDams.isEmpty)
                                        Container(
                                          padding: const EdgeInsets.all(20),
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            color: AppColors.surface,
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            border: Border.all(
                                                color: AppColors.border),
                                          ),
                                          child: const Text(
                                            'Không có dữ liệu đo đạc thủy điện cho ngày đã chọn',
                                            style: TextStyle(
                                              color: AppColors.textMuted,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        )
                                      else ...[
                                        if (boDams.isNotEmpty) ...[
                                          _buildRiverDamSubheader(
                                            'LƯU VỰC SÔNG BỒ (THỦY ĐIỆN HƯƠNG ĐIỀN)',
                                            AppColors.riverBo,
                                          ),
                                          const SizedBox(height: 8),
                                          ...boDams.map(
                                              (d) => SingleDamHistoryChart(
                                                  dam: d)),
                                          const SizedBox(height: 12),
                                        ],
                                        if (huongDams.isNotEmpty) ...[
                                          _buildRiverDamSubheader(
                                            'LƯU VỰC SÔNG HƯƠNG (BÌNH ĐIỀN & TẢ TRẠCH)',
                                            AppColors.riverHuong,
                                          ),
                                          const SizedBox(height: 8),
                                          ...huongDams.map(
                                              (d) => SingleDamHistoryChart(
                                                  dam: d)),
                                        ],
                                      ],
                                      const SizedBox(height: 24),
                                    ],
                                  ],
                                ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNav(WidgetRef ref, int selectedTab) {
    Widget sideTab(Map<String, Object> item) {
      final tabIndex = item['index'] as int;
      final isSelected = selectedTab == tabIndex;
      return Expanded(
        child: InkWell(
          onTap: () =>
              ref.read(selectedTabProvider.notifier).selectTab(tabIndex),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: isSelected ? AppColors.accentLight : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  item['icon'] as IconData,
                  size: 20,
                  color: isSelected ? AppColors.primary : AppColors.textMuted,
                ),
                const SizedBox(height: 4),
                Text(
                  item['title'] as String,
                  style: TextStyle(
                    color: isSelected
                        ? AppColors.primary
                        : AppColors.textSecondary,
                    fontSize: 10,
                    fontWeight:
                        isSelected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  width: isSelected ? 18 : 0,
                  height: 3,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Two tabs on the left, the home icon in the middle, two on the right.
    final homeSelected = selectedTab == _homeTab;
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border, width: 1.0)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Row(
          children: [
            sideTab(_tabs[0]),
            sideTab(_tabs[1]),
            SizedBox(
              width: 66,
              child: InkWell(
                onTap: () => ref
                    .read(selectedTabProvider.notifier)
                    .selectTab(_homeTab),
                borderRadius: BorderRadius.circular(12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: homeSelected
                            ? AppColors.primary
                            : Colors.transparent,
                        shape: BoxShape.circle,
                        border: homeSelected
                            ? null
                            : Border.all(color: AppColors.border, width: 1.2),
                      ),
                      child: Icon(
                        Icons.home_rounded,
                        size: 22,
                        color:
                            homeSelected ? Colors.white : AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Trang chủ',
                      style: TextStyle(
                        color: homeSelected
                            ? AppColors.primary
                            : AppColors.textSecondary,
                        fontSize: 9,
                        fontWeight: homeSelected
                            ? FontWeight.w800
                            : FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            sideTab(_tabs[2]),
            sideTab(_tabs[3]),
          ],
        ),
      ),
    );
  }

  Widget _buildUpdateTag(String label, String rawTime) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.schedule_outlined,
              size: 13, color: AppColors.textMuted),
          const SizedBox(width: 6),
          Text(
            'Cập nhật $label: ${_formatTime(rawTime)}',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // The server already sends every timestamp as "HH:mm dd/MM/yyyy" in
  // Vietnam time, so the UI only needs to display it as-is.
  String _formatTime(String raw) =>
      raw.isEmpty ? 'đang cập nhật' : raw;

  Widget _buildSkeletonForTab(int tab) {
    if (tab == 4) {
      return const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ShimmerBox(height: 70, radius: 12),
          SizedBox(height: 12),
          ShimmerBox(height: 70, radius: 12),
          SizedBox(height: 12),
          ShimmerBox(height: 70, radius: 12),
          SizedBox(height: 12),
          ShimmerBox(height: 70, radius: 12),
        ],
      );
    }
    if (tab == 1) {
      return const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ShimmerBox(height: 56, radius: 10),
          SizedBox(height: 12),
          ShimmerBox(height: 200, radius: 14),
          SizedBox(height: 12),
          ShimmerBox(height: 200, radius: 14),
          SizedBox(height: 12),
          ShimmerBox(height: 200, radius: 14),
        ],
      );
    }

    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: ShimmerBox(height: 80)),
            SizedBox(width: 10),
            Expanded(child: ShimmerBox(height: 80)),
          ],
        ),
        SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: ShimmerBox(height: 80)),
            SizedBox(width: 10),
            Expanded(child: ShimmerBox(height: 80)),
          ],
        ),
        SizedBox(height: 20),
        ShimmerBox(height: 22, width: 200),
        SizedBox(height: 12),
        ShimmerBox(height: 150, radius: 14),
        SizedBox(height: 12),
        ShimmerBox(height: 150, radius: 14),
        SizedBox(height: 16),
        ShimmerBox(height: 90),
        SizedBox(height: 10),
        ShimmerBox(height: 90),
        SizedBox(height: 10),
        ShimmerBox(height: 90),
      ],
    );
  }

  Widget _buildRiverDamSubheader(String title, Color riverColor) {
    return Row(
      children: [
        Container(
          width: 3,
          height: 14,
          decoration: BoxDecoration(
            color: riverColor,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          title,
          style: TextStyle(
            color: riverColor,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.5,
          ),
        ),
      ],
    );
  }

  Widget _buildQuickSummary(
    DashboardData dashboard,
    double huongDepth,
    double boDepth,
    List<dynamic> boDams,
    List<dynamic> huongDams,
  ) {
    final topRain = dashboard.rainfall.stations.isNotEmpty
        ? dashboard.rainfall.stations.first
        : null;

    double boDischarge = 0;
    for (final dam in boDams) {
      boDischarge += (dam.outFlow as num).toDouble();
    }

    double huongDischarge = 0;
    for (final dam in huongDams) {
      huongDischarge += (dam.outFlow as num).toDouble();
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _buildMetricTile(
                  title: 'Sông Hương (Dã Viên)',
                  value: '${huongDepth.toStringAsFixed(2)}m',
                  subtitle:
                      'Nhận xả: ${huongDischarge.toStringAsFixed(0)} m³/s',
                  accentColor: AppColors.riverHuong,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMetricTile(
                  title: 'Sông Bồ (Tứ Phú)',
                  value: '${boDepth.toStringAsFixed(2)}m',
                  subtitle: 'Nhận xả: ${boDischarge.toStringAsFixed(0)} m³/s',
                  accentColor: AppColors.riverBo,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildMetricTile(
                  title: 'Mưa lớn nhất',
                  value: topRain != null
                      ? '${topRain.sumDepth.toStringAsFixed(1)}mm'
                      : '--',
                  subtitle:
                      topRain != null ? topRain.stationName : 'Đang cập nhật',
                  accentColor: AppColors.rainHeavy,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMetricTile(
                  title: 'Tổng xả các hồ',
                  value:
                      '${(boDischarge + huongDischarge).toStringAsFixed(0)} m³/s',
                  subtitle: 'Hương Điền + Bình Điền + Tả Trạch',
                  accentColor: AppColors.damOutflow,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricTile({
    required String title,
    required String value,
    required String subtitle,
    required Color accentColor,
  }) {
    return Container(
      height: 80,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x05000000),
            blurRadius: 6,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration:
                    BoxDecoration(color: accentColor, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          Text(
            value,
            style: TextStyle(
              color: accentColor,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            subtitle,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 10,
              fontWeight: FontWeight.w500,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: AppColors.primary, size: 18),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildErrorView(WidgetRef ref, String error) {
    return Center(
      child: Container(
        margin: const EdgeInsets.all(24),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border.all(color: AppColors.border, width: 1.5),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded,
                color: AppColors.primary, size: 40),
            const SizedBox(height: 12),
            const Text(
              'Không thể kết nối đến máy chủ giám sát',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              error,
              style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () =>
                  ref.read(dashboardNotifierProvider.notifier).refresh(),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.textWhite,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text('Thử lại'),
            ),
          ],
        ),
      ),
    );
  }
}
