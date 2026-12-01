import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:retropod/core/models/spotify_models.dart';
import 'package:retropod/core/navigation/routes.dart';
import 'package:retropod/core/providers/spotify_library_providers.dart';
import 'package:retropod/core/widgets/display_list_tile.dart';
import 'package:retropod/core/widgets/empty_state_widget.dart';
import 'package:retropod/features/custom_screen_elements/custom_screen.dart';
import 'package:retropod/features/status_bar/widgets/status_bar.dart';

class SpotifyPlaylistsScreen extends ConsumerStatefulWidget {
  const SpotifyPlaylistsScreen({super.key});

  @override
  ConsumerState<SpotifyPlaylistsScreen> createState() =>
      _SpotifyPlaylistsScreenState();
}

class _SpotifyPlaylistsScreenState extends ConsumerState<SpotifyPlaylistsScreen>
    with CustomScreen {
  bool _onlyMarkedOffline = false;

  @override
  String get routeName => Routes.spotifyPlaylists.name;

  @override
  List<SpotifyPlaylist> get displayItems {
    final SpotifyPlaylistListState? state = ref
        .watch(spotifyPlaylistsProvider)
        .asData
        ?.value;
    final List<SpotifyPlaylist> all = state?.playlists ?? const [];
    if (!_onlyMarkedOffline) {
      return all;
    }
    final Set<String> marked = ref.watch(spotifyOfflineMarkedIdsProvider);
    return all
        .where((SpotifyPlaylist p) => marked.contains(p.id))
        .toList(growable: false);
  }

  @override
  Future<void> onSelectPressed() async {
    final List<SpotifyPlaylist> items = displayItems;
    if (items.isEmpty || selectedDisplayItem >= items.length) {
      return;
    }
    await _openPlaylist(items[selectedDisplayItem], selectedDisplayItem);
  }

  @override
  void onSelectLongPress() {
    final List<SpotifyPlaylist> items = displayItems;
    if (items.isEmpty || selectedDisplayItem >= items.length) {
      return;
    }
    unawaited(
      ref
          .read(spotifyOfflineMarkedIdsProvider.notifier)
          .toggleMarked(items[selectedDisplayItem].id),
    );
  }

  Future<void> _openPlaylist(SpotifyPlaylist playlist, int index) async {
    setState(() => selectedDisplayItem = index);
    await context.pushNamed(
      Routes.spotifyPlaylistTracks.name,
      extra: playlist,
    );
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<SpotifyPlaylistListState> playlistsAsync = ref.watch(
      spotifyPlaylistsProvider,
    );
    final Set<String> markedIds = ref.watch(spotifyOfflineMarkedIdsProvider);
    final List<SpotifyPlaylist> items = displayItems;
    if (selectedDisplayItem >= items.length && items.isNotEmpty) {
      selectedDisplayItem = items.length - 1;
    }

    final SpotifyPlaylistListState? data = playlistsAsync.asData?.value;
    final String sourceLabel = (data?.isFromCache ?? false)
        ? 'Offline Cache'
        : 'Online';

    return CupertinoPageScaffold(
      child: Column(
        children: [
          StatusBar(title: Routes.spotifyPlaylists.title(context)),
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
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  sourceLabel,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Row(
                  children: [
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          _onlyMarkedOffline = !_onlyMarkedOffline;
                          selectedDisplayItem = 0;
                        });
                      },
                      child: Text(
                        _onlyMarkedOffline ? '[Marked Only]' : '[All]',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: CupertinoColors.activeBlue,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () {
                        unawaited(
                          ref.read(spotifyPlaylistsProvider.notifier).refresh(),
                        );
                      },
                      child: const Text(
                        'Refresh',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: CupertinoColors.activeBlue,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: playlistsAsync.when(
              loading: () => const Center(child: CupertinoActivityIndicator()),
              error: (Object error, StackTrace _) => EmptyStateWidget(
                emptyDescription: error.toString(),
              ),
              data: (SpotifyPlaylistListState state) {
                if (items.isEmpty) {
                  return EmptyStateWidget(
                    emptyDescription: _onlyMarkedOffline
                        ? 'Long-press any playlist to mark it for offline.'
                        : (state.errorMessage ?? 'No Spotify playlists found.'),
                  );
                }
                return CupertinoScrollbar(
                  controller: scrollController,
                  child: ListView.builder(
                    controller: scrollController,
                    itemCount: items.length,
                    prototypeItem: const DisplayListTile(
                      text: '',
                      isSelected: false,
                    ),
                    itemBuilder: (BuildContext context, int index) {
                      final SpotifyPlaylist playlist = items[index];
                      final bool isMarked = markedIds.contains(playlist.id);
                      final String label = isMarked
                          ? '[Offline] ${playlist.name}'
                          : playlist.name;
                      return GestureDetector(
                        onLongPress: () {
                          unawaited(
                            ref
                                .read(spotifyOfflineMarkedIdsProvider.notifier)
                                .toggleMarked(playlist.id),
                          );
                        },
                        child: DisplayListTile(
                          text: label,
                          isSelected: selectedDisplayItem == index,
                          onTap: () async => _openPlaylist(playlist, index),
                        ),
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
