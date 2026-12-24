import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'player_controller.dart';

class MiniPlayerNotifier extends Notifier<PlayerController?> {
  PlayerController? _current;

  @override
  PlayerController? build() {
    ref.onDispose(() {
      final ctrl = _current;
      _current = null;
      ctrl?.dispose();
    });
    return null;
  }

  void attach(PlayerController controller) {
    final prev = _current;
    if (prev != null && prev != controller) {
      prev.dispose();
    }
    _current = controller;
    state = controller;
  }

  PlayerController? detachForExpand() {
    final current = _current;
    _current = null;
    state = null;
    return current;
  }

  void close() {
    final current = _current;
    _current = null;
    state = null;
    current?.dispose();
  }
}

final miniPlayerProvider =
    NotifierProvider<MiniPlayerNotifier, PlayerController?>(
  MiniPlayerNotifier.new,
);
