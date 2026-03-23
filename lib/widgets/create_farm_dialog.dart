import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../app_colors.dart';
import '../providers/app_state_provider.dart';
import '../providers/farm_state_provider.dart';
import '../providers/financial_report_provider.dart';
import '../l10n/app_localizations.dart';
import '../models/farm.dart';

class CreateFarmDialog extends ConsumerStatefulWidget {
  final Farm? farm;
  const CreateFarmDialog({super.key, this.farm});

  @override
  ConsumerState<CreateFarmDialog> createState() => _CreateFarmDialogState();
}

class _CreateFarmDialogState extends ConsumerState<CreateFarmDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _ownerNameController;
  late final TextEditingController _addressController;
  late final TextEditingController _gradeController;
  String _animalType = 'Chicken'; // default
  List<String> _selectedGrades = [];
  String? _logoBase64;
  final ImagePicker _picker = ImagePicker();
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.farm?.name);
    _ownerNameController = TextEditingController(text: widget.farm?.ownerName);
    _addressController = TextEditingController(
        text: widget.farm?.address ?? widget.farm?.location);
    _gradeController = TextEditingController();
    
    if (widget.farm != null) {
      _animalType = widget.farm!.animalType ?? 'Chicken';
      _logoBase64 = widget.farm!.logoUrl;
      _selectedGrades = List<String>.from(widget.farm!.eggGrades ?? []);
      if (!_selectedGrades.contains('broken')) {
        _selectedGrades.add('broken');
      }
    } else {
      // Default grades for new farm
      _updateDefaultGrades(_animalType);
    }
  }

  void _updateDefaultGrades(String type) {
    if (type == 'Chicken') {
      _selectedGrades = ['brown', 'white', 'broken'];
    } else {
      _selectedGrades = ['grade_a', 'grade_b', 'grade_c', 'broken'];
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ownerNameController.dispose();
    _addressController.dispose();
    _gradeController.dispose();
    super.dispose();
  }

  Future<void> _pickLogo() async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 400,
        maxHeight: 400,
        imageQuality: 85,
      );
      if (picked != null) {
        final bytes = await picked.readAsBytes();
        setState(() => _logoBase64 = base64Encode(bytes));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error picking image: $e')),
      );
    }
  }

  Future<void> _handleSave() async {
    final appProvider = ref.read(appStateProvider);
    final l10n = AppLocalizations(appProvider.locale.languageCode);

    String name = _nameController.text.trim();
    final ownerName = _ownerNameController.text.trim();
    final address = _addressController.text.trim();

    if (name.isEmpty || address.isEmpty || ownerName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n.languageCode == 'id'
                ? 'Nama, pemilik, dan lokasi wajib diisi.'
                : 'Name, owner, and location are required.',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    // --- Sanitize Farm Name ---
    // Capitalize each word and handle multiple spaces/empty words
    name = name.split(' ').where((w) => w.isNotEmpty).map((word) {
      return word[0].toUpperCase() + word.substring(1).toLowerCase();
    }).join(' ');

    // Auto-append ' Farm' if not present
    if (!name.toLowerCase().endsWith(' farm')) {
      name = '$name Farm';
    } else {
      // Ensure ' Farm' suffix is correctly capitalized even if it was already there but lowercase
      if (!name.endsWith(' Farm')) {
        name = '${name.substring(0, name.length - 5)} Farm';
      }
    }
    // --- End Sanitize ---

    if (_selectedGrades.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n.languageCode == 'id'
                ? 'Harap tentukan setidaknya satu grade telur.'
                : 'Please define at least one egg grade.',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      if (widget.farm != null) {
        final updatedFarm = widget.farm!.copyWith(
          name: name,
          ownerName: ownerName,
          address: address,
          animalType: _animalType,
          logoUrl: _logoBase64,
        );
        await ref.read(farmRepositoryProvider).updateFarm(updatedFarm);
      } else {
        final newFarm = Farm(
          name: name,
          ownerName: ownerName,
          address: address,
          animalType: _animalType,
          eggGrades: _selectedGrades,
          logoUrl: _logoBase64,
          createdDate: DateTime.now(),
        );

        final farmId =
            await ref.read(farmRepositoryProvider).createFarm(newFarm);
        ref.read(selectedFarmIdProvider.notifier).state = farmId;
      }

      ref.invalidate(farmsProvider);
      ref.invalidate(eggPriceCardsProvider);

      if (mounted) {
        Navigator.pop(context);
        // Add a slight delay for smooth transition
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                  content: Text(l10n.languageCode == 'id'
                      ? (widget.farm != null
                          ? 'Peternakan $name berhasil diperbarui!'
                          : 'Peternakan $name berhasil dibuat!')
                      : (widget.farm != null
                          ? 'Farm $name updated successfully!'
                          : 'Farm $name created successfully!'))),
            );
          }
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final appProvider = ref.watch(appStateProvider);
    final l10n = AppLocalizations(appProvider.locale.languageCode);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(40)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 24,
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
          ),
          decoration: BoxDecoration(
            color: isDark 
                ? const Color(0xFF1E241E).withOpacity(0.85) 
                : Colors.white.withOpacity(0.85),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(40)),
            border: Border.all(
              color: isDark ? Colors.white.withOpacity(0.1) : Colors.black.withOpacity(0.05),
              width: 1,
            ),
          ),
          child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
            Center(
              child: Container(
                width: 48,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.dividerColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.limeGreen.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.storefront_rounded,
                    color: AppColors.limeGreen,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.farm != null
                            ? (l10n.languageCode == 'id'
                                ? 'Edit Peternakan'
                                : 'Edit Farm')
                            : (l10n.languageCode == 'id'
                                ? 'Buat Peternakan Baru'
                                : 'Create New Farm'),
                        style: GoogleFonts.montserrat(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.5,
                          color: theme.textTheme.titleMedium?.color,
                        ),
                      ),
                      Text(
                        widget.farm != null
                            ? (l10n.languageCode == 'id'
                                ? 'Perbarui informasi peternakanmu.'
                                : 'Update your farm information.')
                            : (l10n.languageCode == 'id'
                                ? 'Berikan nama untuk peternakan pertamamu.'
                                : 'Give your first farm a memorable name.'),
                        style: GoogleFonts.montserrat(
                          fontSize: 13,
                          fontWeight: FontWeight.w400,
                          color: theme.textTheme.bodySmall?.color
                              ?.withOpacity(0.7),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Center(
              child: GestureDetector(
                onTap: _pickLogo,
                child: Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withOpacity(0.05)
                        : Colors.black.withOpacity(0.05),
                    shape: BoxShape.circle,
                    border:
                        Border.all(color: theme.dividerColor.withOpacity(0.1)),
                    image: _logoBase64 != null
                        ? DecorationImage(
                            image: MemoryImage(base64Decode(_logoBase64!)),
                            fit: BoxFit.cover,
                          )
                        : null,
                  ),
                  child: _logoBase64 == null
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add_a_photo_rounded,
                                color: theme.iconTheme.color?.withOpacity(0.5)),
                            const SizedBox(height: 4),
                            Text(
                              l10n.languageCode == 'id' ? 'Logo' : 'Logo',
                              style: GoogleFonts.montserrat(
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                                color: theme.textTheme.bodySmall?.color
                                    ?.withOpacity(0.5),
                              ),
                            ),
                          ],
                        )
                      : null,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Container(
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.05),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isDark ? Colors.white.withOpacity(0.1) : Colors.black.withOpacity(0.1),
                ),
              ),
              child: TextField(
                controller: _nameController,
                style: GoogleFonts.montserrat(
                  color: theme.textTheme.titleMedium?.color,
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                ),
                decoration: InputDecoration(
                  labelText: l10n.languageCode == 'id' ? 'Nama Peternakan' : 'Farm Name',
                  labelStyle: GoogleFonts.montserrat(
                    color: isDark ? Colors.white54 : Colors.black54,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                  hintText: l10n.languageCode == 'id'
                      ? 'Contoh: Sumber Rejeki'
                      : 'E.g., Sunnydale',
                  hintStyle: GoogleFonts.montserrat(
                    color: isDark ? Colors.white24 : Colors.black26,
                  ),
                  border: InputBorder.none,
                  prefixIcon: Icon(Icons.storefront_rounded,
                      color: AppColors.limeGreen.withOpacity(0.7)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                ),
                textInputAction: TextInputAction.next,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.05),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isDark ? Colors.white.withOpacity(0.1) : Colors.black.withOpacity(0.1),
                ),
              ),
              child: TextField(
                controller: _ownerNameController,
                style: GoogleFonts.montserrat(
                  color: theme.textTheme.titleMedium?.color,
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                ),
                decoration: InputDecoration(
                  labelText: l10n.languageCode == 'id' ? 'Nama Pemilik' : 'Owner Name',
                  labelStyle: GoogleFonts.montserrat(
                    color: isDark ? Colors.white54 : Colors.black54,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                  hintText: l10n.languageCode == 'id'
                      ? 'Contoh: Mike'
                      : 'E.g., Mike',
                  hintStyle: GoogleFonts.montserrat(
                    color: isDark ? Colors.white24 : Colors.black26,
                  ),
                  border: InputBorder.none,
                  prefixIcon: Icon(Icons.person_rounded,
                      color: AppColors.limeGreen.withOpacity(0.7)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                ),
                textInputAction: TextInputAction.next,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.05),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isDark ? Colors.white.withOpacity(0.1) : Colors.black.withOpacity(0.1),
                ),
              ),
              child: TextField(
                controller: _addressController,
                style: GoogleFonts.montserrat(
                  color: theme.textTheme.titleMedium?.color,
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                ),
                decoration: InputDecoration(
                  labelText: l10n.languageCode == 'id'
                      ? 'Lokasi / Alamat'
                      : 'Location / Address',
                  labelStyle: GoogleFonts.montserrat(
                    color: isDark ? Colors.white54 : Colors.black54,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                  hintText: l10n.languageCode == 'id'
                      ? 'Contoh: Blitar, Jawa Timur'
                      : 'E.g., Farmville, FL',
                  hintStyle: GoogleFonts.montserrat(
                    color: isDark ? Colors.white24 : Colors.black26,
                  ),
                  border: InputBorder.none,
                  prefixIcon: Icon(Icons.location_on_rounded,
                      color: AppColors.limeGreen.withOpacity(0.7)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                ),
                textInputAction: TextInputAction.done,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.05),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? Colors.white.withOpacity(0.1) : Colors.black.withOpacity(0.1),
                ),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _animalType,
                  isExpanded: true,
                  icon: Icon(Icons.keyboard_arrow_down_rounded,
                      color: AppColors.limeGreen.withOpacity(0.7)),
                  dropdownColor: isDark ? const Color(0xFF1E241E) : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  items: [
                    DropdownMenuItem(
                      value: 'Chicken',
                      child: Row(
                        children: [
                          const Icon(Icons.pets_rounded,
                              size: 18, color: AppColors.limeGreen),
                          const SizedBox(width: 12),
                          Text(
                              l10n.languageCode == 'id'
                                  ? 'Ayam Petelur'
                                  : 'Layer Chicken',
                              style: GoogleFonts.montserrat(
                                  fontWeight: FontWeight.w600, fontSize: 15)),
                        ],
                      ),
                    ),
                    DropdownMenuItem(
                      value: 'Duck',
                      child: Row(
                        children: [
                          const Icon(Icons.water_drop_rounded,
                              size: 18, color: AppColors.info),
                          const SizedBox(width: 12),
                          Text(
                              l10n.languageCode == 'id'
                                  ? 'Bebek Petelur'
                                  : 'Layer Duck',
                              style: GoogleFonts.montserrat(
                                  fontWeight: FontWeight.w600, fontSize: 15)),
                        ],
                      ),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null && v != _animalType) {
                      setState(() {
                        _animalType = v;
                        _updateDefaultGrades(v);
                      });
                    }
                  },
                ),
              ),
            ),
            const SizedBox(height: 24),
             const SizedBox(height: 8),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _handleSave,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.limeGreen,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 0,
                ),
                child: _isLoading
                    ? const SizedBox(
                        height: 24,
                        width: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.black,
                        ),
                      )
                    : Text(
                        l10n.languageCode == 'id'
                            ? 'Simpan Peternakan'
                            : 'Save Farm',
                        style: GoogleFonts.montserrat(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.2,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    ),
  ),
);
}
}
