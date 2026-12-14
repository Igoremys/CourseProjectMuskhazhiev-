import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:material_ui/material_ui.dart';

import '../services/narration_settings.dart';
import '../theme/app_theme.dart';

class VoiceSettingsScreen extends StatefulWidget {
  const VoiceSettingsScreen({super.key});

  @override
  State<VoiceSettingsScreen> createState() => _VoiceSettingsScreenState();
}

class _VoiceSettingsScreenState extends State<VoiceSettingsScreen> {
  final _tts = FlutterTts();
  final _settings = NarrationSettingsStore();
  List<SpeechVoice> _voices = const [];
  String? _selectedVoiceKey;
  String? _loadError;
  String? _actionError;
  double _speechRate = kIsWeb ? 0.9 : 0.44;
  bool _isLoading = true;
  bool _isSpeaking = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _tts.setCompletionHandler(() {
      if (mounted) setState(() => _isSpeaking = false);
    });
    _tts.setCancelHandler(() {
      if (mounted) setState(() => _isSpeaking = false);
    });
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _loadError = null;
      });
    }
    try {
      dynamic rawVoices;
      for (var attempt = 0; attempt < (kIsWeb ? 8 : 1); attempt++) {
        rawVoices = await _tts.getVoices;
        final hasRussianVoice = rawVoices is List &&
            rawVoices.any((voice) {
              return SpeechVoice.tryParse(voice)
                      ?.locale
                      .toLowerCase()
                      .startsWith('ru') ==
                  true;
            });
        if (hasRussianVoice || attempt == (kIsWeb ? 7 : 0)) break;
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
      final savedVoiceKey = await _settings.loadVoiceKey();
      final savedRate = await _settings.loadSpeechRate();
      final voices = rawVoices is List
          ? rawVoices
              .map(SpeechVoice.tryParse)
              .whereType<SpeechVoice>()
              .where((voice) => voice.locale.toLowerCase().startsWith('ru'))
              .toList()
          : <SpeechVoice>[];
      voices.sort(_compareVoices);
      final selectedVoiceKey = voices.any((voice) => voice.key == savedVoiceKey)
          ? savedVoiceKey
          : voices.firstOrNull?.key;
      if (selectedVoiceKey != savedVoiceKey) {
        await _settings.saveVoiceKey(selectedVoiceKey);
      }

      if (!mounted) return;
      setState(() {
        _voices = voices;
        _selectedVoiceKey = selectedVoiceKey;
        _speechRate = savedRate;
        _isLoading = false;
        _loadError = null;
      });
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'Не удалось получить системные голоса: ${error.message ?? error.code}';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'Не удалось загрузить настройки озвучивания: $error';
      });
    }
  }

  int _compareVoices(SpeechVoice first, SpeechVoice second) {
    final quality = _qualityRank(second.quality).compareTo(_qualityRank(first.quality));
    if (quality != 0) return quality;
    final offline = (first.networkRequired ? 1 : 0)
        .compareTo(second.networkRequired ? 1 : 0);
    if (offline != 0) return offline;
    return first.name.compareTo(second.name);
  }

  int _qualityRank(String quality) {
    switch (quality.toLowerCase()) {
      case 'premium':
      case 'enhanced':
      case 'very high':
      case '500':
        return 4;
      case 'high':
      case '400':
        return 3;
      case 'normal':
      case '300':
        return 2;
      case 'low':
      case '200':
        return 1;
      default:
        return 0;
    }
  }

  Future<void> _selectVoice(String? key) async {
    if (key == null || _isSaving) return;
    setState(() {
      _isSaving = true;
      _actionError = null;
    });
    try {
      await _settings.saveVoiceKey(key);
      if (!mounted) return;
      setState(() {
        _selectedVoiceKey = key;
        _isSaving = false;
      });
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _actionError = 'Не удалось сохранить выбранный голос: ${error.message ?? error.code}';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _actionError = 'Не удалось сохранить выбранный голос: $error';
      });
    }
  }

  Future<void> _updateSpeechRate(double rate) async {
    setState(() {
      _speechRate = rate;
      _actionError = null;
    });
    try {
      await _settings.saveSpeechRate(rate);
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => _actionError =
              'Не удалось сохранить темп речи: ${error.message ?? error.code}',
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() => _actionError = 'Не удалось сохранить темп речи: $error');
      }
    }
  }

  Future<void> _previewVoice() async {
    try {
      await _tts.stop();
      if (!mounted) return;
      setState(() {
        _isSpeaking = true;
        _actionError = null;
      });
      await _tts.setLanguage('ru-RU');
      await _tts.setSpeechRate(_speechRate);
      final selected = _voices.where((voice) => voice.key == _selectedVoiceKey);
      if (selected.isNotEmpty) {
        await _tts.setVoice(selected.first.toPluginMap());
      }
      await _tts.speak(
        'Послушайте историю города. Сделайте паузу, оглянитесь вокруг — '
        'у каждой улицы есть своя история.',
      );
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() {
        _isSpeaking = false;
        _actionError = 'Не удалось запустить пример: ${error.message ?? error.code}';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSpeaking = false;
        _actionError = 'Не удалось запустить пример: $error';
      });
    }
  }

  Future<void> _stopPreview() async {
    try {
      await _tts.stop();
      if (mounted) setState(() => _isSpeaking = false);
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() {
          _isSpeaking = false;
          _actionError = 'Не удалось остановить озвучивание: ${error.message ?? error.code}';
        });
      }
    }
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selectedVoice = _voices.where((voice) => voice.key == _selectedVoiceKey);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Голос рассказчика',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.green))
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              children: [
                Container(
                  padding: const EdgeInsets.all(17),
                  decoration: BoxDecoration(
                    color: AppColors.mint,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.record_voice_over_rounded, color: AppColors.green),
                      SizedBox(width: 11),
                      Expanded(
                        child: Text(
                          'Выберите русский голос, который звучит приятнее, и '
                          'прослушайте пример. Доступные варианты зависят от '
                          'голосового движка и языковых пакетов устройства.',
                          style: TextStyle(
                            color: AppColors.greenDark,
                            height: 1.4,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                const Text(
                  'Системный голос',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 9),
                if (_voices.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          kIsWeb
                              ? 'Браузер не обнаружил русский системный голос. '
                                  'Установите русскую речь в настройках устройства '
                                  '(в Windows: Параметры → Время и язык → Речь → '
                                  'Управление голосами), затем обновите список.'
                              : 'На устройстве не найден русский голос для выбора. '
                                  'Установите или скачайте русскую речь в настройках '
                                  'синтеза речи устройства, затем обновите список.',
                          style: TextStyle(
                            color: AppColors.muted,
                            height: 1.45,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextButton.icon(
                          onPressed: _isLoading ? null : _loadSettings,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Обновить список голосов'),
                        ),
                      ],
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        value: _selectedVoiceKey,
                        items: [
                          for (final voice in _voices)
                            DropdownMenuItem(
                              value: voice.key,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    voice.name,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.ink,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    '${voice.locale} · ${voice.qualityLabel}'
                                    '${voice.gender == null ? '' : ' · ${voice.gender}'}',
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.muted,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                        onChanged: _selectVoice,
                      ),
                    ),
                  ),
                if (selectedVoice.isNotEmpty && selectedVoice.first.networkRequired)
                  const Padding(
                    padding: EdgeInsets.only(top: 8, left: 3),
                    child: Text(
                      'Этот голос может требовать интернет-соединение.',
                      style: TextStyle(color: AppColors.muted, fontSize: 11),
                    ),
                  ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Темп речи',
                        style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      _speechRate < (kIsWeb ? 0.88 : 0.43)
                          ? 'Медленнее'
                          : _speechRate > (kIsWeb ? 0.94 : 0.52)
                              ? 'Быстрее'
                              : 'Спокойный',
                      style: const TextStyle(
                        color: AppColors.green,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: _speechRate,
                  min: kIsWeb ? 0.75 : 0.35,
                  max: kIsWeb ? 1.15 : 0.6,
                  divisions: kIsWeb ? 8 : 10,
                  label: _speechRate.toStringAsFixed(2),
                  onChanged: (rate) => setState(() => _speechRate = rate),
                  onChangeEnd: _updateSpeechRate,
                ),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Медленно', style: TextStyle(color: AppColors.muted, fontSize: 11)),
                    Text('Бодрее', style: TextStyle(color: AppColors.muted, fontSize: 11)),
                  ],
                ),
                const SizedBox(height: 21),
                FilledButton.icon(
                  onPressed: _isSpeaking ? _stopPreview : _previewVoice,
                  icon: Icon(_isSpeaking ? Icons.stop_rounded : Icons.play_arrow_rounded),
                  label: Text(_isSpeaking ? 'Остановить пример' : 'Послушать пример'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.green,
                    minimumSize: const Size.fromHeight(52),
                  ),
                ),
                if (_loadError != null || _actionError != null) ...[
                  const SizedBox(height: 13),
                  Text(
                    _actionError ?? _loadError!,
                    style: const TextStyle(
                      color: Color(0xFFB63D32),
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                const Text(
                  'Путевод использует голосовой движок устройства. Чтобы получить '
                  'более естественное звучание, выберите голос с пометкой '
                  '«Высокое качество» или установите дополнительный голос в '
                  'настройках Android/iOS.',
                  style: TextStyle(color: AppColors.muted, fontSize: 12, height: 1.45),
                ),
              ],
            ),
    );
  }
}
