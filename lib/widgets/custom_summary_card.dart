import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../app_colors.dart';

class CustomSummaryCard extends StatelessWidget {
  final String value;
  final String title;
  final String? subtitle;
  final String? badgeText;
  final IconData? badgeIcon;
  final bool isPrimary; // True for Lime Green, False for Purple
  final Widget? topTrailingWidget;
  final String? topLabel;

  const CustomSummaryCard({
    super.key,
    required this.value,
    required this.title,
    this.subtitle,
    this.badgeText,
    this.badgeIcon,
    this.isPrimary = true,
    this.topTrailingWidget,
    this.topLabel,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = isPrimary ? AppColors.limeGreen : AppColors.accentPurple;
    final textColor = isPrimary ? Colors.black : Colors.white;
    final iconBgColor = isPrimary
        ? Colors.black.withOpacity(0.1)
        : Colors.white.withOpacity(0.2);
    final badgeBgColor = isPrimary
        ? Colors.black.withOpacity(0.1)
        : Colors.white.withOpacity(0.2);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: bgColor.withOpacity(0.35),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Background large concentric rings (watermark pattern from design)
          Positioned(
            right: -20,
            bottom: -20,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isPrimary
                      ? Colors.white.withOpacity(0.15)
                      : Colors.white.withOpacity(0.1),
                  width: 25,
                ),
              ),
            ),
          ),

          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Top Right Arrow Icon or Custom Widget
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (topLabel != null)
                    Expanded(
                      child: Text(
                        topLabel!,
                        style: GoogleFonts.montserrat(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          letterSpacing: -0.2,
                          color: textColor.withOpacity(0.8),
                        ),
                      ),
                    )
                  else
                    const Spacer(),
                  topTrailingWidget ??
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: iconBgColor,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.north_east_rounded,
                          color: textColor,
                          size: 16,
                        ),
                      ),
                ],
              ),

              // Spacing before value
              const SizedBox(height: 8),

              // Value is already in a FittedBox below
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: GoogleFonts.montserrat(
                    fontSize: 42,
                    fontWeight:
                        FontWeight.w800, // Explicitly bold to match design
                    letterSpacing: -1.0,
                    color: textColor,
                    height: 1.1,
                  ),
                ),
              ),

              const SizedBox(height: 2),

              // Title text
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  title,
                  style: GoogleFonts.montserrat(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -0.2,
                    color: textColor.withOpacity(0.9),
                  ),
                ),
              ),

              // Optional Subtitle (e.g., "Today")
              if (subtitle != null) ...[
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    subtitle!,
                    style: GoogleFonts.montserrat(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      letterSpacing: -0.2,
                      color: textColor.withOpacity(0.9),
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 12),

              // Bottom Badge
              if (badgeText != null) ...[
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: badgeBgColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (badgeIcon != null) ...[
                        Icon(
                          badgeIcon,
                          color: textColor,
                          size: 14,
                        ),
                        const SizedBox(width: 6),
                      ],
                      Text(
                        badgeText!,
                        style: GoogleFonts.montserrat(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.2,
                          color: textColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                // Maintain height if no badge exists
                const SizedBox(height: 24),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
