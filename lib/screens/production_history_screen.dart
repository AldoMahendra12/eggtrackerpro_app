import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../app_colors.dart';
import '../models/egg_log.dart';
import '../models/cage.dart';
import '../l10n/app_localizations.dart';
import '../providers/app_state_provider.dart';
import '../providers/cage_state_provider.dart';
import '../providers/egg_log_state_provider.dart';


class ProductionHistoryScreen extends ConsumerStatefulWidget {
  const ProductionHistoryScreen({super.key});

  @override
  ConsumerState<ProductionHistoryScreen> createState() =>
      _ProductionHistoryScreenState();
}

class _ProductionHistoryScreenState
    extends ConsumerState<ProductionHistoryScreen> {
  String _selectedFilter = 'all'; // all, today, week, month

  @override
  Widget build(BuildContext context) {
    final appProvider = ref.watch(appStateProvider);
    final l10n = AppLocalizations(appProvider.locale.languageCode);

    final logsAsync = ref.watch(recentLogsProvider);
    final cagesAsync = ref.watch(currentFarmCagesProvider);

    if (logsAsync.isLoading || cagesAsync.isLoading) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: Center(
            child: CircularProgressIndicator(
                color: Theme.of(context).primaryColor)),
      );
    }

    final allLogs = logsAsync.value ?? [];
    final cages = cagesAsync.value ?? [];

    final filteredLogs = allLogs.where((log) {
      // Date filter
      bool matchesDate = true;
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);

      if (_selectedFilter == 'today') {
        matchesDate =
            log.date.isAfter(today.subtract(const Duration(seconds: 1)));
      } else if (_selectedFilter == 'week') {
        final weekAgo = now.subtract(const Duration(days: 7));
        matchesDate = log.date.isAfter(weekAgo);
      } else if (_selectedFilter == 'month') {
        final monthAgo = now.subtract(const Duration(days: 30));
        matchesDate = log.date.isAfter(monthAgo);
      } else if (_selectedFilter == 'year') {
        final yearAgo = now.subtract(const Duration(days: 365));
        matchesDate = log.date.isAfter(yearAgo);
      }

      return matchesDate;
    }).toList();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 16),
              _buildHeader(context, l10n),
              _buildFilterChips(context, l10n),
              const SizedBox(height: 22),
              _buildLogEntries(context, l10n, filteredLogs, cages),
              const SizedBox(height: 100),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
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
            child: Text(
              l10n.t('productionHistory'),
              style: GoogleFonts.montserrat(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
                color: theme.textTheme.titleMedium?.color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChips(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final filters = [
      {'id': 'all', 'label': l10n.t('all')},
      {'id': 'today', 'label': l10n.t('today')},
      {'id': 'week', 'label': l10n.t('thisWeek')},
      {'id': 'month', 'label': l10n.t('thisMonth')},
      {'id': 'year', 'label': l10n.t('thisYear')},
    ];

    String capitalize(String s) =>
        s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

    return Wrap(
      spacing: 8,
      runSpacing: 10,
      children: filters.map((filter) {
        final isSelected = _selectedFilter == filter['id'];
        return GestureDetector(
          onTap: () => setState(() => _selectedFilter = filter['id']!),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: isSelected ? AppColors.limeGreen : theme.cardTheme.color,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isSelected
                    ? AppColors.limeGreen
                    : theme.dividerColor.withOpacity(0.05),
              ),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: AppColors.limeGreen.withOpacity(0.25),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      )
                    ]
                  : null,
            ),
            child: Text(
              capitalize(filter['label']!),
              style: GoogleFonts.montserrat(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                color: isSelected
                    ? Colors.black
                    : theme.textTheme.bodySmall?.color,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildLogEntries(BuildContext context, AppLocalizations l10n,
      List<EggLog> logs, List<Cage> cages) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.t('logEntries'),
          style: GoogleFonts.montserrat(
            fontSize: 16,
            fontWeight: FontWeight.w400,
            letterSpacing: -0.2,
            color: theme.textTheme.titleMedium?.color,
          ),
        ),
        const SizedBox(height: 14),
        if (logs.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Column(
                children: [
                  Icon(Icons.history_rounded,
                      size: 48,
                      color:
                          theme.textTheme.bodySmall?.color?.withOpacity(0.3)),
                  const SizedBox(height: 12),
                  Text(l10n.t('noLogsFound'),
                      style: GoogleFonts.montserrat(
                          fontWeight: FontWeight.w300,
                          letterSpacing: -0.2,
                          color: theme.textTheme.bodySmall?.color)),
                ],
              ),
            ),
          )
        else
          ...logs.map((log) {
            final cage = cages.firstWhere((c) => c.id == log.cageId,
                orElse: () => Cage(
                    id: 0,
                    farmId: 0,
                    name: l10n.t('unknownBarn'),
                    birdType: '',
                    totalBirds: 0,
                    initialBirds: 0,
                    ageInWeeks: 0,
                    startProductionDate: DateTime.now(),
                    status: ''));
            return _buildLogCard(context, l10n, log, cage);
          }),
      ],
    );
  }

  Widget _buildLogCard(
      BuildContext context, AppLocalizations l10n, EggLog log, Cage cage) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    void openDetail() {
      showDialog(
        context: context,
        barrierColor: Colors.black.withOpacity(0.6),
        builder: (dialogCtx) {
          final isDarkInner = Theme.of(context).brightness == Brightness.dark;
          return BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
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
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(isDarkInner ? 0.3 : 0.1),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: const BoxDecoration(
                            color: AppColors.palePurple,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.edit_note_rounded,
                              color: AppColors.accentPurple, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                cage.name,
                                style: GoogleFonts.montserrat(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: theme.textTheme.titleMedium?.color,
                                ),
                              ),
                              Text(
                                DateFormat('EEEE, MMM d, yyyy').format(log.date),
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
                        IconButton(
                          onPressed: () => Navigator.pop(dialogCtx),
                          icon: const Icon(Icons.close_rounded),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Text(
                      l10n.languageCode == 'id' ? 'Catatan Tambahan' : 'Additional Notes',
                      style: GoogleFonts.montserrat(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                        color: AppColors.accentPurple,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Flexible(
                      child: SingleChildScrollView(
                        child: Text(
                          (log.notes == null || log.notes!.trim().isEmpty)
                              ? (l10n.languageCode == 'id'
                                  ? 'Tidak ada catatan'
                                  : 'No notes provided')
                              : log.notes!,
                          style: GoogleFonts.montserrat(
                            fontSize: 16,
                            fontWeight: FontWeight.w400,
                            height: 1.5,
                            color: theme.textTheme.titleMedium?.color?.withOpacity(0.9),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildNoteMetric(
                          context,
                          Icons.egg_rounded,
                          AppColors.eggOrange,
                          '${log.totalEggs} eggs',
                        ),
                        if (log.mortalityCount > 0 || log.cullCount > 0)
                          _buildNoteMetric(
                            context,
                            Icons.heart_broken_rounded,
                            AppColors.error,
                            '${log.mortalityCount + log.cullCount} loss',
                          ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    // ——— Edit / Delete actions ———
                    Row(
                      children: [
                        // Delete button
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              Navigator.pop(dialogCtx);
                              final confirmed = await showDialog<bool>(
                                context: context,
                                barrierColor: Colors.black.withOpacity(0.6),
                                builder: (c) {
                                  final isDarkInnerDialog = theme.brightness == Brightness.dark;
                                  return BackdropFilter(
                                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                                    child: Dialog(
                                      backgroundColor: Colors.transparent,
                                      child: Container(
                                        padding: const EdgeInsets.all(24),
                                        decoration: BoxDecoration(
                                          color: isDarkInnerDialog
                                              ? Colors.black.withOpacity(0.7)
                                              : Colors.white.withOpacity(0.85),
                                          borderRadius: BorderRadius.circular(28),
                                          border: Border.all(
                                            color: isDarkInnerDialog
                                                ? Colors.white.withOpacity(0.10)
                                                : Colors.black.withOpacity(0.06),
                                          ),
                                        ),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              l10n.languageCode == 'id'
                                                  ? 'Hapus Log?'
                                                  : 'Delete Log?',
                                              style: GoogleFonts.montserrat(
                                                  fontSize: 20,
                                                  fontWeight: FontWeight.w600,
                                                  color: theme.textTheme.titleMedium?.color),
                                            ),
                                            const SizedBox(height: 16),
                                            Text(
                                              l10n.languageCode == 'id'
                                                  ? 'Data ini akan dihapus secara permanen.'
                                                  : 'This entry will be permanently deleted.',
                                              textAlign: TextAlign.center,
                                              style: GoogleFonts.montserrat(
                                                  fontSize: 14,
                                                  color: theme.textTheme.bodySmall?.color?.withOpacity(0.7)),
                                            ),
                                            const SizedBox(height: 24),
                                            Row(
                                              mainAxisAlignment: MainAxisAlignment.end,
                                              children: [
                                                TextButton(
                                                  onPressed: () => Navigator.pop(c, false),
                                                  child: Text(l10n.t('cancel'),
                                                      style: GoogleFonts.montserrat(
                                                          color: theme.textTheme.bodySmall?.color)),
                                                ),
                                                const SizedBox(width: 8),
                                                ElevatedButton(
                                                  onPressed: () => Navigator.pop(c, true),
                                                  style: ElevatedButton.styleFrom(
                                                    backgroundColor: AppColors.error,
                                                    foregroundColor: Colors.white,
                                                    shape: RoundedRectangleBorder(
                                                        borderRadius: BorderRadius.circular(12)),
                                                  ),
                                                  child: Text(
                                                    l10n.languageCode == 'id' ? 'Hapus' : 'Delete',
                                                    style: GoogleFonts.montserrat(
                                                        fontWeight: FontWeight.w600),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              );
                              if (confirmed == true && log.id != null) {
                                await ref
                                    .read(eggLogRepositoryProvider)
                                    .deleteEggLog(log.id!);
                                ref.invalidate(recentLogsProvider);
                                ref.invalidate(todayLogsForFarmProvider);
                                ref.invalidate(todayTotalEggsProvider);
                              }
                            },
                            icon: const Icon(Icons.delete_outline_rounded,
                                color: Colors.red, size: 18),
                            label: Text(
                              l10n.languageCode == 'id' ? 'Hapus' : 'Delete',
                              style: GoogleFonts.montserrat(
                                  color: Colors.red, fontWeight: FontWeight.w600),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Colors.red, width: 1),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        // Edit button
                        Expanded(
                          flex: 2,
                          child: ElevatedButton.icon(
                            onPressed: () {
                              Navigator.pop(dialogCtx);
                              _showEditLogDialog(context, l10n, log, cage);
                            },
                            icon: const Icon(Icons.edit_rounded, size: 18,
                                color: Colors.black),
                            label: Text(
                              l10n.t('edit'),
                              style: GoogleFonts.montserrat(
                                  fontWeight: FontWeight.w600, color: Colors.black),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.limeGreen,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    }

    return GestureDetector(
      onTap: openDetail,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: theme.cardTheme.color,
          borderRadius: BorderRadius.circular(32),
          border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(isDark ? 0.3 : 0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            // Date Badge
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey[100],
                shape: BoxShape.circle,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    DateFormat('dd').format(log.date),
                    style: GoogleFonts.montserrat(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: theme.textTheme.titleMedium?.color?.withOpacity(0.8),
                      height: 1.0,
                    ),
                  ),
                  Text(
                    DateFormat('MMM').format(log.date).toUpperCase(),
                    style: GoogleFonts.montserrat(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: theme.textTheme.bodySmall?.color?.withOpacity(0.5),
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            // Barn Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cage.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.montserrat(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.5,
                      color: isDark ? Colors.white : const Color(0xFF1A1C1E),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        (log.notes != null && log.notes!.trim().isNotEmpty)
                            ? Icons.edit_note_rounded
                            : Icons.speaker_notes_off_rounded,
                        size: 14,
                        color: theme.textTheme.bodySmall?.color?.withOpacity(0.4),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          (log.notes != null && log.notes!.trim().isNotEmpty)
                              ? log.notes!
                              : (l10n.languageCode == 'id'
                                  ? 'Tidak ada catatan'
                                  : 'No notes'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.montserrat(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: theme.textTheme.bodySmall?.color?.withOpacity(0.5),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            // Egg Count
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    log.totalEggs.toString(),
                    style: GoogleFonts.montserrat(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.5,
                      color: isDark ? Colors.white : const Color(0xFF1A1C1E),
                    ),
                  ),
                ),
                Text(
                  'eggs',
                  style: GoogleFonts.montserrat(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: theme.textTheme.bodySmall?.color?.withOpacity(0.4),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showEditLogDialog(BuildContext context, AppLocalizations l10n, EggLog log, Cage cage) {
    final theme = Theme.of(context);
    final totalEggsCtrl = TextEditingController(text: log.totalEggs.toString());
    final brokenEggsCtrl = TextEditingController(text: log.brokenEggs.toString());
    final mortalityCtrl = TextEditingController(text: log.mortalityCount.toString());
    final notesCtrl = TextEditingController(text: log.notes ?? '');

    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.6),
      builder: (dialogCtx) {
        final isDarkInner = Theme.of(context).brightness == Brightness.dark;
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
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
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(isDarkInner ? 0.3 : 0.1),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.languageCode == 'id' ? 'Edit Log Telur' : 'Edit Egg Log',
                    style: GoogleFonts.montserrat(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: theme.textTheme.titleMedium?.color,
                    ),
                  ),
                  Text(
                    '${cage.name} — ${DateFormat('MMM d, yyyy').format(log.date)}',
                    style: GoogleFonts.montserrat(
                      fontSize: 12,
                      color: theme.textTheme.bodySmall?.color?.withOpacity(0.5),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          _editField(context, totalEggsCtrl,
                              l10n.languageCode == 'id' ? 'Total Telur' : 'Total Eggs', theme,
                              isNumber: true),
                          const SizedBox(height: 12),
                          _editField(context, brokenEggsCtrl,
                              l10n.languageCode == 'id' ? 'Telur Pecah' : 'Broken Eggs', theme,
                              isNumber: true),
                          const SizedBox(height: 12),
                          _editField(context, mortalityCtrl,
                              l10n.languageCode == 'id' ? 'Kematian' : 'Mortality', theme,
                              isNumber: true),
                          const SizedBox(height: 12),
                          _editField(context, notesCtrl,
                              l10n.languageCode == 'id' ? 'Catatan' : 'Notes', theme,
                              maxLines: 3),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: () => Navigator.pop(dialogCtx),
                          child: Text(l10n.t('cancel'),
                              style: GoogleFonts.montserrat(
                                  fontWeight: FontWeight.w500,
                                  color: theme.textTheme.bodySmall?.color)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          onPressed: () async {
                            final updatedLog = EggLog(
                              id: log.id,
                              date: log.date,
                              farmId: log.farmId,
                              cageId: log.cageId,
                              totalEggs: int.tryParse(totalEggsCtrl.text) ?? log.totalEggs,
                              brokenEggs: int.tryParse(brokenEggsCtrl.text) ?? log.brokenEggs,
                              mortalityCount: int.tryParse(mortalityCtrl.text) ?? log.mortalityCount,
                              cullCount: log.cullCount,
                              grades: log.grades,
                              feedKg: log.feedKg,
                              eggWeightKg: log.eggWeightKg,
                              eggPrice: log.eggPrice,
                              notes: notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
                              createdAt: log.createdAt,
                              updatedAt: DateTime.now(),
                            );
                            await ref.read(eggLogRepositoryProvider).updateEggLog(updatedLog);
                            ref.invalidate(recentLogsProvider);
                            ref.invalidate(todayLogsForFarmProvider);
                            ref.invalidate(todayTotalEggsProvider);
                            if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.limeGreen,
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16)),
                            elevation: 0,
                          ),
                          child: Text(l10n.t('save'),
                              style: GoogleFonts.montserrat(fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _editField(BuildContext context, TextEditingController ctrl,
      String label, ThemeData theme, {bool isNumber = false, int maxLines = 1}) {
    return TextField(
      controller: ctrl,
      keyboardType: isNumber ? TextInputType.number : TextInputType.text,
      maxLines: maxLines,
      style: GoogleFonts.montserrat(fontSize: 15, color: theme.textTheme.bodyLarge?.color),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: GoogleFonts.montserrat(
            fontSize: 12,
            color: theme.textTheme.bodySmall?.color?.withOpacity(0.5)),
        filled: true,
        fillColor: theme.brightness == Brightness.dark
            ? Colors.white.withOpacity(0.05)
            : const Color(0xFFF5F7F9),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: AppColors.limeGreen, width: 2)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
    );
  }

  Widget _buildNoteMetric(
      BuildContext context, IconData icon, Color color, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 14),
          const SizedBox(width: 8),
          Text(
            value,
            style: GoogleFonts.montserrat(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
