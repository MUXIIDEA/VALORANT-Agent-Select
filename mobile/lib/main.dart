import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models/agent.dart';
import 'providers/app_providers.dart';
import 'theme/tokens.dart';
import 'ui/home_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 启动阶段一次性加载：本地配置 + 特工清单。
  // 用 Provider override 注入，各 Notifier 的 build() 就能同步读取，
  // 界面首帧不会出现「加载中」闪烁。
  final prefs = await SharedPreferences.getInstance();
  final catalog = await _loadCatalog();

  // 全面屏：内容延伸到系统栏下方，配合 SafeArea 避开刘海与手势条。
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  runApp(
    ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        agentsProvider.overrideWithValue(catalog),
      ],
      child: const VapApp(),
    ),
  );
}

/// 读取 `assets/data/agents.json`。解析失败时返回空清单，界面会提示去英雄池启用特工。
Future<AgentCatalog> _loadCatalog() async {
  try {
    final raw = await rootBundle.loadString('assets/data/agents.json');
    final decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic>) return AgentCatalog.fromJson(decoded);
  } catch (_) {
    // 资源缺失或格式错误：降级为空清单，不让应用起不来
  }
  return const AgentCatalog(version: '', agents: <Agent>[]);
}

class VapApp extends StatelessWidget {
  const VapApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'VALORANT 直播选人器',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: VapColors.bg0,
        colorScheme: const ColorScheme.dark(
          primary: VapColors.teal,
          secondary: VapColors.red,
          surface: VapColors.bg1,
        ),
      ),
      home: const HomePage(),
    );
  }
}
