import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../app_colors.dart';
import '../providers/financial_report_provider.dart';
import '../providers/farm_state_provider.dart';

class EggPriceCardDialog extends ConsumerStatefulWidget {
  final EggPriceCard? existingCard;
  final VoidCallback onSaved;

  const EggPriceCardDialog({
    super.key,
    this.existingCard,
    required this.onSaved,
  });

  @override
  ConsumerState<EggPriceCardDialog> createState() => _EggPriceCardDialogState();
}

class _EggPriceCardDialogState extends ConsumerState<EggPriceCardDialog> {
  final _labelCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    if (widget.existingCard != null) {
      _labelCtrl.text = widget.existingCard!.label;
      _priceCtrl.text = widget.existingCard!.pricePerKg > 0
          ? widget.existingCard!.pricePerKg.toStringAsFixed(0)
          : '';
    }
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final label = _labelCtrl.text.trim();
    final priceStr = _priceCtrl.text.trim();
    if (label.isEmpty || priceStr.isEmpty) return;

    final price = double.tryParse(priceStr) ?? 0;
    if (price <= 0) return;

    setState(() => _isSaving = true);

    final currentCards =
        (await ref.read(eggPriceCardsProvider.future)).toList();

    if (widget.existingCard != null) {
      final index =
          currentCards.indexWhere((c) => c.id == widget.existingCard!.id);
      if (index >= 0) {
        currentCards[index] = EggPriceCard(
          id: widget.existingCard!.id,
          label: label,
          pricePerKg: price,
        );
      }
    } else {
      if (currentCards.length < 4) {
        currentCards.add(EggPriceCard(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          label: label,
          pricePerKg: price,
        ));
      }
    }

    final farmId = ref.read(selectedFarmIdProvider);
    await saveEggPriceCards(currentCards, farmId?.toString());
    widget.onSaved();
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    if (widget.existingCard == null) return;

    setState(() => _isSaving = true);
    final currentCards =
        (await ref.read(eggPriceCardsProvider.future)).toList();
    currentCards.removeWhere((c) => c.id == widget.existingCard!.id);

    final farmId = ref.read(selectedFarmIdProvider);
    await saveEggPriceCards(currentCards, farmId?.toString());
    widget.onSaved();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isEditing = widget.existingCard != null;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
      child: Container(
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: isDark
              ? Colors.black.withOpacity(0.65)
              : Colors.white.withOpacity(0.80),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(
            color: isDark
                ? Colors.white.withOpacity(0.10)
                : Colors.black.withOpacity(0.06),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.5),
              blurRadius: 40,
              spreadRadius: 5,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isEditing ? 'Edit Harga Telur' : 'Tambah Harga Telur',
                  style: GoogleFonts.montserrat(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: theme.textTheme.titleLarge?.color,
                  ),
                ),
                if (isEditing)
                  IconButton(
                    onPressed: _isSaving ? null : _delete,
                    icon: const Icon(Icons.delete_outline,
                        color: AppColors.error),
                    tooltip: 'Hapus',
                  ),
              ],
            ),
            const SizedBox(height: 24),
            Text(
              'Grade Label',
              style: GoogleFonts.montserrat(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: isDark ? Colors.white54 : Colors.black54,
                  letterSpacing: 0.5),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.05),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: isDark ? Colors.white.withOpacity(0.1) : Colors.black.withOpacity(0.1)),
              ),
              child: TextField(
                controller: _labelCtrl,
                style: GoogleFonts.montserrat(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white : Colors.black),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  hintText: 'e.g. Grade A',
                  hintStyle: GoogleFonts.montserrat(
                      color: isDark ? Colors.white24 : Colors.black26,
                      fontSize: 18,
                      fontWeight: FontWeight.w600),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Harga (per kg)',
              style: GoogleFonts.montserrat(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: isDark ? Colors.white54 : Colors.black54,
                  letterSpacing: 0.5),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.05),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: isDark ? Colors.white.withOpacity(0.1) : Colors.black.withOpacity(0.1)),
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
                      width: 1,
                      height: 24,
                      color: isDark ? Colors.white.withOpacity(0.1) : Colors.black.withOpacity(0.1)),
                  Expanded(
                    child: TextField(
                      controller: _priceCtrl,
                      keyboardType: TextInputType.number,
                      style: GoogleFonts.montserrat(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white : Colors.black),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 16),
                        hintText: 'e.g. 25000',
                        hintStyle: GoogleFonts.montserrat(
                            color: isDark ? Colors.white24 : Colors.black26,
                            fontSize: 18,
                            fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    child: Text(
                      'Batal',
                      style: GoogleFonts.montserrat(
                        color: isDark ? Colors.white54 : Colors.black54,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: _isSaving ? null : _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.limeGreen,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: _isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.black,
                            ),
                          )
                        : Text(
                            'Simpan',
                            style: GoogleFonts.montserrat(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
