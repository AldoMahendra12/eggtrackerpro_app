import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:async';
import '../app_colors.dart';
import '../services/auth_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _authService = AuthService();
  bool _isLoading = false;
  bool _agreedToTerms = false;

  // Animation variables
  late AnimationController _cursorController;
  String _displayedText = "";
  final String _fullText = "Let's track your success.";
  int _charIndex = 0;
  Timer? _typingTimer;

  @override
  void initState() {
    super.initState();
    _cursorController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    )..repeat(reverse: true);

    _startTyping();
  }

  void _startTyping() {
    _typingTimer = Timer.periodic(const Duration(milliseconds: 100), (timer) {
      if (_charIndex < _fullText.length) {
        setState(() {
          _displayedText += _fullText[_charIndex];
          _charIndex++;
        });
      } else {
        _typingTimer?.cancel();
      }
    });
  }

  @override
  void dispose() {
    _cursorController.dispose();
    _typingTimer?.cancel();
    super.dispose();
  }

  Future<void> _handleGoogleSignIn() async {
    if (!_agreedToTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content:
              const Text('Please agree to the Terms and Privacy Policy first.'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    setState(() => _isLoading = true);
    try {
      await _authService.signInWithGoogle();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Sign-In failed: ${e.toString()}'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ── DEBUG ONLY — uncomment to re-enable during development ──
  // Future<void> _handleDebugSignIn() async {
  //   setState(() => _isLoading = true);
  //   try {
  //     await _authService.signInAnonymously();
  //   } catch (e) {
  //     if (!mounted) return;
  //     ScaffoldMessenger.of(context).showSnackBar(
  //       SnackBar(content: Text('Bypass failed: $e')),
  //     );
  //   } finally {
  //     if (mounted) setState(() => _isLoading = false);
  //   }
  // }
  // ── END DEBUG ──

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: Stack(
        children: [
          // Theme-aware Gradient Background
          Container(
            decoration: BoxDecoration(
              gradient: isDark
                  ? const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFF0A0C08), // Very dark near black
                        Color(0xFF1A2A0A), // Dark forest green
                        Color(0xFF2C4A0B), // Deep lime depth
                      ],
                    )
                  : const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFFF1F8E9), // Very light lime
                        Color(0xFFDCEDC8), // Light lime
                        Color(0xFFC5E1A5), // Soft lime
                      ],
                    ),
            ),
          ),

          // Noise/Texture Overlay (Subtle)
          Opacity(
            opacity: isDark ? 0.03 : 0.05,
            child: Container(
              decoration: BoxDecoration(
                color: isDark ? Colors.white : Colors.black,
                backgroundBlendMode:
                    isDark ? BlendMode.overlay : BlendMode.softLight,
              ),
            ),
          ),

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
              child: Column(
                children: [
                  const SizedBox(height: 60),

                  // App Logo
                  Center(
                    child: Container(
                      width: 220,
                      height: 120,
                      decoration: BoxDecoration(
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.limeGreen
                                .withOpacity(isDark ? 0.2 : 0.1),
                            blurRadius: 40,
                            spreadRadius: 10,
                          ),
                        ],
                      ),
                      child: Image.asset(
                        isDark
                            ? 'assets/images/logo.png'
                            : 'assets/images/logo_black.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),

                  const SizedBox(height: 40),

                  // Typing Animation
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _displayedText,
                        style: GoogleFonts.montserrat(
                          fontSize: 24,
                          fontWeight: FontWeight.w400,
                          color: isDark ? Colors.white : AppColors.textDark,
                          letterSpacing: -0.5,
                        ),
                      ),
                      FadeTransition(
                        opacity: _cursorController,
                        child: Container(
                          width: 12,
                          height: 12,
                          margin: const EdgeInsets.only(left: 4, top: 4),
                          decoration: BoxDecoration(
                            color: isDark ? Colors.white : AppColors.textDark,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const Spacer(),

                  // Bottom Container for Buttons
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.black.withOpacity(0.4)
                          : Colors.white.withOpacity(0.6),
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
                        // Google Button
                        _buildAuthButton(
                          onPressed: _isLoading ? null : _handleGoogleSignIn,
                          icon: Image.network(
                            'https://upload.wikimedia.org/wikipedia/commons/thumb/c/c1/Google_"G"_logo.svg/1200px-Google_"G"_logo.svg.png',
                            height: 20,
                          ),
                          label: "Continue with Google",
                          backgroundColor: Colors.white,
                          textColor: Colors.black,
                        ),

                        // ── DEBUG ONLY — uncomment to re-enable during development ──
                        // if (kDebugMode) ...[
                        //   const SizedBox(height: 12),
                        //   _buildAuthButton(
                        //     onPressed: _isLoading ? null : _handleDebugSignIn,
                        //     icon: const Icon(Icons.bug_report_rounded,
                        //         color: Colors.white70, size: 20),
                        //     label: "Debug Sign In",
                        //     backgroundColor: isDark
                        //         ? Colors.white.withOpacity(0.1)
                        //         : Colors.black.withOpacity(0.05),
                        //     textColor:
                        //         isDark ? Colors.white : AppColors.textDark,
                        //     isBordered: isDark,
                        //   ),
                        // ],
                        // ── END DEBUG ──

                        const SizedBox(height: 20),

                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 24,
                              height: 24,
                              child: Checkbox(
                                value: _agreedToTerms,
                                onChanged: (val) {
                                  setState(() => _agreedToTerms = val ?? false);
                                },
                                activeColor: AppColors.limeGreen,
                                checkColor: Colors.black,
                                side: BorderSide(
                                  color:
                                      isDark ? Colors.white54 : Colors.black54,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                "I agree to the Terms and Privacy Policy (UU PDP compliant).",
                                style: GoogleFonts.montserrat(
                                  fontSize: 10,
                                  color: isDark
                                      ? Colors.white54
                                      : AppColors.textMedium,
                                ),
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
          ),

          if (_isLoading)
            Container(
              color: Colors.black45,
              child: const Center(
                child: CircularProgressIndicator(
                  valueColor:
                      AlwaysStoppedAnimation<Color>(AppColors.limeGreen),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAuthButton({
    required VoidCallback? onPressed,
    required Widget icon,
    required String label,
    required Color backgroundColor,
    required Color textColor,
    bool isBordered = false,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: backgroundColor,
          foregroundColor: textColor,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: isBordered
                ? BorderSide(color: Colors.white.withOpacity(0.2))
                : BorderSide.none,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            icon,
            const SizedBox(width: 12),
            Text(
              label,
              style: GoogleFonts.montserrat(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
