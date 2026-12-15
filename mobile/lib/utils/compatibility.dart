import 'dart:math';
import '../models/float_models.dart';

double haversineKm(double lat1, double lng1, double lat2, double lng2) {
  double toRad(double deg) => deg * pi / 180.0;
  const r = 6371.0;
  final dLat = toRad(lat2 - lat1);
  final dLng = toRad(lng2 - lng1);
  final a = pow(sin(dLat / 2), 2) +
      cos(toRad(lat1)) * cos(toRad(lat2)) * pow(sin(dLng / 2), 2);
  return 2 * r * atan2(sqrt(a), sqrt(1 - a));
}

bool _isAttractedTo(Profile viewer, Profile candidate) {
  final s = viewer.sexuality;
  final vg = viewer.gender;
  final cg = candidate.gender;

  if (s == 'Bisexual' || s == 'Queer') return true;
  if (s == 'Straight') {
    if (vg == 'Woman') return cg == 'Man';
    if (vg == 'Man') return cg == 'Woman';
    return true;
  }
  if (s == 'Gay') {
    if (vg == 'Man') return cg == 'Man';
    if (vg == 'Woman') return cg == 'Woman';
    return true;
  }
  if (s == 'Lesbian') {
    return cg == 'Woman';
  }
  return true;
}

bool isMutuallyCompatibleOrientation(Profile a, Profile b) =>
    _isAttractedTo(a, b) && _isAttractedTo(b, a);

int calculateProximityScore(Profile? a, Profile? b) {
  if (a == null || b == null) return 0;
  final km = haversineKm(a.lat, a.lng, b.lat, b.lng);
  if (km <= 3) return 8;
  if (km <= 6) return 5;
  if (km <= 12) return 2;
  return 0;
}

String formatDurationMs(int ms) {
  final safeMs = max(0, ms);
  final totalSec = safeMs ~/ 1000;
  final h = totalSec ~/ 3600;
  final m = (totalSec % 3600) ~/ 60;
  final s = totalSec % 60;
  String pad(int n) => n.toString().padLeft(2, '0');
  return '${pad(h)}:${pad(m)}:${pad(s)}';
}
