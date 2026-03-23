import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../app_colors.dart';
import '../models/cage.dart';
import '../models/egg_log.dart';
import '../providers/egg_log_state_provider.dart';
import '../providers/farm_state_provider.dart';

class FCRInputDialog extends ConsumerStatefulWidget {
  final Cage cage;
  final EggLog? existingLog;

  const FCRInputDialog({
    super.key,
    required this.cage,
    this.existingLog,
  });

  @override
  ConsumerState<FCRInputDialog> createState() => _FCRInputDialogState();
}

class _FCRInputDialogState extends ConsumerState<FCRInputDialog> {
  final _feedController = TextEditingController();
  final _eggCountController = TextEditingController();
  final _eggWeightController = TextEditingController();
  double _calculatedFCR = 0.0;
  double _estimatedWeight = 0.0;

  @override
  void initState() {
    super.initState();
    if (widget.existingLog != null) {
      _feedController.text = widget.existingLog!.feedKg?.toString() ?? '';
      _eggCountController.text = widget.existingLog!.totalEggs.toString();
      _eggWeightController.text = widget.existingLog!.eggWeightKg?.toString() ?? '';
    }
    _calculateFCR();
  }

  void _calculateFCR() {
    final feedInput = double.tryParse(_feedController.text);
    final eggCount = double.tryParse(_eggCountController.text) ?? 0.0;
    final eggWeight = double.tryParse(_eggWeightController.text);

    // Default feed estimate: birds * daily_target_grams / 1000
    final defaultFeed = (widget.cage.totalBirds * widget.cage.dailyFeedTargetGrams) / 1000.0;
    final effectiveFeed = feedInput ?? defaultFeed;

    setState(() {
      final isDuck = widget.cage.birdType.toLowerCase().contains('duck');
      final avgWt = isDuck ? 0.07 : 0.062;

      if (eggWeight != null && eggWeight > 0) {
        _calculatedFCR = effectiveFeed / eggWeight;
        _estimatedWeight = 0;
      } else {
        _estimatedWeight = eggCount * avgWt;
        _calculatedFCR = (_estimatedWeight > 0) ? effectiveFeed / _estimatedWeight : 0.0;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isDuck = widget.cage.birdType.toLowerCase().contains('duck');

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
                'Log Efisiensi Pakan (FCR)',
                style: GoogleFonts.montserrat(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white : AppColors.textDark,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                widget.cage.name,
                style: GoogleFonts.montserrat(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  color: isDark ? Colors.white60 : AppColors.textMedium,
                ),
              ),
              const SizedBox(height: 24),
              _buildInputField(
                label: 'Pakan Digunakan (kg)',
                controller: _feedController,
                icon: Icons.rice_bowl_rounded,
                isDark: isDark,
              ),
              const SizedBox(height: 20),
              _buildInputField(
                label: 'Jumlah Telur (Butir)',
                controller: _eggCountController,
                icon: Icons.egg_rounded,
                isDark: isDark,
              ),
              if (!isDuck) ...[
                const SizedBox(height: 20),
                _buildInputField(
                  label: 'Berat Telur (kg) - Opsional',
                  controller: _eggWeightController,
                  icon: Icons.monitor_weight_rounded,
                  isDark: isDark,
                ),
              ],
              // Estimation Hint
              if (_calculatedFCR > 0) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppColors.limeGreen.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        (double.tryParse(_feedController.text) == null || (double.tryParse(_eggWeightController.text) == null && !isDuck))
                            ? Icons.auto_awesome_rounded
                            : Icons.check_circle_outline,
                        color: AppColors.limeGreen,
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          (double.tryParse(_feedController.text) == null)
                              ? 'Menggunakan Estimasi Pakan: ${(widget.cage.totalBirds * widget.cage.dailyFeedTargetGrams / 1000).toStringAsFixed(1)} kg'
                              : (double.tryParse(_eggWeightController.text) == null && !isDuck)
                                  ? 'Menggunakan Estimasi Berat: ${_estimatedWeight.toStringAsFixed(2)} kg'
                                  : 'Menggunakan Data Akurat',
                          style: GoogleFonts.montserrat(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AppColors.limeGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 32),
              Container(
                padding:
                    const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                decoration: BoxDecoration(
                  gradient: AppColors.limeGradient,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'HASIL FCR',
                          style: GoogleFonts.montserrat(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.black54,
                          ),
                        ),
                        Text(
                          _calculatedFCR.toStringAsFixed(3),
                          style: GoogleFonts.montserrat(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: Colors.black,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      isDuck ? 'kg/butir' : 'kg/kg',
                      style: GoogleFonts.montserrat(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(
                        'Batal',
                        style: GoogleFonts.montserrat(
                            color: isDark ? Colors.white60 : Colors.black54),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: _calculatedFCR > 0 ? _onSave : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.textDark,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                      ),
                      child: Text(
                        'Simpan Log',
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

  Widget _buildInputField({
    required String label,
    required TextEditingController controller,
    required IconData icon,
    required bool isDark,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.montserrat(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: isDark ? Colors.white38 : Colors.black45,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => _calculateFCR(),
          style: GoogleFonts.montserrat(
            color: isDark ? Colors.white : AppColors.textDark,
            fontWeight: FontWeight.w600,
          ),
          decoration: InputDecoration(
            prefixIcon: Icon(icon, color: AppColors.limeGreen, size: 20),
            filled: true,
            fillColor: isDark
                ? Colors.white.withOpacity(0.05)
                : Colors.black.withOpacity(0.02),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
            contentPadding: const EdgeInsets.symmetric(vertical: 16),
          ),
        ),
      ],
    );
  }

  Future<void> _onSave() async {
    final feed = double.tryParse(_feedController.text) ?? 0.0;
    final eggCount = double.tryParse(_eggCountController.text) ?? 0.0;
    final eggWeight = double.tryParse(_eggWeightController.text) ?? 0.0;

    final farmId = ref.read(selectedFarmIdProvider);
    if (farmId == null) return;

    final now = DateTime.now();

    final newLog = EggLog(
      id: widget.existingLog?.id,
      date: widget.existingLog?.date ?? DateTime(now.year, now.month, now.day),
      farmId: farmId,
      cageId: widget.cage.id!,
      totalEggs: eggCount.toInt(),
      feedKg: feed,
      eggWeightKg: eggWeight > 0 ? eggWeight : null,
      createdAt: widget.existingLog?.createdAt ?? now,
      updatedAt: now,
    );

    try {
      await ref.read(eggLogRepositoryProvider).createEggLog(newLog);
      ref.invalidate(recentLogsProvider);
      ref.invalidate(todayLogsForFarmProvider);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }
}
