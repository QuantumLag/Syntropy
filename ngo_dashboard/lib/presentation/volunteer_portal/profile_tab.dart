import 'package:flutter/material.dart';
import 'package:syntropy/core/services/session.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/presentation/auth/change_password.dart';
import 'package:syntropy/presentation/common/ui.dart';
import 'package:syntropy/presentation/volunteer_portal/outbox_screen.dart';
import 'package:syntropy/presentation/volunteer_portal/volunteer_controller.dart';

class ProfileTab extends StatelessWidget {
  final VolunteerController controller;
  const ProfileTab({super.key, required this.controller});

  Future<void> _signOut(BuildContext context) async {
    final n = controller.sync.items.length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Sign out?"),
        content: Text(n == 0
            ? "You'll need a connection to sign in again."
            : "$n unsent ${n == 1 ? 'item stays' : 'items stay'} on this phone and will only send "
                "after you sign in here again. You'll need a connection to do that."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Cancel")),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text("Sign out")),
        ],
      ),
    );
    if (ok == true) await Session.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final me = controller.me;
    final waiting = controller.sync.items.length;
    final available = me.status != "off_duty";
    Widget row(IconData icon, String label, String? value) => ListTile(
          leading: Icon(icon, color: AppColors.textMuted),
          title: Text(label, style: AppTextStyles.caption),
          subtitle: Text(value == null || value.isEmpty ? "Not set" : value,
              style: AppTextStyles.body),
          dense: true,
        );

    return ListView(padding: const EdgeInsets.all(16), children: [
      Row(children: [
        Avatar(me.initials, size: 60),
        const SizedBox(width: 16),
        Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(me.name, style: AppTextStyles.h2),
          Text(me.specialty ?? "", style: AppTextStyles.bodySmall),
          Text("${me.missionsCompleted} missions completed", style: AppTextStyles.caption),
        ])),
      ]),
      const SizedBox(height: 20),
      Panel(
        padding: EdgeInsets.zero,
        child: SwitchListTile(
          value: available,
          onChanged: controller.setAvailable,
          title: Text("Available for missions", style: AppTextStyles.title),
          subtitle: Text(
              available ? "Coordinators can assign you." : "You won't be assigned to anything new.",
              style: AppTextStyles.caption),
        ),
      ),
      const SizedBox(height: 12),
      Panel(
        padding: EdgeInsets.zero,
        child: ListTile(
          onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => OutboxScreen(sync: controller.sync))),
          leading: Icon(waiting == 0 ? Icons.cloud_done_outlined : Icons.cloud_upload_outlined,
              color: waiting == 0 ? AppColors.accentGreen : AppColors.accentAmber),
          title: Text(waiting == 0 ? "Everything has been sent" : "$waiting waiting to send",
              style: AppTextStyles.title),
          trailing: const Icon(Icons.chevron_right, color: AppColors.textMuted),
        ),
      ),
      const SizedBox(height: 24),
      const SectionTitle("Your details"),
      Panel(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(children: [
          row(Icons.place_outlined, "Base", me.area),
          row(Icons.phone_outlined, "Phone", me.phone),
          row(Icons.translate, "Languages", me.languages.join(", ")),
          row(Icons.workspace_premium_outlined, "Experience", me.experienceLevel),
          row(Icons.inventory_2_outlined, "Equipment", me.assets.join(", ")),
        ]),
      ),
      const SizedBox(height: 24),
      if (!Session.instance.isDemo)
        TextButton(
            onPressed: () => showChangePassword(context), child: const Text("Change password")),
      TextButton(
        onPressed: () =>
            Session.instance.isDemo ? Session.instance.leaveDemo() : _signOut(context),
        child: Text(Session.instance.isDemo ? "Leave the demo" : "Sign out",
            style: AppTextStyles.title.copyWith(color: AppColors.accentRed)),
      ),
    ]);
  }
}
