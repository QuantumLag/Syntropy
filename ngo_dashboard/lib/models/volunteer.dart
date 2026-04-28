class Volunteer {
  final String name;
  final String specialty;
  final String location;
  final List<String> availableAssets;
  final String experienceLevel;
  final double latitude;
  final double longitude;
  final double distanceKm;
  final String teamRole;

  const Volunteer({
    required this.name,
    required this.specialty,
    required this.location,
    required this.availableAssets,
    required this.experienceLevel,
    required this.latitude,
    required this.longitude,
    required this.distanceKm,
    this.teamRole = 'Support',
  });

  factory Volunteer.fromMap(Map<String, dynamic> map) {
    double asDouble(dynamic value, double fallback) {
      if (value is num) return value.toDouble();
      return fallback;
    }

    final dynamic rawAssets = map['available_assets'];
    final assets = rawAssets is List
        ? rawAssets.map((e) => e.toString()).toList(growable: false)
        : <String>[];

    return Volunteer(
      name: (map['name'] ?? 'Volunteer').toString(),
      specialty: (map['specialty'] ?? 'General').toString(),
      location: (map['location'] ?? 'Unknown').toString(),
      availableAssets: assets,
      experienceLevel: (map['experience_level'] ?? 'Unknown').toString(),
      latitude: asDouble(map['latitude'], 12.9716),
      longitude: asDouble(map['longitude'], 77.5946),
      distanceKm: asDouble(map['distance_km'], 0.0),
      teamRole: (map['team_role'] ?? 'Support').toString(),
    );
  }
}

class StrategicMatchResult {
  final String strategyText;
  final List<Volunteer> volunteers;

  const StrategicMatchResult({
    required this.strategyText,
    required this.volunteers,
  });
}
