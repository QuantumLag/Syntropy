import '../models/incident_model.dart';

class DummyData {
  static List<IncidentModel> get incidents {
    return [
      IncidentModel(
        id: "INC-2024-0047",
        cluster: UNCluster.health,
        priority: PriorityLevel.p1,
        location: "Sector 14 Downtown",
        description: "Major disease outbreak reported in a densely populated area. Immediate medical assistance required.",
        reportedAt: DateTime.now().subtract(const Duration(hours: 2)),
        status: IncidentStatus.active,
        latitude: 28.6139,
        longitude: 77.2090,
        miraScore: 87,
        severityScore: 35,
        urgencyScore: 38,
        vulnerabilityScore: 14,
        miraPhase: "PHASE 3 — CRITICAL",
        aiReasoning: "The combination of a high population density and a contagious disease outbreak presents a critical risk. The P1 priority is justified by the potential for rapid escalation.",
        strategicBriefing: [
          "Deploy mobile medical units to the affected sector immediately.",
          "Establish quarantine zones to contain the spread.",
          "Initiate a public health awareness campaign on hygiene and prevention."
        ],
        sphereChecks: [
          SphereCheck(standard: "Water, Sanitation and Hygiene Promotion (WASH): Access to safe and potable water.", isCompliant: false, gap: "Water sources contaminated. 50% of population lacks access to clean water."),
          SphereCheck(standard: "Health Action: Access to essential medicines and medical supplies.", isCompliant: true),
        ],
        reportedBy: "Field Worker A",
      ),
      IncidentModel(
        id: "INC-2024-0048",
        cluster: UNCluster.wash,
        priority: PriorityLevel.p2,
        location: "Riverside Camp Block C",
        description: "Contamination of the main water supply for the Riverside refugee camp.",
        reportedAt: DateTime.now().subtract(const Duration(hours: 8)),
        status: IncidentStatus.processing,
        latitude: 28.6150,
        longitude: 77.2110,
        miraScore: 71,
        severityScore: 28,
        urgencyScore: 30,
        vulnerabilityScore: 13,
        miraPhase: "PHASE 2 — HIGH",
        aiReasoning: "Water contamination in a camp setting can lead to widespread illness. Priority is high due to the vulnerable population.",
        strategicBriefing: [
          "Distribute water purification tablets and bottled water.",
          "Identify and isolate the source of contamination.",
          "Conduct health screenings for waterborne diseases."
        ],
        sphereChecks: [],
        reportedBy: "Camp Manager",
      ),
      IncidentModel(
        id: "INC-2024-0049",
        cluster: UNCluster.foodSecurity,
        priority: PriorityLevel.p3,
        location: "North District Market",
        description: "Disruption in food supply chain leading to severe shortages at the main market.",
        reportedAt: DateTime.now().subtract(const Duration(days: 1)),
        status: IncidentStatus.deployed,
        latitude: 28.6200,
        longitude: 77.2200,
        miraScore: 54,
        severityScore: 20,
        urgencyScore: 22,
        vulnerabilityScore: 12,
        miraPhase: "PHASE 2 — HIGH",
        aiReasoning: "Food shortages can quickly lead to malnutrition and social unrest. Deployment of aid is underway.",
        strategicBriefing: [
          "Coordinate with logistics to establish an alternative food supply route.",
          "Implement a fair distribution system for available food stocks.",
          "Monitor market prices to prevent exploitation."
        ],
        sphereChecks: [],
        reportedBy: "Local Authorities",
      ),
      IncidentModel(
        id: "INC-2024-0050",
        cluster: UNCluster.protection,
        priority: PriorityLevel.p2,
        location: "East Shelter Zone",
        description: "Reports of violence and exploitation against vulnerable groups in the East Shelter Zone.",
        reportedAt: DateTime.now().subtract(const Duration(hours: 5)),
        status: IncidentStatus.active,
        latitude: 28.6100,
        longitude: 77.2300,
        miraScore: 68,
        severityScore: 30,
        urgencyScore: 28,
        vulnerabilityScore: 10,
        miraPhase: "PHASE 2 — HIGH",
        aiReasoning: "Protection issues require immediate intervention to ensure the safety and dignity of affected individuals.",
        strategicBriefing: [
          "Increase security patrols in the shelter zone.",
          "Establish safe spaces for women and children.",
          "Provide psychosocial support services."
        ],
        sphereChecks: [],
        reportedBy: "Anonymous Tip",
      ),
      IncidentModel(
        id: "INC-2024-0S1",
        cluster: UNCluster.shelter,
        priority: PriorityLevel.p4,
        location: "Temporary Housing Unit 7",
        description: "Structural damage to a temporary housing unit, requiring assessment and repair.",
        reportedAt: DateTime.now().subtract(const Duration(days: 3)),
        status: IncidentStatus.resolved,
        latitude: 28.6000,
        longitude: 77.2000,
        miraScore: 41,
        severityScore: 15,
        urgencyScore: 15,
        vulnerabilityScore: 11,
        miraPhase: "PHASE 1 — MODERATE",
        aiReasoning: "The issue was localized and has been addressed. The incident is now resolved.",
        strategicBriefing: [
          "Engineering team dispatched for structural assessment.",
          "Repairs completed ahead of schedule.",
          "Post-repair inspection passed."
        ],
        sphereChecks: [],
        reportedBy: "Maintenance Crew",
      ),
      IncidentModel(
        id: "INC-2024-0052",
        cluster: UNCluster.logistics,
        priority: PriorityLevel.p5,
        location: "Warehouse 3B",
        description: "Routine inventory check scheduled for tomorrow.",
        reportedAt: DateTime.now().subtract(const Duration(days: 1)),
        status: IncidentStatus.resolved,
        latitude: 28.5900,
        longitude: 77.1900,
        miraScore: 25,
        severityScore: 5,
        urgencyScore: 10,
        vulnerabilityScore: 10,
        miraPhase: "PHASE 0 — LOW",
        aiReasoning: "This is a routine operational task with no immediate humanitarian impact.",
        strategicBriefing: ["Confirm logistics team availability for inventory count."],
        sphereChecks: [],
        reportedBy: "Logistics Coordinator",
      ),
    ];
  }

