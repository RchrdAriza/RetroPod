import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:retropod/core/models/music_metadata.dart';
import 'package:retropod/core/providers/playback_source_provider.dart';
import 'package:retropod/core/services/spotify_service.dart';
import 'package:spotify_sdk/spotify_sdk.dart';

const String defaultSpotifyClientId = String.fromEnvironment(
  'SPOTIFY_CLIENT_ID',
  defaultValue: 'retropod-spotify-client',
);

const String defaultSpotifyRedirectUri = String.fromEnvironment(
  'SPOTIFY_REDIRECT_URI',
  defaultValue: 'retropod://spotify-callback',
);

enum SpotifyConnectionStatus {
  disconnected,
  connecting,
  connected,
  error,
}

final spotifyServiceProvider = Provider<SpotifyService>((_) {
  return SpotifyService();
});

final spotifyConnectionStateProvider =
    NotifierProvider<SpotifyConnectionNotifier, SpotifyConnectionStatus>(
      SpotifyConnectionNotifier.new,
    );

class SpotifyConnectionNotifier extends Notifier<SpotifyConnectionStatus> {
  @override
  SpotifyConnectionStatus build() {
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
    if (ref.read(playbackSourceProvider) == PlaybackSource.spotify) {
      await ref.read(playbackSourceProvider.notifier).switchToLocal();
    }
  }
}

final spotifyPlayerStateProvider = StreamProvider<PlayerState?>((ref) {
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

  final String artistName = track.artist.name ?? 'Unknown Artist';
  final String? albumName = track.album.name;

  String? thumbnailPath;
  final String rawImageUri = track.imageUri.raw;
  if (rawImageUri.isNotEmpty) {
    if (rawImageUri.startsWith('http://') ||
        rawImageUri.startsWith('https://')) {
      thumbnailPath = rawImageUri;
    } else {
      final String imageId = rawImageUri.split(':').last;
      thumbnailPath = 'https://i.scdn.co/image/$imageId';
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
