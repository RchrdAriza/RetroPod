import 'dart:async';
import 'dart:io' as io;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:retropod/core/extensions/build_context_extensions.dart';
import 'package:retropod/core/navigation/routes.dart';
import 'package:retropod/core/providers/playback_source_provider.dart';
import 'package:retropod/core/providers/spotify_providers.dart';
import 'package:retropod/core/services/audio_player_service.dart';
import 'package:retropod/core/widgets/display_list_tile.dart';
import 'package:retropod/features/custom_screen_elements/custom_screen.dart';
import 'package:retropod/features/menu/controller/split_screen_controller.dart';
import 'package:retropod/features/menu/models/split_screen_type.dart';
import 'package:retropod/features/status_bar/widgets/status_bar.dart';
import 'package:retropod/features/tutorial/controller/tutorial_controller.dart';

enum _MainMenuDisplayItems {
  music,
  spotify,
  extras,
  media,
  settings,
  shuffleSongs,
  nowPlaying,
  powerOff;

  String title(BuildContext context) {
    switch (this) {
      case music:
        return context.localization.musicMenuScreenTitle;
      case spotify:
        return context.localization.spotifyMenuTitle;
      case extras:
        return context.localization.extrasMenuTitle;
      case media:
        return context.localization.mediaMenuTitle;
      case settings:
        return context.localization.settingsScreenTitle;
      case shuffleSongs:
        return context.localization.shuffleSongsMenuTitle;
      case nowPlaying:
        return context.localization.nowPlayingScreenTitle;
      case powerOff:
        return context.localization.powerOffMenuTitle;
    }
  }
}

class MainMenuScreen extends ConsumerStatefulWidget {
  final bool showTutorial;

  const MainMenuScreen({super.key, this.showTutorial = false});

  @override
  ConsumerState createState() => _MainMenuScreenState();
}

class _MainMenuScreenState extends ConsumerState<MainMenuScreen>
    with CustomScreen {
  @override
  String get routeName => Routes.menu.name;

  @override
  List<_MainMenuDisplayItems> get displayItems {
    final bool spotifyEnabled =
        kSpotifyCompiledIn && ref.read(spotifyEnabledProvider);
    if (spotifyEnabled) {
      return _MainMenuDisplayItems.values;
    }
    return _MainMenuDisplayItems.values
        .where(
          (_MainMenuDisplayItems item) =>
              item != _MainMenuDisplayItems.spotify,
        )
        .toList(growable: false);
  }

  @override
  void onMenuButtonPressed() {
    return;
  }

  @override
  Future<void> onSelectPressed() {
    final List<_MainMenuDisplayItems> items = displayItems;
    if (items.isEmpty || selectedDisplayItem >= items.length) {
      return Future<void>.value();
    }
    return _navigateToScreen(items[selectedDisplayItem]);
  }

  Future<void> _navigateToScreen(_MainMenuDisplayItems menuItem) async {
    setState(() => selectedDisplayItem = displayItems.indexOf(menuItem));
    switch (menuItem) {
      case _MainMenuDisplayItems.music:
        context.goNamed(Routes.musicMenu.name);
        break;
      case _MainMenuDisplayItems.spotify:
        if (!kSpotifyCompiledIn || !ref.read(spotifyEnabledProvider)) {
          break;
        }
        await context.pushNamed(Routes.spotifyMenu.name);
        break;
      case _MainMenuDisplayItems.extras:
        await context.pushNamed(Routes.extras.name);
        break;
      case _MainMenuDisplayItems.media:
        await context.pushNamed(Routes.media.name);
        break;
      case _MainMenuDisplayItems.nowPlaying:
        await _navigateToNowPlayingScreen();
        break;
      case _MainMenuDisplayItems.settings:
        context.goNamed(Routes.settings.name);
        break;
      case _MainMenuDisplayItems.shuffleSongs:
        await ref.read(audioPlayerServiceProvider.notifier).shuffleAllSongs();
        await _navigateToNowPlayingScreen();
        break;
      case _MainMenuDisplayItems.powerOff:
        await _powerOff();
        break;
    }
  }

  Future<void> _powerOff() async {
    await ref.read(audioPlayerServiceProvider.notifier).stop();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    if (kIsWeb) {
      await SystemNavigator.pop();
    } else if (io.Platform.isIOS) {
      await SystemNavigator.pop();
    } else {
      io.exit(0);
    }
  }

  Future<void> _navigateToNowPlayingScreen() async {
    unawaited(ref.read(splitScreenViewControllerProvider).closeSplitView());
    if (kSpotifyCompiledIn &&
        ref.read(playbackSourceProvider) == PlaybackSource.spotify) {
      await context.pushNamed(
        Routes.spotifyNowPlaying.name,
        extra: Routes.menu.name,
      );
    } else {
      await context.pushNamed(Routes.nowPlaying.name, extra: Routes.menu.name);
    }
    unawaited(ref.read(splitScreenViewControllerProvider).openSplitView());
  }

  Future<void> _changeSplitScreenType() async {
    await Future.delayed(const Duration(milliseconds: 150));
    switch (displayItems[selectedDisplayItem]) {
      case _MainMenuDisplayItems.music:
        ref.read(splitScreenControllerProvider.notifier).changeSplitScreenType =
            SplitScreenType.albumArt;
        break;
      case _MainMenuDisplayItems.settings:
        ref.read(splitScreenControllerProvider.notifier).changeSplitScreenType =
            SplitScreenType.settings;
        break;
      case _MainMenuDisplayItems.shuffleSongs:
        ref.read(splitScreenControllerProvider.notifier).changeSplitScreenType =
            SplitScreenType.shuffle;
        break;
      case _MainMenuDisplayItems.nowPlaying:
        ref.read(splitScreenControllerProvider.notifier).changeSplitScreenType =
            SplitScreenType.nowPlaying;
        break;
      default:
        break;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(tutorialControllerProvider.notifier).playMenuTutorial();
    });
  }

  @override
  void didUpdateWidget(covariant MainMenuScreen oldWidget) {
    if (widget.showTutorial) {
      ref.read(tutorialControllerProvider.notifier).playMenuTutorial();
    }
    super.didUpdateWidget(oldWidget);
  }

  @override
  Widget build(BuildContext context) {
    final bool spotifyEnabled =
        kSpotifyCompiledIn && ref.watch(spotifyEnabledProvider);
    final List<_MainMenuDisplayItems> items = spotifyEnabled
        ? _MainMenuDisplayItems.values
        : displayItems;
    if (selectedDisplayItem >= items.length && items.isNotEmpty) {
      selectedDisplayItem = items.length - 1;
    }
    unawaited(_changeSplitScreenType());
    if (!ref.read(splitScreenViewControllerProvider).isScreenVisible) {
      unawaited(ref.read(splitScreenViewControllerProvider).openSplitView());
    }

    return CupertinoPageScaffold(
      child: Column(
        children: [
          StatusBar(title: Routes.menu.title(context)),
          Expanded(
            child: CupertinoScrollbar(
              controller: scrollController,
              child: ListView.builder(
                controller: scrollController,
                itemCount: items.length,
                prototypeItem: const DisplayListTile(
                  text: '',
                  isSelected: false,
                ),
                itemBuilder: (context, index) {
                  return DisplayListTile(
                    key: ValueKey(items[index]),
                    text: items[index].title(context),
                    isSelected: selectedDisplayItem == index,
                    onTap: () async => _navigateToScreen(items[index]),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
