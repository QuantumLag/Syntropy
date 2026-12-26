import 'package:flutter/material.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';

/// What a new organisation sees before its first incident.
class GettingStarted extends StatelessWidget {
  final bool hasVolunteers;
  final VoidCallback onVolunteers;
  final VoidCallback onReport;
  final VoidCallback onPhones;
  const GettingStarted({
    super.key,
    required this.hasVolunteers,
    required this.onVolunteers,
    required this.onReport,
    required this.onPhones,
  });

  @override
  Widget build(BuildContext context) {
    Widget step(
      IconData icon,
      String title,
      String text,
      VoidCallback onTap, {
      bool done = false,
    }) => ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      leading: Icon(
        done ? Icons.check_circle : icon,
        color: done ? AppColors.accentGreen : AppColors.accent,
      ),
      title: Text(title, style: AppTextStyles.title),
      subtitle: Text(text, style: AppTextStyles.bodySmall),
      trailing: const Icon(Icons.chevron_right, color: AppColors.textMuted),
    );
    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("No incidents yet", style: AppTextStyles.h3),
              const SizedBox(height: 4),
              Text(
                "Reports from your volunteers will appear here.",
                style: AppTextStyles.bodySmall,
              ),
            ],
          ),
        ),
        step(
          Icons.group_add_outlined,
          "Add your volunteers",
          "One at a time, or from a spreadsheet",
          onVolunteers,
          done: hasVolunteers,
        ),
        step(Icons.qr_code_2, "Connect their phones", "They scan a QR code in Settings", onPhones),
        step(
          Icons.note_add_outlined,
          "Add a report yourself",
          "A photo, voice note, document or typed text",
          onReport,
        ),
      ],
    );
  }
}
