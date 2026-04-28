import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/presentation/auth/scanline_overlay.dart';

class CredentialScreen extends StatefulWidget {
  final String portalType;
  final VoidCallback onBack;
  final VoidCallback onLoginSuccess;

  const CredentialScreen({
    super.key,
    required this.portalType,
    required this.onBack,
    required this.onLoginSuccess,
  });

  @override
  State<CredentialScreen> createState() => _CredentialScreenState();
}

class _CredentialScreenState extends State<CredentialScreen> {
  final _userController = TextEditingController();
  final _passController = TextEditingController();
  bool _obscurePass = true;
  bool _isLoading = false;
  String? _errorMessage;
  bool _rememberMe = false;

  void _handleLogin() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    await Future.delayed(const Duration(milliseconds: 1200));
    if (_userController.text == "coordinator" &&
        _passController.text == "syntropy2024") {
      widget.onLoginSuccess();
    } else {
      setState(() {
        _isLoading = false;
        _errorMessage = "Invalid credentials. Try again.";
      });
    }
  }

  @override
  void dispose() {
    _userController.dispose();
    _passController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundPrimary,
      body: Stack(
        children: [
          const ScanlineOverlay(),
          Center(
            child: SingleChildScrollView(
              child: Container(
                width: 420,
                padding: const EdgeInsets.all(40),
                decoration: BoxDecoration(
                  color: AppColors.backgroundSecondary,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.borderSubtle),
                  boxShadow: const [
                    BoxShadow(
                      color: AppColors.accentGreenGlow,
                      blurRadius: 40,
                      spreadRadius: 0,
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GestureDetector(
                      onTap: widget.onBack,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.arrow_back_ios, size: 12, color: AppColors.textMuted),
                          SizedBox(width: 4),
                          Text("PORTALS", style: AppTextStyles.label),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.accentGreenSubtle,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: AppColors.accentGreen, width: 1),
                      ),
                      child: Text(
                        "COMMAND CENTER ACCESS",
                        style: AppTextStyles.terminalGreen.copyWith(
                          fontSize: 10,
                          letterSpacing: 2.0,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text("Sign in", style: AppTextStyles.h2),
                    const SizedBox(height: 6),
                    Text(
                      "Enter your coordinator credentials to access\n"
                      "the SYNTROPY command center.",
                      style: AppTextStyles.bodySmall,
                    ),
                    const SizedBox(height: 32),
                    Text("USERNAME", style: AppTextStyles.label),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _userController,
                      style: AppTextStyles.body.copyWith(
                        fontFamily: GoogleFonts.spaceMono().fontFamily,
                      ),
                      decoration: const InputDecoration(
                        hintText: "coordinator",
                        prefixIcon: Icon(Icons.person_outline, size: 18, color: AppColors.textMuted),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text("PASSWORD", style: AppTextStyles.label),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _passController,
                      obscureText: _obscurePass,
                      style: AppTextStyles.body.copyWith(
                        fontFamily: GoogleFonts.spaceMono().fontFamily,
                      ),
                      decoration: InputDecoration(
                        hintText: "••••••••••••",
                        prefixIcon: const Icon(Icons.lock_outline, size: 18, color: AppColors.textMuted),
                        suffixIcon: IconButton(
                          onPressed: () => setState(() => _obscurePass = !_obscurePass),
                          icon: Icon(
                            _obscurePass ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                            size: 18,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: Checkbox(
                            value: _rememberMe,
                            onChanged: (v) => setState(() => _rememberMe = v!),
                            activeColor: AppColors.accentGreen,
                            checkColor: AppColors.backgroundPrimary,
                            side: const BorderSide(color: AppColors.borderSubtle, width: 1),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(3)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text("Remember this device", style: AppTextStyles.bodySmall),
                      ],
                    ),
                    if (_errorMessage != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.accentRed.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.accentRed.withOpacity(0.4)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.warning_amber_rounded, size: 14, color: AppColors.accentRed),
                            const SizedBox(width: 8),
                            Text(
                              _errorMessage!,
                              style: AppTextStyles.caption.copyWith(color: AppColors.accentRed),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 28),
                    _isLoading
                        ? Container(
                            height: 48,
                            decoration: BoxDecoration(
                              color: AppColors.backgroundTertiary,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: AppColors.accentGreen),
                            ),
                            child: Center(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.accentGreen,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                    "AUTHENTICATING...",
                                    style: AppTextStyles.terminalGreen.copyWith(
                                      fontSize: 12,
                                      letterSpacing: 1.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ElevatedButton(
                            onPressed: _handleLogin,
                            child: Text(
                              "ACCESS COMMAND CENTER",
                              style: AppTextStyles.terminalGreen.copyWith(
                                color: AppColors.backgroundPrimary,
                                fontSize: 12,
                                letterSpacing: 1.5,
                              ),
                            ),
                          ),
                    const SizedBox(height: 24),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.backgroundTertiary,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: AppColors.borderDim),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline, size: 14, color: AppColors.textMuted),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "DEMO CREDENTIALS",
                                  style: AppTextStyles.label.copyWith(fontSize: 9, letterSpacing: 1.5),
                                ),
                                const SizedBox(height: 2),
                                RichText(
                                  text: TextSpan(
                                    style: AppTextStyles.codeStyle.copyWith(fontSize: 10),
                                    children: [
                                      const TextSpan(text: "user: "),
                                      TextSpan(
                                        text: "coordinator",
                                        style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w600),
                                      ),
                                      const TextSpan(text: "  ·  pass: "),
                                      TextSpan(
                                        text: "syntropy2024",
                                        style: TextStyle(color: AppColors.accentGreen, fontWeight: FontWeight.w600),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
