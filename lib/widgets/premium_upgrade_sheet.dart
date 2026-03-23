import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../app_colors.dart';
import '../services/midtrans_service.dart';

class PremiumUpgradeSheet extends StatelessWidget {
  const PremiumUpgradeSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
      child: Container(
        padding:
            const EdgeInsets.only(top: 24, left: 24, right: 24, bottom: 40),
        decoration: BoxDecoration(
          color: isDark
              ? const Color(0xFF1E1E1E).withOpacity(0.85)
              : Colors.white.withOpacity(0.85),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          border: Border.all(
            color: Colors.white.withOpacity(0.1),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.2),
              blurRadius: 30,
              offset: const Offset(0, -5),
            )
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Handle bar
            Container(
              width: 50,
              height: 5,
              margin: const EdgeInsets.only(bottom: 24),
              decoration: BoxDecoration(
                color: theme.dividerColor.withOpacity(0.2),
                borderRadius: BorderRadius.circular(10),
              ),
            ),

            // Icon / Hero graphic
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                  gradient: AppColors.limeGradient,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.limeGreen.withOpacity(0.3),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    )
                  ]),
              child: const Icon(Icons.workspace_premium_rounded,
                  size: 48, color: AppColors.darkGreen),
            ),
            const SizedBox(height: 24),

            // Title
            Text(
              'EggTrackerPro Premium',
              textAlign: TextAlign.center,
              style: GoogleFonts.montserrat(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.5,
                color: theme.textTheme.titleLarge?.color,
              ),
            ),
            const SizedBox(height: 12),

            // Subtitle
            Text(
              'Unlock the full potential of your farm with professional tools designed for scale.',
              textAlign: TextAlign.center,
              style: GoogleFonts.montserrat(
                fontSize: 14,
                fontWeight: FontWeight.w400,
                height: 1.5,
                color: theme.textTheme.bodyMedium?.color?.withOpacity(0.7),
              ),
            ),
            const SizedBox(height: 32),

            // Features list
            _buildFeatureRow(context, Icons.block_rounded, 'Ad-Free Experience',
                'No interruptions, perfectly clean UI.'),
            const SizedBox(height: 16),
            _buildFeatureRow(context, Icons.picture_as_pdf_rounded,
                'PDF Reporting', 'Export professional harvest data logs.'),
            const SizedBox(height: 16),
            _buildFeatureRow(context, Icons.corporate_fare_rounded,
                'Multi-Farm Management', 'Add unlimited barns and farms.'),
            const SizedBox(height: 40),

            // Purchase Button
            ElevatedButton(
              onPressed: () async {
                final midtrans = MidtransService();
                await midtrans.initSDK();
                midtrans.setTransactionFinishedCallback((result) {
                  if (!context.mounted) return;
                  // Wait for the Webhook to grant premium, or verify here if needed
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                        content: Text(
                            'Payment Status: ${result.transactionStatus}')),
                  );
                });

                // Note: In production, you would fetch this token from your Cloud Function first.
                // Using a placeholder token for sandbox illustration
                const String snapToken =
                    'PLACEHOLDER_TOKEN_REQUESTED_FROM_BACKEND';

                if (!context.mounted) return;
                Navigator.pop(context);
                await midtrans.startPayment(snapToken);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.limeGreen,
                foregroundColor: AppColors.darkGreen,
                minimumSize: const Size(double.infinity, 56),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                elevation: 0,
              ),
              child: Text(
                'Upgrade Now - Rp 49.000 / mo',
                style: GoogleFonts.montserrat(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Maybe Later',
                style: GoogleFonts.montserrat(
                    fontWeight: FontWeight.w500,
                    color: theme.textTheme.bodyMedium?.color?.withOpacity(0.6)),
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _buildFeatureRow(
      BuildContext context, IconData icon, String title, String subtitle) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.limeGreen.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: AppColors.limeGreen, size: 22),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.montserrat(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: theme.textTheme.titleMedium?.color,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: GoogleFonts.montserrat(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: theme.textTheme.bodySmall?.color?.withOpacity(0.7),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
