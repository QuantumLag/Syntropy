import 'package:flutter/material.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/presentation/auth/credential_screen.dart';
import 'package:syntropy/presentation/auth/portal_select_screen.dart';
import 'package:syntropy/presentation/shell/shell_layout.dart';

class LoginGateway extends StatefulWidget {
  const LoginGateway({super.key});

  @override
  State<LoginGateway> createState() => _LoginGatewayState();
}

class _LoginGatewayState extends State<LoginGateway> {
  int _step = 0; // 0 = portal selection, 1 = credential entry
  String _selectedPortal = ""; // "command" or "volunteer"

  void _showVolunteerDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.backgroundSecondary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: AppColors.borderSubtle),
        ),
        title: Text("Mobile app only", style: AppTextStyles.h3),
        content: Text(
          "The Volunteer portal is available exclusively on the SYNTROPY mobile app. Please download it from the App Store or Google Play.",
          style: AppTextStyles.bodySmall,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text("Got it", style: AppTextStyles.terminalGreen),
          ),
        ],
      ),
    );
  }

  void _navigateToShell() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const ShellLayout()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      transitionBuilder: (child, anim) => FadeTransition(opacity: anim, child: child),
      child: _step == 0
          ? PortalSelectScreen(
              key: const ValueKey("portal"),
              onPortalSelected: (portal) => setState(() {
                _selectedPortal = portal;
                if (portal == "command") {
                  _step = 1;
                } else {
                  _showVolunteerDialog();
                }
              }),
            )
          : CredentialScreen(
              key: const ValueKey("creds"),
              portalType: _selectedPortal,
              onBack: () => setState(() => _step = 0),
              onLoginSuccess: _navigateToShell,
            ),
    );
  }
}
