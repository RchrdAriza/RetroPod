import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:retropod/core/models/music_metadata.dart';
import 'package:retropod/core/models/spotify_models.dart';
import 'package:retropod/core/providers/playback_source_provider.dart';
import 'package:retropod/core/providers/shared_preferences_with_cache_provider.dart';
import 'package:retropod/core/services/spotify_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String defaultSpotifyClientId = String.fromEnvironment('SPOTIFY_CLIENT_ID');

const String defaultSpotifyRedirectUri = String.fromEnvironment(
  'SPOTIFY_REDIRECT_URI',
  defaultValue: 'retropod://spotify-callback',
);

const String spotifyCachedPlaylistsKey = 'spotify_cached_playlists_v1';
const String spotifyCachedTracksPrefix = 'spotify_cached_tracks_v1_';
const String spotifyOfflineMarkedIdsKey = 'spotify_offline_marked_ids_v1';

const bool kSpotifyCompiledIn =
    !kReleaseMode ||
    (defaultSpotifyClientId != '' &&
        appFlavor != 'production' &&
        appFlavor != 'dev');

bool isSpotifyBuildConfigured({
  required String clientId,
  required String? flavor,
  required bool isWeb,
}) {
  if (clientId.trim().isEmpty) {
    return false;
  }
  if (!isWeb && (flavor == 'production' || flavor == 'dev')) {
    return false;
  }
  return true;
}

bool isSpotifyBuildEnabled() {
  if (!kSpotifyCompiledIn) {
    return false;
  }
  return isSpotifyBuildConfigured(
    clientId: defaultSpotifyClientId,
    flavor: appFlavor,
    isWeb: kIsWeb,
  );
}

final spotifyEnabledProvider = Provider<bool>((ref) {
  return isSpotifyBuildEnabled();
});

enum SpotifyConnectionStatus {
  disconnected,
  connecting,
  connected,
  error,
}

final spotifyServiceProvider = Provider<SpotifyService>((ref) {
  final SpotifyService service = SpotifyService();
  ref.onDispose(() => unawaited(service.dispose()));
  return service;
});

final spotifySessionRevisionProvider =
    NotifierProvider<SpotifySessionRevisionNotifier, int>(
      SpotifySessionRevisionNotifier.new,
    );

class SpotifySessionRevisionNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void bump() {
    state++;
  }
}

final spotifyConnectionStateProvider =
    NotifierProvider<SpotifyConnectionNotifier, SpotifyConnectionStatus>(
      SpotifyConnectionNotifier.new,
    );

class SpotifyConnectionNotifier extends Notifier<SpotifyConnectionStatus> {
  @override
  SpotifyConnectionStatus build() {
    final SpotifyService spotifyService = ref.watch(spotifyServiceProvider);
    final StreamSubscription<bool> subscription = spotifyService
        .onConnectionChanged
        .listen((bool isConnected) {
          final SpotifyConnectionStatus nextStatus = isConnected
              ? SpotifyConnectionStatus.connected
              : SpotifyConnectionStatus.disconnected;
          if (state != nextStatus) {
            state = nextStatus;
          }
          if (!isConnected &&
              ref.read(playbackSourceProvider) == PlaybackSource.spotify) {
            unawaited(ref.read(playbackSourceProvider.notifier).switchToLocal());
          }
        });
    ref.onDispose(() => unawaited(subscription.cancel()));
    return SpotifyConnectionStatus.disconnected;
  }

  Future<bool> connect({
    required String clientId,
    required String redirectUri,
  }) async {
    state = SpotifyConnectionStatus.connecting;
    final spotifyService = ref.read(spotifyServiceProvider);
    final bool success = await spotifyService.connect(
      clientId: clientId,
      redirectUri: redirectUri,
    );

    if (success) {
      state = SpotifyConnectionStatus.connected;
      ref.read(spotifyPlayerStateProvider);
      await ref.read(playbackSourceProvider.notifier).switchToSpotify();
    } else {
      state = SpotifyConnectionStatus.error;
    }
    return success;
  }

  Future<void> disconnect() async {
    final spotifyService = ref.read(spotifyServiceProvider);
    await spotifyService.disconnect();
    state = SpotifyConnectionStatus.disconnected;
    await _clearSpotifyLibraryCache();
    ref.read(spotifySessionRevisionProvider.notifier).bump();
    if (ref.read(playbackSourceProvider) == PlaybackSource.spotify) {
      await ref.read(playbackSourceProvider.notifier).switchToLocal();
    }
  }

  Future<void> _clearSpotifyLibraryCache() async {
    try {
      final SharedPreferencesWithCache prefs = await ref.read(
        sharedPreferencesWithCacheProvider.future,
      );
      await prefs.remove(spotifyCachedPlaylistsKey);
      await prefs.remove(spotifyOfflineMarkedIdsKey);
      for (final String key in prefs.keys.toList(growable: false)) {
        if (key.startsWith(spotifyCachedTracksPrefix)) {
          await prefs.remove(key);
        }
      }
    } catch (_) {}
  }
}

final spotifyPlayerStateProvider = StreamProvider<SpotifyPlayerState?>((ref) {
  final spotifyService = ref.watch(spotifyServiceProvider);
  final connectionStatus = ref.watch(spotifyConnectionStateProvider);

  if (connectionStatus != SpotifyConnectionStatus.connected) {
    return Stream.value(null);
  }

  return spotifyService.playerStateStream ?? Stream.value(null);
});

final spotifyTrackMetadataProvider = Provider<MusicMetadata?>((ref) {
  final playerState = ref.watch(spotifyPlayerStateProvider).asData?.value;
  final track = playerState?.track;

  if (track == null) {
    return null;
  }

  final String? rawArtistName = track.artistName;
  final String artistName = (rawArtistName != null && rawArtistName.isNotEmpty)
      ? rawArtistName
      : 'Unknown Artist';
  final String? albumName = track.albumName;

  String? thumbnailPath;
  final String rawImageUri = track.imageUriRaw ?? '';
  if (rawImageUri.isNotEmpty) {
    if (rawImageUri.startsWith('http://') ||
        rawImageUri.startsWith('https://')) {
      thumbnailPath = rawImageUri;
    } else {
      final String imageId = rawImageUri.split(':').last;
      if (imageId.isNotEmpty) {
        thumbnailPath = 'https://i.scdn.co/image/$imageId';
      }
    }
  }

  return MusicMetadata(
    trackName: track.name.isNotEmpty ? track.name : 'Unknown Track',
    trackArtistNames: [artistName],
    albumName: albumName,
    albumArtistName: artistName,
    trackDuration: track.duration,
    isOnDevice: false,
    filePath: track.uri,
    thumbnailPath: thumbnailPath,
  );
});
