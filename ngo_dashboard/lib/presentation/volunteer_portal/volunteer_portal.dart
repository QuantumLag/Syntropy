import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:syntropy/core/models/incident_model.dart';
import 'package:syntropy/core/services/api_service.dart';
import 'package:syntropy/core/services/session.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/presentation/common/ui.dart';
import 'package:syntropy/presentation/shell/widgets/data_bar.dart';
import 'package:syntropy/presentation/volunteer_portal/mission_screen.dart';
import 'package:syntropy/presentation/volunteer_portal/outbox_screen.dart';
import 'package:syntropy/presentation/volunteer_portal/profile_tab.dart';
import 'package:syntropy/presentation/volunteer_portal/report_screen.dart';
import 'package:syntropy/presentation/volunteer_portal/volunteer_controller.dart';

/// Phone-width page; on a laptop it sits centred like a phone screen.
class PhonePage extends StatelessWidget {
  final Widget child;
  const PhonePage({super.key, required this.child});

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: AppColors.backgroundTertiary,
        child: Center(
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: child)),
      );
}

/// The app volunteers use in the field: missions, nearby incidents, reports, profile.
class VolunteerPortal extends StatefulWidget {
  const VolunteerPortal({super.key});

  @override
  State<VolunteerPortal> createState() => _VolunteerPortalState();
}

class _VolunteerPortalState extends State<VolunteerPortal> {
  final _c = VolunteerController();
  int _tab = 0;
  Set<String?>? _known; // missions already on screen

  @override
  void initState() {
    super.initState();
    _c.addListener(_onData);
    _onData();
  }

