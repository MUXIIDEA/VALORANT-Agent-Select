import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/session_codec.dart';
import '../engine/audio.dart';
import '../engine/haptics.dart';
import '../models/app_settings.dart';
import 'app_providers.dart';

/// 设置状态。持久化 key 与桌面版一致（`vap.settings.v1`）。
class SettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() {
    final prefs = ref.watch(sharedPrefsProvider);
    final settings = decodeSettings(prefs.getString(StorageKeys.settings));
    _apply(settings);
    return settings;
  }

  /// 把设置同步到全局副作用（音量、静音、触觉开关）。
  void _apply(AppSettings settings) {
    sfx.setMuted(settings.muted);
    sfx.setVolume(settings.volume);
    Haptics.enabled = settings.haptics;
  }

  void update(AppSettings Function(AppSettings current) transform) {
    final next = transform(state);
    state = next;
    _apply(next);
    ref
        .read(sharedPrefsProvider)
        .setString(StorageKeys.settings, encodeJson(next.toJson()));
  }

  void toggleMuted() => update((s) => s.copyWith(muted: !s.muted));

  void setVolume(double volume) => update((s) => s.copyWith(volume: volume));

  void setAnimLevel(AnimLevel level) => update((s) => s.copyWith(animLevel: level));

  void setHaptics(bool value) => update((s) => s.copyWith(haptics: value));

  void setShakeToPick(bool value) => update((s) => s.copyWith(shakeToPick: value));

  void setKeepScreenOn(bool value) => update((s) => s.copyWith(keepScreenOn: value));
}

final settingsProvider =
    NotifierProvider<SettingsNotifier, AppSettings>(SettingsNotifier.new);
