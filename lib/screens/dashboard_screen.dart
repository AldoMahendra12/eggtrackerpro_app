import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../app_colors.dart';
import 'package:intl/intl.dart';
import '../l10n/app_localizations.dart';
import '../providers/app_state_provider.dart';
import '../providers/farm_state_provider.dart';
import '../providers/egg_log_state_provider.dart';
import '../providers/cage_state_provider.dart';
import '../widgets/custom_summary_card.dart';
import '../models/egg_log.dart';
import '../models/cage.dart';
import '../models/farm.dart';
import '../utils/formatters.dart';
import '../services/ad_manager.dart';
import '../providers/user_profile_provider.dart';
import '../providers/financial_report_provider.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../widgets/create_farm_dialog.dart';

import '../services/feed_sync_service.dart';
import 'dart:ui';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(feedSyncServiceProvider).checkAndSync();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appProvider = ref.watch(appStateProvider);
    final l10n = AppLocalizations(appProvider.locale.languageCode);

    final cagesAsync = ref.watch(currentFarmCagesProvider);
    final recentLogsAsync = ref.watch(recentLogsProvider);
    final farmsAsync = ref.watch(farmsProvider);
    final todayEggsAsync = ref.watch(todayTotalEggsProvider);
    final isPremium = ref.watch(isPremiumProvider);

    if (farmsAsync.isLoading) {
      return const Scaffold(
        body: Center(
            child: CircularProgressIndicator(color: AppColors.limeGreen)),
      );
    }

    final farms = farmsAsync.value ?? [];
    
    // Auto-initialize selectedFarmId if null
    if (farms.isNotEmpty && ref.read(selectedFarmIdProvider) == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ref.read(selectedFarmIdProvider) == null) {
          ref.read(selectedFarmIdProvider.notifier).state = farms.first.id;
        }
      });
    }

    if (farms.isEmpty) {
      return Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      color: AppColors.limeGreen.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.agriculture_rounded,
                      size: 64,
                      color: AppColors.limeGreen,
                    ),
                  ),
                  const SizedBox(height: 32),
                  Text(
                    l10n.languageCode == 'id'
                        ? 'Belum Ada Peternakan'
                        : 'No Farms Yet',
                    style: GoogleFonts.montserrat(
                      fontSize: 24,
                      fontWeight: FontWeight.w600,
                      color: theme.textTheme.titleLarge?.color,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.languageCode == 'id'
                        ? 'Buat peternakan pertama Anda untuk mulai mencatat dan menganalisis produksi telur.'
                        : 'Create your first farm to start logging and analyzing your egg production data.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.montserrat(
                      fontSize: 14,
                      color: theme.textTheme.bodySmall?.color?.withOpacity(0.7),
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 48),
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (context) => const CreateFarmDialog(),
                        );
                      },
                      icon: const Icon(Icons.add_rounded, size: 24),
                      label: Text(
                        l10n.languageCode == 'id'
                            ? 'Buat Peternakan'
                            : 'Create Farm',
                        style: GoogleFonts.montserrat(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.limeGreen,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 0,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(context, l10n, ref),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeroCards(
                      context,
                      l10n,
                      todayEggsAsync.value ?? 0,
                      cagesAsync.value ?? [],
                    ),
                    const SizedBox(height: 24),
                    _buildWeeklyChart(context, l10n, recentLogsAsync.value ?? [],
                        cagesAsync.value ?? []),
                    const SizedBox(height: 24),
                    _buildTodaySummary(context, l10n, ref),
                    if (!isPremium) const _DashboardBannerAd(),
                    const SizedBox(height: 100),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }



  Widget _buildHeader(
      BuildContext context, AppLocalizations l10n, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final farmsAsync = ref.watch(farmsProvider);
    final selectedFarmId = ref.watch(selectedFarmIdProvider);
    final currentFarm = farmsAsync.value?.firstWhere(
      (f) => f.id == selectedFarmId,
      orElse: () {
        final farms = farmsAsync.value;
        if (farms != null && farms.isNotEmpty) return farms.first;
        return Farm(name: '...', createdDate: DateTime.now());
      },
    );

    final userProfileAsync = ref.watch(userProfileProvider);
    final userName = currentFarm?.ownerName?.split(' ').first ?? 
                     userProfileAsync.value?['displayName']?.split(' ').first ?? 
                     (l10n.languageCode == 'id' ? 'Peternak' : 'Farmer');

    final priceCardsAsync = ref.watch(eggPriceCardsProvider);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF2E5BFF), // Vibrant Blue
            Color(0xFF003DFF), // Deeper Blue
          ],
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(48)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF003DFF).withOpacity(0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Background icon removed (eco_rounded)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 40, 24, 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    // Profile Photo / Logo
                    GestureDetector(
                      onTap: () {
                        if (currentFarm != null) {
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (context) => CreateFarmDialog(farm: currentFarm),
                          );
                        }
                      },
                      child: Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.1),
                          shape: BoxShape.circle,
                          // Border removed
                          image: currentFarm?.logoUrl != null
                              ? DecorationImage(
                                  image: MemoryImage(base64Decode(currentFarm!.logoUrl!)),
                                  fit: BoxFit.cover,
                                )
                              : null,
                        ),
                        child: currentFarm?.logoUrl == null
                            ? const Icon(Icons.agriculture_rounded, color: Colors.white, size: 40)
                            : null,
                      ),
                    ),
                    // Action Icons
                    _AnimatedSetupButton(
                      onTap: () {
                        if (currentFarm != null) {
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (context) => CreateFarmDialog(farm: currentFarm),
                          );
                        }
                      },
                      l10n: l10n,
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                // Greeting matching photo style: 3 lines
                RichText(
                  text: TextSpan(
                    style: GoogleFonts.montserrat(
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                      letterSpacing: -1,
                      color: Colors.white,
                    ),
                    children: [
                      TextSpan(text: 'Hi $userName, '),
                      TextSpan(
                        text: l10n.languageCode == 'id' ? 'berikut' : "here's",
                        style: GoogleFonts.montserrat(
                          fontSize: 32,
                          fontWeight: FontWeight.w400,
                          fontStyle: FontStyle.italic,
                          color: Colors.white.withOpacity(0.9),
                        ),
                      ),
                      TextSpan(
                        text: l10n.languageCode == 'id' 
                            ? '\nrangkuman hari ini di' 
                            : "\ntoday overview in",
                         style: GoogleFonts.montserrat(
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          color: Colors.white.withOpacity(0.9),
                        ),
                      ),
                      TextSpan(
                        text: '\n${currentFarm?.name ?? (l10n.languageCode == 'id' ? 'Peternakanmu' : 'Your Farm')}.',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                // Egg Price Cards
                priceCardsAsync.when(
                  data: (cards) {
                    if (cards.isEmpty) return const SizedBox.shrink();
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          child: Row(
                            children: cards.map((card) => _buildPriceMiniCard(context, card, isDark)).toList(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const Icon(Icons.info_outline_rounded, size: 14, color: Colors.white70),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                l10n.languageCode == 'id'
                                    ? 'Perbarui harga telurmu hari ini!'
                                    : 'Keep your egg prices updated everyday!',
                                style: GoogleFonts.montserrat(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white70,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                  loading: () => const SizedBox(height: 40, child: Center(child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.limeGreen))),
                  error: (_, __) => const SizedBox.shrink(),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ],
      ),
    );
  }


  Widget _buildPriceMiniCard(BuildContext context, EggPriceCard card, bool isDark) {
    return Container(
        margin: const EdgeInsets.only(right: 12),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24), // Even taller
        decoration: BoxDecoration(
          color: Colors.white, // White BG
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              card.label,
              style: GoogleFonts.montserrat(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: Colors.black54, // Black text
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Rp ${AppFormatters.formatNumber(card.pricePerKg.toInt())}',
              style: GoogleFonts.montserrat(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Colors.black, // Black text
              ),
            ),
          ],
        ),
      );
  }

  Widget _buildHeroCards(BuildContext context, AppLocalizations l10n,
      int todayTotalEggs, List<Cage> cages) {
    final totalBirds = cages.fold(0, (sum, cage) => sum + cage.totalBirds);
    final productivity =
        totalBirds > 0 ? (todayTotalEggs / totalBirds) * 100 : 0.0;

    String status = '...';
    IconData statusIcon = Icons.help_outline_rounded;
    if (productivity >= 85) {
      status = l10n.languageCode == 'id' ? 'Terbaik' : 'Best';
      statusIcon = Icons.stars_rounded;
    } else if (productivity >= 70) {
      status = l10n.languageCode == 'id' ? 'Bagus' : 'Good';
      statusIcon = Icons.check_circle_outline_rounded;
    } else if (productivity > 0) {
      status = l10n.languageCode == 'id' ? 'Kurang' : 'Average';
      statusIcon = Icons.trending_flat_rounded;
    } else {
      status = l10n.languageCode == 'id' ? 'Belum Ada' : 'None';
      statusIcon = Icons.info_outline_rounded;
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: CustomSummaryCard(
              value: AppFormatters.formatNumber(todayTotalEggs),
              title: l10n.t('totalEggsToday'),
              isPrimary: true,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: CustomSummaryCard(
              value:
                  '${productivity.toStringAsFixed(productivity < 10 ? 1 : 0)}%',
              title: l10n.t('productivity'),
              isPrimary: false,
              badgeText: status,
              badgeIcon: statusIcon,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeeklyChart(BuildContext context, AppLocalizations l10n,
      List<EggLog> logs, List<Cage> cages) {
    final theme = Theme.of(context);
    final now = DateTime.now();

    final totalBirds = cages.fold(0, (sum, cage) => sum + cage.totalBirds);

    final Map<int, Map<String, dynamic>> dailyData = {};
    double totalHdep = 0;
    int daysWithData = 0;

    for (int i = 0; i < 7; i++) {
      final date =
          DateTime(now.year, now.month, now.day).subtract(Duration(days: i));
      final dayLogs = logs.where((l) =>
          l.date.year == date.year &&
          l.date.month == date.month &&
          l.date.day == date.day);

      final eggCount = dayLogs.fold(0, (sum, l) => sum + l.totalEggs);
      final dayHdep = totalBirds > 0 ? (eggCount / totalBirds) * 100 : 0.0;

      dailyData[6 - i] = {
        'hdep': dayHdep,
        'eggs': eggCount,
        'birds': totalBirds,
      };

      if (dayHdep > 0) {
        totalHdep += dayHdep;
        daysWithData++;
      }
    }

    final avgHdep =
        daysWithData > 0 ? totalHdep / 7 : 0.0; // Show weekly avg even if 0

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.cardTheme.color,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black
                .withOpacity(theme.brightness == Brightness.dark ? 0.3 : 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.languageCode == 'id'
                          ? 'Performa Produktivitas Mingguan'
                          : 'Weekly Productivity Performance',
                      style: GoogleFonts.montserrat(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.2,
                        color: theme.textTheme.titleMedium?.color,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Avg. Productivity: ${avgHdep.toStringAsFixed(1)}%',
                      style: GoogleFonts.montserrat(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: avgHdep >= 85
                            ? AppColors.limeGreen
                            : AppColors.accentPurple,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 180,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: 110, // Max percentage + some padding
                barTouchData: BarTouchData(
                  enabled: true,
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => theme.cardTheme.color!,
                    tooltipRoundedRadius: 12,
                    tooltipPadding: const EdgeInsets.all(12),
                    tooltipMargin: 8,
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      final data = dailyData[group.x]!;
                      return BarTooltipItem(
                        '${data['hdep'].toStringAsFixed(1)}%\n',
                        GoogleFonts.montserrat(
                          color: data['hdep'] >= 85
                              ? AppColors.limeGreen
                              : AppColors.accentPurple,
                          fontWeight: FontWeight.bold,
                        ),
                        children: [
                          TextSpan(
                            text:
                                '${AppFormatters.formatNumber(data['eggs'])} eggs\n',
                            style: GoogleFonts.montserrat(
                              color: theme.textTheme.bodyMedium?.color,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          TextSpan(
                            text: '${data['birds']} birds',
                            style: GoogleFonts.montserrat(
                              color: theme.textTheme.bodySmall?.color
                                  ?.withOpacity(0.6),
                              fontSize: 10,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  show: true,
                  topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 30,
                      getTitlesWidget: (value, meta) {
                        if (value == 0 || value == 50 || value == 100) {
                          return SideTitleWidget(
                            axisSide: meta.axisSide,
                            child: Text(
                              '${value.toInt()}%',
                              style: GoogleFonts.montserrat(
                                fontSize: 10,
                                color: theme.textTheme.bodySmall?.color
                                    ?.withOpacity(0.5),
                              ),
                            ),
                          );
                        }
                        return const SizedBox.shrink();
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        final date = DateTime.now()
                            .subtract(Duration(days: 6 - value.toInt()));
                        final label = DateFormat('E')
                            .format(date); // 3 letters: Mon, Tue, etc.
                        final isToday = value.toInt() == 6;

                        return SideTitleWidget(
                          axisSide: meta.axisSide,
                          child: Text(
                            label,
                            style: GoogleFonts.montserrat(
                              fontSize: 11,
                              fontWeight:
                                  isToday ? FontWeight.w700 : FontWeight.w500,
                              color: isToday
                                  ? theme.textTheme.bodyMedium?.color
                                  : theme.textTheme.bodySmall?.color
                                      ?.withOpacity(0.5),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: 25,
                  getDrawingHorizontalLine: (value) => FlLine(
                    color: theme.dividerColor.withOpacity(0.04),
                    strokeWidth: 1,
                  ),
                ),
                extraLinesData: ExtraLinesData(
                  horizontalLines: [
                    HorizontalLine(
                      y: 85,
                      color:
                          const Color(0xFF0D47A1).withOpacity(0.8), // Deep Blue
                      strokeWidth: 1.2,
                      dashArray: [5, 5],
                      label: HorizontalLineLabel(
                        show: true,
                        alignment: Alignment.topRight,
                        padding: const EdgeInsets.only(right: 8, bottom: 2),
                        style: GoogleFonts.montserrat(
                          fontSize: 9,
                          color: const Color(0xFF0D47A1), // Deep Blue
                          fontWeight: FontWeight.bold,
                        ),
                        labelResolver: (line) => 'TARGET (85%)',
                      ),
                    ),
                  ],
                ),
                borderData: FlBorderData(show: false),
                barGroups: List.generate(7, (index) {
                  final hdep = dailyData[index]?['hdep'] ?? 0.0;
                  return BarChartGroupData(
                    x: index,
                    barRods: [
                      BarChartRodData(
                        toY: hdep,
                        color: hdep >= 85
                            ? AppColors.limeGreen
                            : AppColors.accentPurple,
                        width: 24, // Wider bars like in the photo
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(8)),
                        backDrawRodData: BackgroundBarChartRodData(
                          show: true,
                          toY: 100,
                          color: theme.brightness == Brightness.dark
                              ? Colors.white.withOpacity(0.05)
                              : Colors.black.withOpacity(0.03),
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTodaySummary(
      BuildContext context, AppLocalizations l10n, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final cagesAsync = ref.watch(currentFarmCagesProvider);
    final cages = cagesAsync.value ?? [];

    if (cages.isEmpty) {
      return const SizedBox.shrink();
    }

    final selectedCageId = ref.watch(dashboardSelectedCageIdProvider);
    final activeCageId = selectedCageId ?? cages.first.id;
    final activeCage = cages.firstWhere((c) => c.id == activeCageId,
        orElse: () => cages.first);

    final todayLogsAsync = ref.watch(todayLogsForFarmProvider);
    final todayLogs = todayLogsAsync.value ?? [];

    final cageLogsToday =
        todayLogs.where((l) => l.cageId == activeCageId).toList();
    final totalEggsToday = cageLogsToday.fold(0, (sum, l) => sum + l.totalEggs);
    final feedToday =
        cageLogsToday.fold(0.0, (sum, l) => sum + (l.feedKg ?? 0.0));

    final totalBirds = activeCage.totalBirds;
    final hdep = totalBirds > 0 ? (totalEggsToday / totalBirds) * 100 : 0.0;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: theme.cardTheme.color,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.3 : 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  l10n.languageCode == 'id'
                      ? 'Ringkasan Hari Ini'
                      : 'Today\'s Summary',
                  style: GoogleFonts.montserrat(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.2,
                    color: theme.textTheme.titleMedium?.color,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.limeGreen.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  DateFormat('dd MMM').format(DateTime.now()),
                  style: GoogleFonts.montserrat(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.limeGreen,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          // Barn selector
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withOpacity(0.03) : Colors.grey[50],
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                value: activeCageId,
                isExpanded: true,
                icon: Icon(Icons.keyboard_arrow_down_rounded,
                    color: theme.iconTheme.color?.withOpacity(0.7)),
                dropdownColor: theme.cardTheme.color,
                menuMaxHeight: 300,
                items: cages.map((cage) {
                  return DropdownMenuItem<int>(
                    value: cage.id,
                    child: Row(
                      children: [
                        Icon(Icons.house_siding_rounded,
                            size: 18,
                            color: AppColors.limeGreen.withOpacity(0.8)),
                        const SizedBox(width: 10),
                        Text(
                          cage.name,
                          style: GoogleFonts.montserrat(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: theme.textTheme.titleMedium?.color,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
                onChanged: (newId) {
                  if (newId != null) {
                    ref.read(dashboardSelectedCageIdProvider.notifier).state =
                        newId;
                  }
                },
              ),
            ),
          ),
          const SizedBox(height: 24),
          // Stats Row 1
          Row(
            children: [
              Expanded(
                child: _buildSummaryItem(
                  context: context,
                  title: l10n.t('totalEggs'),
                  value: AppFormatters.formatNumber(totalEggsToday),
                  icon: Icons.egg_rounded,
                  color: AppColors.limeGreen,
                ),
              ),
              Expanded(
                child: _buildSummaryItem(
                  context: context,
                  title: l10n.languageCode == 'id'
                      ? 'Produktivitas'
                      : 'Productivity',
                  value: '${hdep.toStringAsFixed(1)}%',
                  icon: Icons.percent_rounded,
                  color: AppColors.accentPurple,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Stats Row 2
          Row(
            children: [
              Expanded(
                child: _buildSummaryItem(
                  context: context,
                  title: l10n.languageCode == 'id'
                      ? 'Total Populasi'
                      : 'Total Population',
                  value: AppFormatters.formatNumber(totalBirds),
                  icon: Icons.pets_rounded,
                  color: AppColors.warmOrange,
                ),
              ),
              Expanded(
                child: _buildSummaryItem(
                  context: context,
                  title: l10n.languageCode == 'id'
                      ? 'Pakan Terkonsumsi'
                      : 'Feed Consumed',
                  value: '${feedToday.toStringAsFixed(1)} kg',
                  icon: Icons.restaurant_rounded,
                  color: AppColors.accentPurple,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryItem({
    required BuildContext context,
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    final theme = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: color.withOpacity(0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title.toUpperCase(),
                style: GoogleFonts.montserrat(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.8,
                  color: theme.textTheme.bodySmall?.color?.withOpacity(0.4),
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: GoogleFonts.montserrat(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                    color: theme.textTheme.titleMedium?.color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }


}

class _DashboardBannerAd extends ConsumerStatefulWidget {
  const _DashboardBannerAd();

  @override
  ConsumerState<_DashboardBannerAd> createState() => _DashboardBannerAdState();
}

class _DashboardBannerAdState extends ConsumerState<_DashboardBannerAd> {
  BannerAd? _bannerAd;

  @override
  void initState() {
    super.initState();
    _loadAd();
  }

  void _loadAd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final adManager = ref.read(adManagerProvider);
      setState(() {
        _bannerAd = adManager.createBannerAd();
      });
    });
  }

  @override
  void dispose() {
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_bannerAd == null) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 24),
      width: double.infinity,
      alignment: Alignment.center,
      height: _bannerAd!.size.height.toDouble(),
      child: AdWidget(ad: _bannerAd!),
    );
  }
}

class _AnimatedSetupButton extends StatefulWidget {
  final VoidCallback onTap;
  final AppLocalizations l10n;

  const _AnimatedSetupButton({required this.onTap, required this.l10n});

  @override
  State<_AnimatedSetupButton> createState() => _AnimatedSetupButtonState();
}

class _AnimatedSetupButtonState extends State<_AnimatedSetupButton> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.95).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _controller.forward(),
      onTapUp: (_) => _controller.reverse(),
      onTapCancel: () => _controller.reverse(),
      onTap: widget.onTap,
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12), // Square-ish
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 10,
                offset: const Offset(0, 4),
              )
            ],
          ),
          child: const Center(
            child: Icon(Icons.settings_rounded, size: 24, color: Colors.black),
          ),
        ),
      ),
    );
  }
}
