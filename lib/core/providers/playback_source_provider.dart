import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:retropod/core/providers/spotify_providers.dart';
import 'package:retropod/core/services/audio_player_service.dart';

enum PlaybackSource {
  local,
  spotify,
}

final playbackSourceProvider =
    NotifierProvider<PlaybackSourceNotifier, PlaybackSource>(
      PlaybackSourceNotifier.new,
    );

class PlaybackSourceNotifier extends Notifier<PlaybackSource> {
  @override
  PlaybackSource build() {
    return PlaybackSource.local;
  }

  Future<void> switchToLocal() async {
    if (state == PlaybackSource.local) {
      return;
    }
    if (kSpotifyCompiledIn) {
      final spotifyService = ref.read(spotifyServiceProvider);
      await spotifyService.pause();
    }
    state = PlaybackSource.local;
  }

  Future<void> switchToSpotify() async {
    if (state == PlaybackSource.spotify) {
      return;
    }
    final audioPlayerNotifier = ref.read(audioPlayerServiceProvider.notifier);
    await audioPlayerNotifier.pause();
    state = PlaybackSource.spotify;
  }

  void setSource(PlaybackSource source) {
    if (source == PlaybackSource.local) {
      unawaited(switchToLocal());
    } else {
      unawaited(switchToSpotify());
    }
  }
}
