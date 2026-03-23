import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../app_colors.dart';
import '../l10n/app_localizations.dart';
import '../models/cage.dart';
import '../providers/farm_state_provider.dart';
import '../providers/cage_state_provider.dart';
import '../providers/user_profile_provider.dart';
import '../widgets/premium_upgrade_sheet.dart';
import '../widgets/success_notification.dart';

void showAddBarnDialog(
    BuildContext context, WidgetRef ref, AppLocalizations l10n,
    {Cage? existingCage}) {
  if (existingCage == null) {
    final isPremium = ref.read(isPremiumProvider);
    final cagesAsync = ref.read(currentFarmCagesProvider);
    final cages = cagesAsync.value ?? [];
    if (!isPremium && cages.isNotEmpty) {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) => const PremiumUpgradeSheet(),
      );
      return;
    }
  }

  final nameController = TextEditingController(text: existingCage?.name);
  final birdsController =
      TextEditingController(text: existingCage?.totalBirds.toString());
  final ageController =
      TextEditingController(text: existingCage?.ageInWeeks.toString());
  final breedController = TextEditingController(text: existingCage?.breed);
  final feedTargetController = TextEditingController(
      text: (existingCage?.dailyFeedTargetGrams ?? 120).toString());

  // Read the farm's animal type to auto-set and optionally hide the selector
  final farms = ref.read(farmsProvider).value ?? [];
  final selectedFarmId = ref.read(selectedFarmIdProvider);
  final currentFarm = farms.isNotEmpty
      ? farms.firstWhere((f) => f.id == selectedFarmId, orElse: () => farms.first)
      : null;
  final farmAnimalType = currentFarm?.animalType; // e.g. 'Chicken'/'Duck' or null

  // Normalize farm animal type to match l10n keys
  String? normalizedFarmType;
  if (farmAnimalType != null) {
    final lower = farmAnimalType.toLowerCase();
    if (lower == 'chicken' || lower == l10n.t('chicken').toLowerCase()) {
      normalizedFarmType = l10n.t('chicken');
    } else if (lower == 'duck' || lower == l10n.t('duck').toLowerCase()) {
      normalizedFarmType = l10n.t('duck');
    }
  }

  // If editing a cage, keep its birdType; otherwise inherit from farm or default to chicken
  String selectedBirdType = existingCage?.birdType ?? normalizedFarmType ?? l10n.t('chicken');

  final theme = Theme.of(context);
  final isDark = theme.brightness == Brightness.dark;

  showDialog(
    context: context,
    barrierColor: Colors.black.withOpacity(0.4),
    builder: (context) => StatefulBuilder(
      builder: (context, setDialogState) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
          child: Dialog(
            backgroundColor: Colors.transparent,
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.black.withOpacity(0.7)
                    : Colors.white.withOpacity(0.8),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withOpacity(0.1)
                      : Colors.black.withOpacity(0.05),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    existingCage == null
                        ? l10n.t('addNewBarn')
                        : l10n.t('edit'),
                    style: GoogleFonts.montserrat(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.5,
                      color: isDark ? Colors.white : AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildModernTextField(context, nameController,
                              l10n.t('barnNameHint'), theme),
                          const SizedBox(height: 20),
                          // Only show the bird type selector if the farm has NOT set an animal type yet
                          if (normalizedFarmType == null) ...[                            
                            Row(
                              children: [
                                Expanded(
                                    child: _buildTypeSelector(
                                        context,
                                        l10n.t('chicken'),
                                        Icons.egg_rounded,
                                        selectedBirdType == l10n.t('chicken'),
                                        () => setDialogState(() =>
                                            selectedBirdType = l10n.t('chicken')),
                                        theme,
                                        isDark)),
                                const SizedBox(width: 12),
                                Expanded(
                                    child: _buildTypeSelector(
                                        context,
                                        l10n.t('duck'),
                                        Icons.egg_outlined,
                                        selectedBirdType == l10n.t('duck'),
                                        () => setDialogState(() =>
                                            selectedBirdType = l10n.t('duck')),
                                        theme,
                                        isDark)),
                              ],
                            ),
                            const SizedBox(height: 20),
                          ],
                          Row(
                            children: [
                              Expanded(
                                  child: _buildModernTextField(
                                      context,
                                      birdsController,
                                      l10n.t('totalBirdsField'),
                                      theme,
                                      isNumber: true)),
                              const SizedBox(width: 16),
                              Expanded(
                                  child: _buildModernTextField(
                                      context,
                                      ageController,
                                      l10n.t('ageInWeeks'),
                                      theme,
                                      isNumber: true)),
                            ],
                          ),
                          const SizedBox(height: 20),
                          _buildModernTextField(context, breedController,
                              l10n.t('breedOptional'), theme),
                          const SizedBox(height: 20),
                          _buildModernTextField(
                            context,
                            feedTargetController,
                            l10n.languageCode == 'id'
                                ? 'Target Pakan Harian (Grams/Bird)'
                                : 'Daily Feed Target (Grams/Bird)',
                            theme,
                            isNumber: true,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: () => Navigator.pop(context),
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
                            final name = nameController.text.trim();
                            final birdsText = birdsController.text.trim();
                            final ageText = ageController.text.trim();
                            final breed = breedController.text.trim();

                            if (name.isEmpty ||
                                birdsText.isEmpty ||
                                ageText.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                      content:
                                          Text(l10n.t('fillRequiredFields'))));
                              return;
                            }

                            final totalBirds = int.tryParse(birdsText) ?? 0;
                            final ageInWeeks = int.tryParse(ageText) ?? 0;

                            try {
                              final farmsList =
                                  ref.read(farmsProvider).value ?? [];
                              final selectedId =
                                  ref.read(selectedFarmIdProvider);

                              int? farmId = existingCage?.farmId ?? selectedId;
                              if (farmId == null) {
                                if (farmsList.isNotEmpty) {
                                  farmId = farmsList.first.id;
                                } else {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                                        content: Text(l10n.languageCode == 'id'
                                            ? 'Tidak ada peternakan untuk menambahkan kandang.'
                                            : 'No farm available to add a barn. Please create a farm first.')));
                                  }
                                  return;
                                }
                              }

                              final cage = Cage(
                                id: existingCage?.id,
                                farmId: farmId!,
                                name: name,
                                birdType: selectedBirdType,
                                totalBirds: totalBirds,
                                initialBirds:
                                    existingCage?.initialBirds ?? totalBirds,
                                ageInWeeks: ageInWeeks,
                                breed: breed.isEmpty ? null : breed,
                                startProductionDate:
                                    existingCage?.startProductionDate ??
                                        DateTime.now(),
                                status: existingCage?.status ?? 'Active',
                                dailyFeedTargetGrams: int.tryParse(feedTargetController.text) ?? 120,
                              );

                              await ref
                                  .read(cageRepositoryProvider)
                                  .createCage(cage);
                              // Invalidating forces the UI to refresh with the new barn
                              ref.invalidate(currentFarmCagesProvider);

                              if (!context.mounted) return;
                              Navigator.pop(context);
                              _showSuccessToast(
                                  context,
                                  existingCage == null
                                      ? l10n.t('barnAddedTitle')
                                      : 'Barn Updated!',
                                  '');
                            } catch (e) {
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Error: $e')));
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.limeGreen,
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16)),
                            elevation: 0,
                          ),
                          child: Text(
                              existingCage == null
                                  ? l10n.t('addBarnTitle')
                                  : l10n.t('save'),
                              style: GoogleFonts.montserrat(
                                  fontWeight: FontWeight.w600)),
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
    ),
  );
}