  /// Says so when a coordinator sends this volunteer somewhere new.
  void _onData() {
    final active = _c.data?.missions.where((m) => m.isActive).toList();
    if (active == null) return;
    final fresh = _known == null
        ? const <VolunteerMission>[]
        : active.where((m) => !_known!.contains(m.incident.reportId)).toList();
    _known = {...?_known, for (final m in active) m.incident.reportId};
    if (fresh.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      showToast(context, "New mission: ${fresh.first.incident.location}");
      setState(() => _tab = 0);
    });
  }

  @override
  void dispose() {
    _c.removeListener(_onData);
    _c.dispose();
    super.dispose();
  }

  void _openMission(VolunteerMission m) => Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => MissionScreen(controller: _c, reportId: m.incident.reportId!)));

  void _openReport() async {
    final saved = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
            fullscreenDialog: true, builder: (_) => ReportScreen(me: _c.me)));
    if (saved == true && mounted) {
      showToast(
          context,
          _c.sync.online
              ? "Report saved. Sending it now."
              : "Report saved on this phone. It will send when you have a connection.");
    }
  }

  Future<void> _offer(IncidentModel i) async {
    final note = await askNote(context,
        title: "Offer to help",
        message: i.location,
        hint: "How can you help? For example: I can be there in 30 minutes with a first aid kit",
        action: "Send offer");
    if (note != null) await _c.postUpdate(i.reportId!, 'offered', note: note);
  }

  @override
  Widget build(BuildContext context) {
    return PhonePage(
      child: ListenableBuilder(
        listenable: Listenable.merge([_c, Session.instance]),
        builder: (context, _) {
          final data = _c.data;
          final active = data?.missions.where((m) => m.isActive).length ?? 0;
          return Scaffold(
            appBar: AppBar(
              title: Text(const ["Missions", "Nearby", "Profile"][_tab]),
              actions: [
                IconButton(
                  tooltip: "Refresh",
                  onPressed: _c.loading
                      ? null
                      : () {
                          _c.sync.flush();
                          _c.refresh();
                        },
                  icon: _c.loading
                      ? const SizedBox(
                          width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.refresh),
                ),
                const SizedBox(width: 4),
              ],
            ),
            body: Column(children: [
              if (Session.instance.isDemo) const DataBar(organisation: "", topInset: false),
              SyncBar(controller: _c),
              Expanded(
                child: switch (_tab) {
                  0 => _MissionsTab(controller: _c, onOpen: _openMission, onNearby: () => setState(() => _tab = 1)),
                  1 => _NearbyTab(controller: _c, onOffer: _offer),
                  _ => ProfileTab(controller: _c),
                },
              ),
            ]),
            floatingActionButton: _tab == 2
                ? null
                : FloatingActionButton.extended(
                    onPressed: _openReport,
                    backgroundColor: AppColors.accent,
                    foregroundColor: Colors.white,
                    elevation: 2,
                    icon: const Icon(Icons.add_a_photo_outlined),
                    label: const Text("Report"),
                  ),
            bottomNavigationBar: NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: (i) => setState(() => _tab = i),
              destinations: [
                NavigationDestination(
                    icon: Badge(
                        isLabelVisible: active > 0,
                        backgroundColor: AppColors.accentRed,
                        label: Text("$active"),
                        child: const Icon(Icons.assignment_outlined)),
                    selectedIcon: const Icon(Icons.assignment),
                    label: "Missions"),
                const NavigationDestination(
                    icon: Icon(Icons.near_me_outlined),
                    selectedIcon: Icon(Icons.near_me),
                    label: "Nearby"),
                const NavigationDestination(
                    icon: Icon(Icons.person_outline),
                    selectedIcon: Icon(Icons.person),
                    label: "Profile"),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Tells the volunteer, in one line, whether their work has reached anyone.
class SyncBar extends StatelessWidget {
  final VolunteerController controller;
  const SyncBar({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final sync = controller.sync;
    final items = sync.items;
    final failed = items.where((i) => i.failed).length;
    final n = items.length;
    final things = n == 1 ? "1 item" : "$n items";
    void open() =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => OutboxScreen(sync: sync)));

    if (Session.instance.expired) {
      return NoticeBar(
        icon: Icons.lock_outline,
        color: AppColors.accentRed,
        text: n == 0
            ? "Your sign-in has expired."
            : "Your sign-in has expired. $things will send after you sign in.",
        actionLabel: "Sign in",
        onAction: () => showDialog(context: context, builder: (_) => const _ReauthDialog()),
      );
    }
    if (failed > 0) {
      return NoticeBar(
          icon: Icons.error_outline,
          color: AppColors.accentRed,
          text: failed == 1 ? "1 item couldn't be sent." : "$failed items couldn't be sent.",
          actionLabel: "Review",
          onAction: open);
    }
    if (!sync.online) {
      return NoticeBar(
          icon: Icons.cloud_off_outlined,
          text: n == 0
              ? "No connection. You can keep working."
              : "No connection. $things saved on this phone.",
          actionLabel: n == 0 ? null : "View",
          onAction: n == 0 ? null : open);
    }
    if (n > 0) {
      return NoticeBar(
          icon: Icons.cloud_upload_outlined,
          color: AppColors.accent,
          text: "Sending $things…",
          busy: sync.syncing,
          actionLabel: "View",
          onAction: open);
    }
    return const SizedBox.shrink();
  }
}

class _ReauthDialog extends StatefulWidget {
  const _ReauthDialog();

  @override
  State<_ReauthDialog> createState() => _ReauthDialogState();
}

class _ReauthDialogState extends State<_ReauthDialog> {
  final _pass = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _pass.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    try {
      await ApiService.login(
          (Session.instance.volunteer?['username'] ?? '').toString(), _pass.text);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text("Sign in again"),
        content: TextField(
          controller: _pass,
          obscureText: true,
          autofocus: true,
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(
              labelText: "Password for ${Session.instance.volunteer?['username'] ?? 'your account'}",
              errorText: _error),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          FilledButton(onPressed: _submit, child: const Text("Sign in")),
        ],
      );
}

/// Asks for a note. Returns null if cancelled.
Future<String?> askNote(BuildContext context,
    {required String title,
    String? message,
    required String hint,
    required String action,
    bool required = false}) {
  var text = "";
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTextStyles.h2),
              if (message != null) Text(message, style: AppTextStyles.bodySmall),
              const SizedBox(height: 16),
              TextField(
                autofocus: true,
                minLines: 3,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (v) => setSheet(() => text = v.trim()),
                decoration: InputDecoration(hintText: hint, hintMaxLines: 3),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                    onPressed: required && text.isEmpty ? null : () => Navigator.pop(ctx, text),
                    child: Text(action)),
              ),
            ]),
      ),
    ),
  );
}

class _MissionsTab extends StatelessWidget {
  final VolunteerController controller;
  final ValueChanged<VolunteerMission> onOpen;
  final VoidCallback onNearby;
  const _MissionsTab({required this.controller, required this.onOpen, required this.onNearby});

