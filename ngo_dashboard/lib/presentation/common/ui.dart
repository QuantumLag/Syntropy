import 'package:flutter/material.dart';
import 'package:syntropy/core/models/incident_model.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';

String timeAgo(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return "just now";
  if (d.inMinutes < 60) return "${d.inMinutes} min ago";
  if (d.inHours < 24) return "${d.inHours} hr ago";
  return d.inDays == 1 ? "yesterday" : "${d.inDays} days ago";
}

void showToast(BuildContext context, String message, {bool error = false}) {
  final wide = MediaQuery.sizeOf(context).width > 600;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: error ? AppColors.accentRed : null,
      width: wide ? 440 : null,
    ));
}

class AppLogo extends StatelessWidget {
  final double size;
  const AppLogo({super.key, this.size = 40});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
            color: AppColors.accent, borderRadius: BorderRadius.circular(size * 0.26)),
        child: Icon(Icons.hub_outlined, color: Colors.white, size: size * 0.58),
      );
}

class Avatar extends StatelessWidget {
  final String initials;
  final double size;
  const Avatar(this.initials, {super.key, this.size = 40});

  @override
  Widget build(BuildContext context) => CircleAvatar(
        radius: size / 2,
        backgroundColor: AppColors.accentSoft,
        child: Text(initials,
            style: AppTextStyles.label.copyWith(color: AppColors.accent, fontSize: size * 0.36)),
      );
}

/// White card with a hairline border.
class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final bool selected;
  const Panel(
      {super.key,
      required this.child,
      this.padding = const EdgeInsets.all(16),
      this.onTap,
      this.selected = false});

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? AppColors.accentSoft : AppColors.backgroundSecondary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: selected ? AppColors.accent : AppColors.borderSubtle),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      );
}

/// "Critical · Water" line used wherever an incident is listed.
class IncidentMeta extends StatelessWidget {
  final IncidentModel incident;
  final Widget? trailing;
  const IncidentMeta(this.incident, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Row(children: [
        Icon(Icons.circle, size: 9, color: incident.priority.color),
        const SizedBox(width: 6),
        Text(incident.priority.label,
            style: AppTextStyles.label.copyWith(color: incident.priority.color)),
        const SizedBox(width: 12),
        Icon(incident.cluster.icon, size: 15, color: AppColors.textMuted),
        const SizedBox(width: 4),
        Expanded(
            child: Text(incident.cluster.label,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.caption)),
        ?trailing,
      ]);
}

/// Small filled tag for a state or role.
class Tag extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;
  const Tag(this.text, {super.key, this.color = AppColors.textSecondary, this.icon});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration:
            BoxDecoration(color: color.withAlpha(24), borderRadius: BorderRadius.circular(6)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 13, color: color), const SizedBox(width: 4)],
          Text(text,
              style: AppTextStyles.micro.copyWith(color: color, fontWeight: FontWeight.w500)),
        ]),
      );
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [
          Expanded(child: Text(text, style: AppTextStyles.h3)),
          ?trailing,
        ]),
      );
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  const EmptyState(
      {super.key,
      required this.icon,
      required this.title,
      required this.message,
      this.actionLabel,
      this.onAction});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 40, color: AppColors.textMuted),
            const SizedBox(height: 12),
            Text(title, style: AppTextStyles.h3, textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text(message, style: AppTextStyles.bodySmall, textAlign: TextAlign.center),
            if (actionLabel != null) ...[
              const SizedBox(height: 16),
              OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ]),
        ),
      );
}

/// Full-width message bar, e.g. for connection state.
class NoticeBar extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool busy;
  const NoticeBar(
      {super.key,
      required this.icon,
      required this.text,
      this.color = AppColors.accentAmber,
      this.actionLabel,
      this.onAction,
      this.busy = false});

  @override
  Widget build(BuildContext context) => Material(
        color: Color.alphaBlend(color.withAlpha(26), AppColors.backgroundSecondary),
        child: InkWell(
          onTap: onAction,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(children: [
              busy
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: color))
                  : Icon(icon, size: 18, color: color),
              const SizedBox(width: 12),
              Expanded(
                  child: Text(text,
                      style: AppTextStyles.bodySmall.copyWith(color: AppColors.textPrimary))),
              if (actionLabel != null)
                Text(actionLabel!, style: AppTextStyles.label.copyWith(color: color)),
            ]),
          ),
        ),
      );
}

/// One entry in an incident's timeline.
class UpdateRow extends StatelessWidget {
  final MissionUpdate update;
  final bool waiting;
  const UpdateRow(this.update, {super.key, this.waiting = false});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Icon(Icons.circle, size: 8, color: update.color)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(TextSpan(children: [
                TextSpan(
                    text: update.volunteerName,
                    style: AppTextStyles.bodySmall
                        .copyWith(fontWeight: FontWeight.w500, color: AppColors.textPrimary)),
                TextSpan(text: "  ${update.label.toLowerCase()}", style: AppTextStyles.bodySmall),
              ])),
              if (update.note != null) Text(update.note!, style: AppTextStyles.bodySmall),
              Text(
                  waiting
                      ? "${timeAgo(update.at)} · saved on this phone, not sent yet"
                      : timeAgo(update.at),
                  style: AppTextStyles.micro
                      .copyWith(color: waiting ? AppColors.accentAmber : null)),
            ]),
          ),
        ]),
      );
}

/// Asks before something that can't be taken back, or that affects other people.
Future<bool> confirm(BuildContext context,
        {required String title,
        required String message,
        required String action,
        bool danger = false}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420), child: Text(message)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Cancel")),
          FilledButton(
              style: danger ? FilledButton.styleFrom(backgroundColor: AppColors.accentRed) : null,
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(action)),
        ],
      ),
    ) ==
    true;

class ErrorText extends StatelessWidget {
  final String text;
  const ErrorText(this.text, {super.key});

  @override
  Widget build(BuildContext context) =>
      Text(text, style: AppTextStyles.bodySmall.copyWith(color: AppColors.accentRed));
}
