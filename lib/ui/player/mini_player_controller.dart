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
    // Private Vault playback must never escape into the floating mini-player.
    if (controller.args.isVaultPlayback) {
      controller.dispose();
      return;
    }
    final prev = _current;
    _current = controller;
    state = controller;
    if (prev != null && prev != controller) {
      prev.dispose();
    }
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
