import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../app_colors.dart';
import '../providers/app_state_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/farm_state_provider.dart';
import '../providers/egg_log_state_provider.dart';
import '../services/data_generator_service.dart';
import '../l10n/app_localizations.dart';
import '../widgets/settings_list_item.dart';
import '../providers/user_profile_provider.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});
  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _isGeneratingData = false;

  // ── Helpers ──

  User? get _currentUser => FirebaseAuth.instance.currentUser;

  String get _userName =>
      _currentUser?.displayName ??
      (_currentUser?.isAnonymous == true ? '' : '');

  String get _userEmail => _currentUser?.email ?? '';

  // ── Dialogs & Bottom Sheets ──

  void _showEditProfileDialog(AppLocalizations l10n) {
    final theme = Theme.of(context);
    final farms = ref.read(farmsProvider).value ?? [];
    final selectedFarmId = ref.read(selectedFarmIdProvider);
    final selectedFarm = farms.isNotEmpty
        ? farms.firstWhere((f) => f.id == selectedFarmId,
            orElse: () => farms.first)
        : null;
    final profileData = ref.read(userProfileProvider).value;

    final nameController = TextEditingController(text: _userName);
    final farmNameController =
        TextEditingController(text: selectedFarm?.name ?? '');
    final locationController = TextEditingController(
        text: selectedFarm?.location ?? selectedFarm?.address ?? '');
    final phoneController =
        TextEditingController(text: profileData?['phone'] ?? '');

    bool isUpdating = false;

    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.6),
      builder: (ctx) => StatefulBuilder(builder: (context, setDialogState) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Dialog(
            backgroundColor: Colors.transparent,
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.black.withOpacity(0.7)
                    : Colors.white.withOpacity(0.85),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withOpacity(0.10)
                      : Colors.black.withOpacity(0.06),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.languageCode == 'id'
                        ? 'Edit Profil & Peternakan'
                        : 'Edit Profile & Farm',
                    style: GoogleFonts.montserrat(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: theme.textTheme.titleMedium?.color,
                    ),
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: nameController,
                    style: GoogleFonts.montserrat(
                        color: theme.textTheme.titleSmall?.color),
                    decoration: InputDecoration(
                      labelText: l10n.languageCode == 'id'
                          ? 'Nama Pemilik'
                          : 'Owner Name',
                      filled: true,
                      fillColor: theme.scaffoldBackgroundColor,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: phoneController,
                    keyboardType: TextInputType.phone,
                    style: GoogleFonts.montserrat(
                        color: theme.textTheme.titleSmall?.color),
                    decoration: InputDecoration(
                      labelText: l10n.languageCode == 'id'
                          ? 'Nomor Telepon'
                          : 'Phone Number',
                      filled: true,
                      fillColor: theme.scaffoldBackgroundColor,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: farmNameController,
                    style: GoogleFonts.montserrat(
                        color: theme.textTheme.titleSmall?.color),
                    decoration: InputDecoration(
                      labelText: l10n.languageCode == 'id'
                          ? 'Nama Peternakan'
                          : 'Farm Name',
                      filled: true,
                      fillColor: theme.scaffoldBackgroundColor,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: locationController,
                    style: GoogleFonts.montserrat(
                        color: theme.textTheme.titleSmall?.color),
                    decoration: InputDecoration(
                      labelText: l10n.languageCode == 'id'
                          ? 'Lokasi Peternakan'
                          : 'Farm Location',
                      filled: true,
                      fillColor: theme.scaffoldBackgroundColor,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: isUpdating ? null : () => Navigator.pop(ctx),
                        child: Text(l10n.t('cancel'),
                            style: GoogleFonts.montserrat(
                                color: theme.textTheme.bodySmall?.color)),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryGreen,
                          foregroundColor: Colors.black,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: isUpdating
                            ? null
                            : () async {
                                setDialogState(() => isUpdating = true);
                                final newName = nameController.text.trim();

                                try {
                                  // Update user display name
                                  if (newName.isNotEmpty) {
                                    await _currentUser
                                        ?.updateDisplayName(newName);
                                    await _currentUser?.reload();
                                  }

                                  // Update phone on user profile
                                  if (_currentUser != null) {
                                    await FirebaseFirestore.instance
                                        .collection('users')
                                        .doc(_currentUser!.uid)
                                        .set({
                                      'phone': phoneController.text.trim(),
                                      'updated_at':
                                          FieldValue.serverTimestamp(),
                                    }, SetOptions(merge: true));
                                  }

                                  // Update farm info
                                  if (selectedFarm != null) {
                                    final title =
                                        farmNameController.text.trim();
                                    final location =
                                        locationController.text.trim();
                                    if (title.isNotEmpty) {
                                      final updatedFarm = selectedFarm.copyWith(
                                        name: title,
                                        location: location,
                                        address: location,
                                        eggGrades: selectedFarm.eggGrades != null && !selectedFarm.eggGrades!.contains('broken')
                                            ? [...selectedFarm.eggGrades!, 'broken']
                                            : selectedFarm.eggGrades,
                                      );
                                      await ref
                                          .read(farmRepositoryProvider)
                                          .updateFarm(updatedFarm);
                                      ref.invalidate(farmsProvider);
                                    }
                                  }

                                  if (mounted && ctx.mounted) {
                                    Navigator.pop(ctx);
                                    setState(() {});
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(l10n.t('profileUpdated')),
                                        backgroundColor: AppColors.primaryGreen,
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('Error: $e')));
                                } finally {
                                  if (ctx.mounted) {
                                    setDialogState(() => isUpdating = false);
                                  }
                                }
                              },
                        child: isUpdating
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                    color: Colors.black, strokeWidth: 2))
                            : Text(
                                l10n.languageCode == 'id' ? 'Simpan' : 'Save',
                                style: GoogleFonts.montserrat(
                                    fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }

  void _showPremiumSheet(AppLocalizations l10n) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          margin: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1A1A1A) : Colors.white,
            borderRadius: BorderRadius.circular(32),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 30,
                offset: const Offset(0, 15),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Top Gradient Section
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.limeGreen, Color(0xFF81D494)],
                  ),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(32),
                    topRight: Radius.circular(32),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.circle,
                                  color: Colors.white, size: 6),
                              const SizedBox(width: 6),
                              Text(
                                'Individual & Professional',
                                style: GoogleFonts.montserrat(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Icon(Icons.circle,
                                  color: Colors.white, size: 6),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8F5E9).withOpacity(0.9),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'Save 20%',
                            style: GoogleFonts.montserrat(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF2E7D32),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Perfect for growing\nyour farm business',
                      style: GoogleFonts.montserrat(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),

              // Pricing Section
              Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'IDR 15k',
                          style: GoogleFonts.montserrat(
                            fontSize: 36,
                            fontWeight: FontWeight.w800,
                            color: isDark ? Colors.white : Colors.black87,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8.0, left: 4),
                          child: Text(
                            '/mo',
                            style: GoogleFonts.montserrat(
                              fontSize: 18,
                              fontWeight: FontWeight.w500,
                              color: isDark ? Colors.white54 : Colors.black54,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(25),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.accentPurple.withOpacity(0.4),
                              blurRadius: 15,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.accentPurple,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 18),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(25)),
                            elevation: 0,
                          ),
                          onPressed: () => Navigator.pop(ctx),
                          child: Text(
                            'Update your plan',
                            style: GoogleFonts.montserrat(
                                fontSize: 16, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),
                    _premiumFeatureRow(Icons.check_circle_outline, 'Advanced Analytics & Insights'),
                    _premiumFeatureRow(Icons.check_circle_outline, 'Unlimited Data Exports (PDF/CSV)'),
                    _premiumFeatureRow(Icons.check_circle_outline, 'Priority Cloud Auto-Sync'),
                    _premiumFeatureRow(Icons.check_circle_outline, 'Growth & Profit Tracking'),
                    _premiumFeatureRow(Icons.check_circle_outline, 'Early Access to New Features'),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Widget _premiumFeatureRow(IconData icon, String label) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, color: AppColors.limeGreen, size: 20),
          const SizedBox(width: 12),
          Text(
            label,
            style: GoogleFonts.montserrat(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: theme.textTheme.titleSmall?.color,
            ),
          ),
          const Spacer(),
          const Icon(Icons.check_circle_rounded,
              color: AppColors.limeGreen, size: 18),
        ],
      ),
    );
  }

  /*
  Future<void> _handleGenerateDummyData(AppLocalizations l10n) async {
    if (_isGeneratingData) return;
    setState(() => _isGeneratingData = true);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white)),
            const SizedBox(width: 14),
            Text(l10n.t('generatingData')),
          ],
        ),
        backgroundColor: AppColors.accentPurple,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );

    try {
      final generator = DataGeneratorService();
      await generator.generateOneMonthData();

      // Refresh providers
      ref.invalidate(farmsProvider);
      ref.invalidate(recentLogsProvider);
      ref.invalidate(todayTotalEggsProvider);
      ref.invalidate(todayGoodEggsProvider);
      ref.invalidate(thisMonthTotalEggsProvider);
      ref.invalidate(todayLogsForFarmProvider);

      // Auto-select the demo farm
      final farmsSnapshot = await ref.read(farmsProvider.future);
      if (farmsSnapshot.isNotEmpty) {
        final demoFarm = farmsSnapshot.firstWhere(
          (f) => f.name.contains('Demo'),
          orElse: () => farmsSnapshot.first,
        );
        ref.read(selectedFarmIdProvider.notifier).state = demoFarm.id;
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle_rounded,
                  color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Text(l10n.t('dataGenerated')),
            ],
          ),
          backgroundColor: AppColors.primaryGreen,
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: ${e.toString()}'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    } finally {
      if (mounted) setState(() => _isGeneratingData = false);
    }
  }
  */

  void _showHelpCenter(AppLocalizations l10n) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        maxChildSize: 0.85,
        minChildSize: 0.4,
        builder: (_, scrollController) => Container(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          decoration: BoxDecoration(
            color: theme.cardTheme.color,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: ListView(
            controller: scrollController,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : Colors.black12,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                l10n.t('helpCenterTitle'),
                style: GoogleFonts.montserrat(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: theme.textTheme.titleMedium?.color,
                ),
              ),
              const SizedBox(height: 20),
              _faqTile(theme, l10n.t('faqQuestion1'), l10n.t('faqAnswer1')),
              _faqTile(theme, l10n.t('faqQuestion2'), l10n.t('faqAnswer2')),
              _faqTile(theme, l10n.t('faqQuestion3'), l10n.t('faqAnswer3')),
            ],
          ),
        ),
      ),
    );
  }

  Widget _faqTile(ThemeData theme, String question, String answer) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        childrenPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        collapsedShape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        iconColor: AppColors.limeGreen,
        collapsedIconColor: theme.textTheme.bodySmall?.color?.withOpacity(0.5),
        title: Text(
          question,
          style: GoogleFonts.montserrat(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: theme.textTheme.titleSmall?.color,
          ),
        ),
        children: [
          Text(
            answer,
            style: GoogleFonts.montserrat(
              fontSize: 13,
              fontWeight: FontWeight.w400,
              color: theme.textTheme.bodySmall?.color?.withOpacity(0.7),
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  void _showPolicySheet(
      AppLocalizations l10n, String titleKey, String contentKey) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.55,
        maxChildSize: 0.85,
        minChildSize: 0.35,
        builder: (_, scrollController) => Container(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          decoration: BoxDecoration(
            color: theme.cardTheme.color,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: ListView(
            controller: scrollController,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : Colors.black12,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                l10n.t(titleKey),
                style: GoogleFonts.montserrat(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: theme.textTheme.titleMedium?.color,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                l10n.t(contentKey),
                style: GoogleFonts.montserrat(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  color: theme.textTheme.bodySmall?.color?.withOpacity(0.7),
                  height: 1.7,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleDeleteAccount(AppLocalizations l10n) async {
    final user = _currentUser;
    if (user == null) return;

    if (!mounted) return;
    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.6),
      builder: (ctx) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Dialog(
            backgroundColor: Colors.transparent,
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.black.withOpacity(0.7)
                    : Colors.white.withOpacity(0.85),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withOpacity(0.10)
                      : Colors.black.withOpacity(0.06),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Delete Account',
                    style: GoogleFonts.montserrat(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.red,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Are you sure you want to permanently delete your account and all associated farm data? This action cannot be undone and complies with UU PDP.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.montserrat(
                      fontSize: 14,
                      color: isDark ? Colors.white70 : Colors.black87,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: Text('Cancel',
                            style: GoogleFonts.montserrat(
                                color:
                                    isDark ? Colors.white70 : Colors.black87)),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () async {
                          Navigator.pop(ctx); // pop first confirmation
                          // Double confirmation
                          showDialog(
                            context: context,
                            barrierColor: Colors.black.withOpacity(0.6),
                            builder: (ctx2) => BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                              child: Dialog(
                                backgroundColor: Colors.transparent,
                                insetPadding: const EdgeInsets.symmetric(
                                    horizontal: 20, vertical: 24),
                                child: Container(
                                  padding: const EdgeInsets.all(24),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? Colors.black.withOpacity(0.7)
                                        : Colors.white.withOpacity(0.85),
                                    borderRadius: BorderRadius.circular(28),
                                    border: Border.all(
                                      color: isDark
                                          ? Colors.white.withOpacity(0.10)
                                          : Colors.black.withOpacity(0.06),
                                    ),
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'Final Confirmation',
                                        style: GoogleFonts.montserrat(
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.red,
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      Text(
                                        'Type "DELETE" to permanently erase all your data.',
                                        textAlign: TextAlign.center,
                                        style: GoogleFonts.montserrat(
                                          fontSize: 14,
                                          color: isDark
                                              ? Colors.white70
                                              : Colors.black87,
                                        ),
                                      ),
                                      const SizedBox(height: 24),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.end,
                                        children: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(ctx2),
                                            child: Text('Cancel',
                                                style: GoogleFonts.montserrat(
                                                    color: isDark
                                                        ? Colors.white70
                                                        : Colors.black87)),
                                          ),
                                          const SizedBox(width: 8),
                                          ElevatedButton(
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: Colors.red,
                                              foregroundColor: Colors.white,
                                              shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          12)),
                                            ),
                                            onPressed: () async {
                                              Navigator.pop(ctx2);
                                              _executeAccountDeletion();
                                            },
                                            child: Text('Permanently Delete',
                                                style: GoogleFonts.montserrat(
                                                    fontWeight:
                                                        FontWeight.w600)),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                        child: Text('Delete',
                            style: GoogleFonts.montserrat(
                                fontWeight: FontWeight.w600)),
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

  Future<void> _executeAccountDeletion() async {
    try {
      final user = _currentUser;
      if (user != null) {
        final uId = user.uid;
        final firestore = FirebaseFirestore.instance;
        final userDocRef = firestore.collection('users').doc(uId);

        // Subcollections to eradicate for Right-to-be-forgotten (UU PDP)
        final subcollections = [
          'farms',
          'cages',
          'egg_logs',
          'settings',
          'feed_stock',
          'stock_logs',
          'transactions'
        ];

        // Batch delete across all subcollections (Max 500 writes/batch)
        for (final subPath in subcollections) {
          final querySnapshot = await userDocRef.collection(subPath).get();
          var batch = firestore.batch();
          int count = 0;
          for (var doc in querySnapshot.docs) {
            batch.delete(doc.reference);
            count++;
            if (count == 500) {
              await batch.commit();
              batch = firestore.batch();
              count = 0;
            }
          }
          if (count > 0) {
            await batch.commit();
          }
        }

        // Delete parent user profile document
        await userDocRef.delete();

        await user.delete(); // Firebase Auth deletion
        await ref.read(authServiceProvider).signOut();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed to delete user: $e')));
      }
    }
  }

  void _showPrivacyDataViewer(AppLocalizations l10n) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(context).size.height * 0.85,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: Colors.grey,
                    borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 20),
            Text('Privacy & Data (UU PDP)',
                style: GoogleFonts.montserrat(
                    fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            Expanded(
              child: SingleChildScrollView(
                child: Text(
                  '''Egg Tracker Pro acts as the Data Controller under the Indonesian Personal Data Protection Law (UU PDP). 

1. Data Collection: We collect Farm Names, Addresses, Phone Numbers, and production metrics solely for the purpose of application functionality.
2. Data Retention: Your data is stored securely using Firebase. It is retained until you explicitly request deletion.
3. Your Rights: Under UU PDP, you have the right to access, rectify, and delete your personal data.
4. Account Deletion: You may use the "Delete Account" feature to permanently erase all your data from our servers.

For any inquiries, contact support at privacy@eggtrackerpro.com.''',
                  style: GoogleFonts.montserrat(
                      height: 1.6,
                      color: isDark ? Colors.white70 : Colors.black87),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showLogoutConfirm(AppLocalizations l10n) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.6),
      builder: (ctx) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Dialog(
            backgroundColor: Colors.transparent,
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.black.withOpacity(0.7)
                    : Colors.white.withOpacity(0.85),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withOpacity(0.10)
                      : Colors.black.withOpacity(0.06),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.t('logoutConfirm'),
                    style: GoogleFonts.montserrat(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).textTheme.titleMedium?.color,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.t('logoutConfirmDesc'),
                    textAlign: TextAlign.center,
                    style: GoogleFonts.montserrat(
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                      color: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.color
                          ?.withOpacity(0.7),
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(
                          l10n.t('cancel'),
                          style: GoogleFonts.montserrat(
                              color:
                                  Theme.of(context).textTheme.bodySmall?.color),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await ref.read(authServiceProvider).signOut();
                        },
                        child: Text(
                          l10n.t('logout'),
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
  }

  // ── Build ──

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appProvider = ref.watch(appStateProvider);
    final l10n = AppLocalizations(appProvider.locale.languageCode);
    final isDark = theme.brightness == Brightness.dark;
    final isPremium = ref.watch(isPremiumProvider);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 16),
              _header(context, l10n),
              const SizedBox(height: 24),
              _profileCard(context, l10n),
              if (!isPremium) ...[
                const SizedBox(height: 12),
                _buildUpgradeBanner(context, l10n),
              ],
              const SizedBox(height: 32),
              _sectionLabel(theme, l10n.t('account')),
              const SizedBox(height: 12),
              _buildGroupedCard(
                context,
                [
                  SettingsListItem(
                    grouped: true,
                    icon: Icons.person_outline_rounded,
                    iconBg: isDark
                        ? const Color(0xFF1A3A2A)
                        : const Color(0xFFE8F5E9),
                    iconColor: AppColors.limeGreen,
                    title: l10n.t('profile'),
                    subtitle: l10n.t('manageInfo'),
                    trailing: const Icon(Icons.chevron_right_rounded,
                        color: AppColors.textMedium, size: 20),
                    onTap: () => _showEditProfileDialog(l10n),
                  ),
                  Divider(
                      height: 1,
                      indent: 76,
                      color: theme.dividerColor.withOpacity(0.05)),
                  SettingsListItem(
                    grouped: true,
                    icon: Icons.verified_user_outlined,
                    iconBg: isDark
                        ? const Color(0xFF1A1A3A)
                        : const Color(0xFFE8EAF6),
                    iconColor: Colors.blueAccent,
                    title: l10n.t('premiumAccess'),
                    subtitle: l10n.t('proSubtitle'),
                    subtitleColor: AppColors.limeGreen,
                    trailing: const Icon(Icons.chevron_right_rounded,
                        color: AppColors.textMedium, size: 20),
                    onTap: () => _showPremiumSheet(l10n),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              _sectionLabel(theme, l10n.t('preferences')),
              const SizedBox(height: 12),
              _buildGroupedCard(
                context,
                [
                  _languageRow(context, appProvider, l10n),
                  Divider(
                      height: 1,
                      indent: 76,
                      color: theme.dividerColor.withOpacity(0.05)),
                  SettingsListItem(
                    grouped: true,
                    icon: Icons.notifications_none_rounded,
                    iconBg: isDark
                        ? const Color(0xFF3A2A10)
                        : const Color(0xFFFFF8E1),
                    iconColor: AppColors.eggOrange,
                    title: l10n.t('dailyReminders'),
                    subtitle: l10n.t('feedCollection'),
                    trailing: Switch(
                      value: appProvider.dailyReminders,
                      onChanged: (v) => appProvider.setDailyReminders(v),
                      activeColor: Colors.white,
                      activeTrackColor: AppColors.limeGreen,
                      thumbColor: WidgetStateProperty.resolveWith((states) {
                        return states.contains(WidgetState.selected)
                            ? Colors.white
                            : Colors.grey;
                      }),
                      trackOutlineColor:
                          WidgetStateProperty.all(Colors.transparent),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              _sectionLabel(theme, 'Privacy & Data (UU PDP)'),
              const SizedBox(height: 12),
              _buildGroupedCard(
                context,
                [
                  SettingsListItem(
                    grouped: true,
                    icon: Icons.shield_outlined,
                    iconBg: isDark
                        ? const Color(0xFF1A1A3A)
                        : const Color(0xFFE8EAF6),
                    iconColor: Colors.blueAccent,
                    title: l10n.t('privacyPolicy'),
                    subtitle: 'How we handle your data',
                    trailing: const Icon(Icons.chevron_right_rounded,
                        color: AppColors.textMedium, size: 20),
                    onTap: () => _showPrivacyDataViewer(l10n),
                  ),
                  Divider(
                      height: 1,
                      indent: 76,
                      color: theme.dividerColor.withOpacity(0.05)),
                  SettingsListItem(
                    grouped: true,
                    icon: Icons.library_books_rounded,
                    iconBg: isDark
                        ? const Color(0xFF1A1A3A)
                        : const Color(0xFFE8EAF6),
                    iconColor: Colors.blueAccent,
                    title: l10n.t('termsOfService'),
                    subtitle: 'Usage guidelines',
                    trailing: const Icon(Icons.chevron_right_rounded,
                        color: AppColors.textMedium, size: 20),
                    onTap: () => _showPolicySheet(
                        l10n, 'termsOfService', 'termsOfServiceContent'),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              _sectionLabel(theme, l10n.t('support')),
              const SizedBox(height: 12),
              _buildGroupedCard(
                context,
                [
                  SettingsListItem(
                    grouped: true,
                    icon: Icons.help_center_outlined,
                    iconBg: isDark
                        ? const Color(0xFF2E1A3A)
                        : const Color(0xFFF3E5F5),
                    iconColor: AppColors.accentPurple,
                    title: l10n.t('helpCenter'),
                    subtitle: 'FAQ & Contact Support',
                    trailing: const Icon(Icons.launch_rounded,
                        color: AppColors.textMedium, size: 18),
                    onTap: () => _showHelpCenter(l10n),
                  ),
                  Divider(
                      height: 1,
                      indent: 76,
                      color: theme.dividerColor.withOpacity(0.05)),
                  SettingsListItem(
                    grouped: true,
                    icon: Icons.star_border_rounded,
                    iconBg: isDark
                        ? const Color(0xFF3A3A10)
                        : const Color(0xFFFFFDE7),
                    iconColor: AppColors.eggOrange,
                    title: 'Rate App',
                    subtitle: 'Love Egg Tracker? Let us know!',
                    trailing: const Icon(Icons.chevron_right_rounded,
                        color: AppColors.textMedium, size: 20),
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Opening stores...')));
                    },
                  ),
                ],
              ),
              const SizedBox(height: 24),
              _sectionLabel(theme, 'Developer Mode'),
              const SizedBox(height: 12),
              _buildGroupedCard(
                context,
                [
                  /*
                  SettingsListItem(
                    grouped: true,
                    icon: Icons.analytics_outlined,
                    iconBg: isDark
                        ? const Color(0xFF1B2E1A)
                        : const Color(0xFFF9FBE7),
                    iconColor: AppColors.limeGreen,
                    title: l10n.t('generateDummyData'),
                    subtitle: 'Populate 30 days of demo data',
                    trailing: _isGeneratingData
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: AppColors.limeGreen))
                        : const Icon(Icons.auto_awesome_rounded,
                            color: AppColors.textMedium, size: 20),
                    onTap: () => _handleGenerateDummyData(l10n),
                  ),
                  Divider(
                      height: 1,
                      indent: 76,
                      color: theme.dividerColor.withOpacity(0.05)),
                  */
                  SettingsListItem(
                    grouped: true,
                    icon: Icons.unfold_more_double_rounded,
                    iconBg: isDark
                        ? const Color(0xFF3A1C3A)
                        : const Color(0xFFFCE4EC),
                    iconColor: Colors.pinkAccent,
                    title: 'Bypass Premium',
                    subtitle: 'Test premium output & limits',
                    trailing: Switch(
                      value: ref.watch(premiumBypassProvider),
                      onChanged: (v) =>
                          ref.read(premiumBypassProvider.notifier).state = v,
                      activeColor: Colors.white,
                      activeTrackColor: AppColors.limeGreen,
                      thumbColor: WidgetStateProperty.resolveWith((states) {
                        return states.contains(WidgetState.selected)
                            ? Colors.white
                            : Colors.grey;
                      }),
                      trackOutlineColor:
                          WidgetStateProperty.all(Colors.transparent),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 40),
              _buildDangerZoneCollapse(context, l10n),
              const SizedBox(height: 40),
              _logoutButton(l10n),
              const SizedBox(height: 24),
              _footer(l10n),
              const SizedBox(height: 100),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Row(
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
            child: Row(
              children: [
                Text(
                  l10n.t('settings'),
                  style: GoogleFonts.montserrat(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                    color: theme.textTheme.titleMedium?.color,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUpgradeBanner(BuildContext context, AppLocalizations l10n) {
    return GestureDetector(
      onTap: () => _showPremiumSheet(l10n),
      child: Container(
        width: double.infinity,
        height: 160,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.bottomLeft,
            end: Alignment.topRight,
            colors: [
              Color(0xFF5CC076),
              Color(0xFF81D494),
            ],
          ),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF5CC076).withOpacity(0.3),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            // Floating 3D Graph
            Positioned(
              right: -20,
              top: -10,
              bottom: -10,
              child: Image.asset(
                'assets/images/pro_upgrade_icon.png',
                fit: BoxFit.contain,
              ),
            ),
            // Content
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Pro\nMember',
                    style: GoogleFonts.montserrat(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      height: 1.1,
                    ),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      const Icon(Icons.north_east_rounded,
                          color: Colors.white, size: 16),
                      const SizedBox(width: 8),
                      Text(
                        'UPGRADE',
                        style: GoogleFonts.montserrat(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _profileCard(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final name = _userName.isNotEmpty ? _userName : l10n.t('guestUser');
    final email = _userEmail.isNotEmpty ? _userEmail : l10n.t('guestEmail');
    final profileData = ref.watch(userProfileProvider).value;
    final photoBase64 = profileData?['photo_base64'] as String?;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [const Color(0xFF1E1E2E), const Color(0xFF1A1A2A)]
              : [Colors.white, const Color(0xFFF8F9FA)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.3 : 0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () async {
              try {
                final picker = ImagePicker();
                final XFile? image = await picker.pickImage(
                    source: ImageSource.gallery,
                    maxWidth: 512,
                    maxHeight: 512,
                    imageQuality: 70);
                if (image == null) return;

                final bytes = await image.readAsBytes();
                final base64Image = base64Encode(bytes);

                if (_currentUser != null) {
                  await FirebaseFirestore.instance
                      .collection('users')
                      .doc(_currentUser!.uid)
                      .set({
                    'photo_base64': base64Image,
                    'updated_at': FieldValue.serverTimestamp(),
                  }, SetOptions(merge: true));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                        content: Text('Profile photo updated'),
                        backgroundColor: AppColors.primaryGreen,
                        behavior: SnackBarBehavior.floating));
                  }
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Failed to update photo')));
                }
              }
            },
            child: Stack(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    gradient: AppColors.limeGradient,
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: Colors.white.withOpacity(0.2), width: 2),
                    image: photoBase64 != null
                        ? DecorationImage(
                            image: MemoryImage(base64Decode(photoBase64)),
                            fit: BoxFit.cover,
                            alignment: Alignment.center,
                          )
                        : null,
                  ),
                  child: photoBase64 == null
                      ? Center(
                          child: Text(
                            name.isNotEmpty ? name[0].toUpperCase() : '?',
                            style: GoogleFonts.montserrat(
                              fontSize: 28,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textDark,
                            ),
                          ),
                        )
                      : null,
                ),
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: AppColors.limeGreen,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.add_a_photo_rounded,
                        size: 12, color: AppColors.textDark),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: GestureDetector(
              onTap: () => _showEditProfileDialog(l10n),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: GoogleFonts.montserrat(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.2,
                      color: theme.textTheme.titleMedium?.color,
                    ),
                  ),
                  Text(
                    email,
                    style: GoogleFonts.montserrat(
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      color: theme.textTheme.bodySmall?.color
                          ?.withOpacity(isDark ? 0.5 : 0.75),
                    ),
                  ),
                  Builder(
                    builder: (ctx) {
                      final farms = ref.watch(farmsProvider).value ?? [];
                      final selectedFarmId = ref.watch(selectedFarmIdProvider);
                      final farmName = farms.isNotEmpty
                          ? farms
                              .firstWhere((f) => f.id == selectedFarmId,
                                  orElse: () => farms.first)
                              .name
                          : null;
                      if (farmName == null) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: 4, bottom: 8),
                        child: Row(
                          children: [
                            Icon(Icons.store_rounded,
                                size: 11,
                                color: theme.textTheme.bodySmall?.color
                                    ?.withOpacity(0.4)),
                            const SizedBox(width: 4),
                            Text(farmName,
                                style: GoogleFonts.montserrat(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w400,
                                    color: theme.textTheme.bodySmall?.color
                                        ?.withOpacity(0.45))),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 6),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(ThemeData theme, String label) {
    final isDark = theme.brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        label.toUpperCase(),
        style: GoogleFonts.montserrat(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
          color:
              theme.textTheme.bodySmall?.color?.withOpacity(isDark ? 0.4 : 0.6),
        ),
      ),
    );
  }

  Widget _languageRow(BuildContext context, AppStateNotifier appProvider,
      AppLocalizations l10n) {
    final isId = appProvider.locale.languageCode == 'id';
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SettingsListItem(
      icon: Icons.translate_rounded,
      iconBg: isDark ? const Color(0xFF2A2A1A) : const Color(0xFFF9FBE7),
      iconColor: AppColors.limeGreen,
      title: l10n.t('language'),
      subtitle: isId ? 'Bahasa Indonesia' : 'English',
      trailing: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF121212) : const Color(0xFFEEEEEE),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: ['id', 'en'].map((code) {
            final sel = appProvider.locale.languageCode == code;
            return GestureDetector(
              onTap: () => appProvider.setLocale(Locale(code)),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: sel ? AppColors.limeGreen : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: sel
                      ? [
                          BoxShadow(
                            color: AppColors.limeGreen.withOpacity(0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          )
                        ]
                      : null,
                ),
                child: Text(
                  code.toUpperCase(),
                  style: GoogleFonts.montserrat(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: sel
                        ? AppColors.textDark
                        : Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.color
                            ?.withOpacity(0.4),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _logoutButton(AppLocalizations l10n) => Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(horizontal: 4),
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.red.withOpacity(0.1),
            foregroundColor: Colors.red,
            elevation: 0,
            padding: const EdgeInsets.symmetric(vertical: 18),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: Colors.red.withOpacity(0.2)),
            ),
          ),
          onPressed: () => _showLogoutConfirm(l10n),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.logout_rounded, size: 20),
              const SizedBox(width: 10),
              Text(
                l10n.t('logout'),
                style: GoogleFonts.montserrat(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                ),
              ),
            ],
          ),
        ),
      );

  Widget _footer(AppLocalizations l10n) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: Column(
        children: [
          Text(
            'Egg Tracker Pro',
            style: GoogleFonts.montserrat(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textMedium,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${l10n.t('appVersion')} 2.0.1 beta',
            style: GoogleFonts.montserrat(
              fontSize: 12,
              fontWeight: FontWeight.w400,
              color: AppColors.textMedium.withOpacity(isDark ? 0.5 : 0.8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGroupedCard(BuildContext context, List<Widget> children) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.cardTheme.color,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Column(
          children: children,
        ),
      ),
    );
  }

  Widget _buildDangerZoneCollapse(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Theme(
      data: theme.copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        leading: Icon(Icons.warning_amber_rounded, color: Colors.red[400]),
        title: Text(
          'Danger Zone',
          style: GoogleFonts.montserrat(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Colors.red[400],
          ),
        ),
        children: [
          const SizedBox(height: 8),
          _buildGroupedCard(
            context,
            [
              SettingsListItem(
                grouped: true,
                icon: Icons.delete_forever_rounded,
                iconBg:
                    isDark ? const Color(0xFF3A1A1A) : const Color(0xFFFFEBEE),
                iconColor: Colors.redAccent,
                title: 'Delete Account',
                subtitle: 'Permanently erase all your data',
                trailing: const Icon(Icons.chevron_right_rounded,
                    color: AppColors.textMedium, size: 20),
                onTap: () => _handleDeleteAccount(l10n),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
