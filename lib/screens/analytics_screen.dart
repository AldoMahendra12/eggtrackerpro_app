import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../app_colors.dart';
import '../providers/farm_state_provider.dart';
import '../providers/cage_state_provider.dart';
import '../providers/egg_log_state_provider.dart';
import '../services/pdf_service.dart';
import '../models/egg_log.dart';
import '../models/stock_log.dart';
import '../models/cage.dart';
import '../l10n/app_localizations.dart';
import '../providers/app_state_provider.dart';
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';
import '../providers/user_profile_provider.dart';
import '../widgets/premium_upgrade_sheet.dart';
import '../utils/formatters.dart';
import '../providers/feed_provider.dart';
import '../widgets/manual_adjustment_dialog.dart';
import '../widgets/feed_history_overlay.dart';
import '../widgets/fcr_input_dialog.dart';
import '../widgets/egg_price_dialog.dart';
import 'barn_management_screen.dart';
import '../providers/financial_report_provider.dart';
import '../screens/financial_report_screen.dart';
import '../models/egg_stock.dart';
import '../models/egg_stock_log.dart';
import '../providers/egg_stock_provider.dart';
import '../models/invoice.dart';
import '../providers/invoice_provider.dart';
import 'invoice_screen.dart';
import '../widgets/egg_stock_adjustment_dialog.dart';

