import 'package:flutter/material.dart';
import 'package:syntropy/core/constants/app_spacing.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/core/data/dummy_data.dart';
import 'package:syntropy/presentation/shell/widgets/left_pane_body.dart';
import 'package:syntropy/presentation/shell/widgets/left_pane_header.dart';
import 'package:syntropy/presentation/map/widgets/detail_drawer.dart';
import 'package:syntropy/presentation/map/map_screen.dart';
import 'package:syntropy/presentation/vault/vault_screen.dart';
import 'package:syntropy/presentation/analytics/analytics_screen.dart';
import 'package:syntropy/presentation/volunteers/volunteers_screen.dart';

class ShellLayout extends StatefulWidget {
  const ShellLayout({super.key});

  @override
  State<ShellLayout> createState() => _ShellLayoutState();
}

class _ShellLayoutState extends State<ShellLayout> {
  int _selectedIndex = 0;
  int? _selectedIncidentIndex;

  final incidents = DummyData.incidents;
  final files = DummyData.files;
  final volunteers = DummyData.volunteers;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundPrimary,
      body: Row(
        children: [
          // Child 1: Navigation Rail
          Container(
            width: AppSpacing.navRailWidth,
            color: AppColors.backgroundPrimary,
            child: Column(
              children: [
                const SizedBox(height: 16),
                const _NavLogo(),
                const SizedBox(height: 24),
                Expanded(
                  child: Column(
                    children: [
                      _NavItem(
                        icon: Icons.shield_outlined,
                        index: 0,
                        isSelected: _selectedIndex == 0,
                        onTap: () => setState(() => _selectedIndex = 0),
                      ),
                      _NavItem(
                        icon: Icons.map_outlined,
                        index: 1,
                        isSelected: _selectedIndex == 1,
                        onTap: () => setState(() => _selectedIndex = 1),
                      ),
                      _NavItem(
                        icon: Icons.folder_open_outlined,
                        index: 2,
                        isSelected: _selectedIndex == 2,
                        onTap: () => setState(() => _selectedIndex = 2),
                      ),
                      _NavItem(
                        icon: Icons.people_outline,
                        index: 3,
                        isSelected: _selectedIndex == 3,
                        onTap: () => setState(() => _selectedIndex = 3),
                      ),
                      _NavItem(
                        icon: Icons.bar_chart_outlined,
                        index: 4,
                        isSelected: _selectedIndex == 4,
                        onTap: () => setState(() => _selectedIndex = 4),
                      ),
                    ],
                  ),
                ),
                _NavItem(
                  icon: Icons.settings_outlined,
                  index: 5,
                  isSelected: _selectedIndex == 5,
                  onTap: () => setState(() => _selectedIndex = 5),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
          // Child 2: Left Pane
          Container(
            width: AppSpacing.leftPaneWidth,
            color: AppColors.backgroundSecondary,
            child: Column(
              children: [
                const LeftPaneHeader(),
                Expanded(
                  child: LeftPaneBody(
                    incidents: incidents,
                    files: files,
                    selectedIndex: _selectedIncidentIndex,
                    onIncidentTap: (index) {
                      setState(() => _selectedIncidentIndex =
                          _selectedIncidentIndex == index ? null : index);
                    },
                  ),
                ),
              ],
            ),
          ),
          // Child 3: Center + optional Drawer
          Expanded(
            child: Stack(
              children: [
                AnimatedSwitcher(
                  duration: Duration(milliseconds: 200),
                  transitionBuilder: (child, animation) =>
                      FadeTransition(opacity: animation, child: child),
                  child: KeyedSubtree(
                    key: ValueKey(_selectedIndex),
                    child: _centerScreen(),
                  ),
                ),
                if (_selectedIncidentIndex != null)
                  Positioned(
                    right: 0,
                    top: 0,
                    bottom: 0,
                    child: DetailDrawer(
                      incident: incidents[_selectedIncidentIndex!],
                      volunteers: volunteers,
                      onClose: () {
                        setState(() => _selectedIncidentIndex = null);
                      },
                      onDeploy: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Team deployed!')),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _centerScreen() {
    switch (_selectedIndex) {
      case 0:
      case 1:
        return MapScreen(
          incidents: DummyData.incidents,
          selectedIndex: _selectedIncidentIndex ?? -1,
          onIncidentTap: (index) {
            setState(() => _selectedIncidentIndex =
                _selectedIncidentIndex == index ? null : index);
          },
        );
      case 2:
        return VaultScreen(files: files);
      case 3:
        return VolunteersScreen(volunteers: volunteers);
      case 4:
        return AnalyticsScreen();
      case 5:
      default:
        return _SettingsPlaceholder();
    }
  }
}

class _NavLogo extends StatelessWidget {
  const _NavLogo();

  @override
  Widget build(BuildContext context) {
    return const Icon(
      Icons.shield,
      color: AppColors.accentCyan,
      size: 32,
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final int index;
  final bool isSelected;
  final VoidCallback onTap;

  static const List<String> tooltips = [
    "Dashboard",
    "Spatial Grid",
    "Vault",
    "Volunteers",
    "Analytics",
    "Settings"
  ];

  const _NavItem({
    required this.icon,
    required this.index,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltips[index],
      child: GestureDetector(
        onTap: onTap,
        child: Stack(
          children: [
            Container(
              width: 56,
              height: 48,
              alignment: Alignment.center,
              child: Icon(
                icon,
                size: 20,
                color: isSelected ? AppColors.accentCyan : AppColors.textMuted,
              ),
            ),
            if (isSelected)
              Positioned(
                left: 0,
                top: 8,
                bottom: 8,
                child: Container(
                  width: 3,
                  height: 32,
                  color: AppColors.accentCyan,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SettingsPlaceholder extends StatelessWidget {
  const _SettingsPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.backgroundPrimary,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.settings_outlined,
              size: 40,
              color: AppColors.textMuted,
            ),
            SizedBox(height: AppSpacing.md),
            Text(
              "Settings coming soon",
              style: AppTextStyles.body.copyWith(
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}


