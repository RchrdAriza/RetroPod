import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retropod/core/models/music_metadata.dart';
import 'package:retropod/core/providers/spotify_providers.dart';
import 'package:retropod/features/spotify/screens/spotify_menu_screen.dart';
import 'package:retropod/features/spotify/screens/spotify_now_playing_screen.dart';
import 'package:retropod/l10n/generated/app_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget buildSpotifyMenuScreen({
    SpotifyConnectionStatus status = SpotifyConnectionStatus.disconnected,
  }) {
    final container = ProviderContainer(
      overrides: [
        spotifyConnectionStateProvider.overrideWith(
          () => _FakeSpotifyConnectionNotifier(status),
        ),
      ],
    );

    return UncontrolledProviderScope(
      container: container,
      child: const CupertinoApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale('en'),
        home: SpotifyMenuScreen(),
      ),
    );
  }

  Widget buildSpotifyNowPlayingScreen({
    MusicMetadata? metadata,
  }) {
    final container = ProviderContainer(
      overrides: [
        spotifyTrackMetadataProvider.overrideWithValue(metadata),
      ],
    );

    return UncontrolledProviderScope(
      container: container,
      child: const CupertinoApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale('en'),
        home: SpotifyNowPlayingScreen(),
      ),
    );
  }

  group('SpotifyMenuScreen Widget Tests', () {
    testWidgets('renders menu title, status banner, and options', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildSpotifyMenuScreen(),
      );
      await tester.pumpAndSettle();

      expect(find.text('Spotify'), findsOneWidget);
      expect(find.text('Status: Disconnected'), findsOneWidget);
      expect(find.text('Now Playing'), findsOneWidget);
      expect(find.text('Connect to Spotify'), findsOneWidget);
      expect(find.text('Disconnect'), findsOneWidget);
    });

    testWidgets('renders connected status correctly', (tester) async {
      await tester.pumpWidget(
        buildSpotifyMenuScreen(status: SpotifyConnectionStatus.connected),
      );
      await tester.pumpAndSettle();

      expect(find.text('Status: Connected'), findsOneWidget);
    });
  });

  group('SpotifyNowPlayingScreen Widget Tests', () {
    testWidgets('renders empty state when no track is playing', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildSpotifyNowPlayingScreen(),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('No active track found'),
        findsOneWidget,
      );
    });

    testWidgets('renders track title and artist when metadata is present', (
      tester,
    ) async {
      final sampleMetadata = MusicMetadata(
        trackName: 'Starboy',
        trackArtistNames: ['The Weeknd'],
        albumName: 'Starboy (Deluxe)',
        albumArtistName: 'The Weeknd',
        trackDuration: 230000,
        isOnDevice: false,
        filePath: 'spotify:track:sample',
        thumbnailPath: 'https://i.scdn.co/image/sample',
      );

      await tester.pumpWidget(
        buildSpotifyNowPlayingScreen(metadata: sampleMetadata),
      );
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Starboy'), findsOneWidget);
      expect(find.text('The Weeknd'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 3));
    });
  });
}

class _FakeSpotifyConnectionNotifier extends SpotifyConnectionNotifier {
  final SpotifyConnectionStatus initialStatus;

  _FakeSpotifyConnectionNotifier(this.initialStatus);

  @override
  SpotifyConnectionStatus build() {
    return initialStatus;
  }
}