class AnalyticsScreen extends ConsumerStatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  ConsumerState<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends ConsumerState<AnalyticsScreen> {
  List<EggLog> _previewLogs = [];
  bool _isLoadingPreview = false;
  String _eggPeriod = 'thisMonth'; // thisDay, thisWeek, thisMonth, thisYear
  DateTime _exportStart = DateTime.now().subtract(const Duration(days: 30));
  DateTime _exportEnd = DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadPreviewData();
    });
  }

  Future productivityNow() async => _loadPreviewData();

  Future<void> _loadPreviewData() async {
    if (!mounted) return;
    setState(() => _isLoadingPreview = true);

    final start = _exportStart;
    final end = _exportEnd;

    final repo = ref.read(eggLogRepositoryProvider);
    final farmId = ref.read(selectedFarmIdProvider);
    if (farmId == null) {
      if (!mounted) return;
      setState(() => _isLoadingPreview = false);
      return;
    }

    // Fetch all logs using pagination loop
    List<EggLog> allLogs = [];
    DocumentSnapshot? lastDoc;
    bool hasMore = true;
    while (hasMore) {
      final result = await repo.getLogsByRange(farmId, start, end,
          startAfter: lastDoc, limit: 100);
      final pageLogs = result['logs'] as List<EggLog>;
      allLogs.addAll(pageLogs);
      lastDoc = result['lastDoc'] as DocumentSnapshot?;
      if (pageLogs.length < 100) {
        hasMore = false;
      }
    }

    if (!mounted) return;
    setState(() {
      _previewLogs = allLogs;
      _isLoadingPreview = false;
    });
  }

  Future<void> _handleExport() async {
    final isPremium = ref.read(isPremiumProvider);
    final appProvider = ref.read(appStateProvider);
    final l10n = AppLocalizations(appProvider.locale.languageCode);

    if (!isPremium) {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) => const PremiumUpgradeSheet(),
      );
      return;
    }

    final farms = ref.read(farmsProvider).value ?? [];
    if (farms.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.t('exportErrorNoFarm'))),
        );
      }
      return;
    }

    final farm = farms.first;
    final start = _exportStart;
    final end = _exportEnd;
    final farmId = ref.read(selectedFarmIdProvider) ?? farm.id ?? 0;
    final cages = ref.read(currentFarmCagesProvider).value ?? [];

    // Always fetch logs fresh at export time
    List<EggLog> exportLogs = _previewLogs;
    if (exportLogs.isEmpty) {
      final repo = ref.read(eggLogRepositoryProvider);
      List<EggLog> allLogs = [];
      DocumentSnapshot? lastDoc;
      bool hasMore = true;
      while (hasMore) {
        final result = await repo.getLogsByRange(farmId, start, end,
            startAfter: lastDoc, limit: 100);
        final pageLogs = result['logs'] as List<EggLog>;
        allLogs.addAll(pageLogs);
        lastDoc = result['lastDoc'] as DocumentSnapshot?;
        if (pageLogs.length < 100) hasMore = false;
      }
      exportLogs = allLogs;
    }

    if (exportLogs.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(l10n.t('exportErrorNoLogs'))),
        );
      }
      return;
    }

    // Load financial data for custom range
    FinancialReportData? financialData;
    try {
      final eggPrices = await ref.read(eggPriceCardsProvider.future);
      final financialSett = await ref.read(financialSettingsProvider.future);
      final userProfile = ref.read(userProfileProvider).value;
      final currentPrice =
          (userProfile?['current_egg_price'] as num?)?.toDouble() ?? 0.0;

      financialData = FinancialCalculator.calculate(
        logs: exportLogs,
        eggPriceCards: eggPrices,
        cages: cages,
        financialSett: financialSett,
        currentEggPrice: currentPrice,
        start: start,
        end: end,
      );
    } catch (_) {
      financialData = null;
    }

    if (!mounted) return;
    // Load egg prices
    List<EggPriceCard>? eggPrices;
    try {
      eggPrices = await ref.read(eggPriceCardsProvider.future);
    } catch (_) {
      eggPrices = null;
    }

    if (!mounted) return;
    List<StockLog>? stockLogs;
    try {
      stockLogs = await ref.read(stockLogsProvider.future);
    } catch (_) {
      stockLogs = null;
    }

    if (!mounted) return;

    final pdfBytes = await PdfService.generatePdfBytes(
      format: PdfPageFormat.a4,
      farm: farm,
      logs: exportLogs,
      cages: cages,
      start: start,
      end: end,
      languageCode: appProvider.locale.languageCode,
      financialData: financialData,
      eggPrices: eggPrices,
      stockLogs: stockLogs,
    );

    await Printing.layoutPdf(
      onLayout: (format) async => pdfBytes,
      name: 'production_report_${farm.name}.pdf',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appProvider = ref.watch(appStateProvider);
    final l10n = AppLocalizations(appProvider.locale.languageCode);

    final recentLogsAsync = ref.watch(recentLogsProvider);
    final cagesAsync = ref.watch(currentFarmCagesProvider);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: recentLogsAsync.isLoading || cagesAsync.isLoading
            ? Center(
                child: CircularProgressIndicator(color: theme.primaryColor))
            : Builder(
                builder: (context) {
                  final logs = recentLogsAsync.value ?? [];
                  final cages = cagesAsync.value ?? [];

                  if (logs.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.analytics_outlined,
                              size: 64,
                              color: theme.textTheme.bodySmall?.color
                                  ?.withOpacity(0.2)),
                          const SizedBox(height: 16),
                          Text(l10n.t('noDataYet'),
                              textAlign: TextAlign.center,
                              style: GoogleFonts.montserrat(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w300,
                                  letterSpacing: -0.2,
                                  color: theme.textTheme.bodySmall?.color
                                      ?.withOpacity(0.6))),
                        ],
                      ),
                    );
                  }

                  return SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 16),
                        _buildProHeader(context, l10n),
                        const SizedBox(height: 20),
                        _buildSectionHeader(context, l10n.t('sectionProduction')),
                        _buildEggsThisMonth(context, l10n, logs),
                        const SizedBox(height: 20),
                        _buildTotalPopulationCard(context, l10n, logs, cages),
                        const SizedBox(height: 20),
                        _buildMonthlyComparison(context, l10n, logs, cages),
                        const SizedBox(height: 20),
                        _buildSectionHeader(context, l10n.t('sectionEfficiency')),
                        _buildFcrEfficiency(context, l10n, logs, cages),
                        const SizedBox(height: 20),
                        _buildFeedStockCard(context, l10n, cages),
                        const SizedBox(height: 20),
                        _buildTopBarnCard(context, l10n, logs, cages),
                        const SizedBox(height: 20),
                        _buildSectionHeader(context, l10n.t('sectionFinancials')),
                        _buildEggPriceSection(context),
                        const SizedBox(height: 20),
                        _buildFinancialSummaryCards(context, l10n),
                        const SizedBox(height: 20),
                        _buildInvoiceSummaryCard(context, l10n),
                        const SizedBox(height: 28),
                        _buildSectionHeader(context, l10n.t('sectionReports')),
                        _buildExportSection(context, l10n),
                        const SizedBox(height: 100),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 8, left: 4),
      child: Text(
        title.toUpperCase(),
        style: GoogleFonts.montserrat(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.5,
          color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.4),
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────
  // 1. PRO Header with crown badge
  // ─────────────────────────────────────────────────────────
  Widget _buildProHeader(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () => Navigator.maybePop(context),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.cardTheme.color,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
              ),
              child: Icon(Icons.arrow_back_rounded,
                  color: theme.textTheme.titleMedium?.color, size: 20),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      l10n.t('insights'),
                      style: GoogleFonts.montserrat(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        color: theme.textTheme.titleMedium?.color,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFFD700), Color(0xFFFFA500)],
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.workspace_premium_rounded,
                              size: 14, color: Colors.white),
                          const SizedBox(width: 4),
                          Text(
                            l10n.t('proLabel'),
                            style: GoogleFonts.montserrat(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.t('proInsightsDesc'),
                  style: GoogleFonts.montserrat(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: theme.textTheme.bodySmall?.color?.withOpacity(0.5),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────
  // 1b. Eggs summary card with period dropdown
  // ─────────────────────────────────────────────────────────
  int _getFilteredEggs(List<EggLog> logs) {
    final now = DateTime.now();
    late DateTime start;

    switch (_eggPeriod) {
      case 'thisDay':
        start = DateTime(now.year, now.month, now.day);
        break;
      case 'thisWeek':
        final weekday = now.weekday; // Monday = 1
        start = DateTime(now.year, now.month, now.day - (weekday - 1));
        break;
      case 'thisMonth':
        start = DateTime(now.year, now.month, 1);
        break;
      case 'thisYear':
        start = DateTime(now.year, 1, 1);
        break;
      default:
        start = DateTime(now.year, now.month, 1);
    }

    final filtered = logs
        .where(
            (l) => l.date.isAfter(start.subtract(const Duration(seconds: 1))))
        .toList();
    return filtered.fold(0, (acc, l) => acc + l.totalEggs);
  }

  Widget _buildEggsThisMonth(
      BuildContext context, AppLocalizations l10n, List<EggLog> logs) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final eggs = _getFilteredEggs(logs);
    final display = AppFormatters.formatNumber(eggs);
    final periodOptions = ['thisDay', 'thisWeek', 'thisMonth', 'thisYear'];

    final stockAsync = ref.watch(eggStockProvider);
    final stockLogsAsync = ref.watch(eggStockLogsProvider);
    final isLowStock = ref.watch(eggStockAlertProvider);
    final stock = stockAsync.value ?? EggStock(totalEggs: 0);
    final stockLogs = stockLogsAsync.value ?? [];

    // Today's in/out
    final today = DateTime.now();
    final todayLogs = stockLogs.where((l) =>
        l.timestamp.year == today.year &&
        l.timestamp.month == today.month &&
        l.timestamp.day == today.day);
    final todayIn = todayLogs
        .where((l) => l.type == 'IN')
        .fold<int>(0, (s, l) => s + l.amount);
    final todayOut = todayLogs
        .where((l) => l.type == 'OUT')
        .fold<int>(0, (s, l) => s + l.amount.abs());

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.25 : 0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.limeGreen.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.egg_alt_rounded,
                        color: AppColors.limeGreen, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    l10n.t('totalEggs'),
                    style: GoogleFonts.montserrat(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: theme.textTheme.titleMedium?.color,
                    ),
                  ),
                ],
              ),
              Container(
                height: 32,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                decoration: BoxDecoration(
                  color:
                      (isDark ? Colors.white : Colors.black).withOpacity(0.05),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _eggPeriod,
                    icon: Icon(Icons.keyboard_arrow_down_rounded,
                        color: theme.textTheme.bodyMedium?.color, size: 18),
                    dropdownColor: theme.cardColor,
                    borderRadius: BorderRadius.circular(14),
                    isDense: true,
                    style: GoogleFonts.montserrat(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: theme.textTheme.bodyMedium?.color,
                    ),
                    items: periodOptions.map((key) {
                      return DropdownMenuItem<String>(
                        value: key,
                        child: Text(l10n.t(key)),
                      );
                    }).toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _eggPeriod = v);
                    },
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              display,
              style: GoogleFonts.montserrat(
                fontSize: 36,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.0,
                color: theme.textTheme.titleLarge?.color,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.t(_eggPeriod),
            style: GoogleFonts.montserrat(
              fontSize: 12,
              fontWeight: FontWeight.w400,
              color: theme.textTheme.bodySmall?.color?.withOpacity(0.5),
            ),
          ),

          const SizedBox(height: 20),

          GestureDetector(
            onTap: () =>
                _showEggStockDetailSheet(context, l10n, stock, stockLogs),
            behavior: HitTestBehavior.opaque,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Divider with label ──
                Row(
                  children: [
                    Expanded(
                        child: Divider(
                            color: theme.dividerColor.withOpacity(0.08),
                            height: 1)),
                    const SizedBox(width: 10),
                    Text(
                      l10n.languageCode == 'id'
                          ? 'STOK TERSEDIA'
                          : 'STOCK ON HAND',
                      style: GoogleFonts.montserrat(
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.2,
                          color: theme.textTheme.bodySmall?.color
                              ?.withOpacity(0.35)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                        child: Divider(
                            color: theme.dividerColor.withOpacity(0.08),
                            height: 1)),
                  ],
                ),
                const SizedBox(height: 16),

                // ── Stock row: big number + today deltas + tap hint ──
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Stock number
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                NumberFormat.decimalPattern('id')
                                    .format(stock.totalEggs),
                                style: GoogleFonts.montserrat(
                                    fontSize: 28,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -1.0,
                                    color: isLowStock
                                        ? AppColors.error
                                        : theme.textTheme.titleLarge?.color),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'butir',
                                style: GoogleFonts.montserrat(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w400,
                                    color: theme.textTheme.bodySmall?.color
                                        ?.withOpacity(0.45)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          // Low stock warning OR last updated
                          if (isLowStock)
                            Row(
                              children: [
                                const Icon(Icons.warning_amber_rounded,
                                    size: 11, color: AppColors.error),
                                const SizedBox(width: 4),
                                Text(
                                    l10n.languageCode == 'id'
                                        ? 'Stok rendah'
                                        : 'Low stock',
                                    style: GoogleFonts.montserrat(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.error)),
                              ],
                            )
                          else
                            Text(
                              l10n.languageCode == 'id'
                                  ? 'Tap untuk riwayat'
                                  : 'Tap for history',
                              style: GoogleFonts.montserrat(
                                  fontSize: 11,
                                  color: theme.textTheme.bodySmall?.color
                                      ?.withOpacity(0.45)),
                            ),
                        ],
                      ),
                    ),

                    // Today's in/out chips
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        if (todayIn > 0)
                          _stockDeltaChip(
                              '+${NumberFormat.compact().format(todayIn)}',
                              AppColors.limeGreen,
                              isDark),
                        if (todayOut > 0) ...[
                          const SizedBox(height: 4),
                          _stockDeltaChip(
                              '-${NumberFormat.compact().format(todayOut)}',
                              AppColors.accentPurple,
                              isDark),
                        ],
                        if (todayIn == 0 && todayOut == 0)
                          Text(
                            l10n.languageCode == 'id'
                                ? 'Tidak ada gerak hari ini'
                                : 'No movement today',
                            style: GoogleFonts.montserrat(
                                fontSize: 10,
                                color: theme.textTheme.bodySmall?.color
                                    ?.withOpacity(0.3)),
                          ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.languageCode == 'id' ? 'hari ini' : 'today',
                          style: GoogleFonts.montserrat(
                              fontSize: 9,
                              color: theme.textTheme.bodySmall?.color
                                  ?.withOpacity(0.3)),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),

          // ── Last 3 stock movements mini list ──
          if (stockLogs.isNotEmpty) ...[
            const SizedBox(height: 14),
            ...stockLogs.take(3).map((log) {
              final isIn = log.amount > 0;
              return Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Row(
                  children: [
                    Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                            color: isIn ? AppColors.limeGreen : AppColors.accentPurple,
                            shape: BoxShape.circle)),
                    const SizedBox(width: 8),
                    Expanded(
                        child: Text(log.reason,
                            style: GoogleFonts.montserrat(
                                fontSize: 10,
                                color: theme.textTheme.bodySmall?.color
                                    ?.withOpacity(0.5)),
                            overflow: TextOverflow.ellipsis)),
                    Text(
                        '${isIn ? '+' : ''}${NumberFormat.compact().format(log.amount)}',
                        style: GoogleFonts.montserrat(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: isIn ? AppColors.limeGreen : AppColors.accentPurple)),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────
  // 2. Monthly Comparison — This Month vs Last Month
  // ─────────────────────────────────────────────────────────
  Widget _buildMonthlyComparison(BuildContext context, AppLocalizations l10n,
      List<EggLog> logs, List<Cage> cages) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final now = DateTime.now();

    // This month data
    final thisMonthStart = DateTime(now.year, now.month, 1);
    final thisMonthLogs =
        logs.where((l) => l.date.isAfter(thisMonthStart)).toList();
    final thisMonthEggs = thisMonthLogs.fold(0, (acc, l) => acc + l.totalEggs);

    // Last month data
    final lastMonthStart = DateTime(now.year, now.month - 1, 1);
    final lastMonthEnd = DateTime(now.year, now.month, 0);
    final lastMonthLogs = logs
        .where((l) =>
            l.date.isAfter(lastMonthStart) &&
            l.date.isBefore(lastMonthEnd.add(const Duration(days: 1))))
        .toList();
    final lastMonthEggs = lastMonthLogs.fold(0, (acc, l) => acc + l.totalEggs);

    // Percentage change
    final double pctChange = lastMonthEggs > 0
        ? ((thisMonthEggs - lastMonthEggs) / lastMonthEggs) * 100
        : 0;
    final bool isUp = pctChange >= 0;


    final thisMonthName = DateFormat('MMM').format(now);
    final lastMonthName =
        DateFormat('MMM').format(DateTime(now.year, now.month - 1));

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.25 : 0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.limeGreen.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.auto_graph_rounded,
                    color: AppColors.limeGreen, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.t('monthlyComparison'),
                  style: GoogleFonts.montserrat(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.2,
                    color: Colors.white,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          // Two columns: This Month vs Last Month
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: _comparisonColumn(
                  theme,
                  thisMonthName,
                  thisMonthEggs,
                  true,
                ),
              ),
              Expanded(
                child: _comparisonColumn(
                  theme,
                  lastMonthName,
                  lastMonthEggs,
                  false,
                ),
              ),
            ],
          ),
          ...[
            const SizedBox(height: 24),
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: isUp
                      ? AppColors.limeGreen.withOpacity(0.12)
                      : Colors.red.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: (isUp ? AppColors.limeGreen : Colors.red)
                        .withOpacity(0.2),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isUp ? Icons.trending_up : Icons.trending_down,
                      size: 14,
                      color: isUp ? AppColors.limeGreen : Colors.red,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${isUp ? '+' : ''}${pctChange.toStringAsFixed(1)}% vs last month',
                      style: GoogleFonts.montserrat(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isUp ? AppColors.limeGreen : Colors.red,
                        letterSpacing: -0.1,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _comparisonColumn(ThemeData theme, String month, int eggs, bool isCurrent) {
    return Column(
      children: [
        Text(
          month.toUpperCase(),
          style: GoogleFonts.montserrat(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Colors.white.withOpacity(0.5),
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            AppFormatters.formatNumber(eggs),
            style: GoogleFonts.montserrat(
              fontSize: 32,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.0,
              color: isCurrent ? Colors.white : Colors.white.withOpacity(0.5),
            ),
          ),
        ),
      ],
    );
  }

  // ─────────────────────────────────────────────────────────
  // 2b. FCR Efficiency Card — Redesigned
  // ─────────────────────────────────────────────────────────
  Widget _buildFcrEfficiency(BuildContext context, AppLocalizations l10n,
      List<EggLog> logs, List<Cage> cages) {
    final selectedCageId = ref.watch(analyticsSelectedCageIdProvider);
    int? activeCageId = selectedCageId;
    if (activeCageId != null && !cages.any((c) => c.id == activeCageId)) {
      activeCageId = null;
    }
    activeCageId ??= (cages.isNotEmpty ? cages.first.id : null);

    // Fetch individual FCR for the active cage if it exists
    final fcrAsync = activeCageId != null
        ? ref.watch(averageCageFcrProvider(activeCageId))
        : const AsyncValue<double>.data(0.0);
    final activeCage = activeCageId != null
        ? cages.firstWhere((c) => c.id == activeCageId,
            orElse: () => cages.first)
        : null;

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final fcrValue = fcrAsync.value != null && fcrAsync.value! > 0
        ? fcrAsync.value!.toStringAsFixed(3)
        : '–';

    final unitString =
        activeCage != null && activeCage.birdType.toLowerCase().contains('duck')
            ? 'kg/butir'
            : 'kg/kg';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.25 : 0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Label
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.accentPurple.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.analytics_rounded,
                        color: AppColors.accentPurple, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'FCR',
                    style: GoogleFonts.montserrat(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                      color: theme.textTheme.titleMedium?.color,
                    ),
                  ),
                ],
              ),
              IconButton(
                onPressed: () => _showFcrInfoDialog(context),
                icon: Icon(
                  Icons.info_outline_rounded,
                  color: theme.textTheme.bodySmall?.color?.withOpacity(0.4),
                  size: 20,
                ),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
          const SizedBox(height: 24),
          // Barn Selector + Population
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Modern Dropdown
              if (cages.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.limeGreen.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      value: activeCageId,
                      icon: const Icon(Icons.keyboard_arrow_down_rounded,
                          color: AppColors.limeGreen, size: 18),
                      dropdownColor: theme.cardColor,
                      borderRadius: BorderRadius.circular(16),
                      isDense: true,
                      style: GoogleFonts.montserrat(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.limeGreen,
                      ),
                      onChanged: (val) {
                        if (val != null) {
                          ref
                              .read(analyticsSelectedCageIdProvider.notifier)
                              .state = val;
                        }
                      },
                      items: cages
                          .map((c) => DropdownMenuItem(
                                value: c.id,
                                child: Text(c.name),
                              ))
                          .toList(),
                    ),
                  ),
                ),
              if (activeCage != null)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${activeCage.totalBirds}',
                      style: GoogleFonts.montserrat(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: theme.textTheme.titleMedium?.color,
                      ),
                    ),
                    Text(
                      'POPULATION',
                      style: GoogleFonts.montserrat(
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                        color: theme.textTheme.bodySmall?.color?.withOpacity(0.4),
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 24),
          // Main FCR Value
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                fcrValue,
                style: GoogleFonts.montserrat(
                  fontSize: 48,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.5,
                  color: theme.textTheme.titleLarge?.color,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                unitString,
                style: GoogleFonts.montserrat(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: theme.textTheme.bodySmall?.color?.withOpacity(0.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Automatically calculates actual values, falls back to estimations',
            style: GoogleFonts.montserrat(
              fontSize: 11,
              fontWeight: FontWeight.w400,
              fontStyle: FontStyle.italic,
              color: theme.textTheme.bodySmall?.color?.withOpacity(0.4),
            ),
          ),
          const SizedBox(height: 20),
          // Footer button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: activeCage != null
                  ? () {
                      showDialog(
                        context: context,
                        builder: (context) => FCRInputDialog(cage: activeCage),
                      );
                    }
                  : null,
              icon: const Icon(Icons.add_chart_rounded, size: 18),
              label: Text(
                'LOG FEED DATA',
                style: GoogleFonts.montserrat(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.limeGreen,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                elevation: 0,
              ),
            ),
          ),
        ],
      ),
    );
  }


  // ─────────────────────────────────────────────────────────
  // 3. Egg Quality — Pie Chart (kept from original)
  // ─────────────────────────────────────────────────────────
  // ─────────────────────────────────────────────────────────
  // 4. Top Barn Card
  // ─────────────────────────────────────────────────────────
  Widget _buildTopBarnCard(BuildContext context, AppLocalizations l10n,
      List<EggLog> logs, List<Cage> cages) {
    // Find top barn by total eggs
    String topBarnName = '-';
    int topBarnEggs = 0;
    if (cages.isNotEmpty) {
      for (final cage in cages) {
        final cageEggs = logs
            .where((l) => l.cageId == cage.id)
            .fold(0, (acc, l) => acc + l.totalEggs);
        if (cageEggs > topBarnEggs) {
          topBarnEggs = cageEggs;
          topBarnName = cage.name;
        }
      }
    }

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.25 : 0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.accentPurple.withOpacity(0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.emoji_events_rounded,
                    color: AppColors.accentPurple, size: 20),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.t('topBarn'),
                      style: GoogleFonts.montserrat(
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                        color: theme.textTheme.bodySmall?.color?.withOpacity(0.5),
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      topBarnName,
                      style: GoogleFonts.montserrat(
                        fontSize: 24,
                        fontWeight: FontWeight.w600,
                        color: theme.textTheme.titleMedium?.color,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    AppFormatters.formatNumber(topBarnEggs),
                    style: GoogleFonts.montserrat(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: theme.textTheme.titleLarge?.color,
                      letterSpacing: -0.5,
                    ),
                  ),
                  Text(
                    l10n.t('totalEggs').toLowerCase(),
                    style: GoogleFonts.montserrat(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: theme.textTheme.bodySmall?.color?.withOpacity(0.5),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────
  // 4b. Financial Report Overview
  // ─────────────────────────────────────────────────────────
  Widget _buildFinancialSummaryCards(
      BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final reportAsync = ref.watch(financialReportProvider);
    final revFmt = NumberFormat.currency(
      symbol: 'Rp ',
      decimalDigits: 0,
      locale: 'id_ID',
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.25 : 0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.eggOrange.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.account_balance_wallet_rounded,
                          color: AppColors.eggOrange, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Text(
                        l10n.t('financialReport'),
                        style: GoogleFonts.montserrat(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: theme.textTheme.titleMedium?.color,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => _openFinancialScreen(context),
                icon: const Icon(Icons.arrow_forward_ios_rounded,
                    size: 16, color: Colors.grey),
              ),
            ],
          ),
          const SizedBox(height: 16),
          reportAsync.when(
            loading: () => const Center(
                child: Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(color: AppColors.limeGreen),
            )),
            error: (e, _) => Text('Error: $e'),
            data: (data) {
              final profit = data.netProfit;
              final isProfit = profit >= 0;

              return Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => _openFinancialScreen(context),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            vertical: 16, horizontal: 12),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              AppColors.limeGreen.withOpacity(0.15),
                              AppColors.limeGreen.withOpacity(0.05),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                              color: AppColors.limeGreen.withOpacity(0.2)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.t('revenue'),
                              style: GoogleFonts.montserrat(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: AppColors.limeGreen,
                              ),
                            ),
                            const SizedBox(height: 8),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                revFmt.format(data.totalRevenue),
                                style: GoogleFonts.montserrat(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: theme.textTheme.titleMedium?.color,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => _openFinancialScreen(context),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            vertical: 16, horizontal: 12),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              (isProfit ? AppColors.limeGreen : AppColors.error)
                                  .withOpacity(0.15),
                              (isProfit ? AppColors.limeGreen : AppColors.error)
                                  .withOpacity(0.05),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: (isProfit
                                    ? AppColors.limeGreen
                                    : AppColors.error)
                                .withOpacity(0.2),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.t('netProfitLabel'),
                              style: GoogleFonts.montserrat(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: isProfit
                                    ? AppColors.limeGreen
                                    : AppColors.error,
                              ),
                            ),
                            const SizedBox(height: 8),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '${isProfit ? '' : '-'}${revFmt.format(profit.abs())}',
                                style: GoogleFonts.montserrat(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: theme.textTheme.titleMedium?.color,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _stockDeltaChip(String label, Color color, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(8)),
      child: Text(label,
          style: GoogleFonts.montserrat(
              fontSize: 11, fontWeight: FontWeight.w700, color: color)),
    );
  }

  void _showEggStockDetailSheet(BuildContext context, AppLocalizations l10n,
      EggStock stock, List<EggStockLog> logs) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          height: MediaQuery.of(context).size.height * 0.85,
          decoration: BoxDecoration(
            color: isDark
                ? Colors.black.withOpacity(0.85)
                : Colors.white.withOpacity(0.95),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
            border: Border.all(color: isDark ? Colors.white10 : Colors.black12),
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : Colors.black12,
                      borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  children: [
                    Text(
                      l10n.languageCode == 'id' ? 'Detail Stok' : 'Stock Details',
                      style: GoogleFonts.montserrat(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white : Colors.black87),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => _showStockAdjustDialog(context, l10n, stock),
                      icon: const Icon(Icons.add_circle_outline_rounded,
                          color: AppColors.limeGreen),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              // Summary stats
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  children: [
                    _stockStatBox(
                        l10n.languageCode == 'id' ? 'Sekarang' : 'Current',
                        NumberFormat.decimalPattern('id').format(stock.totalEggs),
                        AppColors.limeGreen),
                    const SizedBox(width: 12),
                    _stockStatBox(
                        l10n.languageCode == 'id' ? 'Log' : 'Entries',
                        '${logs.length}',
                        AppColors.accentPurple),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  itemCount: logs.length,
                  itemBuilder: (context, index) {
                    final log = logs[index];
                    final isIn = log.amount > 0;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.02),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                                color: (isIn ? AppColors.limeGreen : AppColors.accentPurple).withOpacity(0.1),
                                shape: BoxShape.circle),
                            child: Icon(
                                isIn ? Icons.south_west_rounded : Icons.north_east_rounded,
                                size: 16,
                                color: isIn ? AppColors.limeGreen : AppColors.accentPurple),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(log.reason,
                                    style: GoogleFonts.montserrat(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: isDark ? Colors.white : Colors.black87)),
                                Text(DateFormat('dd MMM yyyy, HH:mm').format(log.timestamp),
                                    style: GoogleFonts.montserrat(
                                        fontSize: 11, color: isDark ? Colors.white38 : Colors.black38)),
                              ],
                            ),
                          ),
                          Text(
                            '${isIn ? '+' : '-'}${NumberFormat.decimalPattern('id').format(log.amount.abs())}',
                            style: GoogleFonts.montserrat(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: isIn ? AppColors.limeGreen : AppColors.accentPurple),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stockStatBox(String label, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withOpacity(0.1))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: GoogleFonts.montserrat(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: color,
                    letterSpacing: 1.0)),
            const SizedBox(height: 4),
            Text(value,
                style: GoogleFonts.montserrat(
                    fontSize: 20, fontWeight: FontWeight.w800, color: color)),
          ],
        ),
      ),
    );
  }

  void _showStockAdjustDialog(BuildContext context, AppLocalizations l10n, EggStock stock) {
    showDialog(
      context: context,
      builder: (context) => EggStockAdjustmentDialog(
        currentStock: stock.totalEggs.toDouble(),
        onAdjust: (val, reason) {
          final delta = val.toInt() - stock.totalEggs;
          if (delta == 0) return;
          ref.read(eggStockRepositoryProvider).updateStock(
            delta,
            reason,
            delta > 0 ? 'IN' : 'OUT',
          );
        },
      ),
    );
  }

  Widget _buildInvoiceSummaryCard(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final invoicesAsync = ref.watch(invoicesProvider);
    final invoices = invoicesAsync.value ?? [];

    final unpaid = invoices.where((i) => i.effectiveStatus == InvoiceStatus.unpaid).toList();
    final overdue = invoices.where((i) => i.effectiveStatus == InvoiceStatus.overdue).toList();
    final paid = invoices.where((i) => i.effectiveStatus == InvoiceStatus.paid).toList();
    
    final totalUnpaidAmount = unpaid.fold(0.0, (s, i) => s + i.total) + 
                            overdue.fold(0.0, (s, i) => s + i.total);

    final currFmt = NumberFormat.currency(symbol: 'Rp ', decimalDigits: 0, locale: 'id_ID');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.3 : 0.05),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.eggOrange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.receipt_long_rounded, color: AppColors.eggOrange, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.languageCode == 'id' ? 'Ringkasan Invoice' : 'Invoice Summary',
                      style: GoogleFonts.montserrat(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: theme.textTheme.titleMedium?.color,
                      ),
                    ),
                    Text(
                      l10n.languageCode == 'id' ? 'Kelola tagihan pelanggan' : 'Manage your customer billing',
                      style: GoogleFonts.montserrat(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: theme.textTheme.bodySmall?.color?.withOpacity(0.5),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const InvoiceScreen()),
                  );
                },
                icon: const Icon(Icons.add_circle_outline_rounded, color: AppColors.limeGreen),
              ),
            ],
          ),
          const SizedBox(height: 24),
          GestureDetector(
             onTap: () => _showInvoiceDetailSheet(context, l10n, invoices, unpaid, overdue, paid, totalUnpaidAmount),
             child: Row(
              children: [
                _buildInvoiceStat(
                  context: context,
                  label: l10n.languageCode == 'id' ? 'TERLAMBAT' : 'OVERDUE',
                  value: '${overdue.length}',
                  color: AppColors.error,
                  isDark: isDark,
                ),
                const SizedBox(width: 12),
                _buildInvoiceStat(
                  context: context,
                  label: l10n.languageCode == 'id' ? 'BELUM BAYAR' : 'UNPAID',
                  value: '${unpaid.length}',
                  color: AppColors.eggOrange,
                  isDark: isDark,
                ),
                const SizedBox(width: 12),
                _buildInvoiceStat(
                  context: context,
                  label: l10n.languageCode == 'id' ? 'LUNAS' : 'PAID',
                  value: '${paid.length}',
                  color: AppColors.limeGreen,
                  isDark: isDark,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            decoration: BoxDecoration(
              color: AppColors.limeGreen.withOpacity(0.05),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Text(
                  l10n.languageCode == 'id' ? 'Total Tagihan:' : 'Total Due:',
                  style: GoogleFonts.montserrat(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: isDark ? Colors.white60 : Colors.black54,
                  ),
                ),
                const Spacer(),
                Text(
                  currFmt.format(totalUnpaidAmount),
                  style: GoogleFonts.montserrat(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.limeGreen,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInvoiceStat({
    required BuildContext context,
    required String label,
    required String value,
    required Color color,
    required bool isDark,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withOpacity(0.03) : Colors.black.withOpacity(0.02),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.1)),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: GoogleFonts.montserrat(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: GoogleFonts.montserrat(
                fontSize: 8,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
                color: color.withOpacity(0.6),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showInvoiceDetailSheet(
    BuildContext context,
    AppLocalizations l10n,
    List<Invoice> invoices,
    List<Invoice> unpaid,
    List<Invoice> overdue,
    List<Invoice> paid,
    double totalUnpaidAmount,
  ) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final currFmt = NumberFormat.currency(symbol: 'Rp ', decimalDigits: 0, locale: 'id_ID');

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: DraggableScrollableSheet(
          initialChildSize: 0.75,
          maxChildSize: 0.95,
          minChildSize: 0.5,
          builder: (_, scrollController) => Container(
            decoration: BoxDecoration(
              color: isDark ? Colors.black.withOpacity(0.85) : Colors.white.withOpacity(0.95),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
              border: Border.all(color: isDark ? Colors.white10 : Colors.black12),
            ),
            child: ListView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 40),
              children: [
                Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)))),
                const SizedBox(height: 24),
                Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back_ios_new_rounded, 
                        size: 20, color: AppColors.limeGreen),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      l10n.languageCode == 'id' ? 'Detail Invoice' : 'Invoice Details',
                      style: GoogleFonts.montserrat(fontSize: 22, fontWeight: FontWeight.w800),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(color: AppColors.limeGreen.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
                      child: Text('${invoices.length} TOTAL', style: GoogleFonts.montserrat(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.limeGreen)),
                    ),
                  ],
                ),
                const SizedBox(height: 32),
                
                if (overdue.isNotEmpty) ...[
                  _sectionLabel(l10n.languageCode == 'id' ? 'TERLAMBAT' : 'OVERDUE', AppColors.accentPurple),
                  ...overdue.map((inv) => _invoiceTile(context, inv, currFmt, AppColors.accentPurple)),
                  const SizedBox(height: 24),
                ],
                
                if (unpaid.isNotEmpty) ...[
                  _sectionLabel(l10n.languageCode == 'id' ? 'BELUM DIBAYAR' : 'UNPAID', AppColors.eggOrange),
                  ...unpaid.map((inv) => _invoiceTile(context, inv, currFmt, AppColors.eggOrange)),
                  const SizedBox(height: 24),
                ],

                if (paid.isNotEmpty) ...[
                  _sectionLabel(l10n.languageCode == 'id' ? 'BARU LUNAS' : 'RECENTLY PAID', AppColors.limeGreen),
                  ...paid.take(5).map((inv) => _invoiceTile(context, inv, currFmt, AppColors.limeGreen)),
                ],

                if (invoices.isEmpty)
                  Center(child: Padding(padding: const EdgeInsets.symmetric(vertical: 80), child: Text(l10n.languageCode == 'id' ? 'Belum ada data' : 'No data yet'))),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionLabel(String label, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(label, style: GoogleFonts.montserrat(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.5, color: color.withOpacity(0.7))),
    );
  }

  Widget _invoiceTile(BuildContext context, Invoice inv, NumberFormat fmt, Color color) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withOpacity(0.04) : Colors.black.withOpacity(0.02),
        borderRadius: BorderRadius.circular(16),
        border: Border(left: BorderSide(color: color, width: 4)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(inv.buyerName, style: GoogleFonts.montserrat(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('#${inv.invoiceNumber} • ${DateFormat('dd MMM').format(inv.dueDate)}', 
                  style: GoogleFonts.montserrat(fontSize: 11, fontWeight: FontWeight.w500, color: Colors.white38)),
              ],
            ),
          ),
          Text(fmt.format(inv.total), style: GoogleFonts.montserrat(fontSize: 15, fontWeight: FontWeight.w800, color: color)),
        ],
      ),
    );
  }

  void _openFinancialScreen(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.9,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (_, controller) {
          return const FinancialReportScreen();
        },
      ),
    );
  }


  // ─────────────────────────────────────────────────────────
  // 5. Export Section
  // ─────────────────────────────────────────────────────────
  Widget _buildExportSection(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.25 : 0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primaryGreen.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.description_outlined,
                    color: AppColors.primaryGreen, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.t('exportReport'),
                  style: GoogleFonts.montserrat(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: theme.textTheme.titleMedium?.color,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            l10n.t('exportDesc'),
            style: GoogleFonts.montserrat(
              fontSize: 12,
              fontWeight: FontWeight.w300,
              letterSpacing: -0.2,
              color: theme.textTheme.bodySmall?.color?.withOpacity(0.6),
            ),
          ),
          const SizedBox(height: 16),
          // Date Range Selector
          Text(
            'REPORT TIMESPAN',
            style: GoogleFonts.montserrat(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.2,
              color: theme.textTheme.bodySmall?.color?.withOpacity(0.4),
            ),
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: () async {
              final range = await showDateRangePicker(
                context: context,
                firstDate: DateTime(2020),
                lastDate: DateTime.now(),
                initialDateRange: DateTimeRange(start: _exportStart, end: _exportEnd),
                builder: (context, child) {
                  return Theme(
                    data: theme.copyWith(
                      colorScheme: theme.colorScheme.copyWith(
                        primary: AppColors.primaryGreen,
                        onPrimary: Colors.black,
                      ),
                    ),
                    child: child!,
                  );
                },
              );
              if (range != null) {
                setState(() {
                  _exportStart = range.start;
                  _exportEnd = range.end;
                });
                _loadPreviewData();
              }
            },
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: theme.brightness == Brightness.dark
                    ? Colors.white.withOpacity(0.05)
                    : Colors.grey[100],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.calendar_today_rounded,
                      size: 16, color: AppColors.primaryGreen),
                  const SizedBox(width: 12),
                  Text(
                    '${DateFormat('dd MMM yyyy').format(_exportStart)} – ${DateFormat('dd MMM yyyy').format(_exportEnd)}',
                    style: GoogleFonts.montserrat(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const Spacer(),
                  const Icon(Icons.edit_rounded, size: 14, color: AppColors.textMedium),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          // Preview table
          if (_isLoadingPreview)
            const Center(
                child: Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(strokeWidth: 2),
            ))
          else if (_previewLogs.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 20),
              decoration: BoxDecoration(
                color: theme.brightness == Brightness.dark
                    ? Colors.white.withOpacity(0.03)
                    : Colors.grey[50],
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.description_rounded,
                    size: 48,
                    color: AppColors.limeGreen.withOpacity(0.8),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Ready to Export',
                    style: GoogleFonts.montserrat(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      letterSpacing: -0.2,
                      color: theme.textTheme.titleMedium?.color,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${_previewLogs.length} ${l10n.t('logEntries')} will be included',
                    style: GoogleFonts.montserrat(
                      fontSize: 13,
                      fontWeight: FontWeight.w300,
                      letterSpacing: -0.2,
                      color: theme.textTheme.bodySmall?.color?.withOpacity(0.6),
                    ),
                  ),
                  const SizedBox(height: 20),
                  // New Preview List
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: theme.scaffoldBackgroundColor.withOpacity(0.5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        ..._previewLogs.take(5).map((log) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    DateFormat('dd MMM').format(log.date),
                                    style: GoogleFonts.montserrat(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  flex: 3,
                                  child: Text(
                                    '${AppFormatters.formatNumber(log.totalEggs)} eggs',
                                    textAlign: TextAlign.right,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.montserrat(fontSize: 12),
                                  ),
                                ),
                                if (log.feedKg != null) ...[
                                  const SizedBox(width: 8),
                                  Expanded(
                                    flex: 3,
                                    child: Text(
                                      '${AppFormatters.formatNumber(log.feedKg!)}kg feed',
                                      textAlign: TextAlign.right,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.montserrat(
                                          fontSize: 11,
                                          color: AppColors.limeGreen),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        }),
                        if (_previewLogs.length > 5)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              '+ ${_previewLogs.length - 5} more entries...',
                              style: GoogleFonts.montserrat(
                                fontSize: 10,
                                fontStyle: FontStyle.italic,
                                color: theme.textTheme.bodySmall?.color
                                    ?.withOpacity(0.4),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 16),
          // Export button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _handleExport,
              icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
              label: Text(
                l10n.t('exportToPdf'),
                style: GoogleFonts.montserrat(
                  fontWeight: FontWeight.w400,
                  letterSpacing: -0.2,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryGreen,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                elevation: 0,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeedStockCard(
      BuildContext context, AppLocalizations l10n, List<Cage> cages) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final feedStockAsync = ref.watch(feedStockProvider);

    // Calculate total daily target
    int totalBirds = cages.fold(0, (acc, cage) => acc + cage.totalBirds);
    double totalTargetGrams = cages.fold(0.0,
        (acc, cage) => acc + (cage.totalBirds * cage.dailyFeedTargetGrams));
    double avgTargetGrams =
        totalBirds > 0 ? totalTargetGrams / totalBirds : 120.0;

    // For translation context if needed
    final isId = Localizations.localeOf(context).languageCode == 'id';
    final infoText = isId
        ? 'Stok pakan otomatis berkurang sesuai estimasi harian.'
        : 'Feed stock is automatically deducted based on daily estimates.';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.25 : 0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: feedStockAsync.when(
        data: (stock) {
          final isLowStock = stock.currentStockKg < 50.0;
          return InkWell(
            onTap: () {
              showDialog(
                context: context,
                builder: (context) => const ManualAdjustmentDialog(),
              );
            },
            borderRadius: BorderRadius.circular(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.accentPurple.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.inventory_2_outlined,
                                color: AppColors.accentPurple, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Flexible(
                            child: Text(
                              'Feed Stock',
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.montserrat(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: theme.textTheme.titleMedium?.color,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          onPressed: () {
                            showDialog(
                              context: context,
                              barrierColor: Colors.black.withOpacity(0.6),
                              builder: (context) {
                                final isDarkInner = theme.brightness == Brightness.dark;
                                return BackdropFilter(
                                  filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                                  child: Dialog(
                                    backgroundColor: Colors.transparent,
                                    child: Container(
                                      padding: const EdgeInsets.all(24),
                                      decoration: BoxDecoration(
                                        color: isDarkInner
                                            ? Colors.black.withOpacity(0.7)
                                            : Colors.white.withOpacity(0.85),
                                        borderRadius: BorderRadius.circular(28),
                                        border: Border.all(
                                          color: isDarkInner
                                              ? Colors.white.withOpacity(0.10)
                                              : Colors.black.withOpacity(0.06),
                                        ),
                                      ),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Row(
                                            children: [
                                              const Icon(Icons.info_outline,
                                                  color: AppColors.limeGreen),
                                              const SizedBox(width: 8),
                                              Text(
                                                'Info',
                                                style: GoogleFonts.montserrat(
                                                  fontSize: 18,
                                                  fontWeight: FontWeight.w600,
                                                  color: theme.textTheme.titleMedium?.color,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 16),
                                          Text(
                                            infoText,
                                            style: GoogleFonts.montserrat(
                                              fontSize: 14,
                                              color: theme.textTheme.bodySmall?.color?.withOpacity(0.7),
                                            ),
                                          ),
                                          const SizedBox(height: 24),
                                          SizedBox(
                                            width: double.infinity,
                                            child: ElevatedButton(
                                              onPressed: () => Navigator.pop(context),
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: AppColors.limeGreen,
                                                foregroundColor: Colors.black,
                                                shape: RoundedRectangleBorder(
                                                    borderRadius: BorderRadius.circular(12)),
                                                elevation: 0,
                                                padding: const EdgeInsets.symmetric(vertical: 12),
                                              ),
                                              child: Text(
                                                'OK',
                                                style: GoogleFonts.montserrat(fontWeight: FontWeight.bold),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                          icon: const Icon(Icons.info_outline,
                              size: 22, color: Colors.grey),
                        ),
                        const SizedBox(width: 12),
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          onPressed: () {
                            showGeneralDialog(
                              context: context,
                              barrierLabel: "Feed History",
                              barrierDismissible: true,
                              barrierColor: Colors.black54,
                              transitionDuration:
                                  const Duration(milliseconds: 300),
                              pageBuilder: (context, anim1, anim2) =>
                                  const FeedHistoryOverlay(),
                              transitionBuilder:
                                  (context, anim1, anim2, child) {
                                return FadeTransition(
                                    opacity: anim1, child: child);
                              },
                            );
                          },
                          icon: const Icon(Icons.history_rounded,
                              size: 22, color: Colors.grey),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${stock.currentStockKg.toStringAsFixed(1)} kg',
                    style: GoogleFonts.montserrat(
                      fontSize: 36,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.0,
                      color: isLowStock
                          ? AppColors.error
                          : theme.textTheme.titleLarge?.color,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        'Tap to edit the feed stock',
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.montserrat(
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                          color: theme.textTheme.bodySmall?.color
                              ?.withOpacity(0.5),
                        ),
                      ),
                    ),
                    const Icon(Icons.chevron_right,
                        size: 16, color: Colors.grey),
                  ],
                ),
                if (totalBirds > 0) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: (isDark ? Colors.white : Colors.black)
                          .withOpacity(0.03),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Est. Daily Formatted',
                          style: GoogleFonts.montserrat(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: theme.textTheme.bodySmall?.color
                                ?.withOpacity(0.6),
                          ),
                        ),
                        Text(
                          "${(totalBirds * avgTargetGrams / 1000).toStringAsFixed(1)} kg/day",
                          style: GoogleFonts.montserrat(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: isLowStock
                                ? AppColors.error
                                : AppColors.limeGreen,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Text('Error loading stock: $e'),
      ),
    );
  }


  // ─────────────────────────────────────────────────────────
  // Egg Price Cards Section
  // ─────────────────────────────────────────────────────────
  Widget _buildEggPriceSection(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardsAsync = ref.watch(eggPriceCardsProvider);

    return cardsAsync.when(
      data: (cards) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  l10n.t('thisDay'),
                  style: GoogleFonts.montserrat(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                if (cards.length < 4)
                  TextButton.icon(
                    onPressed: () => _showEditCardDialog(context, null),
                    icon: const Icon(Icons.add, size: 16),
                    label: Text(
                      'Price',
                      style: GoogleFonts.montserrat(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.limeGreen,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (cards.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkCard : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border:
                      Border.all(color: theme.dividerColor.withOpacity(0.06)),
                ),
                child: Center(
                  child: Text(
                    'No egg prices set. Tap + Price to add one.',
                    style: GoogleFonts.montserrat(
                      fontSize: 13,
                      color: theme.textTheme.bodySmall?.color?.withOpacity(0.6),
                    ),
                  ),
                ),
              )
            else
              _buildResponsiveCardsGrid(context, cards),
          ],
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Text('Error: $e'),
    );
  }

  Widget _buildResponsiveCardsGrid(
      BuildContext context, List<EggPriceCard> cards) {
    if (cards.length == 1) {
      return _eggPriceCardRaw(context, cards[0], isFullWidth: true);
    } else if (cards.length == 2) {
      return Row(
        children: [
          Expanded(child: _eggPriceCardRaw(context, cards[0])),
          const SizedBox(width: 12),
          Expanded(child: _eggPriceCardRaw(context, cards[1])),
        ],
      );
    } else if (cards.length == 3) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: _eggPriceCardRaw(context, cards[0])),
              const SizedBox(width: 12),
              Expanded(child: _eggPriceCardRaw(context, cards[1])),
            ],
          ),
          const SizedBox(height: 12),
          _eggPriceCardRaw(context, cards[2], isFullWidth: true),
        ],
      );
    } else {
      // 4 cards
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: _eggPriceCardRaw(context, cards[0])),
              const SizedBox(width: 12),
              Expanded(child: _eggPriceCardRaw(context, cards[1])),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _eggPriceCardRaw(context, cards[2])),
              const SizedBox(width: 12),
              Expanded(child: _eggPriceCardRaw(context, cards[3])),
            ],
          ),
        ],
      );
    }
  }

  Widget _eggPriceCardRaw(BuildContext context, EggPriceCard card,
      {bool isFullWidth = false}) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return InkWell(
      onTap: () => _showEditCardDialog(context, card),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: isFullWidth ? double.infinity : null,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(isDark ? 0.2 : 0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  card.label.isNotEmpty ? card.label.toUpperCase() : 'GRADE',
                  style: GoogleFonts.montserrat(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: theme.textTheme.bodySmall?.color?.withOpacity(0.6),
                    letterSpacing: 0.5,
                  ),
                ),
                Icon(Icons.edit,
                    size: 14,
                    color: theme.textTheme.bodySmall?.color?.withOpacity(0.3)),
              ],
            ),
            const SizedBox(height: 12),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                NumberFormat.currency(
                  symbol: 'Rp',
                  decimalDigits: 0,
                  locale: 'id_ID',
                ).format(card.pricePerKg),
                style: GoogleFonts.montserrat(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                  color: AppColors.limeGreen,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '/kg',
              style: GoogleFonts.montserrat(
                fontSize: 10,
                color: theme.textTheme.bodySmall?.color?.withOpacity(0.4),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditCardDialog(BuildContext context, EggPriceCard? cardToEdit) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.7),
      builder: (_) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: EggPriceCardDialog(
          existingCard: cardToEdit,
          onSaved: () {
            ref.invalidate(eggPriceCardsProvider);
            ref.invalidate(financialReportProvider);
          },
        ),
      ),
    );
  }


  // ─────────────────────────────────────────────────────────
  // Total Population Card
  // ─────────────────────────────────────────────────────────
  Widget _buildTotalPopulationCard(BuildContext context, AppLocalizations l10n,
      List<EggLog> logs, List<Cage> cages) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final totalAlive = cages.fold(0, (acc, c) => acc + c.totalBirds);
    final totalDied = logs.fold(0, (acc, l) => acc + l.mortalityCount);
    final totalCulled = logs.fold(0, (acc, l) => acc + l.cullCount);

    return GestureDetector(
      onTap: () => showDialog(
        context: context,
        barrierColor: Colors.transparent,
        builder: (_) => const BarnManagementScreen(),
      ),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(isDark ? 0.25 : 0.05),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.limeGreen.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.pets_rounded,
                      color: AppColors.limeGreen, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.languageCode == 'id'
                        ? 'Total Populasi'
                        : 'Total Population',
                    style: GoogleFonts.montserrat(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: theme.textTheme.titleMedium?.color,
                    ),
                  ),
                ),
                Icon(Icons.chevron_right_rounded,
                    color: theme.textTheme.bodySmall?.color?.withOpacity(0.3),
                    size: 22),
              ],
            ),
            const SizedBox(height: 24),
            // Big number & Active Barns Badge
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    AppFormatters.formatNumber(totalAlive),
                    style: GoogleFonts.montserrat(
                      fontSize: 36,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.0,
                      color: theme.textTheme.titleLarge?.color,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.limeGreen.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                          color: AppColors.limeGreen.withOpacity(0.2)),
                    ),
                    child: Text(
                      '${cages.length} ${l10n.languageCode == 'id' ? 'Kandang' : 'Barns'}',
                      style: GoogleFonts.montserrat(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: AppColors.limeGreen,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              l10n.languageCode == 'id' ? 'ekor hidup' : 'alive birds',
              style: GoogleFonts.montserrat(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: theme.textTheme.bodySmall?.color?.withOpacity(0.5),
              ),
            ),
            const SizedBox(height: 20),
            // Stats Row
            Row(
              children: [
                Expanded(
                  child: _popStatBox(
                    context,
                    icon: Icons.heart_broken_rounded,
                    color: const Color(0xFFEF5350),
                    label: l10n.languageCode == 'id' ? 'Mati' : 'Died',
                    value: AppFormatters.formatNumber(totalDied),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _popStatBox(
                    context,
                    icon: Icons.remove_circle_outline_rounded,
                    color: AppColors.warmOrange,
                    label: l10n.languageCode == 'id' ? 'Afkir' : 'Culled',
                    value: AppFormatters.formatNumber(totalCulled),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _popStatBox(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String label,
    required String value,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withOpacity(0.04)
            : Colors.white.withOpacity(0.7),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: color.withOpacity(isDark ? 0.15 : 0.2),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: GoogleFonts.montserrat(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: theme.textTheme.titleMedium?.color,
                ),
              ),
              Text(
                label,
                style: GoogleFonts.montserrat(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: theme.textTheme.bodySmall?.color?.withOpacity(0.5),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showFcrInfoDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: AlertDialog(
            backgroundColor: isDark ? AppColors.darkCard.withOpacity(0.9) : Colors.white.withOpacity(0.9),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            title: Row(
              children: [
                const Icon(Icons.info_outline_rounded, color: AppColors.accentPurple),
                const SizedBox(width: 12),
                Text(
                  'What is FCR?',
                  style: GoogleFonts.montserrat(
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Feed Conversion Ratio (FCR) is a measure of an animal\'s efficiency in converting feed mass into the desired output.',
                    style: GoogleFonts.montserrat(
                      fontSize: 14,
                      height: 1.5,
                      color: isDark ? Colors.white70 : Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'How we calculate it:',
                    style: GoogleFonts.montserrat(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                      color: AppColors.accentPurple,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _infoItem(
                    isDark,
                    title: 'Chicken Layers',
                    desc: 'Total Feed (kg) / Total Egg Weight (kg). If weight isn\'t logged, we use an average estimation of 62g per egg.',
                  ),
                  const SizedBox(height: 12),
                  _infoItem(
                    isDark,
                    title: 'Ducks',
                    desc: 'Total Feed (kg) / Total Egg Count (butir). Efficiency is measured per egg produced.',
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.limeGreen.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Lower FCR means better efficiency!',
                      style: GoogleFonts.montserrat(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.darkGreen,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  'GOT IT',
                  style: GoogleFonts.montserrat(
                    fontWeight: FontWeight.bold,
                    color: AppColors.limeGreen,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _infoItem(bool isDark, {required String title, required String desc}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GoogleFonts.montserrat(
            fontWeight: FontWeight.bold,
            fontSize: 13,
            color: isDark ? Colors.white : Colors.black,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          desc,
          style: GoogleFonts.montserrat(
            fontSize: 13,
            height: 1.4,
            color: isDark ? Colors.white54 : Colors.black54,
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────
// Egg Price Card Edit Dialog
// ─────────────────────────────────────────────────────────

