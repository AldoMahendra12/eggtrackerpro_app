import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../app_colors.dart';
import '../l10n/app_localizations.dart';

class EggStockAdjustmentDialog extends ConsumerStatefulWidget {
  final double currentStock;
  final Function(double, String) onAdjust;

  const EggStockAdjustmentDialog({
    super.key,
    required this.currentStock,
    required this.onAdjust,
  });

  @override
  ConsumerState<EggStockAdjustmentDialog> createState() =>
      _EggStockAdjustmentDialogState();
}

class _EggStockAdjustmentDialogState
    extends ConsumerState<EggStockAdjustmentDialog> {
  final _amountController = TextEditingController();
  final _otherReasonController = TextEditingController();
  bool _isAddition = true;

  @override
  void dispose() {
    _amountController.dispose();
    _otherReasonController.dispose();
    super.dispose();
  }

  void _handleSubmit() {
    final amountText = _amountController.text.trim();
    if (amountText.isEmpty) return;

    final amount = double.tryParse(amountText) ?? 0.0;
    if (amount <= 0) return;

    final String finalReason = _otherReasonController.text.trim();

    final double adjustment = _isAddition ? amount : -amount;
    final double newTotal = widget.currentStock + adjustment;

    widget.onAdjust(newTotal, finalReason.isEmpty ? (_isAddition ? 'Add' : 'Subtract') : finalReason);
    Navigator.pop(context);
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
                ? Colors.black.withOpacity(0.65)
                : Colors.white.withOpacity(0.75),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: isDark
                  ? Colors.white.withOpacity(0.12)
                  : Colors.black.withOpacity(0.08),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(isDark ? 0.3 : 0.05),
                blurRadius: 30,
                offset: const Offset(0, 10),
              )
            ],
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Pull Bar
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 20),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : Colors.black12,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Text(
                  l10n.languageCode == 'id' ? 'Penyesuaian Stok' : 'Stock Adjustment',
                  style: GoogleFonts.montserrat(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.languageCode == 'id' 
                    ? 'Sesuaikan jumlah stok telur secara manual' 
                    : 'Adjust egg stock level manually',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.montserrat(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: isDark ? Colors.white60 : AppColors.textMedium,
                  ),
                ),
                const SizedBox(height: 28),

                // Segmented Toggle for +/-
                Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withOpacity(0.06)
                        : Colors.black.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      _buildToggleButton(
                          true, l10n.languageCode == 'id' ? 'Tambah' : 'Add', AppColors.limeGreen, isDark),
                      _buildToggleButton(
                          false, l10n.languageCode == 'id' ? 'Kurangi' : 'Subtract', AppColors.accentPurple, isDark),
                    ],
                  ),
                ),
                const SizedBox(height: 28),

                // Amount Field
                Theme(
                  data: Theme.of(context).copyWith(
                    colorScheme: ColorScheme.fromSeed(
                      seedColor: _isAddition ? AppColors.limeGreen : AppColors.accentPurple,
                      brightness: isDark ? Brightness.dark : Brightness.light,
                    ),
                  ),
                  child: TextField(
                    controller: _amountController,
                    autofocus: true,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d*'))
                    ],
                    style: GoogleFonts.montserrat(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                      color: isDark ? Colors.white : AppColors.textDark,
                    ),
                    textAlign: TextAlign.center,
                    decoration: InputDecoration(
                      hintText: '0',
                      hintStyle: GoogleFonts.montserrat(color: Colors.grey.withOpacity(0.3)),
                      suffixText: l10n.languageCode == 'id' ? 'butir' : 'eggs',
                      suffixStyle: GoogleFonts.montserrat(
                        fontSize: 16, 
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.withOpacity(0.6)
                      ),
                      filled: true,
                      fillColor: isDark
                          ? Colors.white.withOpacity(0.03)
                          : Colors.black.withOpacity(0.02),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20),
                        borderSide: BorderSide(
                          color: (_isAddition ? AppColors.limeGreen : AppColors.accentPurple).withOpacity(0.2),
                          width: 1.5,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20),
                        borderSide: BorderSide(
                          color: (_isAddition ? AppColors.limeGreen : AppColors.accentPurple).withOpacity(0.1),
                          width: 1.5,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20),
                        borderSide: BorderSide(
                          color: _isAddition ? AppColors.limeGreen : AppColors.accentPurple,
                          width: 2.5,
                        ),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Notes Field
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Text(
                      (l10n.languageCode == 'id' ? 'Catatan' : 'Notes').toUpperCase(),
                      style: GoogleFonts.montserrat(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                        color: isDark ? Colors.white38 : Colors.black45,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _otherReasonController,
                  maxLines: 2,
                  style: GoogleFonts.montserrat(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: isDark ? Colors.white : AppColors.textDark,
                  ),
                  decoration: InputDecoration(
                    hintText: l10n.languageCode == 'id' ? 'Tulis catatan atau alasan...' : 'Write notes or reason...',
                    hintStyle: GoogleFonts.montserrat(color: Colors.grey.withOpacity(0.5)),
                    filled: true,
                    fillColor: isDark
                        ? Colors.white.withOpacity(0.03)
                        : Colors.black.withOpacity(0.02),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: Colors.grey.withOpacity(0.2)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: _isAddition ? AppColors.limeGreen : AppColors.accentPurple, width: 2),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  ),
                ),
                const SizedBox(height: 32),

                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(
                          l10n.languageCode == 'id' ? 'Batal' : 'Cancel',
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
                              ? (l10n.languageCode == 'id'
                                  ? 'Tambah Stok'
                                  : 'Add Stock')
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
