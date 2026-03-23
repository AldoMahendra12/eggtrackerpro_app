import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../app_colors.dart';
import '../providers/app_state_provider.dart';
import '../l10n/app_localizations.dart';
import 'add_barn_dialog.dart';

class GlassyExpandableFab extends ConsumerStatefulWidget {
  const GlassyExpandableFab({super.key});

  @override
  ConsumerState<GlassyExpandableFab> createState() =>
      _GlassyExpandableFabState();
}

class _GlassyExpandableFabState extends ConsumerState<GlassyExpandableFab>
    with SingleTickerProviderStateMixin {
  bool _isExpanded = false;
  late AnimationController _controller;
  late Animation<double> _opacityAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      value: 0.0,
      duration: const Duration(milliseconds: 400),
      reverseDuration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _opacityAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.4, 1.0, curve: Curves.easeIn),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() {
      _isExpanded = !_isExpanded;
      if (_isExpanded) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return _GlassContainer(
      // The box expands horizontally now
      width: _isExpanded ? 320 : 130, // Expands from pill to wide box
      height: 56,
      borderRadius: 16, // Abstraction to be boxy, not fully pill shaped
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Sub-options (Only visible when expanded)
          if (_isExpanded)
            FadeTransition(
              opacity: _opacityAnimation,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildSubItem(
                    icon: Icons.egg_rounded,
                    label: 'Add Eggs',
                    onTap: () {
                      _toggle();
                      Navigator.pushNamed(context, '/egg-log');
                    },
                  ),
                  _buildSubItem(
                    icon: Icons.house_rounded,
                    label: 'Add Barn',
                    onTap: () {
                      _toggle();
                      final appProvider = ref.read(appStateProvider);
                      final l10n =
                          AppLocalizations(appProvider.locale.languageCode);
                      showAddBarnDialog(context, ref, l10n);
                    },
                  ),
                  // The "Close" X button on the right
                  IconButton(
                    onPressed: _toggle,
                    icon: const Icon(Icons.close_rounded,
                        color: Colors.white70, size: 20),
                  ),
                ],
              ),
            ),

          // Main Button Content (Only visible when NOT expanded)
          if (!_isExpanded)
            InkWell(
              onTap: _toggle,
              borderRadius: BorderRadius.circular(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.add_rounded,
                      color: Colors.white38, size: 24),
                  const SizedBox(width: 8),
                  Text(
                    'Quick Add',
                    style: GoogleFonts.montserrat(
                      color: Colors.white38,
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                      letterSpacing: -0.2,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSubItem({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: AppColors.primaryGreen, size: 20),
          const SizedBox(height: 2),
          Text(
            label,
            style: GoogleFonts.montserrat(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w300,
              letterSpacing: -0.1,
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassContainer extends StatelessWidget {
  final double width;
  final double height;
  final double borderRadius;
  final Widget child;

  const _GlassContainer({
    required this.width,
    required this.height,
    required this.borderRadius,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      width: width,
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            decoration: BoxDecoration(
              // Profile Card Style
              gradient: const LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Color(0xFF1E1E1E),
                  Color(0xFF1E2A1A), // very subtle lime-green tint on right
                ],
              ),
              borderRadius: BorderRadius.circular(borderRadius),
              border: Border.all(color: const Color(0xFF2C3A2C)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.3),
                  blurRadius: 15,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
