import 'package:dio/dio.dart';
import 'package:latlong2/latlong.dart';

class RouteNavigationStep {
  final int index;
  final String type;
  final String modifier;
  final String streetName;
  final LatLng point;
  final double distanceMeters;
  final String destinationName;

  const RouteNavigationStep({
    required this.index,
    required this.type,
    required this.modifier,
    required this.streetName,
    required this.point,
    required this.distanceMeters,
    required this.destinationName,
  });

  bool get isArrival => type == 'arrive';
}

class RouteNavigationResult {
  final List<LatLng> geometry;
  final List<RouteNavigationStep> steps;
  final double distanceMeters;
  final double durationSeconds;

  const RouteNavigationResult({
    required this.geometry,
    required this.steps,
    required this.distanceMeters,
    required this.durationSeconds,
  });
}

class RouteNavigationService {
  RouteNavigationService({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;

  Future<RouteNavigationResult> buildRoute({
    required LatLng start,
    required List<LatLng> destinations,
    required List<String> destinationNames,
  }) async {
    if (destinations.isEmpty) {
      throw StateError('At least one destination is required.');
    }

    final points = <LatLng>[start, ...destinations];
    final coordinates = points
        .map((point) => '${point.longitude},${point.latitude}')
        .join(';');

    final response = await _dio.get(
      'https://router.project-osrm.org/route/v1/driving/$coordinates',
      queryParameters: const {
        'overview': 'full',
        'steps': 'true',
        'geometries': 'geojson',
        'alternatives': 'false',
      },
    );

    final data = response.data;
    if (data is! Map || data['code'] != 'Ok') {
      throw StateError('No navigation route was found.');
    }

    final routes = data['routes'];
    if (routes is! List || routes.isEmpty || routes.first is! Map) {
      throw StateError('No navigation route was found.');
    }

    final route = Map<String, dynamic>.from(routes.first as Map);
    final geometryData = route['geometry'];
    final coordinateData = geometryData is Map
        ? geometryData['coordinates']
        : null;

    final geometry = coordinateData is List
        ? coordinateData
            .whereType<List>()
            .where((pair) => pair.length >= 2)
            .map(
              (pair) => LatLng(
                (pair[1] as num).toDouble(),
                (pair[0] as num).toDouble(),
              ),
            )
            .toList()
        : <LatLng>[];

    final steps = <RouteNavigationStep>[];
    final legs = route['legs'];
    var stepIndex = 0;

    if (legs is List) {
      for (var legIndex = 0; legIndex < legs.length; legIndex++) {
        final rawLeg = legs[legIndex];
        if (rawLeg is! Map) continue;

        final destinationName = legIndex < destinationNames.length
            ? destinationNames[legIndex]
            : 'Destination ${legIndex + 1}';
        final rawSteps = rawLeg['steps'];
        if (rawSteps is! List) continue;

        for (final rawStep in rawSteps) {
          if (rawStep is! Map) continue;

          final step = Map<String, dynamic>.from(rawStep);
          final maneuver = step['maneuver'] is Map
              ? Map<String, dynamic>.from(step['maneuver'] as Map)
              : <String, dynamic>{};
          final location = maneuver['location'];
          if (location is! List || location.length < 2) continue;

          steps.add(
            RouteNavigationStep(
              index: stepIndex++,
              type: (maneuver['type'] ?? '').toString().toLowerCase(),
              modifier:
                  (maneuver['modifier'] ?? '').toString().toLowerCase(),
              streetName: (step['name'] ?? '').toString(),
              point: LatLng(
                (location[1] as num).toDouble(),
                (location[0] as num).toDouble(),
              ),
              distanceMeters:
                  (step['distance'] as num?)?.toDouble() ?? 0,
              destinationName: destinationName,
            ),
          );
        }
      }
    }

    return RouteNavigationResult(
      geometry: geometry,
      steps: steps,
      distanceMeters: (route['distance'] as num?)?.toDouble() ?? 0,
      durationSeconds: (route['duration'] as num?)?.toDouble() ?? 0,
    );
  }

  String instructionFor(
    RouteNavigationStep step, {
    required bool arabic,
    int? distanceMeters,
    bool immediate = false,
  }) {
    if (step.isArrival) {
      return arabic
          ? 'لقد وصلت إلى ${step.destinationName}.'
          : 'You have arrived at ${step.destinationName}.';
    }

    final prefix = distanceMeters == null || immediate
        ? ''
        : arabic
            ? 'بعد $distanceMeters متر، '
            : 'In $distanceMeters meters, ';

    final action = arabic
        ? _arabicAction(step.modifier, step.type)
        : _englishAction(step.modifier, step.type);

    final street = step.streetName.trim();
    if (street.isEmpty) return '$prefix$action';

    return arabic
        ? '$prefix$action إلى $street.'
        : '$prefix$action onto $street.';
  }

  String _arabicAction(String modifier, String type) {
    if (type == 'depart') return 'ابدأ بالسير';

    switch (modifier) {
      case 'right':
        return 'اتجه يمينًا';
      case 'left':
        return 'اتجه يسارًا';
      case 'slight right':
        return 'اتجه قليلًا نحو اليمين';
      case 'slight left':
        return 'اتجه قليلًا نحو اليسار';
      case 'sharp right':
        return 'انعطف يمينًا بشكل حاد';
      case 'sharp left':
        return 'انعطف يسارًا بشكل حاد';
      case 'uturn':
        return 'قم بالاستدارة والعودة';
      case 'straight':
      default:
        return 'استمر إلى الأمام';
    }
  }

  String _englishAction(String modifier, String type) {
    if (type == 'depart') return 'Start moving';

    switch (modifier) {
      case 'right':
        return 'turn right';
      case 'left':
        return 'turn left';
      case 'slight right':
        return 'keep slightly right';
      case 'slight left':
        return 'keep slightly left';
      case 'sharp right':
        return 'make a sharp right turn';
      case 'sharp left':
        return 'make a sharp left turn';
      case 'uturn':
        return 'make a U-turn';
      case 'straight':
      default:
        return 'continue straight';
    }
  }
}
