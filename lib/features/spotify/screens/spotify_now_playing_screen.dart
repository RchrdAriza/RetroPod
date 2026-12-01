import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart' show LoopMode;
import 'package:retropod/core/extensions/build_context_extensions.dart';
import 'package:retropod/core/extensions/go_router_extensions.dart';
import 'package:retropod/core/models/music_metadata.dart';
import 'package:retropod/core/navigation/routes.dart';
import 'package:retropod/core/providers/spotify_providers.dart';
import 'package:retropod/core/widgets/empty_state_widget.dart';
import 'package:retropod/features/device/models/device_action.dart';
import 'package:retropod/features/device/services/device_buttons_service_provider.dart';
import 'package:retropod/features/now_playing/models/now_playing_model.dart';
import 'package:retropod/features/now_playing/widgets/now_playing_widget.dart';
import 'package:retropod/features/now_playing/widgets/seek_bar.dart';
import 'package:retropod/features/status_bar/widgets/status_bar.dart';
import 'package:spotify_sdk/spotify_sdk.dart' show PlayerState;

class SpotifyNowPlayingScreen extends ConsumerStatefulWidget {
  const SpotifyNowPlayingScreen({super.key});

  @override
  ConsumerState<SpotifyNowPlayingScreen> createState() =>
      _SpotifyNowPlayingScreenState();
}

class _SpotifyNowPlayingScreenState
    extends ConsumerState<SpotifyNowPlayingScreen> {
  final String routeName = Routes.spotifyNowPlaying.name;
  Timer? _positionTicker;
  int _lastKnownPositionMs = 0;
  bool _lastSyncedIsPlaying = false;
  String? _lastSyncedTrackUri;
  DateTime? _lastPositionUpdateTime;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _syncPosition(ref.read(spotifyPlayerStateProvider).asData?.value);
      }
    });
  }

  @override
  void dispose() {
    _positionTicker?.cancel();
    super.dispose();
  }

  void _syncPosition(PlayerState? playerState) {
    if (playerState == null) {
      _positionTicker?.cancel();
      _positionTicker = null;
      _lastKnownPositionMs = 0;
      _lastSyncedIsPlaying = false;
      _lastSyncedTrackUri = null;
      _lastPositionUpdateTime = null;
      return;
    }

    final int newPosition = playerState.playbackPosition;
    final bool isPlaying = !playerState.isPaused;
    final String? trackUri = playerState.track?.uri;

    if (_lastSyncedTrackUri != trackUri ||
        _lastKnownPositionMs != newPosition ||
        _lastSyncedIsPlaying != isPlaying) {
      _lastSyncedTrackUri = trackUri;
      _lastKnownPositionMs = newPosition;
      _lastSyncedIsPlaying = isPlaying;
      _lastPositionUpdateTime = DateTime.now();
    }

    if (isPlaying) {
      _positionTicker ??= Timer.periodic(
        const Duration(seconds: 1),
        (_) {
          if (mounted) {
            setState(() {});
          }
        },
      );
    } else {
      _positionTicker?.cancel();
      _positionTicker = null;
    }
  }

  Future<void> _deviceControlHandler(
    DeviceAction? previous,
    DeviceAction? next,
  ) async {
    if (next == null || context.router.locationNamed != routeName) {
      return;
    }
    final spotifyService = ref.read(spotifyServiceProvider);
    switch (next) {
      case DeviceAction.menu:
        context.pop();
        break;
      case DeviceAction.seekForward:
        await spotifyService.skipNext();
        break;
      case DeviceAction.seekBackward:
        await spotifyService.skipPrevious();
        break;
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<DeviceAction?>(
      deviceButtonsServiceProvider,
      (prev, next) => unawaited(_deviceControlHandler(prev, next)),
    );
    ref.listen<AsyncValue<PlayerState?>>(
      spotifyPlayerStateProvider,
      (prev, next) => _syncPosition(next.asData?.value),
    );

    final PlayerState? playerState = ref
        .watch(spotifyPlayerStateProvider)
        .asData
        ?.value;
    final MusicMetadata? metadata = ref.watch(spotifyTrackMetadataProvider);

    if (metadata == null) {
      return CupertinoPageScaffold(
        child: Column(
          children: [
            StatusBar(title: Routes.spotifyNowPlaying.title(context)),
            const Expanded(
              child: EmptyStateWidget(
                emptyDescription:
                    'No active track found. Start playing music in '
                    'Spotify to take control.',
              ),
            ),
          ],
        ),
      );
    }

    final bool isPlaying = !(playerState?.isPaused ?? true);
    final int durationMs = metadata.trackDuration ?? 1000;

    int currentMs = _lastKnownPositionMs;
    if (isPlaying && _lastPositionUpdateTime != null) {
      final elapsed = DateTime.now()
          .difference(_lastPositionUpdateTime!)
          .inMilliseconds;
      currentMs += elapsed;
      if (currentMs > durationMs) {
        currentMs = durationMs;
      }
    }

    final double currentDuration = currentMs / 1000.0;
    final double totalDuration = durationMs / 1000.0;

    final int elapsedMinutes = currentDuration ~/ 60;
    final int elapsedSeconds = (currentDuration % 60).toInt();

    final double remainingDuration = (totalDuration - currentDuration) > 0
        ? (totalDuration - currentDuration)
        : 0;
    final int remainingMinutes = remainingDuration ~/ 60;
    final int remainingSeconds = (remainingDuration % 60).toInt();

    final nowPlayingDetails = NowPlayingModel(
      currentIndex: 0,
      isPlaying: isPlaying,
      nowPlayingType: NowPlayingType.songs,
      currentMetadata: metadata,
      metadataList: [metadata],
      isShuffleEnabled: playerState?.playbackOptions.isShuffling ?? false,
      loopMode: LoopMode.off,
    );

    final String elapsedText =
        '$elapsedMinutes:${elapsedSeconds.toString().padLeft(2, '0')}';
    final String remainingText =
        '-$remainingMinutes:${remainingSeconds.toString().padLeft(2, '0')}';

    return CupertinoPageScaffold(
      child: Column(
        children: [
          StatusBar(title: Routes.spotifyNowPlaying.title(context)),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: 10),
              child: NowPlayingWidget(
                key: const ValueKey('spotify-now-playing-view'),
                nowPlayingDetails: nowPlayingDetails,
              ),
            ),
          ),
          SizedBox(
            height: 30,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  SizedBox(
                    width: 35,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        elapsedText,
                        style: context.appTextStyle.copyWith(
                          color: context.appSecondaryTextColor,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                  SeekBar(
                    max: totalDuration > 0 ? totalDuration : 1.0,
                    value: currentDuration <= totalDuration
                        ? currentDuration
                        : totalDuration,
                    onSeek: (int seconds) => ref
                        .read(spotifyServiceProvider)
                        .seekTo(positionMs: seconds * 1000),
                  ),
                  SizedBox(
                    width: 35,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        remainingText,
                        style: context.appTextStyle.copyWith(
                          color: context.appSecondaryTextColor,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
