import 'package:flutter_test/flutter_test.dart';

import 'package:audio_guide_ar/services/geofence_service.dart';

void main() {
  group('shouldNotifyStop', () {
    test('notifies once when the position is inside the geofence', () {
      expect(
        shouldNotifyStop(
          distanceMeters: 18,
          horizontalAccuracyMeters: 5,
          radiusMeters: 30,
          alreadyNotified: false,
        ),
        isTrue,
      );
    });

    test('does not notify again or when the GPS accuracy is insufficient', () {
      expect(
        shouldNotifyStop(
          distanceMeters: 5,
          horizontalAccuracyMeters: 3,
          radiusMeters: 30,
          alreadyNotified: true,
        ),
        isFalse,
      );
      expect(
        shouldNotifyStop(
          distanceMeters: 5,
          horizontalAccuracyMeters: 40,
          radiusMeters: 30,
          alreadyNotified: false,
        ),
        isFalse,
      );
    });

    test('rejects invalid distance and radius inputs', () {
      expect(
        shouldNotifyStop(
          distanceMeters: -1,
          horizontalAccuracyMeters: 2,
          radiusMeters: 30,
          alreadyNotified: false,
        ),
        isFalse,
      );
      expect(
        shouldNotifyStop(
          distanceMeters: 2,
          horizontalAccuracyMeters: 2,
          radiusMeters: 0,
          alreadyNotified: false,
        ),
        isFalse,
      );
      expect(
        shouldNotifyStop(
          distanceMeters: double.nan,
          horizontalAccuracyMeters: 2,
          radiusMeters: 30,
          alreadyNotified: false,
        ),
        isFalse,
      );
    });
  });
}
