import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../app_colors.dart';
import '../providers/feed_provider.dart';
import '../l10n/app_localizations.dart';

class ManualAdjustmentSheet extends ConsumerStatefulWidget {
  const ManualAdjustmentSheet({super.key});

  @override
  ConsumerState<ManualAdjustmentSheet> createState() =>
      _ManualAdjustmentSheetState();
}

class _ManualAdjustmentSheetState extends ConsumerState<ManualAdjustmentSheet> {
  final _amountController = TextEditingController();
  bool _isAddition = true;
  String _selectedReason = 'Restock';

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);

    final List<String> reasons = [
      l10n.t('reasonRestock'),
      l10n.t('reasonSpillage'),
      l10n.t('reasonWeather'),
      l10n.t('reasonCorrection'),
      l10n.t('reasonQuality'),
    ];

    if (_selectedReason == 'Restock') {
      _selectedReason = l10n.t('reasonRestock');
    }

    return Container(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 32,
        bottom: MediaQuery.of(context).viewInsets.bottom + 32,
      ),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        border: Border.all(
          color: Colors.white.withOpacity(0.05),
          width: 0.5,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.withOpacity(0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            l10n.t('stockAdjustment'),
            style: GoogleFonts.montserrat(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : Colors.black,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.t('adjustFeedLevel'),
            style: GoogleFonts.montserrat(
              fontSize: 14,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 32),

          // Segmented Toggle for +/-
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withOpacity(0.05)
                  : Colors.grey.withOpacity(0.1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                _buildToggleButton(true, l10n.t('addStock'), AppColors.limeGreen),
                _buildToggleButton(false, l10n.t('subtract'), AppColors.accentPurple),
              ],
            ),
          ),
          const SizedBox(height: 32),

          // Amount Field
          TextField(
            controller: _amountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d*'))
            ],
            style: GoogleFonts.montserrat(
              fontSize: 24,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white : Colors.black,
            ),
            decoration: InputDecoration(
              hintText: '0.0',
              hintStyle:
                  GoogleFonts.montserrat(color: Colors.grey.withOpacity(0.3)),
              suffixText: 'kg',
              suffixStyle:
                  GoogleFonts.montserrat(fontSize: 16, color: Colors.grey),
              prefixIcon: Icon(
                _isAddition ? Icons.add_circle : Icons.remove_circle,
                color:
                    _isAddition ? AppColors.limeGreen : AppColors.accentPurple,
                size: 32,
              ),
              filled: true,
              fillColor: isDark
                  ? Colors.white.withOpacity(0.03)
                  : Colors.grey.withOpacity(0.03),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(20),
                borderSide: BorderSide.none,
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            ),
          ),
          const SizedBox(height: 24),

          // Quick Reason Dropdown
          Text(
            l10n.t('quickReason'),
            style: GoogleFonts.montserrat(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.grey,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withOpacity(0.03)
                  : Colors.grey.withOpacity(0.03),
              borderRadius: BorderRadius.circular(16),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selectedReason,
                isExpanded: true,
                dropdownColor: isDark ? const Color(0xFF2C2C2E) : Colors.white,
                items: reasons.map((String reason) {
                  return DropdownMenuItem<String>(
                    value: reason,
                    child: Text(
                      reason,
                      style: GoogleFonts.montserrat(
                        fontSize: 14,
                        color: isDark ? Colors.white : Colors.black,
                      ),
                    ),
                  );
                }).toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _selectedReason = value);
                },
              ),
            ),
          ),
          const SizedBox(height: 40),

          // Submit Button
          SizedBox(
            width: double.infinity,
            height: 64,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: (_isAddition
                            ? AppColors.limeGreen
                            : AppColors.accentPurple)
                        .withOpacity(0.3),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: ElevatedButton(
                onPressed: _handleSubmit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _isAddition
                      ? AppColors.limeGreen
                      : AppColors.accentPurple,
                  foregroundColor: _isAddition ? Colors.black : Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20)),
                  elevation: 0,
                ),
                child: Text(
                  _isAddition ? l10n.t('confirmAddition') : l10n.t('confirmDeduction'),
                  style: GoogleFonts.montserrat(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildToggleButton(bool value, String label, Color activeColor) {
    final isSelected = _isAddition == value;
    final isDark = Theme.of(context).brightness == Brightness.dark;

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

  void _handleSubmit() async {
    final l10n = AppLocalizations.of(context);
    final amountText = _amountController.text.trim();
    if (amountText.isEmpty) return;

    final amount = double.tryParse(amountText) ?? 0.0;
    if (amount <= 0) return;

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
            _selectedReason,
          );

      if (mounted) {
        Navigator.pop(context); // Pop loading
        Navigator.pop(context); // Pop sheet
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
}
