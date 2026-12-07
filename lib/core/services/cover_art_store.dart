import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:retropod/core/models/music_metadata.dart';

/// Persists resolved album and song cover paths so they survive music
/// rescans and stay organized by album.
class CoverArtStore {
  static const String _indexFileName = 'cover_index.json';

  final String thumbnailsDir;
  final Map<String, String> byFilePath;
  final Map<String, String> byAlbum;
  final Map<String, String> byTrack;

  CoverArtStore({
    required this.thumbnailsDir,
    Map<String, String>? byFilePath,
    Map<String, String>? byAlbum,
    Map<String, String>? byTrack,
  }) : byFilePath = byFilePath ?? {},
       byAlbum = byAlbum ?? {},
       byTrack = byTrack ?? {};

  factory CoverArtStore.load(String thumbnailsDir) {
    Directory(thumbnailsDir).createSync(recursive: true);
    final File indexFile = File(p.join(thumbnailsDir, _indexFileName));
    if (!indexFile.existsSync()) {
      return CoverArtStore(thumbnailsDir: thumbnailsDir);
    }

    try {
      final Map<String, dynamic> raw =
          jsonDecode(indexFile.readAsStringSync()) as Map<String, dynamic>;
      return CoverArtStore(
        thumbnailsDir: thumbnailsDir,
        byFilePath: _readStringMap(raw['byFilePath']),
        byAlbum: _readStringMap(raw['byAlbum']),
        byTrack: _readStringMap(raw['byTrack']),
      );
    } catch (_) {
      return CoverArtStore(thumbnailsDir: thumbnailsDir);
    }
  }

  static Map<String, String> _readStringMap(Object? value) {
    if (value is! Map) {
      return {};
    }
    final Map<String, String> result = {};
    for (final MapEntry<dynamic, dynamic> entry in value.entries) {
      if (entry.key is String && entry.value is String) {
        result[entry.key as String] = entry.value as String;
      }
    }
    return result;
  }

  static String _normalize(String value) {
    return value
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String albumKey(MusicMetadata song) {
    final String album = _normalize(song.albumName ?? '');
    if (album.isEmpty || album == 'unknown album') {
      return '';
    }
    final String artist = _normalize(song.getMainArtistName);
    return '$album|$artist';
  }

  static String trackKey(MusicMetadata song) {
    final String title = _normalize(song.getTrackName);
    if (title.isEmpty || title == 'unknown song') {
      return '';
    }
    final String artist = _normalize(song.getMainArtistName);
    return '$title|$artist';
  }

  /// Returns an organized target file path for [song]'s cover art, grouped
  /// under `albums/` when the album is known or `songs/` otherwise.
  static String targetCoverPath({
    required String thumbnailsDir,
    required MusicMetadata song,
  }) {
    final String aKey = albumKey(song);
    if (aKey.isNotEmpty) {
      final String albumsDir = p.join(thumbnailsDir, 'albums');
      Directory(albumsDir).createSync(recursive: true);
      final String slug = _safeSlug('${song.getMainArtistName}_${song.albumName}');
      final String hash = aKey.hashCode.toUnsigned(32).toRadixString(16);
      return p.join(albumsDir, '${slug}_$hash.jpg');
    }

    final String songsDir = p.join(thumbnailsDir, 'songs');
    Directory(songsDir).createSync(recursive: true);
    final String songId = (song.filePath ?? song.getTrackName).hashCode
        .toUnsigned(32)
        .toRadixString(16);
    return p.join(songsDir, 'song_$songId.jpg');
  }

  static String _safeSlug(String value) {
    final String cleaned = value
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    if (cleaned.isEmpty) {
      return 'album';
    }
    return cleaned.length > 40 ? cleaned.substring(0, 40) : cleaned;
  }

  void recordCover({
    required MusicMetadata song,
    required String coverPath,
  }) {
    if (coverPath.isEmpty || !File(coverPath).existsSync()) {
      return;
    }

    final String? filePath = song.filePath;
    if (filePath != null && filePath.isNotEmpty) {
      byFilePath[filePath] = coverPath;
    }

    final String aKey = albumKey(song);
    if (aKey.isNotEmpty) {
      byAlbum[aKey] = coverPath;
    }

    final String tKey = trackKey(song);
    if (tKey.isNotEmpty) {
      byTrack[tKey] = coverPath;
    }
  }

  void snapshotFromMetadata(Iterable<MusicMetadata> songs) {
    for (final MusicMetadata song in songs) {
      final String? thumb = song.thumbnailPath;
      if (thumb != null && thumb.isNotEmpty) {
        recordCover(song: song, coverPath: thumb);
      }
    }
  }

  List<MusicMetadata> restoreMissingCovers(List<MusicMetadata> songs) {
    final List<MusicMetadata> restored = [];
    for (final MusicMetadata song in songs) {
      final String? existing = song.thumbnailPath;
      if (existing != null &&
          existing.isNotEmpty &&
          File(existing).existsSync()) {
        restored.add(song);
        continue;
      }

      final String? resolved = _lookupCover(song);
      if (resolved != null) {
        restored.add(song.copyWith(thumbnailPath: resolved));
      } else {
        restored.add(song);
      }
    }
    return restored;
  }

  String? _lookupCover(MusicMetadata song) {
    final List<String?> candidates = [
      if (song.filePath != null) byFilePath[song.filePath!],
      byAlbum[albumKey(song)],
      byTrack[trackKey(song)],
    ];

    for (final String? candidate in candidates) {
      if (candidate != null &&
          candidate.isNotEmpty &&
          File(candidate).existsSync()) {
        return candidate;
      }
    }
    return null;
  }

  void save() {
    Directory(thumbnailsDir).createSync(recursive: true);
    final File indexFile = File(p.join(thumbnailsDir, _indexFileName));
    final Map<String, dynamic> payload = {
      'byFilePath': byFilePath,
      'byAlbum': byAlbum,
      'byTrack': byTrack,
    };
    indexFile.writeAsStringSync(jsonEncode(payload), flush: true);
  }
}
