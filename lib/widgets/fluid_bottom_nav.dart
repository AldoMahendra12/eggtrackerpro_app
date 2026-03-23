import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../app_colors.dart';
import '../providers/app_state_provider.dart';

/// Premium floating bottom navigation with spring-physics FAB toggle.
class FluidBottomNav extends ConsumerStatefulWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const FluidBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  ConsumerState<FluidBottomNav> createState() => _FluidBottomNavState();
}

class _FluidBottomNavState extends ConsumerState<FluidBottomNav>
    with TickerProviderStateMixin {
  bool _isFabPressed = false;

  // ── Animation Controllers ──
  late AnimationController _breatheController;

  // ── Spring Animations ──
  late Animation<double> _breathe;

  @override
  void initState() {
    super.initState();

    // Breathing animation (idle, extremely subtle)
    _breatheController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    )..repeat(reverse: true);
    _breathe = Tween<double>(begin: -0.5, end: 0.5).animate(
      CurvedAnimation(parent: _breatheController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _breatheController.dispose();
    super.dispose();
  }

  void _onPlusTap() {
    Navigator.pushNamed(context, '/egg-log');
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appStateProvider); // Watch to rebuild on state change if needed

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: SizedBox(
        height: 87,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // ── Main Navbar Bar ──
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              height: 65,
              child: _buildNavBar(),
            ),

            // ── Plus Button ──
            _buildPlusButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildNavBar() {
    return AnimatedBuilder(
      animation: _breathe,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, _breathe.value),
          child: child,
        );
      },
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Color(0xFF1E1E1E), Color(0xFF1E2A1A)],
          ),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: const Color(0xFF2C3A2C)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.35),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            _buildNavItem(Icons.home_rounded, 0),
            _buildNavItem(Icons.receipt_long_rounded, 1),
            const Expanded(child: SizedBox()), // Plus notch
            _buildNavItem(Icons.bar_chart_rounded, 2),
            _buildNavItem(Icons.settings_rounded, 3),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem(IconData icon, int index) {
    final bool isSelected = widget.currentIndex == index;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          widget.onTap(index);
        },
        behavior: HitTestBehavior.opaque,
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isSelected
                  ? AppColors.primaryGreen.withOpacity(0.15)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              icon,
              size: 27,
              color: isSelected ? AppColors.primaryGreen : Colors.white38,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPlusButton() {
    return Positioned(
      bottom: 22,
      left: 0,
      right: 0,
      child: Center(
        child: GestureDetector(
          onTapDown: (_) => setState(() => _isFabPressed = true),
          onTapUp: (_) {
            setState(() => _isFabPressed = false);
            _onPlusTap();
          },
          onTapCancel: () => setState(() => _isFabPressed = false),
          child: AnimatedBuilder(
            animation: _breathe,
            builder: (context, child) {
              final double pressScale = _isFabPressed ? 0.93 : 1.0;
              final double breatheY = _breathe.value * 0.5;

              return Transform.translate(
                offset: Offset(0, breatheY),
                child: Transform.scale(
                  scale: pressScale,
                  child: Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      gradient: AppColors.limeGradient,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.primaryGreen.withOpacity(0.3),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primaryGreen.withOpacity(0.35),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.add_rounded,
                      size: 30,
                      color: Colors.black,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
