import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:audio_guide_ar/data/sample_routes.dart';
import 'package:audio_guide_ar/services/geofence_service.dart';
import 'package:audio_guide_ar/services/pedestrian_route_service.dart';

void main() {
  test('repeatable pure-function benchmark records median and p95', () async {
    final geofenceSamples = <int>[];
    final pedestrianSamples = <int>[];

    for (var run = 0; run < 1000; run++) {
      final stopwatch = Stopwatch()..start();
      for (final stop in sampleRoutes.first.stops) {
        shouldNotifyStop(
          distanceMeters: 20,
          horizontalAccuracyMeters: 5,
          radiusMeters: stop.radiusMeters,
          alreadyNotified: false,
        );
      }
      stopwatch.stop();
      geofenceSamples.add(stopwatch.elapsedMicroseconds);
    }

    for (var run = 0; run < 1000; run++) {
      final stopwatch = Stopwatch()..start();
      PedestrianRouteService.decodeResponse(
        '{"code":"Ok","routes":[{"distance":1250,'
        '"geometry":{"type":"LineString","coordinates":'
        '[[41.1,45.1],[41.2,45.2],[41.3,45.3]]}}]}',
      );
      stopwatch.stop();
      pedestrianSamples.add(stopwatch.elapsedMicroseconds);
    }

    final geofenceMedian = _median(geofenceSamples);
    final geofenceP95 = _p95(geofenceSamples);
    final pedestrianMedian = _median(pedestrianSamples);
    final pedestrianP95 = _p95(pedestrianSamples);

    final output = <String, Object>{
      'timestamp': DateTime.now().toIso8601String(),
      'platform': Platform.operatingSystem,
      'runs': 1000,
      'geofence_us': {
        'median': geofenceMedian,
        'p95': geofenceP95,
      },
      'geojson_decode_us': {
        'median': pedestrianMedian,
        'p95': pedestrianP95,
      },
    };

    final outputFile = File('build/performance-benchmark.json');
    await outputFile.parent.create(recursive: true);
    await outputFile.writeAsString(
      const JsonEncoder.withIndent('  ').convert(output),
    );

    expect(outputFile.existsSync(), isTrue);
  });
}

double _median(List<int> values) {
  final sorted = [...values]..sort();
  final middle = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[middle].toDouble()
      : (sorted[middle - 1] + sorted[middle]) / 2;
}

double _p95(List<int> values) {
  final sorted = [...values]..sort();
  final index = ((sorted.length - 1) * 0.95).round();
  return sorted[index].toDouble();
}
