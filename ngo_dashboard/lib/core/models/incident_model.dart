import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

enum UNCluster {
  health,
  wash,
  foodSecurity,
  protection,
  shelter,
  logistics,
}

extension UNClusterExtension on UNCluster {
  String get label {
    switch (this) {
      case UNCluster.health:
        return "HEALTH";
      case UNCluster.wash:
        return "WASH";
      case UNCluster.foodSecurity:
        return "FOOD SECURITY";
      case UNCluster.protection:
        return "PROTECTION";
      case UNCluster.shelter:
        return "SHELTER";
      case UNCluster.logistics:
        return "LOGISTICS";
    }
  }

  Color get color {
    switch (this) {
      case UNCluster.health:
        return AppColors.clusterHealth;
      case UNCluster.wash:
        return AppColors.clusterWASH;
      case UNCluster.foodSecurity:
        return AppColors.clusterFood;
      case UNCluster.protection:
        return AppColors.clusterProtection;
      case UNCluster.shelter:
        return AppColors.clusterShelter;
      case UNCluster.logistics:
        return AppColors.clusterLogistics;
    }
  }

  String get iconPath {
    return name;
  }
}

enum PriorityLevel { p1, p2, p3, p4, p5 }

extension PriorityExtension on PriorityLevel {
  int get number => index + 1;

  Color get color {
    switch (this) {
      case PriorityLevel.p1:
        return AppColors.priorityP1;
      case PriorityLevel.p2:
        return AppColors.priorityP2;
      case PriorityLevel.p3:
        return AppColors.priorityP3;
      case PriorityLevel.p4:
        return AppColors.priorityP4;
      case PriorityLevel.p5:
        return AppColors.priorityP5;
    }
  }

  String get label => "P${index + 1}";
}

enum IncidentStatus { active, processing, deployed, resolved }

extension IncidentStatusExtension on IncidentStatus {
  String get label {
    switch (this) {
      case IncidentStatus.active:
        return "ACTIVE";
      case IncidentStatus.processing:
        return "PROCESSING";
      case IncidentStatus.deployed:
        return "DEPLOYED";
      case IncidentStatus.resolved:
        return "RESOLVED";
    }
  }

  Color get color {
    switch (this) {
      case IncidentStatus.active:
        return AppColors.accentRed;
      case IncidentStatus.processing:
        return AppColors.accentAmber;
      case IncidentStatus.deployed:
        return AppColors.accentGreen;
      case IncidentStatus.resolved:
        return AppColors.textMuted;
    }
  }
}

class IncidentModel {
  final String id; // e.g. "INC-2024-0047"
  final UNCluster cluster;
  final PriorityLevel priority;
  final String location;
  final String description;
  final DateTime reportedAt;
  final IncidentStatus status;
  final double latitude;
  final double longitude;
  final double miraScore; // 0–100
  final double severityScore; // 0–40
  final double urgencyScore; // 0–40
  final double vulnerabilityScore; // 0–20
  final String miraPhase; // e.g. "PHASE 3 — CRITICAL"
  final String aiReasoning;
  final List<String> strategicBriefing; // 3 action items
  final List<SphereCheck> sphereChecks;
  final String reportedBy;

  IncidentModel({
    required this.id,
    required this.cluster,
    required this.priority,
    required this.location,
    required this.description,
    required this.reportedAt,
    required this.status,
    required this.latitude,
    required this.longitude,
    required this.miraScore,
    required this.severityScore,
    required this.urgencyScore,
    required this.vulnerabilityScore,
    required this.miraPhase,
    required this.aiReasoning,
    required this.strategicBriefing,
    required this.sphereChecks,
    required this.reportedBy,
  });
}

class SphereCheck {
  final String standard; // description of the standard
  final bool isCompliant;
  final String? gap; // only if not compliant

  SphereCheck({
    required this.standard,
    required this.isCompliant,
    this.gap,
  });
}

class VolunteerModel {
  final String id;
  final String name;
  final String initials; // 2 letters
  final List<String> skills; // e.g. ["Medical", "WASH"]
  final double latitude;
  final double longitude;
  final double distanceKm;
  final bool isAvailable;
  final int activeDeployments; // 0–3
  final bool isLead;

  VolunteerModel({
    required this.id,
    required this.name,
    required this.initials,
    required this.skills,
    required this.latitude,
    required this.longitude,
    required this.distanceKm,
    required this.isAvailable,
    required this.activeDeployments,
    required this.isLead,
  });

  VolunteerModel copyWith({
    String? id,
    String? name,
    String? initials,
    List<String>? skills,
    double? latitude,
    double? longitude,
    double? distanceKm,
    bool? isAvailable,
    int? activeDeployments,
    bool? isLead,
  }) {
    return VolunteerModel(
      id: id ?? this.id,
      name: name ?? this.name,
      initials: initials ?? this.initials,
      skills: skills ?? this.skills,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      distanceKm: distanceKm ?? this.distanceKm,
      isAvailable: isAvailable ?? this.isAvailable,
      activeDeployments: activeDeployments ?? this.activeDeployments,
      isLead: isLead ?? this.isLead,
    );
  }
}

class ReportFile {
  final String id;
  final String name;
  final String fileType; // "pdf", "image", "audio", "form"
  final DateTime uploadedAt;
  final bool isProcessing;
  final String? linkedIncidentId;

  ReportFile({
    required this.id,
    required this.name,
    required this.fileType,
    required this.uploadedAt,
    required this.isProcessing,
    this.linkedIncidentId,
  });
}
