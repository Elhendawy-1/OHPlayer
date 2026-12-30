import 'package:flutter/foundation.dart';

/// Immutable multi-selection state shared across Video, Audio, Folders,
/// Playlists, Recycle Bin, and External Storage views.
///
/// Key invariant: once selection mode is entered, unselecting the last item
/// (`count == 0`) or pruning vanished items NEVER exits selection mode; only
/// an explicit [exit] returns `isSelectionMode` to `false`.
@immutable
class SelectionState {
  const SelectionState({
    this.isSelectionMode = false,
    this.selectedIds = const <String>{},
  });

  static const SelectionState idle = SelectionState();

  final bool isSelectionMode;
  final Set<String> selectedIds;

  int get count => selectedIds.length;
  bool get hasSelection => selectedIds.isNotEmpty;
  bool get isEmpty => selectedIds.isEmpty;

  bool isSelected(String id) => selectedIds.contains(id);

  bool areAllSelected(Iterable<String> visibleIds) {
    var hasVisible = false;
    for (final id in visibleIds) {
      if (id.isEmpty) continue;
      hasVisible = true;
      if (!selectedIds.contains(id)) return false;
    }
    return hasVisible;
  }

  SelectionState enterWith(String id) {
    if (id.isEmpty) return enterEmpty();
    return SelectionState(
      isSelectionMode: true,
      selectedIds: Set<String>.unmodifiable({id}),
    );
  }

  SelectionState enterEmpty() {
    return const SelectionState(
      isSelectionMode: true,
      selectedIds: <String>{},
    );
  }

  SelectionState toggle(String id) {
    if (id.isEmpty) {
      return isSelectionMode ? this : enterEmpty();
    }
    final next = Set<String>.of(selectedIds);
    if (!next.add(id)) {
      next.remove(id);
    }
    return SelectionState(
      isSelectionMode: true,
      selectedIds: Set<String>.unmodifiable(next),
    );
  }

  SelectionState selectAll(Iterable<String> visibleIds) {
    final next = <String>{
      for (final id in visibleIds)
        if (id.isNotEmpty) id,
    };
    return SelectionState(
      isSelectionMode: true,
      selectedIds: Set<String>.unmodifiable(next),
    );
  }

  SelectionState deselectAll() {
    return const SelectionState(
      isSelectionMode: true,
      selectedIds: <String>{},
    );
  }

  /// Selects every non-empty ID in [visibleIds] that is not currently
  /// selected, deselects currently selected IDs, and keeps
  /// `isSelectionMode: true`.
  SelectionState invertSelection(Iterable<String> visibleIds) {
    final next = <String>{
      for (final id in visibleIds)
        if (id.isNotEmpty && !selectedIds.contains(id)) id,
    };
    return SelectionState(
      isSelectionMode: true,
      selectedIds: Set<String>.unmodifiable(next),
    );
  }

  SelectionState exit() => idle;

  SelectionState pruneMissing(Set<String> validIds) {
    if (selectedIds.isEmpty) return this;
    final next = selectedIds.where(validIds.contains).toSet();
    if (next.length == selectedIds.length) return this;
    return SelectionState(
      isSelectionMode: isSelectionMode,
      selectedIds: Set<String>.unmodifiable(next),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is SelectionState &&
            other.isSelectionMode == isSelectionMode &&
            setEquals(other.selectedIds, selectedIds));
  }

  @override
  int get hashCode =>
      Object.hash(isSelectionMode, Object.hashAllUnordered(selectedIds));

  @override
  String toString() =>
      'SelectionState(isSelectionMode: $isSelectionMode, count: ${selectedIds.length})';
}

/// Reusable stateful controller encapsulating OH Player's multi-selection
/// lifecycle with explicit exit semantics.
class SelectionController extends ChangeNotifier {
  SelectionController([SelectionState initialState = SelectionState.idle])
      : _state = initialState;

  SelectionState _state;

  SelectionState get state => _state;
  bool get isSelectionMode => _state.isSelectionMode;
  Set<String> get selectedIds => _state.selectedIds;
  int get count => _state.count;
  bool get hasSelection => _state.hasSelection;
  bool isSelected(String id) => _state.isSelected(id);
  bool areAllSelected(Iterable<String> visibleIds) =>
      _state.areAllSelected(visibleIds);

  void _apply(SelectionState next) {
    if (next == _state) return;
    _state = next;
    notifyListeners();
  }

  /// Enters selection mode with [id] selected.
  void enterWith(String id) => _apply(_state.enterWith(id));

  /// Enters selection mode with 0 items selected.
  void enterEmpty() => _apply(_state.enterEmpty());

  /// Toggles [id] in selection; ALWAYS keeps `isSelectionMode = true`
  /// even when the last item is deselected (`count == 0`).
  void toggle(String id) => _apply(_state.toggle(id));

  /// Selects all non-empty [visibleIds] and ensures `isSelectionMode = true`.
  void selectAll(Iterable<String> visibleIds) =>
      _apply(_state.selectAll(visibleIds));

  /// Clears selected IDs while keeping `isSelectionMode = true`.
  void deselectAll() => _apply(_state.deselectAll());

  /// Inverts selection over [visibleIds] while keeping `isSelectionMode = true`.
  void invertSelection(Iterable<String> visibleIds) =>
      _apply(_state.invertSelection(visibleIds));

  /// Explicitly exits selection mode and clears all selected IDs.
  void exit() => _apply(_state.exit());

  /// Removes IDs that no longer exist in [validIds] without exiting
  /// selection mode.
  void pruneMissing(Set<String> validIds) =>
      _apply(_state.pruneMissing(validIds));
}
