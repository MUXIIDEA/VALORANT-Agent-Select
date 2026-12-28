import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 轻提示类型。
enum ToastKind { info, warn, good }

class ToastItem {
  const ToastItem({required this.id, required this.text, required this.kind});

  final int id;
  final String text;
  final ToastKind kind;
}

/// 顶部轻提示（与桌面版 `ToastStack` 行为一致：2.6 秒后自动消失）。
class ToastNotifier extends Notifier<List<ToastItem>> {
  int _seq = 0;
  bool _disposed = false;

  @override
  List<ToastItem> build() {
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    return const <ToastItem>[];
  }

  void show(String text, {ToastKind kind = ToastKind.info}) {
    final id = ++_seq;
    state = <ToastItem>[...state, ToastItem(id: id, text: text, kind: kind)];
    Future<void>.delayed(const Duration(milliseconds: 2600), () {
      if (_disposed) return;
      state = state.where((t) => t.id != id).toList(growable: false);
    });
  }
}

final toastProvider =
    NotifierProvider<ToastNotifier, List<ToastItem>>(ToastNotifier.new);

/// 底部抽屉种类。
enum SheetKind { pool, history, settings, help }

/// 当前打开的抽屉（null = 无）。
///
/// 桌面版用居中模态框；手机端改为底部抽屉，单手可关闭。
class SheetNotifier extends Notifier<SheetKind?> {
  @override
  SheetKind? build() => null;

  void open(SheetKind kind) => state = kind;

  void close() => state = null;
}

final sheetProvider = NotifierProvider<SheetNotifier, SheetKind?>(SheetNotifier.new);
