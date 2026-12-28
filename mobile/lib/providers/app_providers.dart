import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/agent.dart';

/// 启动时由 `main()` 加载完成后覆盖（见 `lib/main.dart`）。
///
/// 这样各 Notifier 的 `build()` 可以同步读取，无需 AsyncNotifier，
/// 界面首帧也不会出现「加载中」闪烁。
final sharedPrefsProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPrefsProvider 必须在 main 中覆盖'),
);

/// 特工清单（来自 `assets/data/agents.json`），启动时加载。
final agentsProvider = Provider<AgentCatalog>(
  (ref) => throw UnimplementedError('agentsProvider 必须在 main 中覆盖'),
);
