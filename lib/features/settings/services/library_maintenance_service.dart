import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:path/path.dart' as p;
import 'package:permission_handler/permission_handler.dart';
import 'package:retropod/core/constants/constants.dart';
import 'package:retropod/core/models/music_metadata.dart';
import 'package:retropod/core/providers/device_directory_provider.dart';
import 'package:retropod/core/providers/filtered_audio_files_provider.dart';
import 'package:retropod/core/services/audio_files_service.dart';
import 'package:retropod/core/services/cover_art_store.dart';

enum LibraryMaintenancePhase {
  idle,
  requestingPermission,
  scanningDuplicates,
  deletingDuplicates,
  fetchingArtwork,
  completed,
  error,
}

class DuplicateGroup {
  final MusicMetadata keptSong;
  final List<MusicMetadata> duplicatesToDelete;

  const DuplicateGroup({
    required this.keptSong,
    required this.duplicatesToDelete,
  });
}

class LibraryMaintenanceState {
  final LibraryMaintenancePhase phase;
  final String statusMessage;
  final String currentItem;
  final int processedCount;
  final int totalCount;
  final int duplicatesFound;
  final int duplicatesDeleted;
  final int spotubeKeptCount;
  final int spaceFreedBytes;
  final int coversUpdated;
  final int coversFailed;
  final int deletionErrors;
  final String? errorMessage;

  const LibraryMaintenanceState({
    this.phase = LibraryMaintenancePhase.idle,
    this.statusMessage = 'Listo para organizar tu biblioteca',
    this.currentItem = '',
    this.processedCount = 0,
    this.totalCount = 0,
    this.duplicatesFound = 0,
    this.duplicatesDeleted = 0,
    this.spotubeKeptCount = 0,
    this.spaceFreedBytes = 0,
    this.coversUpdated = 0,
    this.coversFailed = 0,
    this.deletionErrors = 0,
    this.errorMessage,
  });

  bool get isRunning =>
      phase != LibraryMaintenancePhase.idle &&
      phase != LibraryMaintenancePhase.completed &&
      phase != LibraryMaintenancePhase.error;

  double get progress =>
      totalCount > 0 ? (processedCount / totalCount).clamp(0.0, 1.0) : 0.0;

  LibraryMaintenanceState copyWith({
    LibraryMaintenancePhase? phase,
    String? statusMessage,
    String? currentItem,
    int? processedCount,
    int? totalCount,
    int? duplicatesFound,
    int? duplicatesDeleted,
    int? spotubeKeptCount,
    int? spaceFreedBytes,
    int? coversUpdated,
    int? coversFailed,
    int? deletionErrors,
    String? errorMessage,
  }) {
    return LibraryMaintenanceState(
      phase: phase ?? this.phase,
      statusMessage: statusMessage ?? this.statusMessage,
      currentItem: currentItem ?? this.currentItem,
      processedCount: processedCount ?? this.processedCount,
      totalCount: totalCount ?? this.totalCount,
      duplicatesFound: duplicatesFound ?? this.duplicatesFound,
      duplicatesDeleted: duplicatesDeleted ?? this.duplicatesDeleted,
      spotubeKeptCount: spotubeKeptCount ?? this.spotubeKeptCount,
      spaceFreedBytes: spaceFreedBytes ?? this.spaceFreedBytes,
      coversUpdated: coversUpdated ?? this.coversUpdated,
      coversFailed: coversFailed ?? this.coversFailed,
      deletionErrors: deletionErrors ?? this.deletionErrors,
      errorMessage: errorMessage,
    );
  }
}

final libraryMaintenanceProvider =
    NotifierProvider<LibraryMaintenanceNotifier, LibraryMaintenanceState>(
      LibraryMaintenanceNotifier.new,
    );

class LibraryMaintenanceNotifier extends Notifier<LibraryMaintenanceState> {
  static const List<String> _localCoverNames = [
    'cover.jpg',
    'cover.jpeg',
    'cover.png',
    'folder.jpg',
    'folder.jpeg',
    'folder.png',
    'album.jpg',
    'album.png',
    'front.jpg',
    'artwork.jpg',
  ];

  @override
  LibraryMaintenanceState build() {
    return const LibraryMaintenanceState();
  }

