import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:retropod/core/models/spotify_models.dart';
import 'package:retropod/core/providers/shared_preferences_with_cache_provider.dart';
import 'package:retropod/core/providers/spotify_providers.dart';
import 'package:retropod/core/services/spotify_library_service.dart';
import 'package:retropod/core/services/spotify_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

Future<SharedPreferencesWithCache?> _getPrefs(Ref ref) async {
  try {
    return await ref.read(sharedPreferencesWithCacheProvider.future);
  } catch (_) {
    return null;
  }
}

final spotifyOfflineMarkedIdsProvider =
    NotifierProvider<SpotifyOfflineMarkedIdsNotifier, Set<String>>(
      SpotifyOfflineMarkedIdsNotifier.new,
    );

class SpotifyOfflineMarkedIdsNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    ref.watch(spotifySessionRevisionProvider);
    final prefs = ref.watch(sharedPreferencesWithCacheProvider).asData?.value;
    final List<String>? saved = prefs?.getStringList(
      spotifyOfflineMarkedIdsKey,
    );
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
    final SharedPreferencesWithCache? prefs = await _getPrefs(ref);
    await prefs?.setStringList(spotifyOfflineMarkedIdsKey, updated.toList());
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
    ref.watch(spotifySessionRevisionProvider);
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
      final List<SpotifyPlaylist> cached = await _readCachedPlaylists();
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

    final List<SpotifyPlaylist> cached = await _readCachedPlaylists();
    return SpotifyPlaylistListState(
      playlists: cached,
      isFromCache: cached.isNotEmpty,
      errorMessage: cached.isEmpty
          ? 'Connect to Spotify with internet once to load playlists.'
          : null,
    );
  }

  Future<void> _saveCachedPlaylists(List<SpotifyPlaylist> playlists) async {
    final SharedPreferencesWithCache? prefs = await _getPrefs(ref);
    if (prefs == null) {
      return;
    }
    final String encoded = jsonEncode(
      playlists.map((SpotifyPlaylist p) => p.toJson()).toList(),
    );
    await prefs.setString(spotifyCachedPlaylistsKey, encoded);
  }

  Future<List<SpotifyPlaylist>> _readCachedPlaylists() async {
    final SharedPreferencesWithCache? prefs = await _getPrefs(ref);
    final String? raw = prefs?.getString(spotifyCachedPlaylistsKey);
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
  ref.watch(spotifySessionRevisionProvider);
  final SpotifyService spotifyService = ref.read(spotifyServiceProvider);
  final SpotifyLibraryService libraryService = ref.read(
    spotifyLibraryServiceProvider,
  );
  final SharedPreferencesWithCache? prefs = await _getPrefs(ref);
  final String cacheKey = '$spotifyCachedTracksPrefix$playlistId';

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