  @override
  Widget build(BuildContext context) {
    final data = controller.data;
    if (data == null) return _NoData(controller);
    final active = data.missions.where((m) => m.isActive).toList();
    final past = data.missions.where((m) => !m.isActive).toList();
    return RefreshIndicator(
      onRefresh: controller.refresh,
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 96), children: [
        if (active.isEmpty)
          EmptyState(
              icon: Icons.assignment_turned_in_outlined,
              title: "No active missions",
              message: "You'll see a mission here when a coordinator assigns you.",
              actionLabel: "See incidents nearby",
              onAction: onNearby),
        for (final m in active)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Panel(
              onTap: () => onOpen(m),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                IncidentMeta(m.incident,
                    trailing: m.role == "Lead"
                        ? const Tag("Team lead", color: AppColors.accent)
                        : const Tag("Support")),
                const SizedBox(height: 10),
                Text(m.incident.location, style: AppTextStyles.h2),
                const SizedBox(height: 4),
                Text(m.incident.gapAnalysis ?? m.incident.description,
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.bodySmall),
                const SizedBox(height: 16),
                MissionProgress(step: m.step),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                      child: Text(
                          [
                            if (m.distanceKm != null) "${m.distanceKm!.toStringAsFixed(1)} km away",
                            "reported ${timeAgo(m.incident.reportedAt)}",
                          ].join(" · "),
                          style: AppTextStyles.caption)),
                  const Icon(Icons.chevron_right, color: AppColors.textMuted),
                ]),
              ]),
            ),
          ),
        if (past.isNotEmpty) ...[
          const SizedBox(height: 12),
          const SectionTitle("Completed"),
          Panel(
            padding: EdgeInsets.zero,
            child: Column(children: [
              for (final (k, m) in past.indexed) ...[
                if (k > 0) const Divider(indent: 16),
                ListTile(
                  onTap: () => onOpen(m),
                  title: Text(m.incident.location, style: AppTextStyles.title),
                  subtitle: Text(
                      "${m.incident.cluster.label} · ${timeAgo(m.incident.reportedAt)}",
                      style: AppTextStyles.caption),
                  trailing: const Icon(Icons.check_circle, color: AppColors.accentGreen, size: 20),
                ),
              ],
            ]),
          ),
        ],
        const SizedBox(height: 16),
        Center(
            child: Text("Updated ${timeAgo(data.fetchedAt)}", style: AppTextStyles.micro)),
      ]),
    );
  }
}

class _NoData extends StatelessWidget {
  final VolunteerController controller;
  const _NoData(this.controller);

  @override
  Widget build(BuildContext context) => controller.error == null
      ? const Center(child: CircularProgressIndicator())
      : EmptyState(
          icon: Icons.cloud_off_outlined,
          title: "Nothing saved on this phone yet",
          message:
              "Connect once to download your missions. After that they stay available offline.",
          actionLabel: "Try again",
          onAction: controller.refresh);
}

class _NearbyTab extends StatelessWidget {
  final VolunteerController controller;
  final ValueChanged<IncidentModel> onOffer;
  const _NearbyTab({required this.controller, required this.onOffer});

  @override
  Widget build(BuildContext context) {
    final data = controller.data;
    if (data == null) return _NoData(controller);
    return RefreshIndicator(
      onRefresh: controller.refresh,
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 96), children: [
        Text("Incidents still waiting for a team. Ones that match your skills are first.",
            style: AppTextStyles.bodySmall),
        const SizedBox(height: 12),
        if (data.nearby.isEmpty)
          const EmptyState(
              icon: Icons.check_circle_outline,
              title: "Nothing open nearby",
              message: "Every incident in your area has a team."),
        for (final m in data.nearby)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                IncidentMeta(m.incident,
                    trailing: m.distanceKm == null
                        ? null
                        : Text("${m.distanceKm!.toStringAsFixed(1)} km",
                            style: AppTextStyles.label)),
                const SizedBox(height: 10),
                Text(m.incident.location, style: AppTextStyles.h3),
                const SizedBox(height: 4),
                Text(m.incident.gapAnalysis ?? m.incident.description,
                    maxLines: 3, overflow: TextOverflow.ellipsis, style: AppTextStyles.bodySmall),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                      child: Text(
                          m.skillMatch
                              ? "Matches your skills"
                              : "Reported ${timeAgo(m.incident.reportedAt)}",
                          style: m.skillMatch
                              ? AppTextStyles.label.copyWith(color: AppColors.accent)
                              : AppTextStyles.caption)),
                  m.iOffered
                      ? const Tag("You offered to help",
                          color: AppColors.accentGreen, icon: Icons.check)
                      : OutlinedButton(
                          onPressed: () => onOffer(m.incident), child: const Text("Offer to help")),
                ]),
              ]),
            ),
          ),
      ]),
    );
  }
}
