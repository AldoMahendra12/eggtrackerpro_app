import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../app_colors.dart';
import '../providers/feed_provider.dart';
import '../l10n/app_localizations.dart';

class ManualAdjustmentDialog extends ConsumerStatefulWidget {
  const ManualAdjustmentDialog({super.key});

  @override
  ConsumerState<ManualAdjustmentDialog> createState() =>
      _ManualAdjustmentDialogState();
}

class _ManualAdjustmentDialogState
    extends ConsumerState<ManualAdjustmentDialog> {
  final _amountController = TextEditingController();
  final _otherReasonController = TextEditingController();
  bool _isAddition = true;

  @override
  void dispose() {
    _amountController.dispose();
    _otherReasonController.dispose();
    super.dispose();
  }

  void _handleSubmit() async {
    final l10n = AppLocalizations.of(context);
    final amountText = _amountController.text.trim();
    if (amountText.isEmpty) return;

    final amount = double.tryParse(amountText) ?? 0.0;
    if (amount <= 0) return;

    final String finalReason = _otherReasonController.text.trim();

    // Show loading indicator
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
          child: CircularProgressIndicator(color: AppColors.limeGreen)),
    );

    try {
      await ref.read(feedRepositoryProvider).manualStockAdjustment(
            amount,
            _isAddition,
            finalReason.isEmpty ? (_isAddition ? 'Add' : 'Subtract') : finalReason,
          );

      if (mounted) {
        Navigator.pop(context); // Pop loading
        Navigator.pop(context); // Pop dialog
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.t('stockUpdated')),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context); // Pop loading
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${l10n.t('stockUpdateFailed')}: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);

    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
      child: Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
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
                l10n.t('stockAdjustment'),
                style: GoogleFonts.montserrat(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white : AppColors.textDark,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.t('adjustFeedLevel'),
                textAlign: TextAlign.center,
                style: GoogleFonts.montserrat(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  color: isDark ? Colors.white60 : AppColors.textMedium,
                ),
              ),
              const SizedBox(height: 24),

              // Segmented Toggle for +/-
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withOpacity(0.05)
                      : Colors.black.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    _buildToggleButton(
                        true, l10n.t('addStock'), AppColors.limeGreen, isDark),
                    _buildToggleButton(
                        false, l10n.t('subtract'), AppColors.accentPurple, isDark),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Amount Field
              TextField(
                controller: _amountController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d*'))
                ],
                style: GoogleFonts.montserrat(
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white : AppColors.textDark,
                ),
                decoration: InputDecoration(
                  hintText: '0.0',
                  hintStyle: GoogleFonts.montserrat(
                      color: Colors.grey.withOpacity(0.5)),
                  suffixText: 'kg',
                  suffixStyle:
                      GoogleFonts.montserrat(fontSize: 16, color: Colors.grey),
                  prefixIcon: Icon(
                    _isAddition ? Icons.add_circle : Icons.remove_circle,
                    color: _isAddition
                        ? AppColors.limeGreen
                        : AppColors.accentPurple,
                    size: 24,
                  ),
                  filled: true,
                  fillColor: isDark
                      ? Colors.white.withOpacity(0.05)
                      : Colors.black.withOpacity(0.02),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                ),
              ),
              const SizedBox(height: 20),

              // Notes Field
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  l10n.languageCode == 'id' ? 'CATATAN' : 'NOTES',
                  style: GoogleFonts.montserrat(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: isDark ? Colors.white38 : Colors.black45,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _otherReasonController,
                maxLines: 2,
                style: GoogleFonts.montserrat(
                  fontSize: 14,
                  color: isDark ? Colors.white : AppColors.textDark,
                ),
                decoration: InputDecoration(
                  hintText: l10n.languageCode == 'id' ? 'Tulis catatan atau alasan...' : 'Write notes or reason...',
                  hintStyle: GoogleFonts.montserrat(
                      color: Colors.grey.withOpacity(0.5)),
                  filled: true,
                  fillColor: isDark
                      ? Colors.white.withOpacity(0.05)
                      : Colors.black.withOpacity(0.02),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(
                        color: _isAddition
                            ? AppColors.limeGreen
                            : AppColors.accentPurple,
                        width: 2),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 14),
                ),
              ),
              const SizedBox(height: 32),

              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(
                        l10n.t('cancel'),
                        style: GoogleFonts.montserrat(
                            color: isDark ? Colors.white60 : Colors.black54),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: _handleSubmit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _isAddition
                            ? AppColors.limeGreen
                            : AppColors.accentPurple,
                        foregroundColor:
                            _isAddition ? Colors.black : Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                        elevation: 4,
                        shadowColor: (_isAddition
                                ? AppColors.limeGreen
                                : AppColors.accentPurple)
                            .withOpacity(0.5),
                      ),
                      child: Text(
                        _isAddition
                            ? l10n.t('addStock')
                            : (l10n.languageCode == 'id'
                                ? 'Kurangi Stok'
                                : 'Subtract Stock'),
                        style:
                            GoogleFonts.montserrat(fontWeight: FontWeight.w600),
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
  }

  Widget _buildToggleButton(
      bool value, String label, Color activeColor, bool isDark) {
    final isSelected = _isAddition == value;

    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _isAddition = value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOut,
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? activeColor : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(
            child: Text(
              label,
              style: GoogleFonts.montserrat(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected
                    ? (value ? Colors.black : Colors.white)
                    : (isDark
                        ? Colors.white.withOpacity(0.5)
                        : Colors.black.withOpacity(0.5)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
