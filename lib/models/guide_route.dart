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

  GuideStop copyWith({
    String? id,
    String? title,
    String? subtitle,
    String? description,
    double? latitude,
    double? longitude,
    int? minutes,
    double? radiusMeters,
    String? travelHint,
    String? imageSource,
    String? imageCredit,
  }) {
    return GuideStop(
      id: id ?? this.id,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      description: description ?? this.description,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      minutes: minutes ?? this.minutes,
      radiusMeters: radiusMeters ?? this.radiusMeters,
      travelHint: travelHint ?? this.travelHint,
      imageSource: imageSource ?? this.imageSource,
      imageCredit: imageCredit ?? this.imageCredit,
    );
  }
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

  GuideRoute copyWith({
    String? id,
    String? title,
    String? subtitle,
    String? description,
    double? distanceKm,
    int? durationMinutes,
    String? category,
    int? colorValue,
    IconData? icon,
    List<GuideStop>? stops,
    String? travelNote,
    String? sourceUrl,
    String? coverImageSource,
    String? coverImageCredit,
    bool? isWalkingRoute,
  }) {
    return GuideRoute(
      id: id ?? this.id,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      description: description ?? this.description,
      distanceKm: distanceKm ?? this.distanceKm,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      category: category ?? this.category,
      colorValue: colorValue ?? this.colorValue,
      icon: icon ?? this.icon,
      stops: stops ?? this.stops,
      travelNote: travelNote ?? this.travelNote,
      sourceUrl: sourceUrl ?? this.sourceUrl,
      coverImageSource: coverImageSource ?? this.coverImageSource,
      coverImageCredit: coverImageCredit ?? this.coverImageCredit,
      isWalkingRoute: isWalkingRoute ?? this.isWalkingRoute,
    );
  }
}
