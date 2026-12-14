import 'package:material_ui/material_ui.dart';

class GuideStop {
  const GuideStop({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.description,
    required this.latitude,
    required this.longitude,
    required this.minutes,
    this.radiusMeters = 50,
    this.travelHint,
    this.imageSource,
    this.imageCredit,
  });

  final String id;
  final String title;
  final String subtitle;
  final String description;
  final double latitude;
  final double longitude;
  final int minutes;
  final double radiusMeters;
  final String? travelHint;
  final String? imageSource;
  final String? imageCredit;
}

class GuideRoute {
  const GuideRoute({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.description,
    required this.distanceKm,
    required this.durationMinutes,
    required this.category,
    required this.colorValue,
    required this.icon,
    required this.stops,
    this.travelNote,
    this.sourceUrl,
    this.coverImageSource,
    this.coverImageCredit,
    this.isWalkingRoute = true,
  });

  final String id;
  final String title;
  final String subtitle;
  final String description;
  final double distanceKm;
  final int durationMinutes;
  final String category;
  final int colorValue;
  final IconData icon;
  final List<GuideStop> stops;
  final String? travelNote;
  final String? sourceUrl;
  final String? coverImageSource;
  final String? coverImageCredit;
  final bool isWalkingRoute;
}
