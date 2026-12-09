import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:retropod/core/extensions/build_context_extensions.dart';
import 'package:retropod/core/models/spotify_models.dart';
import 'package:retropod/core/navigation/routes.dart';
import 'package:retropod/core/providers/playback_source_provider.dart';
import 'package:retropod/core/providers/spotify_library_providers.dart';
import 'package:retropod/core/providers/spotify_providers.dart';
import 'package:retropod/core/services/spotify_service.dart';
import 'package:retropod/core/widgets/display_list_tile.dart';
import 'package:retropod/core/widgets/empty_state_widget.dart';
import 'package:retropod/features/custom_screen_elements/custom_screen.dart';
import 'package:retropod/features/status_bar/widgets/status_bar.dart';

class SpotifyPlaylistTracksScreen extends ConsumerStatefulWidget {
  final SpotifyPlaylist playlist;

  const SpotifyPlaylistTracksScreen({
    super.key,
    required this.playlist,
  });

  @override
  ConsumerState<SpotifyPlaylistTracksScreen> createState() =>
      _SpotifyPlaylistTracksScreenState();
}

class _SpotifyPlaylistTracksScreenState
    extends ConsumerState<SpotifyPlaylistTracksScreen>
    with CustomScreen {
  @override
  String get routeName => Routes.spotifyPlaylistTracks.name;

  @override
  List<SpotifyTrackItem> get displayItems {
    return ref
            .read(spotifyPlaylistTracksProvider(widget.playlist.id))
            .asData
            ?.value
            .tracks ??
        const [];
  }

  @override
  Future<void> onSelectPressed() async {
    final List<SpotifyTrackItem> items = displayItems;
    if (items.isEmpty || selectedDisplayItem >= items.length) {
      return;
    }
    await _playTrack(items[selectedDisplayItem], selectedDisplayItem);
  }

  Future<void> _playTrack(SpotifyTrackItem track, int index) async {
    setState(() => selectedDisplayItem = index);

    final SpotifyService spotifyService = ref.read(spotifyServiceProvider);
    if (!spotifyService.isSupportedPlatform) {
      await _showPlaybackNotice(
        title: context.localization.spotifyPlatformNoticeTitle,
        message: context.localization.spotifyPlatformNoticeMessage,
      );
      return;
    }

    if (!spotifyService.isConnected) {
      final bool connected = await ref
          .read(spotifyConnectionStateProvider.notifier)
          .connect(
            clientId: defaultSpotifyClientId,
            redirectUri: defaultSpotifyRedirectUri,
          );
      if (!mounted) {
        return;
      }
      if (!connected) {
        await _showPlaybackNotice(
          title: context.localization.spotifyConnectionFailedTitle,
          message:
              spotifyService.lastErrorMessage ??
              context.localization.spotifyConnectionFailedMessage,
        );
        return;
      }
    }

    final bool started = await spotifyService.playFromPlaylist(
      playlistUri: widget.playlist.uri,
      trackIndex: track.playlistIndex,
      fallbackTrackUri: track.uri,
    );
    if (!mounted) {
      return;
    }
    if (!started) {
      await _showPlaybackNotice(
        title: context.localization.spotifyPlaybackFailedTitle,
        message:
            spotifyService.lastErrorMessage ??
            context.localization.spotifyPlaybackFailedMessage,
      );
      return;
    }

    await ref.read(playbackSourceProvider.notifier).switchToSpotify();
    if (mounted) {
      unawaited(context.pushNamed(Routes.spotifyNowPlaying.name));
    }
  }

  Future<void> _showPlaybackNotice({
    required String title,
    required String message,
  }) async {
    if (!mounted) {
      return;
    }
    await showCupertinoDialog<void>(
      context: context,
      builder: (BuildContext ctx) => CupertinoAlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          CupertinoDialogAction(
            child: Text(ctx.localization.buttonConfirmText),
            onPressed: () => Navigator.of(ctx).pop(),
          ),
        ],
      ),
    );
  }

  String _emptyMessage(BuildContext context, SpotifyTrackListState state) {
    if (state.emptyReason == SpotifyLibraryEmptyReason.noCachedTracks) {
      return context.localization.spotifyNoCachedTracksHint;
    }
    return state.errorMessage ??
        context.localization.spotifyNoPlaylistTracksFound;
  }

  String _headerTitle(BuildContext context) {
    if (widget.playlist.isLikedSongs) {
      return context.localization.spotifyLikedSongs;
    }
    if (widget.playlist.name.isEmpty) {
      return context.localization.spotifyUntitledPlaylist;
    }
    return widget.playlist.name;
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<SpotifyTrackListState> tracksAsync = ref.watch(
      spotifyPlaylistTracksProvider(widget.playlist.id),
    );
    final SpotifyTrackListState? data = tracksAsync.asData?.value;

    return CupertinoPageScaffold(
      child: Column(
        children: [
          StatusBar(title: _headerTitle(context)),
          if (data?.isFromCache ?? false)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: CupertinoColors.separator.resolveFrom(context),
                    width: 0.5,
                  ),
                ),
              ),
              child: Text(
                context.localization.spotifyOfflineCacheSource,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          Expanded(
            child: tracksAsync.when(
              loading: () => const Center(child: CupertinoActivityIndicator()),
              error: (Object error, StackTrace _) => EmptyStateWidget(
                emptyDescription: error.toString(),
              ),
              data: (SpotifyTrackListState state) {
                if (state.tracks.isEmpty) {
                  return EmptyStateWidget(
                    emptyDescription: _emptyMessage(context, state),
                  );
                }
                return CupertinoScrollbar(
                  controller: scrollController,
                  child: ListView.builder(
                    controller: scrollController,
                    itemCount: state.tracks.length,
                    prototypeItem: const DisplayListTile(
                      text: '',
                      isSelected: false,
                    ),
                    itemBuilder: (BuildContext context, int index) {
                      final SpotifyTrackItem track = state.tracks[index];
                      final String trackName = track.name.isNotEmpty
                          ? track.name
                          : context.localization.unknownSong;
                      final String artistName = track.artistName.isNotEmpty
                          ? track.artistName
                          : context.localization.unknownArtist;
                      return DisplayListTile(
                        text: '$trackName - $artistName',
                        isSelected: selectedDisplayItem == index,
                        onTap: () async => _playTrack(track, index),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
