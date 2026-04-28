class Incident {
  final String id;
  final String location;
  final String unCluster;
  final double priorityScore;
  final double latitude;
  final double longitude;
  final String gapAnalysis;

  const Incident({
    required this.id,
    required this.location,
    required this.unCluster,
    required this.priorityScore,
    required this.latitude,
    required this.longitude,
    required this.gapAnalysis,
  });

  factory Incident.fromMap(Map<String, dynamic> map) {
    double asDouble(dynamic value, double fallback) {
      if (value is num) return value.toDouble();
      return fallback;
    }

    return Incident(
      id: (map['id'] ?? '').toString(),
      location: (map['location'] ?? 'Unknown Location').toString(),
      unCluster: (map['un_cluster'] ?? map['category'] ?? 'General').toString(),
      priorityScore: asDouble(map['priority_score'], 5.0),
      latitude: asDouble(map['latitude'], 12.9716),
      longitude: asDouble(map['longitude'], 77.5946),
      gapAnalysis: (map['gap_analysis'] ?? '').toString(),
    );
  }
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'location': location,
      'un_cluster': unCluster,
      'priority_score': priorityScore,
      'latitude': latitude,
      'longitude': longitude,
      'gap_analysis': gapAnalysis,
    };
  }
}
