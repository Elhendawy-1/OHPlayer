import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/selection/selection_controller.dart';

void main() {
  group('SelectionController & SelectionState', () {
    test('starts idle with isSelectionMode = false and empty set', () {
      final controller = SelectionController();
      addTearDown(controller.dispose);

      expect(controller.isSelectionMode, isFalse);
      expect(controller.selectedIds, isEmpty);
      expect(controller.count, 0);
      expect(controller.hasSelection, isFalse);
      expect(controller.state, SelectionState.idle);
    });

    test('enterWith and enterEmpty enter selection mode cleanly', () {
      final controller = SelectionController();
      addTearDown(controller.dispose);

      controller.enterWith('item-1');
      expect(controller.isSelectionMode, isTrue);
      expect(controller.selectedIds, {'item-1'});
      expect(controller.isSelected('item-1'), isTrue);
      expect(controller.count, 1);

      controller.enterEmpty();
      expect(controller.isSelectionMode, isTrue);
      expect(controller.selectedIds, isEmpty);
      expect(controller.count, 0);
    });

    test('toggle keeps isSelectionMode = true even when count drops to 0', () {
      final controller = SelectionController();
      addTearDown(controller.dispose);

      controller.enterWith('vid-1');
      controller.toggle('vid-2');
      expect(controller.selectedIds, {'vid-1', 'vid-2'});
      expect(controller.isSelectionMode, isTrue);

      controller.toggle('vid-1');
      expect(controller.selectedIds, {'vid-2'});
      expect(controller.isSelectionMode, isTrue);

      // Deselecting the last remaining item MUST keep selection mode active!
      controller.toggle('vid-2');
      expect(controller.selectedIds, isEmpty);
      expect(controller.count, 0);
      expect(controller.isSelectionMode, isTrue);

      // Can immediately toggle another item back on without re-entering.
      controller.toggle('vid-3');
      expect(controller.selectedIds, {'vid-3'});
      expect(controller.isSelectionMode, isTrue);
    });

    test('selectAll & deselectAll keep isSelectionMode = true', () {
      final controller = SelectionController();
      addTearDown(controller.dispose);

      controller.selectAll(['a', 'b', '', 'c', 'a']);
      expect(controller.isSelectionMode, isTrue);
      expect(controller.selectedIds, {'a', 'b', 'c'});
      expect(controller.areAllSelected(['a', 'b', 'c']), isTrue);
      expect(controller.areAllSelected(['a', 'b', 'c', 'd']), isFalse);
      expect(controller.areAllSelected(const []), isFalse);

      controller.deselectAll();
      expect(controller.isSelectionMode, isTrue);
      expect(controller.selectedIds, isEmpty);
      expect(controller.count, 0);
    });

    test('pruneMissing removes vanished IDs without exiting selection mode', () {
      final controller = SelectionController();
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.addListener(() => notifications++);

      controller.selectAll(['a', 'b', 'c']);
      notifications = 0;

      // No-op prune should not notify listeners.
      controller.pruneMissing({'a', 'b', 'c', 'd'});
      expect(notifications, 0);

      controller.pruneMissing({'b', 'd'});
      expect(notifications, 1);
      expect(controller.isSelectionMode, isTrue);
      expect(controller.selectedIds, {'b'});

      // Pruning the last selected item still preserves selection mode!
      controller.pruneMissing({'z'});
      expect(notifications, 2);
      expect(controller.isSelectionMode, isTrue);
      expect(controller.selectedIds, isEmpty);
    });

    test('exit is the explicit way to leave selection mode and clears selection', () {
      final controller = SelectionController();
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.addListener(() => notifications++);

      controller.selectAll(['a', 'b']);
      notifications = 0;

      controller.exit();
      expect(notifications, 1);
      expect(controller.isSelectionMode, isFalse);
      expect(controller.selectedIds, isEmpty);

      // Calling exit again while idle is a no-op.
      controller.exit();
      expect(notifications, 1);
    });

    test('selectedIds set is unmodifiable and SelectionState equality works', () {
      final controller = SelectionController();
      addTearDown(controller.dispose);

      controller.enterWith('x');
      expect(() => controller.selectedIds.add('y'), throwsUnsupportedError);

      const s1 = SelectionState(isSelectionMode: true, selectedIds: {'a', 'b'});
      const s2 = SelectionState(isSelectionMode: true, selectedIds: {'b', 'a'});
      expect(s1, equals(s2));
      expect(s1.hashCode, equals(s2.hashCode));
    });
  });
}
