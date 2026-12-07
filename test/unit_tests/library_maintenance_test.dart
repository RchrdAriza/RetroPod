import 'package:flutter_test/flutter_test.dart';
import 'package:retropod/core/models/music_metadata.dart';
import 'package:retropod/features/settings/services/library_maintenance_service.dart';

void main() {
  group('LibraryMaintenanceNotifier deduplication', () {
    test('detects Spotube paths case-insensitively', () {
      expect(
        LibraryMaintenanceNotifier.isSpotubePath(
          '/storage/emulated/0/Music/Spotube/song.mp3',
        ),
        isTrue,
      );
      expect(
        LibraryMaintenanceNotifier.isSpotubePath(
          '/storage/emulated/0/Download/song.mp3',
        ),
        isFalse,
      );
    });

    test('keeps Spotube copy when duplicates exist', () {
      final MusicMetadata downloadCopy = MusicMetadata(
        trackName: 'Midnight City',
        trackArtistNames: ['M83'],
        filePath: '/storage/emulated/0/Download/Midnight City.mp3',
        bitrate: 320,
      );
      final MusicMetadata spotubeCopy = MusicMetadata(
        trackName: 'midnight city',
        trackArtistNames: ['M83'],
        filePath: '/storage/emulated/0/Music/Spotube/Midnight City.m4a',
        bitrate: 192,
      );

      final List<DuplicateGroup> groups =
          LibraryMaintenanceNotifier.findDuplicateGroups([
            downloadCopy,
            spotubeCopy,
          ]);

      expect(groups.length, 1);
      expect(groups.first.keptSong.filePath, spotubeCopy.filePath);
      expect(groups.first.duplicatesToDelete.length, 1);
      expect(
        groups.first.duplicatesToDelete.first.filePath,
        downloadCopy.filePath,
      );
    });

    test('does not group songs with same title by different artists', () {
      final MusicMetadata songA = MusicMetadata(
        trackName: 'Dreams',
        trackArtistNames: ['Fleetwood Mac'],
        filePath: '/storage/emulated/0/Music/a.mp3',
      );
      final MusicMetadata songB = MusicMetadata(
        trackName: 'Dreams',
        trackArtistNames: ['The Cranberries'],
        filePath: '/storage/emulated/0/Music/b.mp3',
      );

      final List<DuplicateGroup> groups =
          LibraryMaintenanceNotifier.findDuplicateGroups([songA, songB]);

      expect(groups, isEmpty);
    });
  });
}
