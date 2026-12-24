part of 'oh_database.dart';

mixin _OHDatabaseHistoryMixin on _$OHDatabase implements OHDataStore {
  // --- Video History ---
  @override
  Future<void> upsertHistory(VideoHistoriesCompanion entry) {
    return into(videoHistories).insertOnConflictUpdate(entry);
  }

  @override
  Future<VideoHistory?> getHistory(String contentUri) {
    return (select(videoHistories)
          ..where((t) => t.contentUri.equals(contentUri)))
        .getSingleOrNull();
  }

  @override
  Stream<List<VideoHistory>> watchAllHistory() {
    return (select(videoHistories)
          ..orderBy([(t) => OrderingTerm.desc(t.lastPlayedAt)]))
        .watch();
  }

  @override
  Future<int> deleteHistoryByUri(String contentUri) {
    return (delete(videoHistories)
          ..where((t) => t.contentUri.equals(contentUri)))
        .go();
  }

  @override
  Future<int> clearHistory() => delete(videoHistories).go();

  // --- Bluetooth A/V Delay ---
  @override
  Future<int> getBluetoothDelay(String deviceName) async {
    final row = await (select(bluetoothDelays)
          ..where((t) => t.deviceName.equals(deviceName)))
        .getSingleOrNull();
    return row?.delayMs ?? 0;
  }

  @override
  Future<void> setBluetoothDelay(String deviceName, int delayMs) {
    return into(bluetoothDelays).insertOnConflictUpdate(
      BluetoothDelaysCompanion.insert(
        deviceName: deviceName,
        delayMs: delayMs.clamp(-2000, 2000),
      ),
    );
  }

  @override
  Stream<List<BluetoothDelay>> watchBluetoothDelays() {
    return select(bluetoothDelays).watch();
  }
}
