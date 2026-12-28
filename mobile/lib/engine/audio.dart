import 'package:audioplayers/audioplayers.dart';

/// 音效枚举，文件名与 `scripts/make-sfx.py` 的输出一一对应
/// （音色参数照搬桌面版 `engine/audio.ts`）。
enum Sfx {
  tick('tick'),
  spinStart('spin_start'),
  flash0('flash_0'),
  flash1('flash_1'),
  flash2('flash_2'),
  eliminate('eliminate'),
  lock('lock'),
  win('win'),
  diceRattle('dice_rattle'),
  flip('flip'),
  blip520('blip_520'),
  blip660('blip_660'),
  blip990('blip_990'),
  deny('deny'),
  click('click');

  const Sfx(this.fileName);

  final String fileName;
}

/// 音效播放器。
///
/// 所有调用都做了异常兜底：测试环境（无插件实现）或插件缺失时静默降级，
/// 绝不能因为音效失败影响抽人主流程。
class SfxPlayer {
  final Map<Sfx, AudioPlayer> _players = <Sfx, AudioPlayer>{};
  double _volume = 0.7;
  bool _muted = false;
  int _lastTickAt = 0;

  double get volume => _volume;
  bool get muted => _muted;

  void setVolume(double volume) {
    _volume = volume.clamp(0.0, 1.0);
  }

  void setMuted(bool muted) {
    _muted = muted;
  }

  Future<void> _play(Sfx sfx) async {
    if (_muted || _volume <= 0) return;
    try {
      final player = _players.putIfAbsent(sfx, () => AudioPlayer());
      await player.setVolume(_volume);
      await player.play(AssetSource('sfx/${sfx.fileName}.wav'));
    } catch (_) {
      // 测试环境 / 插件缺失 / 音频焦点被占用：静默降级
    }
  }

  /// 转盘跨过一个扇区：短促咔哒。高速时做 22ms 节流，避免糊成一片。
  void tick() {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastTickAt < 22) return;
    _lastTickAt = now;
    _play(Sfx.tick);
  }

  void spinStart() => _play(Sfx.spinStart);

  /// 三连锁定：逐级升高的提示音。
  void flash(int step) {
    final index = step.clamp(0, 2);
    _play(Sfx.values[Sfx.flash0.index + index]);
  }

  void eliminate() => _play(Sfx.eliminate);

  void lock() => _play(Sfx.lock);

  void win() => _play(Sfx.win);

  void diceRattle() => _play(Sfx.diceRattle);

  void flip() => _play(Sfx.flip);

  /// 雷达扫描点。桌面版接受任意频率，这里映射到三个预合成频率。
  void blip(int freq) {
    if (freq >= 900) {
      _play(Sfx.blip990);
    } else if (freq >= 600) {
      _play(Sfx.blip660);
    } else {
      _play(Sfx.blip520);
    }
  }

  void deny() => _play(Sfx.deny);

  void click() => _play(Sfx.click);

  Future<void> dispose() async {
    for (final player in _players.values) {
      try {
        await player.dispose();
      } catch (_) {
        // 忽略
      }
    }
    _players.clear();
  }
}

/// 全局音效实例（与桌面版 `export const audio` 同样的单例用法）。
final SfxPlayer sfx = SfxPlayer();
