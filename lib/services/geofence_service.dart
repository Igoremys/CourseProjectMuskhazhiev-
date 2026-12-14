bool shouldNotifyStop({
  required double distanceMeters,
  required double horizontalAccuracyMeters,
  required double radiusMeters,
  required bool alreadyNotified,
}) {
  if (!distanceMeters.isFinite ||
      !horizontalAccuracyMeters.isFinite ||
      !radiusMeters.isFinite ||
      alreadyNotified ||
      distanceMeters < 0 ||
      horizontalAccuracyMeters < 0 ||
      radiusMeters <= 0) {
    return false;
  }
  if (horizontalAccuracyMeters > radiusMeters) return false;
  return distanceMeters <= radiusMeters;
}
