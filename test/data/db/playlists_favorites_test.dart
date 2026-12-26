import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/db/oh_database.dart';

void main() {
  group('Favorites & Playlists (InMemoryOHStore)', () {
    test('toggles favorites, deduplicates playlist items, reorders, and deletes', () async {
      final store = InMemoryOHStore();
      addTearDown(store.close);

      expect(await store.toggleFavorite('vid://a'), isTrue);
      expect(await store.watchFavoriteUris().first, {'vid://a'});
      expect(await store.toggleFavorite('vid://a'), isFalse);
      expect(await store.watchFavoriteUris().first, isEmpty);

      final plId = await store.createPlaylist('Watch Later');
      expect(plId, greaterThan(0));
      expect(await store.addVideosToPlaylist(plId, ['vid://1', 'vid://2', 'vid://1']), 2);
      var items = await store.watchAllPlaylistItems().first;
      expect(items.map((e) => e.contentUri).toList(), ['vid://1', 'vid://2']);

      await store.reorderPlaylistItem(plId, 0, 1);
      items = await store.watchAllPlaylistItems().first;
      expect(items.map((e) => e.contentUri).toList(), ['vid://2', 'vid://1']);

      await store.renamePlaylist(plId, 'Favorites Mix');
      final pls = await store.watchPlaylists().first;
      expect(pls.single.name, 'Favorites Mix');

      await store.toggleFavorite('vid://2');
      await store.migrateVideoUri('vid://2', 'vid://2_moved');
      expect(await store.watchFavoriteUris().first, {'vid://2_moved'});
      items = await store.watchAllPlaylistItems().first;
      expect(items.map((e) => e.contentUri).toList(), ['vid://2_moved', 'vid://1']);

      await store.deleteVideoMetadata('vid://1');
      items = await store.watchAllPlaylistItems().first;
      expect(items.map((e) => e.contentUri).toList(), ['vid://2_moved']);

      await store.deletePlaylist(plId);
      expect(await store.watchPlaylists().first, isEmpty);
      expect(await store.watchAllPlaylistItems().first, isEmpty);
    });
  });

  group('Favorites & Playlists (Real SQLite Drift v3)', () {
    test('creates v3 schema and persists favorites & playlists cleanly', () async {
      final db = OHDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      expect(db.schemaVersion, 4);
      expect(await db.toggleFavorite('file:///movie.mkv'), isTrue);
      final plId = await db.createPlaylist('Weekend');
      expect(await db.addVideosToPlaylist(plId, ['file:///movie.mkv', 'file:///ep2.mkv']), 2);

      await db.reorderPlaylistItem(plId, 1, 0);
      final items = await db.watchAllPlaylistItems().first;
      expect(items.map((e) => e.contentUri).toList(), ['file:///ep2.mkv', 'file:///movie.mkv']);

      await db.removeVideoFromPlaylist(plId, 'file:///ep2.mkv');
      final afterRemove = await db.watchAllPlaylistItems().first;
      expect(afterRemove.map((e) => e.contentUri).toList(), ['file:///movie.mkv']);
    });
  });
}