  /// Returns `true` if [filePath] belongs to a Spotube folder.
  static bool isSpotubePath(String? filePath) {
    if (filePath == null || filePath.isEmpty) {
      return false;
    }
    final String normalized = filePath.replaceAll(r'\', '/').toLowerCase();
    return normalized.split('/').any((segment) => segment.contains('spotube'));
  }

  /// Builds a normalized key used to group duplicate songs by title + artist.
  static String buildDuplicateKey(MusicMetadata song) {
    final String title = _normalizeText(song.getTrackName);
    final String artist = _normalizeText(song.getMainArtistName);
    if (artist.isEmpty || artist == 'unknown artist') {
      final int durationBucket = (song.trackDuration ?? 0) ~/ 2000;
      return '$title|dur:$durationBucket';
    }
    return '$title|$artist';
  }

  static String _normalizeText(String value) {
    return value
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  /// Finds duplicate song groups, prioritizing keeping any copy inside a
  /// Spotube folder.
  static List<DuplicateGroup> findDuplicateGroups(
    Iterable<MusicMetadata> songs,
  ) {
    final Map<String, List<MusicMetadata>> grouped = {};
    for (final MusicMetadata song in songs) {
      if (!song.isOnDevice ||
          song.filePath == null ||
          song.filePath!.isEmpty) {
        continue;
      }
      final String key = buildDuplicateKey(song);
      grouped.putIfAbsent(key, () => []).add(song);
    }

    final List<DuplicateGroup> duplicateGroups = [];
    for (final List<MusicMetadata> group in grouped.values) {
      if (group.length <= 1) {
        continue;
      }

      final List<MusicMetadata> sorted = List<MusicMetadata>.from(group)
        ..sort((a, b) {
          final int spotubeCompare =
              (isSpotubePath(b.filePath) ? 1 : 0) -
              (isSpotubePath(a.filePath) ? 1 : 0);
          if (spotubeCompare != 0) {
            return spotubeCompare;
          }

          final int thumbCompare =
              (_hasExistingFile(b.thumbnailPath) ? 1 : 0) -
              (_hasExistingFile(a.thumbnailPath) ? 1 : 0);
          if (thumbCompare != 0) {
            return thumbCompare;
          }

          final int bitrateCompare = (b.bitrate ?? 0).compareTo(a.bitrate ?? 0);
          if (bitrateCompare != 0) {
            return bitrateCompare;
          }

          return a.originalSongIndex.compareTo(b.originalSongIndex);
        });

      duplicateGroups.add(
        DuplicateGroup(
          keptSong: sorted.first,
          duplicatesToDelete: sorted.sublist(1),
        ),
      );
    }

    return duplicateGroups;
  }

  static bool _hasExistingFile(String? path) {
    if (path == null || path.isEmpty) {
      return false;
    }
    return File(path).existsSync();
  }

  Future<void> runMaintenance() async {
    if (state.isRunning) {
      return;
    }

    try {
      bool canDeleteFiles = true;
      if (Platform.isAndroid) {
        state = const LibraryMaintenanceState(
          phase: LibraryMaintenancePhase.requestingPermission,
          statusMessage: 'Verificando permiso de archivos...',
        );
        PermissionStatus status = await Permission.manageExternalStorage.status;
        if (!status.isGranted) {
          status = await Permission.manageExternalStorage.request();
        }
        canDeleteFiles = status.isGranted;
      }

      final Box<MusicMetadata> metadataBox = Hive.box<MusicMetadata>(
        Constants.metadataBoxName,
      );

      // Phase 1: Detect duplicates
      state = state.copyWith(
        phase: LibraryMaintenancePhase.scanningDuplicates,
        statusMessage: 'Buscando canciones repetidas...',
        processedCount: 0,
        totalCount: metadataBox.length,
      );

      final List<DuplicateGroup> duplicateGroups = findDuplicateGroups(
        metadataBox.values,
      );
      final List<MusicMetadata> toDelete = duplicateGroups
          .expand((group) => group.duplicatesToDelete)
          .toList();
      final int spotubeKept = duplicateGroups
          .where((group) => isSpotubePath(group.keptSong.filePath))
          .length;

      int deletedCount = 0;
      int deletionErrors = 0;
      int freedBytes = 0;

      // Phase 2: Delete duplicates (if permitted)
      if (toDelete.isNotEmpty) {
        state = state.copyWith(
          phase: LibraryMaintenancePhase.deletingDuplicates,
          statusMessage: canDeleteFiles
              ? 'Eliminando canciones repetidas...'
              : 'Sin permiso para borrar archivos (se omitió el borrado)',
          duplicatesFound: toDelete.length,
          spotubeKeptCount: spotubeKept,
          processedCount: 0,
          totalCount: toDelete.length,
        );

        if (canDeleteFiles) {
          for (int i = 0; i < toDelete.length; i++) {
            final MusicMetadata song = toDelete[i];
            state = state.copyWith(
              currentItem: song.getTrackName,
              processedCount: i + 1,
            );
            try {
              final File audioFile = File(song.filePath!);
              if (audioFile.existsSync()) {
                freedBytes += audioFile.lengthSync();
                await audioFile.delete();
              }
              if (song.isInBox) {
                await song.delete();
              }
              deletedCount += 1;
            } catch (_) {
              deletionErrors += 1;
            }
          }
        }
      }

      // Phase 3: Fetch missing album artwork
      final List<MusicMetadata> allSongs = metadataBox.values.toList();
      final Map<String, String> albumArtCache = {};
      for (final MusicMetadata song in allSongs) {
        if (_hasExistingFile(song.thumbnailPath)) {
          final String albumKey = _albumCacheKey(song);
          if (albumKey.isNotEmpty) {
            albumArtCache.putIfAbsent(albumKey, () => song.thumbnailPath!);
          }
        }
      }

      final List<MusicMetadata> missingArtSongs = allSongs
          .where(
            (song) => song.isOnDevice && !_hasExistingFile(song.thumbnailPath),
          )
          .toList();

      int coversUpdated = 0;
      int coversFailed = 0;

      if (missingArtSongs.isNotEmpty) {
        final Directory docsDir = ref
            .read(deviceDirectoryProvider)
            .requireValue
            .documentsDirectory;
        final String thumbnailsDir =
            '${docsDir.path}/RetroPod/thumbnails';
        Directory(thumbnailsDir).createSync(recursive: true);
        final CoverArtStore coverStore = CoverArtStore.load(thumbnailsDir)
          ..snapshotFromMetadata(allSongs);

        state = state.copyWith(
          phase: LibraryMaintenancePhase.fetchingArtwork,
          statusMessage: 'Buscando carátulas de álbum...',
          duplicatesFound: toDelete.length,
          duplicatesDeleted: deletedCount,
          spotubeKeptCount: spotubeKept,
          spaceFreedBytes: freedBytes,
          deletionErrors: deletionErrors,
          processedCount: 0,
          totalCount: missingArtSongs.length,
        );

        final HttpClient httpClient = HttpClient()
          ..connectionTimeout = const Duration(seconds: 8);

        try {
          for (int i = 0; i < missingArtSongs.length; i++) {
            final MusicMetadata song = missingArtSongs[i];
            state = state.copyWith(
              currentItem: '${song.getTrackName} • ${song.getMainArtistName}',
              processedCount: i + 1,
            );

            String? resolvedCoverPath = _findLocalCover(
              song: song,
              albumArtCache: albumArtCache,
            );

            resolvedCoverPath ??= await _fetchOnlineCover(
              httpClient: httpClient,
              song: song,
              thumbnailsDir: thumbnailsDir,
            );

            if (resolvedCoverPath != null && song.isInBox) {
              final String albumKey = _albumCacheKey(song);
              if (albumKey.isNotEmpty) {
                albumArtCache.putIfAbsent(albumKey, () => resolvedCoverPath!);
              }
              coverStore.recordCover(
                song: song,
                coverPath: resolvedCoverPath,
              );
              await metadataBox.put(
                song.key,
                song.copyWith(thumbnailPath: resolvedCoverPath),
              );
              coversUpdated += 1;
            } else {
              coversFailed += 1;
            }
          }
        } finally {
          coverStore.save();
          httpClient.close(force: true);
        }
      }

      ref.invalidate(audioFilesServiceProvider);
      ref.invalidate(filteredAudioFilesProvider);

      state = state.copyWith(
        phase: LibraryMaintenancePhase.completed,
        statusMessage: 'Proceso completado',
        currentItem: '',
        duplicatesFound: toDelete.length,
        duplicatesDeleted: deletedCount,
        spotubeKeptCount: spotubeKept,
        spaceFreedBytes: freedBytes,
        coversUpdated: coversUpdated,
        coversFailed: coversFailed,
        deletionErrors: deletionErrors,
      );
    } catch (e) {
      state = state.copyWith(
        phase: LibraryMaintenancePhase.error,
        statusMessage: 'Error durante el proceso',
        errorMessage: e.toString(),
      );
    }
  }

  String _albumCacheKey(MusicMetadata song) {
    final String album = _normalizeText(song.albumName ?? '');
    if (album.isEmpty || album == 'unknown album') {
      return '';
    }
    final String artist = _normalizeText(song.getMainArtistName);
    return '$album|$artist';
  }

  String? _findLocalCover({
    required MusicMetadata song,
    required Map<String, String> albumArtCache,
  }) {
    final String albumKey = _albumCacheKey(song);
    if (albumKey.isNotEmpty && albumArtCache.containsKey(albumKey)) {
      final String cached = albumArtCache[albumKey]!;
      if (File(cached).existsSync()) {
        return cached;
      }
    }

    final String? parentDir = song.parentDirectoryPath;
    if (parentDir == null || parentDir.isEmpty) {
      return null;
    }

    for (final String candidate in _localCoverNames) {
      final String candidatePath = p.join(parentDir, candidate);
      if (File(candidatePath).existsSync()) {
        return candidatePath;
      }
    }
    return null;
  }

  static String _cleanSearchTerm(String raw) {
    return raw
        .replaceAll(RegExp(r'\([^)]*\)'), ' ')
        .replaceAll(RegExp(r'\[[^\]]*\]'), ' ')
        .replaceAll(RegExp(r'^\d{1,2}\s*[-.]\s*'), '')
        .replaceAll('_', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  Future<String?> _fetchOnlineCover({
    required HttpClient httpClient,
    required MusicMetadata song,
    required String thumbnailsDir,
  }) async {
    final String title = _cleanSearchTerm(song.getTrackName);
    final String rawArtist = song.getMainArtistName;
    final String artist =
        (rawArtist == 'Unknown Artist') ? '' : _cleanSearchTerm(rawArtist);
    final String rawAlbum = song.albumName ?? '';
    final String album =
        (rawAlbum == 'Unknown Album') ? '' : _cleanSearchTerm(rawAlbum);

    final List<String> queries = [
      if (artist.isNotEmpty && title.isNotEmpty) '$artist $title',
      if (album.isNotEmpty && artist.isNotEmpty) '$artist $album',
      if (title.isNotEmpty) title,
    ];

    for (final String query in queries) {
      final String? artworkUrl =
          await _searchDeezerArtworkUrl(httpClient: httpClient, term: query) ??
          await _searchItunesArtworkUrl(httpClient: httpClient, term: query) ??
          await _searchMusicBrainzArtworkUrl(
            httpClient: httpClient,
            term: query,
          );

      if (artworkUrl == null) {
        await Future<void>.delayed(const Duration(milliseconds: 80));
        continue;
      }

      final String? savedPath = await _downloadCoverToFile(
        httpClient: httpClient,
        url: artworkUrl,
        song: song,
        thumbnailsDir: thumbnailsDir,
      );
      if (savedPath != null) {
        return savedPath;
      }
    }
    return null;
  }

  Future<String?> _searchDeezerArtworkUrl({
    required HttpClient httpClient,
    required String term,
  }) async {
    try {
      final Uri uri = Uri.https('api.deezer.com', '/search', {
        'q': term,
        'limit': '1',
      });
      final HttpClientRequest request = await httpClient.getUrl(uri);
      request.headers.set(HttpHeaders.userAgentHeader, 'RetroPod/1.0');
      final HttpClientResponse response = await request.close();
      if (response.statusCode != 200) {
        await response.drain<void>();
        return null;
      }

      final String body = await response.transform(utf8.decoder).join();
      final Map<String, dynamic> jsonMap =
          jsonDecode(body) as Map<String, dynamic>;
      final List<dynamic>? data = jsonMap['data'] as List<dynamic>?;
      if (data == null || data.isEmpty) {
        return null;
      }

      final Map<String, dynamic> first = data.first as Map<String, dynamic>;
      final Map<String, dynamic>? album =
          first['album'] as Map<String, dynamic>?;
      if (album == null) {
        return null;
      }
      final String? cover =
          (album['cover_medium'] as String?) ??
          (album['cover_big'] as String?) ??
          (album['cover'] as String?);
      return (cover != null && cover.isNotEmpty) ? cover : null;
    } catch (_) {
      return null;
    }
  }

  Future<String?> _searchItunesArtworkUrl({
    required HttpClient httpClient,
    required String term,
  }) async {
    try {
      final Uri uri = Uri.https('itunes.apple.com', '/search', {
        'term': term,
        'media': 'music',
        'entity': 'song',
        'limit': '1',
      });
      final HttpClientRequest request = await httpClient.getUrl(uri);
      request.headers.set(HttpHeaders.userAgentHeader, 'RetroPod/1.0');
      final HttpClientResponse response = await request.close();
      if (response.statusCode != 200) {
        await response.drain<void>();
        return null;
      }

      final String body = await response.transform(utf8.decoder).join();
      final Map<String, dynamic> jsonMap =
          jsonDecode(body) as Map<String, dynamic>;
      final List<dynamic>? results = jsonMap['results'] as List<dynamic>?;
      if (results == null || results.isEmpty) {
        return null;
      }

      final Map<String, dynamic> first =
          results.first as Map<String, dynamic>;
      final String? artwork100 = first['artworkUrl100'] as String?;
      if (artwork100 == null || artwork100.isEmpty) {
        return null;
      }

      return artwork100.replaceAll('100x100bb', '300x300bb');
    } catch (_) {
      return null;
    }
  }

  Future<String?> _searchMusicBrainzArtworkUrl({
    required HttpClient httpClient,
    required String term,
  }) async {
    try {
      final Uri uri = Uri.https('musicbrainz.org', '/ws/2/recording/', {
        'query': term,
        'limit': '1',
        'fmt': 'json',
      });
      final HttpClientRequest request = await httpClient.getUrl(uri);
      request.headers.set(
        HttpHeaders.userAgentHeader,
        'RetroPod/1.0 (https://github.com/RchrdAriza/RetroPod)',
      );
      final HttpClientResponse response = await request.close();
      if (response.statusCode != 200) {
        await response.drain<void>();
        return null;
      }

      final String body = await response.transform(utf8.decoder).join();
      final Map<String, dynamic> jsonMap =
          jsonDecode(body) as Map<String, dynamic>;
      final List<dynamic>? recordings =
          jsonMap['recordings'] as List<dynamic>?;
      if (recordings == null || recordings.isEmpty) {
        return null;
      }

      final Map<String, dynamic> first =
          recordings.first as Map<String, dynamic>;
      final List<dynamic>? releases = first['releases'] as List<dynamic>?;
      if (releases == null || releases.isEmpty) {
        return null;
      }

      final Map<String, dynamic> release =
          releases.first as Map<String, dynamic>;
      final String? releaseId = release['id'] as String?;
      if (releaseId == null || releaseId.isEmpty) {
        return null;
      }

      return 'https://coverartarchive.org/release/$releaseId/front-250';
    } catch (_) {
      return null;
    }
  }

  Future<String?> _downloadCoverToFile({
    required HttpClient httpClient,
    required String url,
    required MusicMetadata song,
    required String thumbnailsDir,
  }) async {
    try {
      final HttpClientRequest request = await httpClient.getUrl(Uri.parse(url));
      request.headers.set(HttpHeaders.userAgentHeader, 'RetroPod/1.0');
      final HttpClientResponse response = await request.close();
      if (response.statusCode != 200) {
        await response.drain<void>();
        return null;
      }

      final List<int> bytes = await response.fold<List<int>>(
        [],
        (buffer, chunk) => buffer..addAll(chunk),
      );
      if (bytes.isEmpty) {
        return null;
      }

      final String targetPath = CoverArtStore.targetCoverPath(
        thumbnailsDir: thumbnailsDir,
        song: song,
      );
      await File(targetPath).writeAsBytes(bytes, flush: true);
      return targetPath;
    } catch (_) {
      return null;
    }
  }
}
