import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';

import 'package:syntropy/presentation/auth/scanline_overlay.dart';

class PortalSelectScreen extends StatelessWidget {
  final ValueChanged<String> onPortalSelected;

  const PortalSelectScreen({super.key, required this.onPortalSelected});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundPrimary,
      body: Stack(
        children: [
          const ScanlineOverlay(),
          Center(
            child: SingleChildScrollView(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const _SyntropyLogo(),
                  const SizedBox(height: 8),
                  Text(
                    "FIELD INTELLIGENCE SYSTEM",
                    style: AppTextStyles.label.copyWith(
                      letterSpacing: 3.0,
                      color: AppColors.accentGreen,
                    ),
                  ),
                  const SizedBox(height: 56),
                  Text(
                    "SELECT ACCESS PORTAL",
                    style: AppTextStyles.label.copyWith(letterSpacing: 2.5),
                  ),
                  const SizedBox(height: 20),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 40),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _PortalCard(
                          title: "COMMAND\nCENTER",
                          subtitle: "Coordinator access",
                          description:
                              "Full system control:\nincident triage, team deployment,\ngeospatial command grid.",
                          icon: Icons.shield_outlined,
                          accentColor: AppColors.accentGreen,
                          onTap: () => onPortalSelected("command"),
                          isAvailable: true,
                        ),
                        const SizedBox(width: 24),
                        _PortalCard(
                          title: "VOLUNTEER\nPORTAL",
                          subtitle: "Field agent access",
                          description:
                              "Upload field data,\nreceive mission briefs,\nGPS-tagged reporting.",
                          icon: Icons.person_outline,
                          accentColor: AppColors.accentCyan,
                          onTap: () => onPortalSelected("volunteer"),
                          isAvailable: false, // mobile only
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 48),
                  Text(
                    "SYNTROPY v1.0 · BETA",
                    style: AppTextStyles.micro.copyWith(
                      letterSpacing: 2.0,
                      color: AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "Powered by Gemini AI · OpenStreetMap · Firebase",
                    style: AppTextStyles.micro,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SyntropyLogo extends StatelessWidget {
  const _SyntropyLogo();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            color: AppColors.accentGreenSubtle,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.accentGreen, width: 1.5),
            boxShadow: const [
              BoxShadow(
                color: AppColors.accentGreenGlow,
                blurRadius: 24,
                spreadRadius: 4,
              )
            ],
          ),
          child: const Icon(Icons.hub_outlined, color: AppColors.accentGreen, size: 36),
        ),
        const SizedBox(height: 16),
        Text(
          "SYNTROPY",
          style: GoogleFonts.spaceMono(
            fontSize: 32,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
            letterSpacing: 6.0,
          ),
        ),
      ],
    );
  }
}

class _PortalCard extends StatefulWidget {
  final String title;
  final String subtitle;
  final String description;
  final IconData icon;
  final Color accentColor;
  final VoidCallback onTap;
  final bool isAvailable;

  const _PortalCard({
    required this.title,
    required this.subtitle,
    required this.description,
    required this.icon,
    required this.accentColor,
    required this.onTap,
    required this.isAvailable,
  });

  @override
  State<_PortalCard> createState() => _PortalCardState();
}

class _PortalCardState extends State<_PortalCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 240,
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: _hovered
                ? widget.accentColor.withOpacity(0.06)
                : AppColors.backgroundSecondary,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _hovered ? widget.accentColor : AppColors.borderSubtle,
              width: _hovered ? 1.5 : 1,
            ),
            boxShadow: _hovered
                ? [
                    BoxShadow(
                      color: widget.accentColor.withOpacity(0.15),
                      blurRadius: 20,
                      spreadRadius: 0,
                    )
                  ]
                : [],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: widget.accentColor.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: widget.accentColor.withOpacity(0.4)),
                ),
                child: Icon(widget.icon, color: widget.accentColor, size: 22),
              ),
              const SizedBox(height: 20),
              Text(
                widget.title,
                style: GoogleFonts.spaceMono(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                widget.subtitle,
                style: AppTextStyles.caption.copyWith(color: widget.accentColor),
              ),
              const SizedBox(height: 14),
              Text(
                widget.description,
                style: AppTextStyles.bodySmall.copyWith(height: 1.6),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Text(
                    widget.isAvailable ? "ENTER →" : "MOBILE ONLY",
                    style: AppTextStyles.terminalGreen.copyWith(
                      color: widget.isAvailable ? widget.accentColor : AppColors.textMuted,
                      fontSize: 11,
                      letterSpacing: 1.5,
                    ),
                  ),
                ],
              ),
              if (!widget.isAvailable) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.backgroundTertiary,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  child: Text(
                    "iOS & Android",
                    style: AppTextStyles.micro.copyWith(letterSpacing: 1.0),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}


