import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:spotify_sdk/models/image_uri.dart';
import 'package:spotify_sdk/models/player_state.dart';
import 'package:spotify_sdk/models/repeat_mode.dart';
import 'package:spotify_sdk/spotify_sdk.dart';

class SpotifyService {
  SpotifyService();

  bool _isConnected = false;

  bool get isConnected => _isConnected;

  bool get isSupportedPlatform {
    if (kIsWeb) {
      return false;
    }
    return Platform.isAndroid || Platform.isIOS;
  }

  Future<bool> connect({
    required String clientId,
    required String redirectUri,
  }) async {
    if (!isSupportedPlatform) {
      debugPrint('Spotify App Remote is not supported on this platform.');
      return false;
    }

    try {
      final bool connected = await SpotifySdk.connectToSpotifyRemote(
        clientId: clientId,
        redirectUrl: redirectUri,
      );
      _isConnected = connected;
      return connected;
    } on PlatformException catch (e) {
      debugPrint(
        'SpotifySdk.connectToSpotifyRemote PlatformException: ${e.message}',
      );
      _isConnected = false;
      return false;
    } on MissingPluginException catch (e) {
      debugPrint('SpotifySdk MissingPluginException: ${e.message}');
      _isConnected = false;
      return false;
    } catch (e) {
      debugPrint('Unexpected error connecting to Spotify App Remote: $e');
      _isConnected = false;
      return false;
    }
  }

  Future<bool> disconnect() async {
    if (!isSupportedPlatform || !_isConnected) {
      _isConnected = false;
      return true;
    }

    try {
      await SpotifySdk.disconnect();
      _isConnected = false;
      return true;
    } catch (e) {
      debugPrint('Error disconnecting from Spotify: $e');
      _isConnected = false;
      return false;
    }
  }

  Stream<PlayerState>? get playerStateStream {
    if (!isSupportedPlatform) {
      return null;
    }
    try {
      return SpotifySdk.subscribePlayerState();
    } catch (e) {
      debugPrint('Error subscribing to Spotify player state: $e');
      return null;
    }
  }

  Future<void> resume() async {
    if (!isSupportedPlatform || !_isConnected) {
      return;
    }
    try {
      await SpotifySdk.resume();
    } catch (e) {
      debugPrint('Error resuming Spotify playback: $e');
    }
  }

  Future<void> pause() async {
    if (!isSupportedPlatform || !_isConnected) {
      return;
    }
    try {
      await SpotifySdk.pause();
    } catch (e) {
      debugPrint('Error pausing Spotify playback: $e');
    }
  }

  Future<void> skipNext() async {
    if (!isSupportedPlatform || !_isConnected) {
      return;
    }
    try {
      await SpotifySdk.skipNext();
    } catch (e) {
      debugPrint('Error skipping to next Spotify track: $e');
    }
  }

  Future<void> skipPrevious() async {
    if (!isSupportedPlatform || !_isConnected) {
      return;
    }
    try {
      await SpotifySdk.skipPrevious();
    } catch (e) {
      debugPrint('Error skipping to previous Spotify track: $e');
    }
  }

  Future<void> seekTo({required int positionMs}) async {
    if (!isSupportedPlatform || !_isConnected) {
      return;
    }
    try {
      await SpotifySdk.seekTo(positionedMilliseconds: positionMs);
    } catch (e) {
      debugPrint('Error seeking in Spotify track: $e');
    }
  }

  Future<void> toggleShuffle() async {
    if (!isSupportedPlatform || !_isConnected) {
      return;
    }
    try {
      await SpotifySdk.toggleShuffle();
    } catch (e) {
      debugPrint('Error toggling Spotify shuffle: $e');
    }
  }

  Future<void> setRepeatMode(RepeatMode repeatMode) async {
    if (!isSupportedPlatform || !_isConnected) {
      return;
    }
    try {
      await SpotifySdk.setRepeatMode(repeatMode: repeatMode);
    } catch (e) {
      debugPrint('Error setting Spotify repeat mode: $e');
    }
  }

  Future<Uint8List?> getImage({required ImageUri imageUri}) async {
    if (!isSupportedPlatform) {
      return null;
    }
    try {
      return await SpotifySdk.getImage(
        imageUri: imageUri,
        dimension: ImageDimension.large,
      );
    } catch (e) {
      debugPrint('Error getting Spotify album artwork: $e');
      return null;
    }
  }
}
