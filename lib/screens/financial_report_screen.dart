import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../app_colors.dart';
import '../providers/financial_report_provider.dart';
import '../l10n/app_localizations.dart';
import '../providers/app_state_provider.dart';

class FinancialReportScreen extends ConsumerStatefulWidget {
  const FinancialReportScreen({super.key});

  @override
  ConsumerState<FinancialReportScreen> createState() =>
      _FinancialReportScreenState();
}

class _FinancialReportScreenState extends ConsumerState<FinancialReportScreen> {
  final _currencyFmt = NumberFormat.currency(
    symbol: 'Rp ',
    decimalDigits: 0,
    locale: 'id_ID',
  );

  String _fmt(double v) => _currencyFmt.format(v);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final timeframe = ref.watch(financialTimeframeProvider);
    final reportAsync = ref.watch(financialReportProvider);
    final appProvider = ref.watch(appStateProvider);
    final l10n = AppLocalizations(appProvider.locale.languageCode);

    return Container(
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Drag handle ────────────────────────────────────────
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: theme.dividerColor.withOpacity(0.3),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 20),

          // ── Header ─────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    gradient: AppColors.limeGradient,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.account_balance_wallet_rounded,
                      color: Colors.black, size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.t('financialReport'),
                        style: GoogleFonts.montserrat(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.5,
                          color: theme.textTheme.titleLarge?.color,
                        ),
                      ),
                      Text(
                        l10n.t('financialSubtitle'),
                        style: GoogleFonts.montserrat(
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                          color: theme.textTheme.bodySmall?.color
                              ?.withOpacity(0.5),
                        ),
                      ),
                    ],
                  ),
                ),
                // Edit costs button
                IconButton(
                  tooltip: l10n.t('editCosts'),
                  icon: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.accentPurple.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.tune_rounded,
                        color: AppColors.accentPurple, size: 18),
                  ),
                  onPressed: () => _showEditCostsDialog(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // ── Period Toggle ───────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withOpacity(0.05)
                    : Colors.black.withOpacity(0.04),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: FinancialTimeframe.values.map((tf) {
                  final isSelected = timeframe == tf;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () => ref
                          .read(financialTimeframeProvider.notifier)
                          .state = tf,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.limeGreen
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _tfLabel(tf, l10n),
                          textAlign: TextAlign.center,
                          style: GoogleFonts.montserrat(
                            fontSize: 12,
                            fontWeight:
                                isSelected ? FontWeight.w700 : FontWeight.w400,
                            color: isSelected
                                ? Colors.black
                                : theme.textTheme.bodySmall?.color
                                    ?.withOpacity(0.6),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 20),

          // ── Scrollable content ──────────────────────────────────
          Flexible(
            child: reportAsync.when(
              loading: () => const Center(
                  child: Padding(
                padding: EdgeInsets.all(40),
                child: CircularProgressIndicator(color: AppColors.limeGreen),
              )),
              error: (e, _) => Center(child: Text('${l10n.t('error')}: $e')),
              data: (data) => _buildContent(context, data, isDark, theme, l10n),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildContent(BuildContext context, FinancialReportData data,
      bool isDark, ThemeData theme, AppLocalizations l10n) {
    final profit = data.netProfit;
    final isProfit = profit >= 0;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── 4 summary stat cards ─────────────────────────────────
          Row(
            children: [
              Expanded(
                child: _statCard(
                  context,
                  icon: Icons.trending_up_rounded,
                  iconBg: AppColors.limeGreen.withOpacity(0.12),
                  iconColor: AppColors.limeGreen,
                  label: l10n.t('revenue'),
                  value: _fmt(data.totalRevenue),
                  isDark: isDark,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _statCard(
                  context,
                  icon: Icons.rice_bowl_rounded,
                  iconBg: AppColors.accentPurple.withOpacity(0.12),
                  iconColor: AppColors.accentPurple,
                  label: l10n.t('feedCost'),
                  value: _fmt(data.totalFeedCost),
                  isDark: isDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _statCard(
                  context,
                  icon: isProfit
                      ? Icons.savings_rounded
                      : Icons.money_off_rounded,
                  iconBg: (isProfit ? AppColors.limeGreen : AppColors.accentPurple)
                      .withOpacity(0.12),
                  iconColor: isProfit ? AppColors.limeGreen : AppColors.accentPurple,
                  label: l10n.t('netProfitLabel'),
                  value: _fmt(profit),
                  valueColor: isProfit ? AppColors.limeGreen : AppColors.accentPurple,
                  isDark: isDark,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _statCard(
                  context,
                  icon: Icons.donut_large_rounded,
                  iconBg: AppColors.eggOrange.withOpacity(0.12),
                  iconColor: AppColors.eggOrange,
                  label: l10n.t('profitMargin'),
                  value: '${data.profitMargin.toStringAsFixed(1)}%',
                  valueColor: data.profitMargin >= 0
                      ? AppColors.limeGreen
                      : AppColors.accentPurple,
                  isDark: isDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // ── Other costs note ─────────────────────────────────────
          if (data.totalOtherCost > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 4),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded,
                      size: 14,
                      color:
                          theme.textTheme.bodySmall?.color?.withOpacity(0.4)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Incl. other costs: ${_fmt(data.totalOtherCost)}',
                      style: GoogleFonts.montserrat(
                        fontSize: 11,
                        color:
                            theme.textTheme.bodySmall?.color?.withOpacity(0.4),
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // ── Feed price hint ──────────────────────────────────────
          if (data.feedPricePerKg == 0)
            GestureDetector(
              onTap: () => _showEditCostsDialog(context),
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 12),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.accentPurple.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                      color: AppColors.accentPurple.withOpacity(0.2)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.lightbulb_outline_rounded,
                        color: AppColors.accentPurple, size: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Set feed price per kg to see cost analysis. Tap the ⚙ icon above.',
                        style: GoogleFonts.montserrat(
                          fontSize: 12,
                          color: AppColors.accentPurple,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          const SizedBox(height: 20),

          // ── Breakdown header ─────────────────────────────────────
          Text(
            'Breakdown',
            style: GoogleFonts.montserrat(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: theme.textTheme.titleMedium?.color,
            ),
          ),
          const SizedBox(height: 12),

          // ── Breakdown list ───────────────────────────────────────
          if (data.breakdown.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'No data available for this period.',
                  style: GoogleFonts.montserrat(
                    fontSize: 13,
                    color: theme.textTheme.bodySmall?.color?.withOpacity(0.4),
                  ),
                ),
              ),
            )
          else
            ...data.breakdown.asMap().entries.map((entry) {
              return _buildBreakdownRow(context, entry.value, isDark, theme,
                  isLast: entry.key == data.breakdown.length - 1);
            }),

          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _statCard(
    BuildContext context, {
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String label,
    required String value,
    Color? valueColor,
    required bool isDark,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1E2C00), Color(0xFF111A00)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.07)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: iconColor.withOpacity(0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 16),
          ),
          const SizedBox(height: 12),
          Text(
            label.toUpperCase(),
            style: GoogleFonts.montserrat(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: Colors.white38,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: GoogleFonts.montserrat(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
                color: valueColor ?? Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBreakdownRow(
      BuildContext context, PeriodicEntry entry, bool isDark, ThemeData theme,
      {bool isLast = false}) {
    final profit = entry.netProfit;
    final isPositive = profit >= 0;

    return Container(
      margin: EdgeInsets.only(bottom: isLast ? 0 : 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withOpacity(0.04)
            : Colors.black.withOpacity(0.02),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? Colors.white.withOpacity(0.06)
              : Colors.black.withOpacity(0.04),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                entry.label,
                style: GoogleFonts.montserrat(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: theme.textTheme.titleSmall?.color,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: (isPositive ? AppColors.limeGreen : AppColors.accentPurple)
                      .withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${isPositive ? '+' : ''}${_fmt(profit)}',
                  style: GoogleFonts.montserrat(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: isPositive ? AppColors.limeGreen : AppColors.accentPurple,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _miniStat('Revenue', entry.revenue, AppColors.limeGreen),
              const SizedBox(width: 12),
              _miniStat('Feed Cost', entry.feedCost, AppColors.accentPurple),
            ],
          ),
        ],
      ),
    );
  }

  Widget _miniStat(String label, double value, Color color) {
    return Expanded(
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.montserrat(
                    fontSize: 10,
                    color: Colors.grey,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _currencyFmt.format(value),
                    style: GoogleFonts.montserrat(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _tfLabel(FinancialTimeframe tf, AppLocalizations l10n) {
    switch (tf) {
      case FinancialTimeframe.day:
        return l10n.t('daily');
      case FinancialTimeframe.week:
        return l10n.t('weekly');
      case FinancialTimeframe.month:
        return l10n.t('monthlyLabel');
      case FinancialTimeframe.year:
        return l10n.t('yearlyLabel');
    }
  }

  void _showEditCostsDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.7),
      builder: (_) => _EditCostsDialog(
        onSaved: () {
          ref.invalidate(financialReportProvider);
          ref.invalidate(financialSettingsProvider);
        },
      ),
    );
  }
}

// ─── Edit Costs Dialog ────────────────────────────────────────────────────────

class _EditCostsDialog extends ConsumerStatefulWidget {
  final VoidCallback onSaved;
  const _EditCostsDialog({required this.onSaved});

  @override
  ConsumerState<_EditCostsDialog> createState() => _EditCostsDialogState();
}

class _EditCostsDialogState extends ConsumerState<_EditCostsDialog> {
  final _feedCtrl = TextEditingController();
  final List<Map<String, dynamic>> _customCosts = [];
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final settings = await ref.read(financialSettingsProvider.future);
    final appProvider = ref.read(appStateProvider);
    final l10n = AppLocalizations(appProvider.locale.languageCode);

    if (!mounted) return;
    setState(() {
      _feedCtrl.text = settings.feedPricePerKg > 0
          ? settings.feedPricePerKg.toStringAsFixed(0)
          : '';
      _customCosts.clear();
      // Migrate base otherCostsPerMonth to custom list if non-zero
      if (settings.otherCostsPerMonth > 0) {
        _customCosts.add({
          'labelCtrl': TextEditingController(text: l10n.t('otherCosts')),
          'amountCtrl': TextEditingController(
              text: settings.otherCostsPerMonth.toStringAsFixed(0)),
        });
      }

      for (final c in settings.customCosts) {
        _customCosts.add({
          'labelCtrl': TextEditingController(text: c.label),
          'amountCtrl': TextEditingController(
              text: c.amount > 0 ? c.amount.toStringAsFixed(0) : ''),
        });
      }

      _loading = false;
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);

    final customEntries = _customCosts.where((c) {
      final lbl = (c['labelCtrl'] as TextEditingController).text.trim();
      final amt =
          double.tryParse((c['amountCtrl'] as TextEditingController).text) ?? 0;
      return lbl.isNotEmpty && amt > 0;
    }).map((c) {
      final lbl = (c['labelCtrl'] as TextEditingController).text.trim();
      final amt =
          double.tryParse((c['amountCtrl'] as TextEditingController).text) ?? 0;
      return CustomCostEntry(label: lbl, amount: amt);
    }).toList();

    final settings = FinancialSettings(
      feedPricePerKg: double.tryParse(_feedCtrl.text) ?? 0,
      feedCostPerMonth: 0,
      otherCostsPerMonth: 0,
      customCosts: customEntries,
    );
    await saveFinancialSettings(settings);
    widget.onSaved();
    if (mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    _feedCtrl.dispose();
    for (final c in _customCosts) {
      (c['labelCtrl'] as TextEditingController).dispose();
      (c['amountCtrl'] as TextEditingController).dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appProvider = ref.watch(appStateProvider);
    final l10n = AppLocalizations(appProvider.locale.languageCode);
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
      child: Container(
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1E2420), Color(0xFF141A10)],
          ),
          borderRadius: BorderRadius.circular(32),
          border: Border.all(color: Colors.white.withOpacity(0.08)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.5),
              blurRadius: 40,
              spreadRadius: 5,
            ),
          ],
        ),
        child: _loading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.limeGreen))
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.t('editOperatingCosts'),
                    style: GoogleFonts.montserrat(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.t('financialDescription'),
                    style: GoogleFonts.montserrat(
                        fontSize: 12, color: Colors.white54),
                  ),
                  const SizedBox(height: 24),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _priceField(
                            label: l10n.t('feedPricePerKg'),
                            hint: 'e.g. 5000',
                            controller: _feedCtrl,
                            icon: Icons.rice_bowl_outlined,
                          ),
                          const SizedBox(height: 16),

                          // Custom Costs Section
                          if (_customCosts.isNotEmpty) ...[
                            Text(
                              l10n.t('otherCosts'),
                              style: GoogleFonts.montserrat(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.white54,
                                  letterSpacing: 0.5),
                            ),
                            const SizedBox(height: 8),
                            ..._customCosts.asMap().entries.map((entry) {
                              final idx = entry.key;
                              final item = entry.value;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Row(
                                  children: [
                                    Expanded(
                                      flex: 3,
                                      child: _compactField(
                                        hint: l10n.t('home'), 
                                        controller: item['labelCtrl']
                                            as TextEditingController,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      flex: 4,
                                      child: _compactField(
                                        hint: l10n.t('amount'),
                                        controller: item['amountCtrl']
                                            as TextEditingController,
                                        isNumber: true,
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(
                                          Icons.remove_circle_outline,
                                          color: AppColors.error,
                                          size: 20),
                                      onPressed: () {
                                        setState(() {
                                          (item['labelCtrl']
                                                  as TextEditingController)
                                              .dispose();
                                          (item['amountCtrl']
                                                  as TextEditingController)
                                              .dispose();
                                          _customCosts.removeAt(idx);
                                        });
                                      },
                                    )
                                  ],
                                ),
                              );
                            }),
                          ],

                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: TextButton.icon(
                              onPressed: () {
                                setState(() {
                                  _customCosts.add({
                                    'labelCtrl': TextEditingController(),
                                    'amountCtrl': TextEditingController(),
                                  });
                                });
                              },
                              icon: const Icon(Icons.add,
                                  color: Colors.black, size: 18),
                              label: Text(
                                l10n.t('addCustomCost'),
                                style: GoogleFonts.montserrat(
                                  color: Colors.black,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                              style: TextButton.styleFrom(
                                backgroundColor: AppColors.limeGreen,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ),

                          const SizedBox(height: 16),
                          Text(
                            '• ${l10n.t('eggPrices')} come from Revenue price settings — no double entry needed.',
                            style: GoogleFonts.montserrat(
                                fontSize: 11,
                                color: Colors.white30,
                                height: 1.5),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(l10n.t('cancel'),
                              style: GoogleFonts.montserrat(
                                  color: Colors.white54,
                                  fontWeight: FontWeight.w500)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          onPressed: _saving ? null : _save,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.limeGreen,
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16)),
                          ),
                          child: _saving
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.black))
                              : Text(l10n.t('save'),
                                  style: GoogleFonts.montserrat(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }

  Widget _priceField({
    required String label,
    required String hint,
    required TextEditingController controller,
    required IconData icon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.montserrat(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Colors.white54,
              letterSpacing: 0.5),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.06),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(0.1)),
          ),
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text('Rp',
                    style: GoogleFonts.montserrat(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.limeGreen)),
              ),
              Container(
                  width: 1, height: 24, color: Colors.white.withOpacity(0.1)),
              Expanded(
                child: TextField(
                  controller: controller,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: GoogleFonts.montserrat(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Colors.white),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 16),
                    hintText: hint,
                    hintStyle: GoogleFonts.montserrat(
                        color: Colors.white24,
                        fontSize: 18,
                        fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _compactField({
    required String hint,
    required TextEditingController controller,
    bool isNumber = false,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.03),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: TextField(
        controller: controller,
        keyboardType: isNumber ? TextInputType.number : TextInputType.text,
        inputFormatters:
            isNumber ? [FilteringTextInputFormatter.digitsOnly] : null,
        style: GoogleFonts.montserrat(
            fontSize: 14, fontWeight: FontWeight.w500, color: Colors.white),
        decoration: InputDecoration(
          border: InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          hintText: hint,
          hintStyle: GoogleFonts.montserrat(
              color: Colors.white24, fontSize: 13, fontWeight: FontWeight.w500),
        ),
      ),
    );
  }
}
