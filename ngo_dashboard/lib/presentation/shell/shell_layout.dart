import 'dart:async';

import 'package:flutter/material.dart';
import 'package:syntropy/core/models/incident_model.dart';
import 'package:syntropy/core/services/api_service.dart';
import 'package:syntropy/core/services/session.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/presentation/analytics/analytics_screen.dart';
import 'package:syntropy/presentation/common/ui.dart';
import 'package:syntropy/presentation/map/map_screen.dart';
import 'package:syntropy/presentation/map/widgets/detail_drawer.dart';
import 'package:syntropy/presentation/settings/settings_screen.dart';
import 'package:syntropy/presentation/shell/widgets/data_bar.dart';
import 'package:syntropy/presentation/shell/widgets/getting_started.dart';
import 'package:syntropy/presentation/shell/widgets/incident_list.dart';
import 'package:syntropy/presentation/upload/upload_bottom_sheet.dart';
import 'package:syntropy/presentation/vault/vault_screen.dart';
import 'package:syntropy/presentation/volunteers/volunteers_screen.dart';

/// Coordinator app: side navigation on a laptop, bottom navigation on a phone.
class ShellLayout extends StatefulWidget {
  const ShellLayout({super.key});

  @override
  State<ShellLayout> createState() => _ShellLayoutState();
}

class _ShellLayoutState extends State<ShellLayout> {
  static const _tabs = [
    (Icons.crisis_alert_outlined, Icons.crisis_alert, "Incidents"),
    (Icons.group_outlined, Icons.group, "Volunteers"),
    (Icons.folder_outlined, Icons.folder, "Files"),
    (Icons.insights_outlined, Icons.insights, "Analytics"),
    (Icons.settings_outlined, Icons.settings, "Settings"),
  ];

  int _tab = 0;
  bool _phoneMap = false;
  String? _selectedId;
  DashboardData? _data = ApiService.cachedDashboard();
  bool _loading = false;
  String? _error;
  Timer? _timer;
  final _changes = ValueNotifier(0); // tells pages opened on top about new data
  final _isDemo = Session.instance.isDemo;

  IncidentModel? get _selected =>
      _data?.incidents.where((i) => i.reportId == _selectedId).firstOrNull;

  @override
  void initState() {
    super.initState();
    Session.instance.addListener(_onSession);
    _load();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _changes.dispose();
    Session.instance.removeListener(_onSession);
    super.dispose();
  }

  void _onSession() {
    // Coordinators have no unsent work to protect, so just ask them to sign in.
    if (!Session.instance.expired) return;
    _isDemo ? Session.instance.leaveDemo() : Session.instance.signOut();
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final d = await ApiService.fetchDashboard();
      if (!mounted) return;
      final known = _data?.incidents.map((i) => i.reportId).toSet();
      final fresh = known == null
          ? const <IncidentModel>[]
          : d.incidents.where((i) => !known.contains(i.reportId)).toList();
      setWorkingArea(d.organisation);
      setState(() {
        _data = d;
        _error = null;
      });
      _changes.value++;
      if (fresh.isNotEmpty) {
        showToast(
          context,
          fresh.length == 1 ? "New report: ${fresh.first.location}" : "${fresh.length} new reports",
        );
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Like [_load], but never settles for a refresh that began before a change.
  Future<void> _reload() async {
    while (_loading) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    if (mounted) await _load();
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    try {
      await action();
      await _reload();
      if (mounted) showToast(context, done);
    } catch (e) {
      if (mounted) showToast(context, "$e", error: true);
    }
  }

  Future<void> _deploy(IncidentModel i, List<VolunteerModel> team) => _run(
    () => ApiService.deployTeam(
      i.reportId!,
      team.map((v) => v.id).toList(),
      leadId: team.where((v) => v.isLead).map((v) => v.id).firstOrNull,
    ),
    "Team sent to ${i.location}",
  );

  Future<void> _setStatus(IncidentModel i, String status) => _run(
    () => ApiService.setStatus(i.reportId!, status),
    status == 'resolved' ? "Incident resolved" : "Incident reopened",
  );

  Future<void> _resetDemo() async {
    if (!await confirm(
      context,
      title: "Reset demo data?",
      message:
          "This deletes everything added to the demo and restores the original samples. Real data isn't affected.",
      action: "Reset",
      danger: true,
    )) {
      return;
    }
    setState(() => _selectedId = null);
    await _run(ApiService.resetDemo, "Demo data restored");
  }

  Future<void> _newReport() async {
    final r = await showModalBottomSheet<IncidentModel>(
      context: context,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 620),
      builder: (_) => const UploadBottomSheet(),
    );
    if (r == null || !mounted) return;
    await _load();
    if (!mounted) return;
    setState(() => _tab = 0);
    _open(r.reportId!);
    showToast(
      context,
      "Report added: ${r.priority.label.toLowerCase()} priority, ${r.cluster.label}",
    );
  }

  bool get _isPhone => MediaQuery.sizeOf(context).width < 760;

  void _open(String id) {
    if (!_isPhone) {
      setState(() => _selectedId = _selectedId == id ? null : id);
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => Scaffold(
          body: SafeArea(
            child: ValueListenableBuilder(
              valueListenable: _changes,
              builder: (_, _, _) =>
                  _detail(id, onClose: () => Navigator.pop(ctx)) ?? const SizedBox(),
            ),
          ),
        ),
      ),
    );
  }

