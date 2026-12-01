import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:retropod/core/models/spotify_models.dart';
import 'package:retropod/core/providers/shared_preferences_with_cache_provider.dart';
import 'package:retropod/core/providers/spotify_providers.dart';
import 'package:retropod/core/services/spotify_library_service.dart';
import 'package:retropod/core/services/spotify_service.dart';

const String _cachedPlaylistsKey = 'spotify_cached_playlists_v1';
const String _cachedTracksPrefix = 'spotify_cached_tracks_v1_';
const String _offlineMarkedIdsKey = 'spotify_offline_marked_ids_v1';

class SpotifyPlaylistListState {
  final List<SpotifyPlaylist> playlists;
  final bool isFromCache;
  final String? errorMessage;

  const SpotifyPlaylistListState({
    required this.playlists,
    this.isFromCache = false,
    this.errorMessage,
  });
}

class SpotifyTrackListState {
  final List<SpotifyTrackItem> tracks;
  final bool isFromCache;
  final String? errorMessage;

  const SpotifyTrackListState({
    required this.tracks,
    this.isFromCache = false,
    this.errorMessage,
  });
}

final spotifyLibraryServiceProvider = Provider<SpotifyLibraryService>((_) {
  return SpotifyLibraryService();
});

final spotifyOfflineMarkedIdsProvider =
    NotifierProvider<SpotifyOfflineMarkedIdsNotifier, Set<String>>(
      SpotifyOfflineMarkedIdsNotifier.new,
    );

class SpotifyOfflineMarkedIdsNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    final prefs = ref.watch(sharedPreferencesWithCacheProvider).asData?.value;
    final List<String>? saved = prefs?.getStringList(_offlineMarkedIdsKey);
    return saved?.toSet() ?? <String>{};
  }

  Future<void> toggleMarked(String playlistId) async {
    final Set<String> updated = Set<String>.from(state);
    if (updated.contains(playlistId)) {
      updated.remove(playlistId);
    } else {
      updated.add(playlistId);
    }
    state = updated;
    final prefs = ref.read(sharedPreferencesWithCacheProvider).asData?.value;
    await prefs?.setStringList(_offlineMarkedIdsKey, updated.toList());
  }
}

final spotifyPlaylistsProvider =
    AsyncNotifierProvider<SpotifyPlaylistsNotifier, SpotifyPlaylistListState>(
      SpotifyPlaylistsNotifier.new,
    );

