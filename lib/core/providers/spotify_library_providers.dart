import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:retropod/core/models/spotify_models.dart';
import 'package:retropod/core/providers/shared_preferences_with_cache_provider.dart';
import 'package:retropod/core/providers/spotify_providers.dart';
import 'package:retropod/core/services/spotify_library_service.dart';
import 'package:retropod/core/services/spotify_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum SpotifyLibraryEmptyReason {
  connectWithInternet,
  noCachedTracks,
}

class SpotifyPlaylistListState {
  final List<SpotifyPlaylist> playlists;
  final bool isFromCache;
  final SpotifyLibraryEmptyReason? emptyReason;
  final String? errorMessage;

  const SpotifyPlaylistListState({
    required this.playlists,
    this.isFromCache = false,
    this.emptyReason,
    this.errorMessage,
  });
}

class SpotifyTrackListState {
  final List<SpotifyTrackItem> tracks;
  final bool isFromCache;
  final SpotifyLibraryEmptyReason? emptyReason;
  final String? errorMessage;

  const SpotifyTrackListState({
    required this.tracks,
    this.isFromCache = false,
    this.emptyReason,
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

List<T> _decodeCachedList<T>(
  SharedPreferencesWithCache? prefs,
  String key,
  T Function(Map<String, dynamic>) fromJson,
) {
  final String? raw = prefs?.getString(key);
  if (raw == null || raw.isEmpty) {
    return const [];
  }
  try {
    final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(fromJson)
        .toList();
  } catch (_) {
    return const [];
  }
}

Future<void> _saveCachedList<T>(
  SharedPreferencesWithCache? prefs,
  String key,
  List<T> items,
  Map<String, dynamic> Function(T) toJson,
) async {
  if (prefs == null) {
    return;
  }
  final String encoded = jsonEncode(items.map(toJson).toList());
  await prefs.setString(key, encoded);
}

Future<List<T>?> _fetchWithSpotifyToken<T>(
  Ref ref,
  Future<List<T>> Function(String token) fetch,
) async {
  final SpotifyService spotifyService = ref.read(spotifyServiceProvider);
  String? token = await spotifyService.ensureAccessToken(
    clientId: defaultSpotifyClientId,
    redirectUri: defaultSpotifyRedirectUri,
  );
  if (token == null || token.isEmpty) {
    return null;
  }
  try {
    return await fetch(token);
  } on SpotifyAuthExpiredException {
    token = await spotifyService.ensureAccessToken(
      clientId: defaultSpotifyClientId,
      redirectUri: defaultSpotifyRedirectUri,
      forceRefresh: true,
    );
    if (token == null || token.isEmpty) {
      return null;
    }
    return fetch(token);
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
    final SpotifyLibraryService libraryService = ref.read(
      spotifyLibraryServiceProvider,
    );
    final SharedPreferencesWithCache? prefs = await _getPrefs(ref);

    try {
      final List<SpotifyPlaylist>? playlists =
          await _fetchWithSpotifyToken<SpotifyPlaylist>(
            ref,
            (String token) => libraryService.fetchUserPlaylists(
              accessToken: token,
            ),
          );
      if (playlists != null) {
        await _saveCachedList<SpotifyPlaylist>(
          prefs,
          spotifyCachedPlaylistsKey,
          playlists,
          (SpotifyPlaylist p) => p.toJson(),
        );
        return SpotifyPlaylistListState(playlists: playlists);
      }
    } catch (e) {
      final List<SpotifyPlaylist> cached = _decodeCachedList<SpotifyPlaylist>(
        prefs,
        spotifyCachedPlaylistsKey,
        SpotifyPlaylist.fromJson,
      );
      return SpotifyPlaylistListState(
        playlists: cached,
        isFromCache: cached.isNotEmpty,
        errorMessage: cached.isEmpty ? e.toString() : null,
      );
    }

    final List<SpotifyPlaylist> cached = _decodeCachedList<SpotifyPlaylist>(
      prefs,
      spotifyCachedPlaylistsKey,
      SpotifyPlaylist.fromJson,
    );
    return SpotifyPlaylistListState(
      playlists: cached,
      isFromCache: cached.isNotEmpty,
      emptyReason: cached.isEmpty
          ? SpotifyLibraryEmptyReason.connectWithInternet
          : null,
    );
  }
}

final spotifyPlaylistTracksProvider = FutureProvider.family<
  SpotifyTrackListState,
  String
>((ref, playlistId) async {
  ref.watch(spotifySessionRevisionProvider);
  final SpotifyLibraryService libraryService = ref.read(
    spotifyLibraryServiceProvider,
  );
  final SharedPreferencesWithCache? prefs = await _getPrefs(ref);
  final String cacheKey = '$spotifyCachedTracksPrefix$playlistId';

  try {
    final List<SpotifyTrackItem>? tracks =
        await _fetchWithSpotifyToken<SpotifyTrackItem>(
          ref,
          (String token) => libraryService.fetchPlaylistTracks(
            accessToken: token,
            playlistId: playlistId,
          ),
        );
    if (tracks != null) {
      await _saveCachedList<SpotifyTrackItem>(
        prefs,
        cacheKey,
        tracks,
        (SpotifyTrackItem t) => t.toJson(),
      );
      return SpotifyTrackListState(tracks: tracks);
    }
  } catch (e) {
    final List<SpotifyTrackItem> cached = _decodeCachedList<SpotifyTrackItem>(
      prefs,
      cacheKey,
      SpotifyTrackItem.fromJson,
    );
    return SpotifyTrackListState(
      tracks: cached,
      isFromCache: cached.isNotEmpty,
      errorMessage: cached.isEmpty ? e.toString() : null,
    );
  }

  final List<SpotifyTrackItem> cached = _decodeCachedList<SpotifyTrackItem>(
    prefs,
    cacheKey,
    SpotifyTrackItem.fromJson,
  );
  return SpotifyTrackListState(
    tracks: cached,
    isFromCache: cached.isNotEmpty,
    emptyReason: cached.isEmpty
        ? SpotifyLibraryEmptyReason.noCachedTracks
        : null,
  );
});