  Widget? _detail(String id, {required VoidCallback onClose}) {
    final i = _data?.incidents.where((x) => x.reportId == id).firstOrNull;
    if (i == null) return null;
    return DetailDrawer(
      key: ValueKey('${i.reportId}-${i.status}'),
      incident: i,
      onClose: onClose,
      onDeploy: (team) async {
        await _deploy(i, team);
        if (_isPhone) onClose();
      },
      onStatusChange: (s) async {
        await _setStatus(i, s);
        if (_isPhone) onClose();
      },
      onChanged: _reload,
      onDelete: () {
        onClose();
        _run(() => ApiService.deleteIncident(i.reportId!), "Incident deleted");
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final notice = _error == null
        ? null
        : NoticeBar(
            icon: Icons.cloud_off_outlined,
            text: d == null ? _error! : "$_error Showing data from ${timeAgo(d.fetchedAt)}.",
            actionLabel: "Try again",
            onAction: _load,
          );

    final Widget body = d == null
        ? (_error == null
              ? const Center(child: CircularProgressIndicator())
              : EmptyState(
                  icon: Icons.cloud_off_outlined,
                  title: "Can't reach the server",
                  message: "Check that the backend is running at ${ApiService.baseUrl}.",
                  actionLabel: "Try again",
                  onAction: _load,
                ))
        : switch (_tab) {
            0 => _isPhone ? _phoneIncidents(d) : _wideIncidents(d),
            1 => VolunteersScreen(volunteers: d.volunteers, onChanged: _reload),
            2 => VaultScreen(files: d.files, incidents: d.incidents, onRefresh: _reload),
            3 => AnalyticsScreen(incidents: d.incidents, files: d.files, volunteers: d.volunteers),
            _ => SettingsScreen(
              data: d,
              online: _error == null,
              onResetDemo: _resetDemo,
              onChanged: _reload,
            ),
          };
    final page = Column(
      children: [
        ?notice,
        Expanded(child: body),
      ],
    );
    final bar = DataBar(
      organisation: (d?.organisation['name'] ?? '').toString(),
      demoAvailable: d?.system['demo'] != false,
    );

    if (_isPhone) {
      return Column(
        children: [
          bar,
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: Scaffold(
                appBar: _tab == 0
                    ? AppBar(
                        title: const Text("Incidents"),
                        actions: [
                          IconButton(
                            tooltip: _phoneMap ? "Show list" : "Show map",
                            onPressed: () => setState(() => _phoneMap = !_phoneMap),
                            icon: Icon(_phoneMap ? Icons.list : Icons.map_outlined),
                          ),
                          const SizedBox(width: 4),
                        ],
                      )
                    : null,
                body: SafeArea(child: page),
                floatingActionButton: _tab == 0
                    ? FloatingActionButton(
                        onPressed: _newReport,
                        tooltip: "New report",
                        backgroundColor: AppColors.accent,
                        foregroundColor: Colors.white,
                        child: const Icon(Icons.add),
                      )
                    : null,
                bottomNavigationBar: NavigationBar(
                  selectedIndex: _tab,
                  onDestinationSelected: (i) => setState(() => _tab = i),
                  destinations: [
                    for (final t in _tabs)
                      NavigationDestination(
                        icon: Icon(t.$1),
                        selectedIcon: Icon(t.$2),
                        label: t.$3,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }

    return Scaffold(
      body: Column(
        children: [
          bar,
          Expanded(
            child: Row(
              children: [
                NavigationRail(
                  minWidth: 88,
                  labelType: NavigationRailLabelType.all,
                  leading: const Padding(
                    padding: EdgeInsets.only(top: 12, bottom: 16),
                    child: AppLogo(size: 38),
                  ),
                  selectedIndex: _tab,
                  onDestinationSelected: (i) => setState(() => _tab = i),
                  destinations: [
                    for (final t in _tabs)
                      NavigationRailDestination(
                        icon: Icon(t.$1),
                        selectedIcon: Icon(t.$2),
                        label: Text(t.$3),
                      ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: page),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(DashboardData d) => IncidentList(
    incidents: d.incidents,
    selectedId: _isPhone ? null : _selectedId,
    onTap: _open,
    whenEmpty: GettingStarted(
      hasVolunteers: d.volunteers.isNotEmpty,
      onVolunteers: () => setState(() => _tab = 1),
      onReport: _newReport,
      onPhones: () => setState(() => _tab = 4),
    ),
  );

  Widget _map(DashboardData d) => MapScreen(
    incidents: d.incidents.where((i) => i.status != IncidentStatus.resolved).toList(),
    selectedId: _selectedId,
    onIncidentTap: _open,
  );

  Widget _phoneIncidents(DashboardData d) => _phoneMap ? _map(d) : _list(d);

  Widget _wideIncidents(DashboardData d) {
    final detail = _selected == null
        ? null
        : _detail(_selectedId!, onClose: () => setState(() => _selectedId = null));
    return LayoutBuilder(
      builder: (context, box) {
        // On small laptops the details replace the map instead of squeezing it.
        final roomForAll = box.maxWidth >= 1080;
        return Row(
          children: [
            SizedBox(
              width: 340,
              child: ColoredBox(
                color: AppColors.backgroundSecondary,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
                      child: Row(
                        children: [
                          Expanded(child: Text("Incidents", style: AppTextStyles.h1)),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                            onPressed: _newReport,
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text("Report"),
                          ),
                        ],
                      ),
                    ),
                    Expanded(child: _list(d)),
                  ],
                ),
              ),
            ),
            const VerticalDivider(width: 1),
            if (detail == null || roomForAll) Expanded(child: _map(d)),
            if (detail != null) ...[
              if (roomForAll) const VerticalDivider(width: 1),
              roomForAll ? SizedBox(width: 420, child: detail) : Expanded(child: detail),
            ],
          ],
        );
      },
    );
  }
}
