import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ActiveSelectionOverlay {
  const ActiveSelectionOverlay({
    required this.ownerId,
    required this.selectedCount,
    required this.onCancel,
    required this.barBuilder,
  });

  final String ownerId;
  final int selectedCount;
  final VoidCallback onCancel;
  final WidgetBuilder barBuilder;
}

class ActiveSelectionHostNotifier extends Notifier<ActiveSelectionOverlay?> {
  @override
  ActiveSelectionOverlay? build() => null;

  void setOverlay(ActiveSelectionOverlay overlay) {
    state = overlay;
  }

  void clearOverlay(String ownerId) {
    if (state?.ownerId == ownerId) {
      state = null;
    }
  }

  void clearAll() {
    state = null;
  }
}

final activeSelectionHostProvider =
    NotifierProvider<ActiveSelectionHostNotifier, ActiveSelectionOverlay?>(
  ActiveSelectionHostNotifier.new,
);
