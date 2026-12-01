import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:retropod/core/extensions/build_context_extensions.dart';
import 'package:retropod/core/navigation/routes.dart';
import 'package:retropod/core/providers/spotify_providers.dart';
import 'package:retropod/core/services/spotify_service.dart';
import 'package:retropod/core/widgets/display_list_tile.dart';
import 'package:retropod/features/custom_screen_elements/custom_screen.dart';
import 'package:retropod/features/status_bar/widgets/status_bar.dart';

const String defaultSpotifyClientId = String.fromEnvironment(
  'SPOTIFY_CLIENT_ID',
  defaultValue: 'retropod-spotify-client',
);

const String defaultSpotifyRedirectUri = String.fromEnvironment(
  'SPOTIFY_REDIRECT_URI',
  defaultValue: 'retropod://spotify-callback',
);

enum _SpotifyMenuDisplayItems {
  nowPlaying,
  connect,
  disconnect;

  String title(BuildContext context) {
    switch (this) {
      case nowPlaying:
        return context.localization.nowPlayingScreenTitle;
      case connect:
        return 'Connect to Spotify';
      case disconnect:
        return 'Disconnect';
    }
  }
}

class SpotifyMenuScreen extends ConsumerStatefulWidget {
  const SpotifyMenuScreen({super.key});

  @override
  ConsumerState<SpotifyMenuScreen> createState() => _SpotifyMenuScreenState();
}

class _SpotifyMenuScreenState extends ConsumerState<SpotifyMenuScreen>
    with CustomScreen {
  @override
  String get routeName => Routes.spotifyMenu.name;

  @override
  List<_SpotifyMenuDisplayItems> get displayItems =>
      _SpotifyMenuDisplayItems.values;

  @override
  Future<void> onSelectPressed() =>
      _navigateToScreen(_SpotifyMenuDisplayItems.values[selectedDisplayItem]);

  Future<void> _navigateToScreen(_SpotifyMenuDisplayItems item) async {
    setState(() => selectedDisplayItem = displayItems.indexOf(item));
    switch (item) {
      case _SpotifyMenuDisplayItems.nowPlaying:
        await context.pushNamed(Routes.spotifyNowPlaying.name);
        break;
      case _SpotifyMenuDisplayItems.connect:
        final SpotifyService service = ref.read(spotifyServiceProvider);
        if (!service.isSupportedPlatform) {
          if (mounted) {
            unawaited(
              showCupertinoDialog<void>(
                context: context,
                builder: (ctx) => CupertinoAlertDialog(
                  title: const Text('Platform Notice'),
                  content: const Text(
                    'Spotify App Remote connects directly to the Spotify '
                    'mobile app on Android and iOS.',
                  ),
                  actions: [
                    CupertinoDialogAction(
                      child: const Text('OK'),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
              ),
            );
          }
          return;
        }
        await ref
            .read(spotifyConnectionStateProvider.notifier)
            .connect(
              clientId: defaultSpotifyClientId,
              redirectUri: defaultSpotifyRedirectUri,
            );
        break;
      case _SpotifyMenuDisplayItems.disconnect:
        await ref.read(spotifyConnectionStateProvider.notifier).disconnect();
        break;
    }
  }

  String _statusText(SpotifyConnectionStatus status) {
    switch (status) {
      case SpotifyConnectionStatus.connected:
        return 'Connected';
      case SpotifyConnectionStatus.connecting:
        return 'Connecting...';
      case SpotifyConnectionStatus.error:
        return 'Error Connecting';
      case SpotifyConnectionStatus.disconnected:
        return 'Disconnected';
    }
  }

  @override
  Widget build(BuildContext context) {
    final SpotifyConnectionStatus connectionStatus = ref.watch(
      spotifyConnectionStateProvider,
    );
    final String? lastError = ref.read(spotifyServiceProvider).lastErrorMessage;

    return CupertinoPageScaffold(
      child: Column(
        children: [
          StatusBar(title: Routes.spotifyMenu.title(context)),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: CupertinoColors.separator.resolveFrom(context),
                  width: 0.5,
                ),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Status: ${_statusText(connectionStatus)}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (connectionStatus == SpotifyConnectionStatus.error &&
                    lastError != null &&
                    lastError.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      lastError,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        color: CupertinoColors.systemRed,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Flexible(
            child: CupertinoScrollbar(
              controller: scrollController,
              child: ListView.builder(
                controller: scrollController,
                itemCount: displayItems.length,
                prototypeItem: const DisplayListTile(
                  text: '',
                  isSelected: false,
                ),
                itemBuilder: (context, index) => DisplayListTile(
                  text: displayItems[index].title(context),
                  isSelected: selectedDisplayItem == index,
                  onTap: () async => _navigateToScreen(displayItems[index]),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
