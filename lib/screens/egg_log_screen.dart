import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../app_colors.dart';
import '../providers/app_state_provider.dart';
import '../providers/cage_state_provider.dart';
import '../providers/egg_log_state_provider.dart';
import '../providers/farm_state_provider.dart';
import '../l10n/app_localizations.dart';
import '../models/cage.dart';
import '../models/egg_log.dart';
import '../models/farm.dart';
import 'package:intl/intl.dart';
import 'dart:ui';
import '../services/ad_manager.dart';
import '../providers/user_profile_provider.dart';
import '../widgets/success_notification.dart';
import '../providers/egg_stock_provider.dart';
import '../providers/financial_report_provider.dart';
import '../widgets/add_barn_dialog.dart';
import '../models/stock_log.dart';
import '../providers/feed_provider.dart';

class EggLogScreen extends ConsumerStatefulWidget {
  const EggLogScreen({super.key});

  @override
  ConsumerState<EggLogScreen> createState() => _EggLogScreenState();
}

class _EggLogScreenState extends ConsumerState<EggLogScreen>
    with SingleTickerProviderStateMixin {
  int _selectedBarnIndex = 0;
  final TextEditingController _totalEggsController =
      TextEditingController(text: '0');
      
  // Dynamic grade controllers
  final Map<String, TextEditingController> _gradeControllers = {};
  final Map<String, FocusNode> _gradeFocusNodes = {};
  final Map<String, TextEditingController> _gradePriceControllers = {};
  final Map<String, FocusNode> _gradePriceFocusNodes = {};

  bool _isSaved = false;
  DateTime _selectedDate = DateTime.now();
  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _feedController =
      TextEditingController(text: '0');
  final TextEditingController _eggWeightController =
      TextEditingController(text: '0');
  final TextEditingController _mortalityController =
      TextEditingController(text: '0');
  final TextEditingController _cullController =
      TextEditingController(text: '0');

  final FocusNode _totalFocusNode = FocusNode();
  final FocusNode _feedFocusNode = FocusNode();
  final FocusNode _weightFocusNode = FocusNode();
  final FocusNode _mortalityFocusNode = FocusNode();
  final FocusNode _cullFocusNode = FocusNode();

  late AnimationController _saveAnimController;
  late Animation<double> _saveAnimation;

  @override
  void initState() {
    super.initState();
    _setupAutoClearFocus(_totalFocusNode, _totalEggsController);
    _setupAutoClearFocus(_feedFocusNode, _feedController);
    _setupAutoClearFocus(_weightFocusNode, _eggWeightController);
    _setupAutoClearFocus(_mortalityFocusNode, _mortalityController);
    _setupAutoClearFocus(_cullFocusNode, _cullController);

    _saveAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _saveAnimation = CurvedAnimation(
      parent: _saveAnimController,
      curve: Curves.elasticOut,
    );
    
    _totalEggsController.addListener(() => setState(() {}));
  }

  void _initGradeController(String grade) {
    if (!_gradeControllers.containsKey(grade)) {
      final controller = TextEditingController(text: '0');
      final focusNode = FocusNode();
      _gradeControllers[grade] = controller;
      _gradeFocusNodes[grade] = focusNode;
      _setupAutoClearFocus(focusNode, controller);
      controller.addListener(() => setState(() {}));

      // Initialize Price Controller - match by ID first, then label
      final priceCards = ref.read(eggPriceCardsProvider).value ?? [];
      final card = priceCards.firstWhere(
        (c) => c.id == grade || c.label.toLowerCase() == grade.toLowerCase(),
        orElse: () => EggPriceCard(id: '', label: '', pricePerKg: 0),
      );

      final priceController = TextEditingController(
          text: card.pricePerKg > 0 ? card.pricePerKg.toStringAsFixed(0) : '0');
      final priceFocusNode = FocusNode();
      _gradePriceControllers[grade] = priceController;
      _gradePriceFocusNodes[grade] = priceFocusNode;
      _setupAutoClearFocus(priceFocusNode, priceController);
      priceController.addListener(() => setState(() {}));
    }
  }

  void _setupAutoClearFocus(
      FocusNode focusNode, TextEditingController controller) {
    focusNode.addListener(() {
      if (focusNode.hasFocus && controller.text == '0') {
        controller.clear();
      } else if (!focusNode.hasFocus && controller.text.isEmpty) {
        controller.text = '0';
      }
    });
  }

  @override
  void dispose() {
    _saveAnimController.dispose();
    _notesController.dispose();
    _totalEggsController.dispose();
    _feedController.dispose();
    _eggWeightController.dispose();
    _mortalityController.dispose();
    _cullController.dispose();
    
    _totalFocusNode.dispose();
    _feedFocusNode.dispose();
    _weightFocusNode.dispose();
    _mortalityFocusNode.dispose();
    _cullFocusNode.dispose();
    
    for (var c in _gradeControllers.values) {
      c.dispose();
    }
    for (var f in _gradeFocusNodes.values) {
      f.dispose();
    }
    for (var c in _gradePriceControllers.values) {
      c.dispose();
    }
    for (var f in _gradePriceFocusNodes.values) {
      f.dispose();
    }
    super.dispose();
  }

  void _onSave(AppLocalizations l10n) async {
    final totalEggs = int.tryParse(_totalEggsController.text) ?? 0;
    final feedKg = double.tryParse(_feedController.text) ?? 0.0;
    final eggWeightKg = double.tryParse(_eggWeightController.text) ?? 0.0;
    final mortalityCount = int.tryParse(_mortalityController.text) ?? 0;
    final cullCount = int.tryParse(_cullController.text) ?? 0;

    if (totalEggs <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.t('pleaseEnterTotalEggs'))),
      );
      return;
    }

    final barns = ref.watch(currentFarmCagesProvider).value ?? [];
    if (barns.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.t('pleaseAddBarnFirst'))),
      );
      return;
    }

    final selectedCage = barns[_selectedBarnIndex < barns.length ? _selectedBarnIndex : 0];
    final isChicken = selectedCage.birdType.toLowerCase().contains('chicken');
    
    // Sync broken count: get value from "broken" grade input.
    // Use Case-Insensitive keys for 'broken' grade entry.
    final brokenValue = double.tryParse(_gradeControllers['broken']?.text ?? 
                        _gradeControllers['Broken']?.text ?? '0') ?? 0.0;
    // Always treat as pieces (butir) as per the UI labels.
    final brokenEggs = brokenValue.round();

    // --- ANTICIPATION SAFEGUARDS ---

    // 1. Productivity Check (> 100%) - HARD RESTRICTION
    if (totalEggs > selectedCage.totalBirds) {
      await showDialog(
        context: context,
        barrierColor: Colors.black.withOpacity(0.6),
        builder: (context) {
          final isDarkInner = Theme.of(context).brightness == Brightness.dark;
          return BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Dialog(
              backgroundColor: Colors.transparent,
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
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.error_outline_rounded,
                            color: AppColors.error, size: 28),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            l10n.languageCode == 'id'
                                ? 'Kesalahan Input'
                                : 'Input Error',
                            style: GoogleFonts.montserrat(
                                fontWeight: FontWeight.w600, fontSize: 18,
                                color: Theme.of(context).textTheme.titleMedium?.color),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      l10n.languageCode == 'id'
                          ? 'Total telur ($totalEggs) tidak boleh melebihi jumlah burung (${selectedCage.totalBirds}). Silakan periksa kembali data Anda.'
                          : 'Total eggs ($totalEggs) cannot exceed the number of birds (${selectedCage.totalBirds}). Please check your data again.',
                      style: GoogleFonts.montserrat(
                          fontSize: 14,
                          color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.7)),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.limeGreen,
                          foregroundColor: Colors.black,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: Text(
                          'OK',
                          style: GoogleFonts.montserrat(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
      return; // BLOCK SAVE
    }

    // 2. Duplicate Entry Check
    final hasExisting = await ref
        .read(eggLogRepositoryProvider)
        .checkExistingLog(selectedCage.id!, _selectedDate);

    if (hasExisting) {
      final confirm = await _showWarningDialog(
        title: l10n.languageCode == 'id' ? 'Data Sudah Ada' : 'Duplicate Entry',
        content: l10n.languageCode == 'id'
            ? 'Data telur untuk kandang ini pada tanggal ini sudah ada. Ingin menambah data lagi?'
            : 'A log already exists for this barn on this date. Do you want to add another one?',
      );
      if (confirm != true) return;
    }

    // --- END SAFEGUARDS ---

    final userProfile = ref.read(userProfileProvider).value;
    final currentPrice =
        (userProfile?['current_egg_price'] as num?)?.toDouble();

    // Collect Grades
    Map<String, double> grades = {};
    Map<String, double> gradePrices = {};
    _gradeControllers.forEach((key, controller) {
      final val = double.tryParse(controller.text) ?? 0.0;
      if (val > 0) {
        grades[key] = val;
      }
    });

    _gradePriceControllers.forEach((key, controller) {
      final val = double.tryParse(controller.text) ?? 0.0;
      if (val > 0) {
        gradePrices[key] = val;
      }
    });

    // --- GRADES VALIDATION ---
    double gradesSum = 0;
    grades.forEach((_, value) => gradesSum += value);

    if (grades.isNotEmpty) {
      if (isChicken) {
        // For chickens, grades are in pieces (butir) just like totalEggs
        if (gradesSum != totalEggs) {
          final confirm = await _showWarningDialog(
            title: l10n.languageCode == 'id' ? 'Jumlah Telur Berbeda' : 'Grade Count Mismatch',
            content: l10n.languageCode == 'id'
                ? 'Total telur ($totalEggs) berbeda dengan jumlah rincian grade (${gradesSum.toInt()}). Tetap simpan?'
                : 'Total eggs ($totalEggs) differs from the sum of grades (${gradesSum.toInt()}). Save anyway?',
          );
          if (confirm != true) return;
        }
      } else if (gradesSum != totalEggs) {
        final confirm = await _showWarningDialog(
          title: l10n.languageCode == 'id' ? 'Jumlah Telur Berbeda' : 'Grade Count Mismatch',
          content: l10n.languageCode == 'id'
              ? 'Total telur ($totalEggs) berbeda dengan jumlah rincian grade ($gradesSum). Tetap simpan?'
              : 'Total eggs ($totalEggs) differs from the sum of grades ($gradesSum). Save anyway?',
        );
        if (confirm != true) return;
      }
    }

    final newLog = EggLog(
      farmId: selectedCage.farmId,
      cageId: selectedCage.id!,
      totalEggs: totalEggs,
      brokenEggs: brokenEggs,
      grades: grades,
      gradePrices: gradePrices,
      feedKg: feedKg > 0 ? feedKg : null,
      eggWeightKg: eggWeightKg > 0 ? eggWeightKg : null,
      eggPrice: currentPrice,
      notes: _notesController.text,
      date: _selectedDate,
      mortalityCount: mortalityCount,
      cullCount: cullCount,
    );

    final logId = await ref.read(eggLogRepositoryProvider).createEggLog(newLog);

    // Update Egg Stock
    final goodEggs = totalEggs - brokenEggs;
    if (goodEggs > 0) {
      await ref.read(eggStockRepositoryProvider).updateStock(
            goodEggs,
            'Produksi: ${selectedCage.name}',
            'production',
            metadata: {'log_id': logId},
          );
    }

    // Update Feed Stock (Inventory)
    // 1. If user entered feedKg, use it.
    // 2. Otherwise, estimate from cage.dailyFeedTargetGrams
    double finalFeedUsedKg = feedKg;
    bool isEstimated = false;

    if (finalFeedUsedKg <= 0) {
      finalFeedUsedKg = (selectedCage.totalBirds * selectedCage.dailyFeedTargetGrams) / 1000.0;
      isEstimated = true;
    }

    if (finalFeedUsedKg > 0) {
      await ref.read(feedRepositoryProvider).addStockLog(StockLog(
            type: isEstimated ? 'AUTO_DECAY' : 'MANUAL_ADJ',
            amountKg: -finalFeedUsedKg,
            timestamp: DateTime.now(),
            reason: 'Consumption: ${selectedCage.name}${isEstimated ? ' (Estimated)' : ''}',
          ));
      ref.invalidate(feedStockProvider);
      ref.invalidate(stockLogsProvider);
    }

    ref.invalidate(currentFarmCagesProvider);

    ref.invalidate(recentLogsProvider);
    ref.invalidate(todayLogsForFarmProvider);
    ref.invalidate(todayTotalEggsProvider);
    ref.invalidate(todayGoodEggsProvider);
    ref.invalidate(thisMonthTotalEggsProvider);
    ref.invalidate(financialReportProvider);
    ref.invalidate(eggPriceCardsProvider);

    final isPremium = ref.read(isPremiumProvider);
    if (!isPremium) {
      ref.read(adManagerProvider).incrementLogAndShowInterstitialIfReady();
    }

    setState(() => _isSaved = true);
    _saveAnimController.forward();
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() {
          _isSaved = false;
          _totalEggsController.text = '0';
          _gradeControllers.forEach((_, c) => c.text = '0');
          _feedController.text = '0';
          _eggWeightController.text = '0';
          _mortalityController.text = '0';
          _cullController.text = '0';
          _notesController.clear();
          _selectedDate = DateTime.now();
        });
        _saveAnimController.reset();
      }
    });
  }

  Future<bool?> _showWarningDialog({required String title, required String content}) {
    return showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withOpacity(0.6),
      builder: (context) {
        final isDarkInner = Theme.of(context).brightness == Brightness.dark;
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Dialog(
            backgroundColor: Colors.transparent,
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
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.warning_amber_rounded,
                          color: Colors.orange, size: 28),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          title,
                          style: GoogleFonts.montserrat(
                              fontWeight: FontWeight.w600, fontSize: 18,
                              color: Theme.of(context).textTheme.titleMedium?.color),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    content,
                    style: GoogleFonts.montserrat(
                        fontSize: 14,
                        color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.7)),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: Text(
                          'Batal',
                          style: GoogleFonts.montserrat(
                              color: Colors.grey, fontWeight: FontWeight.w500),
                        ),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton(
                        onPressed: () => Navigator.pop(context, true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.limeGreen,
                          foregroundColor: Colors.black,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12),
                        ),
                        child: Text(
                          'Lanjutkan',
                          style: GoogleFonts.montserrat(fontWeight: FontWeight.bold),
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

  @override
  Widget build(BuildContext context) {
    final appProvider = ref.watch(appStateProvider);
    final l10n = AppLocalizations(appProvider.locale.languageCode);
    final theme = Theme.of(context);

    final cagesAsync = ref.watch(currentFarmCagesProvider);
    final selectedFarmId = ref.watch(selectedFarmIdProvider);
    final farms = ref.watch(farmsProvider).value ?? [];
    final currentFarm = farms.firstWhere((f) => f.id == selectedFarmId, 
        orElse: () => Farm(name: '', createdDate: DateTime.now()));

    // Initialize grades from farm or defaults
    final isDuckType = currentFarm.animalType?.toLowerCase().contains('duck') ?? false;
    final grades = List<String>.from(currentFarm.eggGrades ?? (isDuckType 
        ? ['grade_a', 'grade_b', 'grade_c'] 
        : ['brown', 'white']));
    // Use Case-Insensitive check to avoid duplicates like 'Broken' and 'broken'
    final containsBroken = grades.any((g) => g.toLowerCase() == 'broken');
    if (!containsBroken) {
      grades.add('broken');
    }
        
    for (var g in grades) {
      _initGradeController(g);
    }

    // Reactively populate prices when data arrives
    ref.listen(eggPriceCardsProvider, (previous, next) {
      next.whenData((cards) {
        for (var card in cards) {
          final grade = card.id; 
          final ctrl = _gradePriceControllers[grade];
          if (ctrl != null && (ctrl.text == '0' || ctrl.text.isEmpty)) {
            ctrl.text = card.pricePerKg > 0 ? card.pricePerKg.toStringAsFixed(0) : '0';
          }
        }
      });
    });

    // Also check current state (for already-loaded data)
    final initialPriceCards = ref.watch(eggPriceCardsProvider).value;
    if (initialPriceCards != null) {
      for (var card in initialPriceCards) {
        final grade = card.id;
        final ctrl = _gradePriceControllers[grade];
        if (ctrl != null && (ctrl.text == '0' || ctrl.text.isEmpty)) {
          ctrl.text = card.pricePerKg > 0 ? card.pricePerKg.toStringAsFixed(0) : '0';
        }
      }
    }

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: cagesAsync.isLoading
            ? Center(
                child: CircularProgressIndicator(color: theme.primaryColor))
            : Builder(
                builder: (context) {
                  final barns = cagesAsync.value ?? [];
                  return Stack(
                    children: [
                      SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 16),
                            _buildHeader(l10n),
                            const SizedBox(height: 16),
                            _buildDateSection(l10n),
                            const SizedBox(height: 16),
                            _buildAddBarnCard(l10n),
                            const SizedBox(height: 20),
                            _buildBarnSelector(barns),
                            const SizedBox(height: 20),
                            _buildTotalCollection(l10n),
                            const SizedBox(height: 16),
                            _buildGradedInputSection(
                                l10n,
                                barns.isNotEmpty
                                    ? barns[_selectedBarnIndex < barns.length
                                        ? _selectedBarnIndex
                                        : 0]
                                    : Cage(
                                        farmId: selectedFarmId ?? 0,
                                        name: l10n.languageCode == 'id'
                                            ? 'Belum ada kandang'
                                            : 'No barn yet',
                                        birdType: currentFarm.animalType ?? 'chicken',
                                        totalBirds: 0,
                                        initialBirds: 0,
                                        ageInWeeks: 0,
                                        startProductionDate: DateTime.now(),
                                        status: 'Active',
                                        dailyFeedTargetGrams: 120,
                                      ),
                                currentFarm),
                            const SizedBox(height: 16),
                            _buildMortalityInputs(l10n),
                            const SizedBox(height: 16),
                            _buildNotesField(l10n),
                            const SizedBox(height: 24),
                            _buildBottomActions(l10n),
                            const SizedBox(height: 40),
                          ],
                        ),
                      ),
                      // Success toast
                      if (_isSaved)
                        Positioned(
                          top: 8,
                          left: 20,
                          right: 20,
                          child: ScaleTransition(
                            scale: _saveAnimation,
                            child: SuccessNotification(
                              title: l10n.t('logSavedTitle'),
                              subtitle: l10n.t('logSavedSubtitle'),
                              onDismiss: () {
                                if (mounted) {
                                  setState(() => _isSaved = false);
                                  _saveAnimController.reset();
                                }
                              },
                            ),
                          ),
                        ),
                    ], // end Stack children
                  ); // end Stack
                }, // end Builder builder
              ), // end Builder
      ), // end SafeArea
    ); // end Scaffold
  } // end build

  Widget _buildHeader(AppLocalizations l10n) {
    final theme = Theme.of(context);
    return Row(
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
            l10n.languageCode == 'id' ? 'Update Harian' : 'Daily Update',
            style: GoogleFonts.montserrat(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
              color: theme.textTheme.titleMedium?.color,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDateSection(AppLocalizations l10n) {
    final bool isToday = _selectedDate.year == DateTime.now().year &&
        _selectedDate.month == DateTime.now().month &&
        _selectedDate.day == DateTime.now().day;
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: () async {
        final DateTime? picked = await showDatePicker(
          context: context,
          initialDate: _selectedDate,
          firstDate: DateTime(2020),
          lastDate: DateTime.now(),
          builder: (context, child) {
            return Theme(
              data: theme.copyWith(
                colorScheme: theme.colorScheme.copyWith(
                  primary: AppColors.darkGreen,
                  onPrimary: Colors.white,
                ),
              ),
              child: child!,
            );
          },
        );
        if (picked != null && picked != _selectedDate) {
          setState(() {
            _selectedDate = picked;
          });
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: theme.cardTheme.color,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isToday ? l10n.t('todaysLog') : l10n.t('pastLog'),
                  style: GoogleFonts.montserrat(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    letterSpacing: -0.2,
                    color: theme.textTheme.bodySmall?.color,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text(
                      DateFormat('MMM d, yyyy').format(_selectedDate),
                      style: GoogleFonts.montserrat(
                        fontSize: 24,
                        fontWeight: FontWeight.w400,
                        letterSpacing: -0.3,
                        color: theme.textTheme.titleLarge?.color,
                      ),
                    ),
                    const SizedBox(width: 10),
                    if (isToday)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.limeGreen,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          l10n.t('active'),
                          style: GoogleFonts.montserrat(
                            fontSize: 11,
                            fontWeight: FontWeight.w400,
                            letterSpacing: -0.2,
                            color: Colors.black,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.calendar_month_rounded,
                  color: theme.textTheme.titleMedium?.color, size: 20),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBarnSelector(List<Cage> barns) {
    if (barns.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: theme.cardTheme.color,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
      ),
      child: Row(
        children: List.generate(barns.length, (index) {
          final isSelected = _selectedBarnIndex == index;
          return Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _selectedBarnIndex = index),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 11),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.limeGreen : Colors.transparent,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isSelected) ...[
                        Icon(
                          Icons.house_rounded,
                          size: 14,
                          color: Colors.black,
                        ),
                        const SizedBox(width: 4),
                      ],
                      Text(
                        barns[index].name,
                        style: GoogleFonts.montserrat(
                          fontSize: 13,
                          fontWeight:
                              isSelected ? FontWeight.w400 : FontWeight.w300,
                          letterSpacing: -0.2,
                          color: isSelected
                              ? Colors.black
                              : theme.textTheme.bodySmall?.color,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildTotalCollection(AppLocalizations l10n) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: theme.cardTheme.color,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.t('totalCollection'),
            style: GoogleFonts.montserrat(
              fontSize: 11,
              fontWeight: FontWeight.w400,
              color: theme.textTheme.bodySmall?.color?.withOpacity(0.6),
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: TextField(
                  controller: _totalEggsController,
                  focusNode: _totalFocusNode,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  textAlign: TextAlign.left,
                  style: GoogleFonts.montserrat(
                    fontSize: 56,
                    fontWeight: FontWeight.w400,
                    color: theme.textTheme.titleLarge?.color?.withOpacity(0.5),
                    height: 1,
                    letterSpacing: -0.5,
                  ),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
              Column(
                children: [
                  _buildRoundedStepBtn(Icons.add_rounded, () {
                    final current =
                        int.tryParse(_totalEggsController.text) ?? 0;
                    _totalEggsController.text = (current + 1).toString();
                  }),
                  const SizedBox(height: 10),
                  _buildRoundedStepBtn(Icons.remove_rounded, () {
                    final current =
                        int.tryParse(_totalEggsController.text) ?? 0;
                    if (current > 0) {
                      _totalEggsController.text = (current - 1).toString();
                    }
                  }),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            l10n.t('enterTotalCount'),
            style: GoogleFonts.montserrat(
              fontSize: 12,
              fontWeight: FontWeight.w300,
              letterSpacing: -0.2,
              color: theme.textTheme.bodySmall?.color?.withOpacity(0.7),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoundedStepBtn(IconData icon, VoidCallback action) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: action,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          shape: BoxShape.circle,
          border: Border.all(color: theme.dividerColor.withOpacity(0.1)),
        ),
        child: Icon(icon, color: theme.textTheme.titleMedium?.color, size: 22),
      ),
    );
  }
  Widget _buildGradedInputSection(AppLocalizations l10n, Cage cage, Farm farm) {
    final isDuckType = farm.animalType?.toLowerCase().contains('duck') ?? false;
    final grades = List<String>.from(farm.eggGrades ?? (isDuckType 
        ? ['grade_a', 'grade_b', 'grade_c'] 
        : ['brown', 'white']));
    // Use Case-Insensitive check to avoid duplicates like 'Broken' and 'broken'
    final containsBroken = grades.any((g) => g.toLowerCase() == 'broken');
    if (!containsBroken) {
      grades.add('broken');
    }

    List<Widget> rows = [];
    for (int i = 0; i < grades.length; i += 2) {
      List<Widget> rowItems = [];
      
      // Item 1
      final g1 = grades[i];
      final isChickenInner = cage.birdType.toLowerCase().contains('chicken');
      final label1 = _getGradeLabel(g1, isChickenInner);
      final accent1 = _getGradeColor(i);
      rowItems.add(Expanded(
        child: _buildSmallCounter(
            label1,
            _gradeControllers[g1]!,
            _gradeFocusNodes[g1]!,
            _gradePriceControllers[g1]!,
            _gradePriceFocusNodes[g1]!,
            accent1,
            accent1.withOpacity(0.1),
            isChickenInner),
      ));

      if (i + 1 < grades.length) {
        rowItems.add(const SizedBox(width: 14));
        // Item 2
        final g2 = grades[i + 1];
        final label2 = _getGradeLabel(g2, isChickenInner);
        final accent2 = _getGradeColor(i + 1);
        rowItems.add(Expanded(
          child: _buildSmallCounter(
              label2,
              _gradeControllers[g2]!,
              _gradeFocusNodes[g2]!,
              _gradePriceControllers[g2]!,
              _gradePriceFocusNodes[g2]!,
              accent2,
              accent2.withOpacity(0.1),
              isChickenInner),
        ));
      } else {
        // Placeholder for single item row
        rowItems.add(const SizedBox(width: 14));
        rowItems.add(const Expanded(child: SizedBox()));
      }

      rows.add(Row(children: rowItems));
      if (i + 2 < grades.length) {
        rows.add(const SizedBox(height: 16));
      }
    }

    double gradedSum = 0;
    _gradeControllers.forEach((key, controller) {
      if (grades.contains(key)) {
        gradedSum += double.tryParse(controller.text) ?? 0;
      }
    });

    final totalEggs = double.tryParse(_totalEggsController.text) ?? 0;
    final remaining = totalEggs - gradedSum;
    final isDone = totalEggs > 0 && remaining == 0;
    final isOver = remaining < 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              l10n.languageCode == 'id' ? 'Rincian Grade' : 'Grade Breakdown',
              style: GoogleFonts.montserrat(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Theme.of(context).textTheme.titleSmall?.color,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: isOver 
                    ? AppColors.error.withOpacity(0.1) 
                    : (isDone ? AppColors.primaryGreen.withOpacity(0.1) : Colors.white10),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                isOver
                    ? (l10n.languageCode == 'id' ? 'Kelebihan: ${remaining.abs().toStringAsFixed(0)}' : 'Over: ${remaining.abs().toStringAsFixed(0)}')
                    : (l10n.languageCode == 'id' ? 'Tersisa: ${remaining.toStringAsFixed(0)}' : 'Remaining: ${remaining.toStringAsFixed(0)}'),
                style: GoogleFonts.montserrat(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: isOver 
                      ? AppColors.error 
                      : (isDone ? AppColors.primaryGreen : Colors.white60),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...rows,
      ],
    );
  }

  String _getGradeLabel(String key, bool isChicken) {
    switch (key) {
      case 'grade_a': return 'Grade A';
      case 'grade_b': return 'Grade B';
      case 'grade_c': return 'Grade C';
      case 'brown': return 'Cokelat (butir)';
      case 'white': return 'Putih (butir)';
      case 'broken': return isChicken ? 'Pecah (butir)' : 'Pecah (butir)';
      default: return key;
    }
  }

  Color _getGradeColor(int index) {
    final colors = [
      AppColors.limeGreen,
      AppColors.eggOrange,
      AppColors.accentPurple,
      Colors.blueGrey,
      Colors.teal,
    ];
    return colors[index % colors.length];
  }

  Widget _buildSmallCounter(
      String label,
      TextEditingController controller,
      FocusNode focusNode,
      TextEditingController priceController,
      FocusNode priceFocusNode,
      Color accent,
      Color bgTint,
      bool isChicken) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardTheme.color,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: bgTint,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  accent == AppColors.error
                      ? Icons.egg_outlined
                      : Icons.water_drop_outlined,
                  color: accent,
                  size: 14,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.montserrat(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    letterSpacing: -0.2,
                    color: theme.textTheme.titleSmall?.color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              GestureDetector(
                onTap: () {
                  final current = int.tryParse(controller.text) ?? 0;
                  if (current > 0) {
                    controller.text = (current - 1).toString();
                  }
                },
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: theme.scaffoldBackgroundColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(Icons.remove,
                      color: theme.textTheme.bodySmall?.color, size: 16),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  textAlign: TextAlign.center,
                  style: GoogleFonts.montserrat(
                    fontSize: 22,
                    fontWeight: FontWeight.w400,
                    letterSpacing: -0.2,
                    color: theme.textTheme.titleMedium?.color,
                  ),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              GestureDetector(
                onTap: () {
                  final current = int.tryParse(controller.text) ?? 0;
                  controller.text = (current + 1).toString();
                },
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: theme.scaffoldBackgroundColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(Icons.add,
                      color: theme.textTheme.bodySmall?.color, size: 16),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, thickness: 0.5),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                'Rp',
                style: GoogleFonts.montserrat(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.limeGreen,
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: TextField(
                  controller: priceController,
                  focusNode: priceFocusNode,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: GoogleFonts.montserrat(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: theme.textTheme.titleMedium?.color,
                  ),
                  decoration: InputDecoration(
                    hintText: isChicken ? 'Rp/kg' : 'Rp/butir',
                    hintStyle: GoogleFonts.montserrat(
                      fontSize: 10,
                      color: theme.textTheme.bodySmall?.color?.withOpacity(0.3),
                    ),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.limeGreen.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  isChicken ? '/kg' : '/butir',
                  style: GoogleFonts.montserrat(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: AppColors.limeGreen,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMortalityInputs(AppLocalizations l10n) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.cardTheme.color,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: const Color(0xFF9E7BFF).withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.heart_broken_rounded,
                    color: Color(0xFF9E7BFF), size: 16),
              ),
              const SizedBox(width: 10),
              Text(
                l10n.languageCode == 'id'
                    ? 'Kematian / Afkir'
                    : 'Mortality / Cull',
                style: GoogleFonts.montserrat(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  letterSpacing: -0.2,
                  color: theme.textTheme.titleSmall?.color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _buildMortalitySubInput(
                  label: l10n.languageCode == 'id' ? 'Mati' : 'Dead',
                  controller: _mortalityController,
                  focusNode: _mortalityFocusNode,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildMortalitySubInput(
                  label: l10n.languageCode == 'id' ? 'Afkir' : 'Culled',
                  controller: _cullController,
                  focusNode: _cullFocusNode,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMortalitySubInput({
    required String label,
    required TextEditingController controller,
    required FocusNode focusNode,
  }) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.montserrat(
            fontSize: 11,
            fontWeight: FontWeight.w300,
            color: theme.textTheme.bodySmall?.color?.withOpacity(0.6),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          focusNode: focusNode,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: GoogleFonts.montserrat(
            fontSize: 18,
            fontWeight: FontWeight.w400,
            color: theme.textTheme.titleMedium?.color,
          ),
          decoration: InputDecoration(
            isDense: true,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            filled: true,
            fillColor: theme.scaffoldBackgroundColor,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNotesField(AppLocalizations l10n) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: theme.cardTheme.color,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: const BoxDecoration(
              color: AppColors.palePurple,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.edit_note_rounded,
                color: AppColors.accentPurple, size: 16),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _notesController,
              decoration: InputDecoration(
                hintText: l10n.t('addOptionalNotes'),
                hintStyle: GoogleFonts.montserrat(
                  fontSize: 14,
                  fontWeight: FontWeight.w300,
                  letterSpacing: -0.2,
                  color: theme.textTheme.bodySmall?.color?.withOpacity(0.5),
                ),
                border: InputBorder.none,
                filled: false,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomActions(AppLocalizations l10n) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: _isSaved
          ? Container(
              key: const ValueKey('saved'),
              height: 52,
              decoration: BoxDecoration(
                color: AppColors.primaryGreen,
                borderRadius: BorderRadius.circular(26),
              ),
              child: Center(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.check_circle_rounded,
                        color: Colors.black, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      l10n.t('saved'),
                      style: GoogleFonts.montserrat(
                        fontSize: 16,
                        fontWeight: FontWeight.w400,
                        letterSpacing: -0.2,
                        color: Colors.black,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : GestureDetector(
              key: const ValueKey('save'),
              onTap: () => _onSave(l10n),
              child: Container(
                height: 52,
                decoration: BoxDecoration(
                  gradient: AppColors.limeGradient,
                  borderRadius: BorderRadius.circular(26),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.limeGreen.withOpacity(0.35),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Center(
                  child: Text(
                    l10n.t('saveLog'),
                    style: GoogleFonts.montserrat(
                      fontSize: 16,
                      fontWeight: FontWeight.w400,
                      letterSpacing: -0.2,
                      color: AppColors.textDark,
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildAddBarnCard(AppLocalizations l10n) {
    return GestureDetector(
      onTap: () => showAddBarnDialog(context, ref, l10n),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: AppColors.limeGradient,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: AppColors.limeGreen.withOpacity(0.2),
              blurRadius: 15,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.languageCode == 'id' ? 'Tambah Kandang' : 'Add Barn',
                    style: GoogleFonts.montserrat(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.languageCode == 'id'
                        ? 'Tambah kandang baru ke farm Anda'
                        : 'Add a new barn to your farm',
                    style: GoogleFonts.montserrat(
                      fontSize: 12,
                      color: Colors.black.withOpacity(0.6),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(
                color: Colors.black,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.add, color: AppColors.limeGreen, size: 24),
            ),
          ],
        ),
      ),
    );
  }
}
