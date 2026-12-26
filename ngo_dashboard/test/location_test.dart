import 'package:flutter_test/flutter_test.dart';
import 'package:syntropy/core/services/api_service.dart';

void main() {
  test('an unknown position stays unknown', () {
    final i = ApiService.incidentFromJson(
        {'id': 'r1', 'location': 'Upper Ridge', 'latitude': null, 'location_lookup': 'pending'});
    expect(i.hasLocation, isFalse);
    expect(i.locationPending, isTrue);
    final v = ApiService.volunteerFromJson({'id': 'v1', 'name': 'Asha Rao', 'distance_km': null});
    expect([v.latitude, v.distanceKm], [null, null]);
  });

  test('a looked-up position says where it came from', () {
    final i = ApiService.incidentFromJson({
      'id': 'r1', 'latitude': 30.1, 'longitude': 78.2, //
      'location_source': 'place_name', 'location_match': 'Rishikesh, India',
    });
    expect(i.hasLocation, isTrue);
    expect([i.locationSource, i.locationMatch], ['place_name', 'Rishikesh, India']);
  });
}
