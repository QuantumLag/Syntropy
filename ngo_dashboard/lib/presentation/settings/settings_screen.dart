import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:syntropy/core/services/api_service.dart';
import 'package:syntropy/core/services/session.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/presentation/common/ui.dart';
import 'package:syntropy/presentation/settings/admin_panels.dart';

class SettingsScreen extends StatefulWidget {
  final DashboardData data;
  final bool online;
  final VoidCallback onResetDemo;
  final Future<void> Function() onChanged;
  const SettingsScreen({
    super.key,
    required this.data,
    required this.online,
    required this.onResetDemo,
    required this.onChanged,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final Future<Map<String, dynamic>> _connect = ApiService.connectInfo();

  @override
  Widget build(BuildContext context) {
    final h = widget.data.system;
    final ai = h['ai'] == 'gemini';
    final waiting = h['waiting_analysis'];
    final session = Session.instance;
    final live = !session.isDemo;
    Widget row(String label, String value, {Color? color}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 120, child: Text(label, style: AppTextStyles.bodySmall)),
          Expanded(
            child: SelectableText(value, style: AppTextStyles.body.copyWith(color: color)),
          ),
        ],
      ),
    );
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("Settings", style: AppTextStyles.h1),
              const SizedBox(height: 24),
              if (live) ...[
                AccountPanel(staff: session.staff ?? const {}),
                if (session.isAdmin) ...[
                  const SizedBox(height: 28),
                  OrganisationPanel(widget.data.organisation, onSaved: widget.onChanged),
                  const SizedBox(height: 28),
                  const StaffPanel(),
                ],
                const SizedBox(height: 28),
              ],
              const SectionTitle("Volunteer app"),
              Panel(
                padding: const EdgeInsets.all(20),
                child: FutureBuilder(
                  future: _connect,
                  builder: (context, snap) {
                    final url = snap.data?['url'] as String?;
                    if (url == null) {
                      return Text(
                        snap.hasError || snap.hasData
                            ? "This computer isn't on a network that phones can reach."
                            : "Loading…",
                        style: AppTextStyles.bodySmall,
                      );
                    }
                    final public = snap.data?['public'] == true;
                    return Wrap(
                      spacing: 24,
                      runSpacing: 20,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        QrImageView(
                          data: "$url/get",
                          size: 160,
                          padding: EdgeInsets.zero,
                          semanticsLabel: "QR code for $url/get",
                        ),
                        SizedBox(
                          width: 380,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text("Scan with a phone's camera", style: AppTextStyles.h3),
                              const SizedBox(height: 6),
                              Text(
                                public
                                    ? "Works from any connection. Volunteers can install the Android app or use the browser."
                                    : "The phone must be on the same Wi-Fi as this computer. Volunteers can install the Android app or use the browser.",
                                style: AppTextStyles.bodySmall,
                              ),
                              const SizedBox(height: 12),
                              Text("Server address for the app", style: AppTextStyles.caption),
                              SelectableText(url, style: AppTextStyles.title),
                              if (snap.data?['apk_available'] != true) ...[
                                const SizedBox(height: 10),
                                Text(
                                  "The Android app hasn't been built on this computer yet. Run .\\start.ps1 -BuildApk.",
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: AppColors.accentAmber,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 28),
              ExportPanel(backups: live && session.isAdmin && h['backups'] == true),
              const SizedBox(height: 28),
              const ActivityPanel(),
              const SizedBox(height: 28),
              const SectionTitle("System"),
              Panel(
                child: Column(
                  children: [
                    row(
                      "Server",
                      widget.online ? "Connected" : "Not reachable",
                      color: widget.online ? AppColors.accentGreen : AppColors.accentRed,
                    ),
                    row(
                      "Data",
                      h['datastore'] == 'firestore' ? "Firebase Firestore" : "Stored on the server",
                    ),
                    row(
                      "Analysis",
                      ai ? "Gemini (${h['model']})" : "Basic keyword scoring",
                      color: ai ? null : AppColors.accentAmber,
                    ),
                    if (!ai && h['ai_error'] != null) row("Reason", h['ai_error'].toString()),
                    if (live && waiting is int && waiting > 0)
                      row(
                        "Waiting",
                        "$waiting ${waiting == 1 ? 'report' : 'reports'} for Gemini. Tried again every 5 minutes.",
                      ),
                  ],
                ),
              ),
              if (!live) ...[
                const SizedBox(height: 28),
                const SectionTitle("Demo"),
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      row("Coordinator", "coordinator / syntropy2024"),
                      row("Volunteers", "rahul, sara, meera, farhan, rohan, divya / field2024"),
                      const SizedBox(height: 8),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(foregroundColor: AppColors.accentRed),
                        onPressed: widget.onResetDemo,
                        child: const Text("Reset demo data"),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 28),
              TextButton(
                onPressed: live ? session.signOut : session.leaveDemo,
                child: Text(
                  live ? "Sign out" : "Leave the demo",
                  style: AppTextStyles.title.copyWith(color: AppColors.accentRed),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
