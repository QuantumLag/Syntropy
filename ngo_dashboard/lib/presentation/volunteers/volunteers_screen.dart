import 'package:flutter/material.dart';
import 'package:syntropy/core/models/incident_model.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/constants/app_spacing.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/presentation/volunteers/widgets/volunteer_card.dart';

class VolunteersScreen extends StatefulWidget {
  final List<VolunteerModel> volunteers;

  const VolunteersScreen({
    super.key,
    required this.volunteers,
  });

  @override
  State<VolunteersScreen> createState() => _VolunteersScreenState();
}

class _VolunteersScreenState extends State<VolunteersScreen> {
  bool _availableOnly = false;
  late TextEditingController _searchController;
  String _searchQuery = "";

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<VolunteerModel> get _filtered {
    var list = widget.volunteers;
    if (_availableOnly) {
      list = list.where((v) => v.isAvailable).toList();
    }
    if (_searchQuery.isNotEmpty) {
      list = list
          .where((v) =>
              v.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
              v.skills.any((s) =>
                  s.toLowerCase().contains(_searchQuery.toLowerCase())))
          .toList();
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // ── Top bar
        Container(
          height: 64,
          padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          color: AppColors.backgroundSecondary,
          child: Row(
            children: [
              Icon(
                Icons.groups_rounded,
                color: AppColors.accentCyan,
                size: 20,
              ),
              SizedBox(width: AppSpacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text("Volunteer Registry", style: AppTextStyles.h3),
                  Text(
                    "${widget.volunteers.where((v) => v.isAvailable).length} available · "
                    "${widget.volunteers.length} total",
                    style: AppTextStyles.micro,
                  ),
                ],
              ),
            ],
          ),
        ),

        // ── Search + filter row
        Padding(
          padding: EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  style: AppTextStyles.body,
                  onChanged: (v) => setState(() => _searchQuery = v),
                  decoration: InputDecoration(
                    hintText: "Search by name or skill...",
                    prefixIcon: Icon(
                      Icons.search,
                      size: 18,
                      color: AppColors.textMuted,
                    ),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = "");
                            },
                            icon: Icon(
                              Icons.close,
                              size: 16,
                              color: AppColors.textMuted,
                            ),
                          )
                        : null,
                  ),
                ),
              ),
              SizedBox(width: AppSpacing.md),
              Row(
                children: [
                  Text(
                    "Available only",
                    style: AppTextStyles.bodySmall,
                  ),
                  SizedBox(width: AppSpacing.sm),
                  Switch(
                    value: _availableOnly,
                    onChanged: (v) => setState(() => _availableOnly = v),
                    activeThumbColor: AppColors.accentCyan,
                    inactiveTrackColor: AppColors.backgroundTertiary,
                    inactiveThumbColor: AppColors.textMuted,
                  ),
                ],
              ),
            ],
          ),
        ),

        Divider(height: 1, color: AppColors.borderSubtle),

        // ── Volunteer list
        Expanded(
          child: _filtered.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.person_search_outlined,
                        size: 40,
                        color: AppColors.textMuted,
                      ),
                      SizedBox(height: AppSpacing.md),
                      Text(
                        "No volunteers match",
                        style: AppTextStyles.body.copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  itemCount: _filtered.length,
                  itemBuilder: (_, i) =>
                      VolunteerListCard(volunteer: _filtered[i]),
                ),
        ),
      ],
    );
  }
}