  static List<VolunteerModel> get volunteers {
    return [
      VolunteerModel(id: "VOL-001", name: "Aarav Sharma", initials: "AS", skills: ["Medical", "Logistics"], latitude: 28.6145, longitude: 77.2095, distanceKm: 0.8, isAvailable: true, activeDeployments: 0, isLead: true),
      VolunteerModel(id: "VOL-002", name: "Priya Singh", initials: "PS", skills: ["WASH", "Protection"], latitude: 28.6180, longitude: 77.2150, distanceKm: 2.1, isAvailable: false, activeDeployments: 1, isLead: false),
      VolunteerModel(id: "VOL-003", name: "Rohan Gupta", initials: "RG", skills: ["Food Security"], latitude: 28.6250, longitude: 77.2250, distanceKm: 3.5, isAvailable: true, activeDeployments: 0, isLead: false),
      VolunteerModel(id: "VOL-004", name: "Anika Patel", initials: "AP", skills: ["Shelter", "Logistics"], latitude: 28.6050, longitude: 77.2350, distanceKm: 4.2, isAvailable: true, activeDeployments: 0, isLead: false),
      VolunteerModel(id: "VOL-005", name: "Vikram Kumar", initials: "VK", skills: ["Medical", "WASH"], latitude: 28.5900, longitude: 77.1900, distanceKm: 6.8, isAvailable: false, activeDeployments: 2, isLead: true),
      VolunteerModel(id: "VOL-006", name: "Neha Reddy", initials: "NR", skills: ["Protection"], latitude: 28.5800, longitude: 77.1800, distanceKm: 8.2, isAvailable: true, activeDeployments: 0, isLead: false),
    ];
  }

  static List<ReportFile> get files {
    return [
      ReportFile(id: "FILE-001", name: "site_photo_01.jpg", fileType: "image", uploadedAt: DateTime.now().subtract(const Duration(minutes: 30)), isProcessing: false, linkedIncidentId: "INC-2024-0047"),
      ReportFile(id: "FILE-002", name: "damage_assessment.pdf", fileType: "pdf", uploadedAt: DateTime.now().subtract(const Duration(hours: 1)), isProcessing: false),
      ReportFile(id: "FILE-003", name: "witness_audio.mp3", fileType: "audio", uploadedAt: DateTime.now().subtract(const Duration(hours: 2)), isProcessing: false),
      ReportFile(id: "FILE-004", name: "intake_form_78.pdf", fileType: "pdf", uploadedAt: DateTime.now().subtract(const Duration(days: 1)), isProcessing: false, linkedIncidentId: "INC-2024-0049"),
      ReportFile(id: "FILE-005", name: "drone_footage_scan.mov", fileType: "image", uploadedAt: DateTime.now().subtract(const Duration(minutes: 5)), isProcessing: true),
      ReportFile(id: "FILE-006", name: "registration_data.form", fileType: "form", uploadedAt: DateTime.now().subtract(const Duration(hours: 4)), isProcessing: false),
    ];
  }
}
