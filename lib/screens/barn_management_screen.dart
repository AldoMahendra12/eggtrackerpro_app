import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:percent_indicator/percent_indicator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../app_colors.dart';
import '../providers/app_state_provider.dart';
import '../providers/farm_state_provider.dart';
import '../providers/cage_state_provider.dart';
import '../l10n/app_localizations.dart';
import '../models/farm.dart';
import '../models/cage.dart';
import '../utils/formatters.dart';
import '../widgets/add_barn_dialog.dart';

class BarnManagementScreen extends ConsumerWidget {
  const BarnManagementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appProvider = ref.watch(appStateProvider);
    final l10n = AppLocalizations(appProvider.locale.languageCode);
    final theme = Theme.of(context);

    final cagesAsync = ref.watch(currentFarmCagesProvider);

    ref.listen<AsyncValue<List<Farm>>>(farmsProvider, (previous, next) {
      if (next.hasValue && next.value!.isNotEmpty) {
        final currentSelected = ref.read(selectedFarmIdProvider);
        if (currentSelected == null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            ref.read(selectedFarmIdProvider.notifier).state =
                next.value!.first.id;
          });
        }
      }
    });

    final isDark = theme.brightness == Brightness.dark;

    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
      child: Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: isDark
                ? Colors.black.withOpacity(0.7)
                : Colors.white.withOpacity(0.85),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: isDark
                  ? Colors.white.withOpacity(0.1)
                  : Colors.black.withOpacity(0.05),
            ),
          ),
          child: cagesAsync.when(
            loading: () => const SizedBox(
              height: 200,
              child: Center(
                  child: CircularProgressIndicator(color: AppColors.limeGreen)),
            ),
            error: (err, stack) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _header(context, l10n),
                const SizedBox(height: 40),
                const Icon(Icons.error_outline_rounded,
                    color: AppColors.error, size: 48),
                const SizedBox(height: 16),
                Text(
                  'Unable to load barns',
                  style: GoogleFonts.montserrat(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                    color: theme.textTheme.titleMedium?.color,
                  ),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: () => ref.invalidate(currentFarmCagesProvider),
                  child: const Text('Retry'),
                ),
              ],
            ),
            data: (barns) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _header(context, l10n),
                const SizedBox(height: 16),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        if (barns.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 40),
                            child: Column(
                              children: [
                                Icon(Icons.house_rounded,
                                    size: 64,
                                    color: theme.textTheme.bodySmall?.color
                                        ?.withOpacity(0.2)),
                                const SizedBox(height: 12),
                                Text(l10n.t('noBarnsYet'),
                                    style: GoogleFonts.montserrat(
                                        fontWeight: FontWeight.w400,
                                        letterSpacing: -0.2,
                                        color:
                                            theme.textTheme.bodySmall?.color)),
                              ],
                            ),
                          )
                        else
                          ...barns.map(
                              (barn) => _barnCard(context, ref, l10n, barn)),
                      ],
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

  Widget _header(BuildContext ctx, AppLocalizations l10n) {
    final theme = Theme.of(ctx);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Column(
          children: [
            Text(
              'Active Barn',
              style: GoogleFonts.montserrat(
                fontSize: 24,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.3,
                color: theme.textTheme.titleMedium?.color,
              ),
            ),
            Text(
              l10n.t('managePoultry'),
              style: GoogleFonts.montserrat(
                fontSize: 12,
                fontWeight: FontWeight.w300,
                letterSpacing: -0.2,
                color: theme.textTheme.bodySmall?.color,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _barnCard(
      BuildContext context, WidgetRef ref, AppLocalizations l10n, Cage barn) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final survivability =
        barn.initialBirds > 0 ? (barn.totalBirds / barn.initialBirds) : 1.0;

    return GestureDetector(
      onTap: () {
        showAddBarnDialog(context, ref, l10n, existingCage: barn);
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
            color: theme.cardTheme.color,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(isDark ? 0.2 : 0.03),
                  blurRadius: 15,
                  offset: const Offset(0, 5))
            ]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Flexible(
                          child: Text('${barn.name} – ${barn.birdType}',
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.montserrat(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: -0.3,
                                  color: theme.textTheme.titleMedium?.color))),
                      const SizedBox(width: 10),
                      Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                              color: AppColors.limeGreen.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(8)),
                          child: Text(l10n.t('active').toUpperCase(),
                              style: GoogleFonts.montserrat(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.5,
                                  color: AppColors.darkGreen))),
                    ]),
                    if (barn.breed != null) ...[
                      const SizedBox(height: 6),
                      Text('${l10n.t('breed')}: ${barn.breed}',
                          style: GoogleFonts.montserrat(
                              fontSize: 14,
                              fontWeight: FontWeight.w400,
                              color: theme.textTheme.bodySmall?.color
                                  ?.withOpacity(0.6))),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              CircularPercentIndicator(
                  radius: 36,
                  lineWidth: 7,
                  percent: survivability,
                  center: Text('${(survivability * 100).toInt()}%',
                      style: GoogleFonts.montserrat(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: theme.textTheme.titleMedium?.color)),
                  progressColor: AppColors.limeGreen,
                  backgroundColor: theme.dividerColor.withOpacity(0.05),
                  circularStrokeCap: CircularStrokeCap.round),
              const SizedBox(width: 20),
              Expanded(
                  child: _buildMetricBox(
                      context,
                      l10n.languageCode == 'id' ? 'BURUNG' : 'BIRDS',
                      AppFormatters.formatNumber(barn.totalBirds))),
              const SizedBox(width: 12),
              Expanded(
                  child: _buildMetricBox(
                      context,
                      l10n.languageCode == 'id' ? 'USIA' : 'AGE',
                      '${barn.ageInWeeks} Wks')),
            ],
          ),
        ]),
      ),
    );
  }

  Widget _buildMetricBox(BuildContext context, String label, String value) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
          color:
              isDark ? Colors.white.withOpacity(0.03) : const Color(0xFFF5F7F9),
          borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: GoogleFonts.montserrat(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                  color: theme.textTheme.bodySmall?.color?.withOpacity(0.5))),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value,
                style: GoogleFonts.montserrat(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: theme.textTheme.titleMedium?.color)),
          ),
        ],
      ),
    );
  }
}
