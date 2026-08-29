import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

enum TimelineStopStatus { pending, next, arrived, late }

class TimelineTrackingResult {
  final List<TimelineStopStatus> statuses;
  final int? activeIndex;
  final int arrivedCount;

  const TimelineTrackingResult({
    required this.statuses,
    this.activeIndex,
    required this.arrivedCount,
  });
}

double timelineDistanceMeters(LatLng a, LatLng b) {
  const earthRadius = 6371000.0;
  final dLat = _degToRad(b.latitude - a.latitude);
  final dLng = _degToRad(b.longitude - a.longitude);
  final lat1 = _degToRad(a.latitude);
  final lat2 = _degToRad(b.latitude);
  final h = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(lat1) * math.cos(lat2) * math.sin(dLng / 2) * math.sin(dLng / 2);
  return earthRadius * 2 * math.atan2(math.sqrt(h), math.sqrt(1 - h));
}

double _degToRad(double deg) => deg * math.pi / 180;

DateTime? parseScheduleTime(String time, DateTime reference) {
  final parts = time.trim().split(':');
  if (parts.length < 2) return null;
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null || minute == null) return null;
  return DateTime(reference.year, reference.month, reference.day, hour, minute);
}

TimelineTrackingResult resolveTimelineStatuses({
  required List<LatLng> stopCoords,
  required List<String> stopTimes,
  LatLng? userPosition,
  DateTime? now,
  double arrivedRadiusMeters = 150,
  int lateGraceMinutes = 20,
}) {
  final reference = now ?? DateTime.now();
  final statuses = List<TimelineStopStatus>.filled(
    stopCoords.length,
    TimelineStopStatus.pending,
  );

  if (stopCoords.isEmpty) {
    return const TimelineTrackingResult(statuses: [], arrivedCount: 0);
  }

  var arrivedCount = 0;
  for (var i = 0; i < stopCoords.length; i++) {
    if (userPosition != null &&
        timelineDistanceMeters(userPosition, stopCoords[i]) <= arrivedRadiusMeters) {
      statuses[i] = TimelineStopStatus.arrived;
      arrivedCount++;
    }
  }

  int? activeIndex;
  for (var i = 0; i < statuses.length; i++) {
    if (statuses[i] != TimelineStopStatus.arrived) {
      activeIndex = i;
      statuses[i] = TimelineStopStatus.next;
      break;
    }
  }

  if (activeIndex != null && activeIndex < stopTimes.length) {
    final scheduled = parseScheduleTime(stopTimes[activeIndex], reference);
    if (scheduled != null &&
        reference.isAfter(scheduled.add(Duration(minutes: lateGraceMinutes)))) {
      statuses[activeIndex] = TimelineStopStatus.late;
    }
  }

  return TimelineTrackingResult(
    statuses: statuses,
    activeIndex: activeIndex,
    arrivedCount: arrivedCount,
  );
}