class SpotifyPlaylistsNotifier
    extends AsyncNotifier<SpotifyPlaylistListState> {
  @override
  Future<SpotifyPlaylistListState> build() async {
    return _loadPlaylists();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = AsyncValue.data(await _loadPlaylists());
  }

  Future<SpotifyPlaylistListState> _loadPlaylists() async {
    final SpotifyService spotifyService = ref.read(spotifyServiceProvider);
    final SpotifyLibraryService libraryService = ref.read(
      spotifyLibraryServiceProvider,
    );

    try {
      String? token = await spotifyService.ensureAccessToken(
        clientId: defaultSpotifyClientId,
        redirectUri: defaultSpotifyRedirectUri,
      );

      if (token != null && token.isNotEmpty) {
        try {
          final List<SpotifyPlaylist> playlists = await libraryService
              .fetchUserPlaylists(accessToken: token);
          await _saveCachedPlaylists(playlists);
          return SpotifyPlaylistListState(playlists: playlists);
        } on SpotifyAuthExpiredException {
          token = await spotifyService.ensureAccessToken(
            clientId: defaultSpotifyClientId,
            redirectUri: defaultSpotifyRedirectUri,
            forceRefresh: true,
          );
          if (token != null && token.isNotEmpty) {
            final List<SpotifyPlaylist> playlists = await libraryService
                .fetchUserPlaylists(accessToken: token);
            await _saveCachedPlaylists(playlists);
            return SpotifyPlaylistListState(playlists: playlists);
          }
        }
      }
    } catch (e) {
      final List<SpotifyPlaylist> cached = _readCachedPlaylists();
      if (cached.isNotEmpty) {
        return SpotifyPlaylistListState(
          playlists: cached,
          isFromCache: true,
          errorMessage: e.toString(),
        );
      }
      return SpotifyPlaylistListState(
        playlists: const [],
        isFromCache: true,
        errorMessage: e.toString(),
      );
    }

    final List<SpotifyPlaylist> cached = _readCachedPlaylists();
    return SpotifyPlaylistListState(
      playlists: cached,
      isFromCache: cached.isNotEmpty,
      errorMessage: cached.isEmpty
          ? 'Connect to Spotify with internet once to load playlists.'
          : null,
    );
  }

  Future<void> _saveCachedPlaylists(List<SpotifyPlaylist> playlists) async {
    final prefs = ref.read(sharedPreferencesWithCacheProvider).asData?.value;
    if (prefs == null) {
      return;
    }
    final String encoded = jsonEncode(
      playlists.map((SpotifyPlaylist p) => p.toJson()).toList(),
    );
    await prefs.setString(_cachedPlaylistsKey, encoded);
  }

  List<SpotifyPlaylist> _readCachedPlaylists() {
    final prefs = ref.read(sharedPreferencesWithCacheProvider).asData?.value;
    final String? raw = prefs?.getString(_cachedPlaylistsKey);
    if (raw == null || raw.isEmpty) {
      return const [];
    }
    try {
      final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(SpotifyPlaylist.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }
}

final spotifyPlaylistTracksProvider = FutureProvider.family<
  SpotifyTrackListState,
  String
>((ref, playlistId) async {
  final SpotifyService spotifyService = ref.read(spotifyServiceProvider);
  final SpotifyLibraryService libraryService = ref.read(
    spotifyLibraryServiceProvider,
  );
  final prefs = ref.read(sharedPreferencesWithCacheProvider).asData?.value;
  final String cacheKey = '$_cachedTracksPrefix$playlistId';

  List<SpotifyTrackItem> readCache() {
    final String? raw = prefs?.getString(cacheKey);
    if (raw == null || raw.isEmpty) {
      return const [];
    }
    try {
      final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(SpotifyTrackItem.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  try {
    String? token = await spotifyService.ensureAccessToken(
      clientId: defaultSpotifyClientId,
      redirectUri: defaultSpotifyRedirectUri,
    );

    if (token != null && token.isNotEmpty) {
      List<SpotifyTrackItem> tracks;
      try {
        tracks = await libraryService.fetchPlaylistTracks(
          accessToken: token,
          playlistId: playlistId,
        );
      } on SpotifyAuthExpiredException {
        token = await spotifyService.ensureAccessToken(
          clientId: defaultSpotifyClientId,
          redirectUri: defaultSpotifyRedirectUri,
          forceRefresh: true,
        );
        if (token == null || token.isEmpty) {
          rethrow;
        }
        tracks = await libraryService.fetchPlaylistTracks(
          accessToken: token,
          playlistId: playlistId,
        );
      }

      if (prefs != null) {
        final String encoded = jsonEncode(
          tracks.map((SpotifyTrackItem t) => t.toJson()).toList(),
        );
        await prefs.setString(cacheKey, encoded);
      }
      return SpotifyTrackListState(tracks: tracks);
    }
  } catch (e) {
    final List<SpotifyTrackItem> cached = readCache();
    return SpotifyTrackListState(
      tracks: cached,
      isFromCache: cached.isNotEmpty,
      errorMessage: cached.isEmpty ? e.toString() : null,
    );
  }

  final List<SpotifyTrackItem> cached = readCache();
  return SpotifyTrackListState(
    tracks: cached,
    isFromCache: cached.isNotEmpty,
    errorMessage: cached.isEmpty
        ? 'No cached tracks yet. Connect with internet to load songs.'
        : null,
  );
});