Widget _buildModernTextField(BuildContext context,
    TextEditingController controller, String label, ThemeData theme,
    {bool isNumber = false}) {
  return TextField(
    controller: controller,
    keyboardType: isNumber ? TextInputType.number : TextInputType.text,
    inputFormatters: isNumber ? [FilteringTextInputFormatter.digitsOnly] : null,
    style: GoogleFonts.montserrat(
        fontSize: 16,
        fontWeight: FontWeight.w500,
        color: theme.textTheme.bodyLarge?.color),
    decoration: _modernInputDecoration(context, label, theme),
  );
}

InputDecoration _modernInputDecoration(
    BuildContext context, String label, ThemeData theme) {
  return InputDecoration(
    labelText: label,
    labelStyle: GoogleFonts.montserrat(
        fontSize: 12,
        fontWeight: FontWeight.w400,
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
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
  );
}

Widget _buildTypeSelector(BuildContext context, String label, IconData icon,
    bool isSelected, VoidCallback onTap, ThemeData theme, bool isDark) {
  return GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: isSelected
            ? (isDark
                ? AppColors.limeGreen.withOpacity(0.15)
                : AppColors.limeGreen)
            : (isDark
                ? Colors.white.withOpacity(0.05)
                : const Color(0xFFF5F7F9)),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: isSelected
                ? AppColors.limeGreen
                : theme.dividerColor.withOpacity(0.05),
            width: 1.5),
      ),
      child: Column(
        children: [
          Icon(icon,
              color: isSelected
                  ? (isDark ? AppColors.limeGreen : Colors.black)
                  : theme.textTheme.bodySmall?.color?.withOpacity(0.5),
              size: 24),
          const SizedBox(height: 8),
          Text(label,
              style: GoogleFonts.montserrat(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                  color: isSelected
                      ? (isDark ? AppColors.limeGreen : Colors.black)
                      : theme.textTheme.bodySmall?.color?.withOpacity(0.7))),
        ],
      ),
    ),
  );
}

void _showSuccessToast(BuildContext context, String title, String subtitle) {
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      elevation: 0,
      backgroundColor: Colors.transparent,
      behavior: SnackBarBehavior.floating,
      padding: EdgeInsets.zero,
      margin: const EdgeInsets.only(bottom: 24, left: 16, right: 16),
      content: SuccessNotification(
        title: title,
        subtitle: subtitle,
        onDismiss: () {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
        },
      ),
    ),
  );
}
