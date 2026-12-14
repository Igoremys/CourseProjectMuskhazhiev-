import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

double normalizeSpeechRate(double? savedRate, {required bool isWeb}) {
  if (isWeb) {
    if (savedRate == null || savedRate < 0.7) return 0.9;
    return savedRate.clamp(0.75, 1.15).toDouble();
  }
  return (savedRate ?? 0.44).clamp(0.35, 0.6).toDouble();
}

class SpeechVoice {
  const SpeechVoice({
    required this.name,
    required this.locale,
    required this.quality,
    required this.networkRequired,
    this.identifier,
    this.gender,
  });

  final String name;
  final String locale;
  final String quality;
  final bool networkRequired;
  final String? identifier;
  final String? gender;

  String get key => identifier ?? '$locale|$name';

  Map<String, String> toPluginMap() => {
        'name': name,
        'locale': locale,
        if (identifier != null) 'identifier': identifier!,
      };

  String get qualityLabel {
    if (quality == 'premium' ||
        quality == 'enhanced' ||
        quality == 'very high' ||
        quality == '500') {
      return 'Высокое качество';
    }
    if (quality == 'high' || quality == '400') return 'Хорошее качество';
    if (networkRequired) return 'Нужен интернет';
    return 'Системный голос';
  }

  static SpeechVoice? tryParse(dynamic value) {
    if (value is! Map) return null;
    final name = value['name'];
    final locale = value['locale'];
    if (name is! String || locale is! String) return null;

    final quality = value['quality'];
    final identifier = value['identifier'];
    final gender = value['gender'];
    final networkRequired = value['network_required'];

    return SpeechVoice(
      name: name,
      locale: locale,
      quality: quality is String
          ? quality.toLowerCase()
          : quality is num
              ? quality.toInt().toString()
              : '',
      identifier: identifier is String && identifier.isNotEmpty ? identifier : null,
      gender: gender is String && gender.isNotEmpty ? gender.toLowerCase() : null,
      networkRequired: networkRequired == '1' || networkRequired == true,
    );
  }
}

class NarrationSettingsStore {
  static const _voiceKey = 'narration_voice_key';
  static const _rateKey = 'narration_speech_rate';

  Future<String?> loadVoiceKey() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getString(_voiceKey);
  }

  Future<void> saveVoiceKey(String? key) async {
    final preferences = await SharedPreferences.getInstance();
    if (key == null) {
      await preferences.remove(_voiceKey);
      return;
    }
    await preferences.setString(_voiceKey, key);
  }

  Future<double> loadSpeechRate() async {
    final preferences = await SharedPreferences.getInstance();
    return normalizeSpeechRate(preferences.getDouble(_rateKey), isWeb: kIsWeb);
  }

  Future<void> saveSpeechRate(double rate) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setDouble(_rateKey, rate);
  }
}
