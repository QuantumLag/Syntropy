import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

enum UNCluster {
  health,
  wash,
  foodSecurity,
  protection,
  shelter,
  logistics,
  education,
}

extension UNClusterExtension on UNCluster {
  String get label {
    switch (this) {
      case UNCluster.health:
        return "Health";
      case UNCluster.wash:
        return "WASH";
      case UNCluster.foodSecurity:
        return "Food security";
      case UNCluster.protection:
        return "Protection";
      case UNCluster.shelter:
        return "Shelter";
      case UNCluster.logistics:
        return "Logistics";
      case UNCluster.education:
        return "Education";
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
      case UNCluster.education:
        return AppColors.clusterEducation;
    }
  }

  IconData get icon => switch (this) {
        UNCluster.health => Icons.medical_services_outlined,
        UNCluster.wash => Icons.water_drop_outlined,
        UNCluster.foodSecurity => Icons.restaurant_outlined,
        UNCluster.protection => Icons.health_and_safety_outlined,
        UNCluster.shelter => Icons.house_outlined,
        UNCluster.logistics => Icons.local_shipping_outlined,
        UNCluster.education => Icons.school_outlined,
      };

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

  String get label => const ["Critical", "Severe", "Moderate", "Low", "Minimal"][index];
}

enum IncidentStatus { active, processing, deployed, resolved }

extension IncidentStatusExtension on IncidentStatus {
  String get label {
    switch (this) {
      case IncidentStatus.active:
        return "Needs a team";
      case IncidentStatus.processing:
        return "Processing";
      case IncidentStatus.deployed:
        return "Team deployed";
      case IncidentStatus.resolved:
        return "Resolved";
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
  final double? latitude; // null when nobody knows where it is
  final double? longitude;
  final String? locationSource; // gps | document | place_name | map
  final String? locationMatch; // what the place name was matched to
  final bool locationPending; // the lookup is waiting for a connection
  final double miraScore; // 0–100
  final double severityScore; // 0–40
  final double urgencyScore; // 0–40
  final double vulnerabilityScore; // 0–20
  final String miraPhase; // e.g. "PHASE 3 — CRITICAL"
  final String aiReasoning;
  final List<String> strategicBriefing; // 3 action items
  final List<SphereCheck> sphereChecks;
  final String reportedBy;

  // Live-backend fields (null for demo data).
  final String? reportId;
  final String? aiMode; // "gemini" | "offline-heuristic" | "partial-heuristic"
  final String? sourceFile;
  final String? photoUrl; // when the report came in as a photo
  final String? gapAnalysis;
  final double? certainty; // 0-10
  final List<MissionUpdate> missionUpdates;
  final List<String> deployedTeam;
  final bool analysisPending; // scored by keywords until Gemini has read it
  final bool outsideArea; // away from where the organisation works

  bool get isLive => reportId != null;
  bool get hasLocation => latitude != null && longitude != null;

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
    this.reportId,
    this.aiMode,
    this.sourceFile,
    this.photoUrl,
    this.gapAnalysis,
    this.certainty,
    this.missionUpdates = const [],
    this.deployedTeam = const [],
    this.locationSource,
    this.locationMatch,
    this.locationPending = false,
    this.analysisPending = false,
    this.outsideArea = false,
  });

  IncidentModel withUpdate(MissionUpdate u) => IncidentModel(
        id: id,
        cluster: cluster,
        priority: priority,
        location: location,
        description: description,
        reportedAt: reportedAt,
        status: status,
        latitude: latitude,
        longitude: longitude,
        miraScore: miraScore,
        severityScore: severityScore,
        urgencyScore: urgencyScore,
        vulnerabilityScore: vulnerabilityScore,
        miraPhase: miraPhase,
        aiReasoning: aiReasoning,
        strategicBriefing: strategicBriefing,
        sphereChecks: sphereChecks,
        reportedBy: reportedBy,
        reportId: reportId,
        aiMode: aiMode,
        sourceFile: sourceFile,
        photoUrl: photoUrl,
        gapAnalysis: gapAnalysis,
        certainty: certainty,
        missionUpdates: [...missionUpdates, u],
        deployedTeam: deployedTeam,
        locationSource: locationSource,
        locationMatch: locationMatch,
        locationPending: locationPending,
        analysisPending: analysisPending,
        outsideArea: outsideArea,
      );
}

/// A field update posted by a volunteer on an incident.
class MissionUpdate {
  final String volunteerId;
  final String volunteerName;
  final String status; // en_route | on_site | completed | offered | note
  final String? note;
  final DateTime at;
  final String? clientId; // id given by the phone that made it

  MissionUpdate({
    required this.volunteerId,
    required this.volunteerName,
    required this.status,
    this.note,
    required this.at,
    this.clientId,
  });

  String get label {
    switch (status) {
      case "en_route":
        return "En route";
      case "on_site":
        return "On site";
      case "completed":
        return "Completed";
      case "offered":
        return "Offered help";
      default:
        return "Note";
    }
  }

  Color get color {
    switch (status) {
      case "en_route":
        return AppColors.accentAmber;
      case "on_site":
        return AppColors.accentCyan;
      case "completed":
        return AppColors.accentGreen;
      case "offered":
        return AppColors.accentPurple;
      default:
        return AppColors.textSecondary;
    }
  }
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
  final double? latitude;
  final double? longitude;
  final double? distanceKm; // null when either position is unknown
  final String? locationMatch;
  final bool locationPending;
  final bool isAvailable;
  final int activeDeployments; // 0–3
  final bool isLead;
  final String? specialty;
  final String? experienceLevel;
  final String? username;
  final String? area;
  final List<String> assets;
  final String status; // available | off_duty | deployed
  final int missionsCompleted;
  final String? phone;
  final List<String> languages;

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
    this.specialty,
    this.experienceLevel,
    this.username,
    this.area,
    this.assets = const [],
    this.status = "available",
    this.missionsCompleted = 0,
    this.phone,
    this.languages = const [],
    this.locationMatch,
    this.locationPending = false,
  });

  VolunteerModel withStatus(String status) => copyWith(status: status);

  VolunteerModel copyWith({
    String? status,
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
      specialty: specialty,
      experienceLevel: experienceLevel,
      username: username,
      area: area,
      assets: assets,
      status: status ?? this.status,
      missionsCompleted: missionsCompleted,
      phone: phone,
      languages: languages,
      locationMatch: locationMatch,
      locationPending: locationPending,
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
  final String? reportId; // the report this file belongs to
  final String? url;
  final int? sizeBytes;

  ReportFile({
    required this.id,
    required this.name,
    required this.fileType,
    required this.uploadedAt,
    required this.isProcessing,
    this.linkedIncidentId,
    this.reportId,
    this.url,
    this.sizeBytes,
  });
}
