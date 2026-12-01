import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:spotify_sdk/spotify_sdk.dart';

class SpotifyService {
  static const String defaultScopes =
      'app-remote-control,'
      'user-read-private,'
      'user-read-playback-state,'
      'user-modify-playback-state,'
      'playlist-read-private,'
      'playlist-read-collaborative,'
      'user-library-read';

  SpotifyService();

  bool _isConnected = false;
  String? _lastErrorMessage;
  String? _accessToken;
  Completer<bool>? _connectInFlight;
  StreamSubscription<ConnectionStatus>? _connectionSubscription;
  final StreamController<bool> _connectionChangesController =
      StreamController<bool>.broadcast();

  bool get isConnected => _isConnected;

  String? get lastErrorMessage => _lastErrorMessage;

  String? get accessToken => _accessToken;

  Stream<bool> get onConnectionChanged => _connectionChangesController.stream;

  Future<void> dispose() async {
    await _connectionSubscription?.cancel();
    _connectionSubscription = null;
    await _connectionChangesController.close();
  }

  void _ensureConnectionListener() {
    if (!isSupportedPlatform || _connectionSubscription != null) {
      return;
    }
    try {
      _connectionSubscription = SpotifySdk.subscribeConnectionStatus().listen(
        (ConnectionStatus status) {
          if (_isConnected != status.connected) {
            _isConnected = status.connected;
            if (!status.connected && status.errorMessage != null) {
              _lastErrorMessage = status.errorMessage;
            }
            if (!_connectionChangesController.isClosed) {
              _connectionChangesController.add(status.connected);
            }
          }
        },
        onError: (Object error) {
          debugPrint('Spotify connection status stream error: $error');
        },
      );
    } catch (e) {
      debugPrint('Error subscribing to Spotify connection status: $e');
    }
  }

  bool get isSupportedPlatform {
    if (kIsWeb) {
      return false;
    }
    return Platform.isAndroid || Platform.isIOS;
  }

  Future<String?> ensureAccessToken({
    required String clientId,
    required String redirectUri,
    bool forceRefresh = false,
  }) async {
    if (!isSupportedPlatform || clientId.trim().isEmpty) {
      return null;
    }
    if (!forceRefresh && _accessToken != null && _accessToken!.isNotEmpty) {
      return _accessToken;
    }
    try {
      final String token = await SpotifySdk.getAccessToken(
        clientId: clientId,
        redirectUrl: redirectUri,
        scope: defaultScopes,
      ).timeout(const Duration(seconds: 45));
      if (token.isNotEmpty) {
        _accessToken = token;
        return token;
      }
      return null;
    } catch (e) {
      _lastErrorMessage = e.toString();
      debugPrint('Error getting Spotify access token: $e');
      return null;
    }
  }

  Future<bool> connect({
    required String clientId,
    required String redirectUri,
  }) async {
    final Completer<bool>? activeConnect = _connectInFlight;
    if (activeConnect != null) {
      return activeConnect.future;
    }

    final Completer<bool> completer = Completer<bool>();
    _connectInFlight = completer;

    try {
      final bool result = await _performConnect(
        clientId: clientId,
        redirectUri: redirectUri,
      );
      if (!completer.isCompleted) {
        completer.complete(result);
      }
      return result;
    } catch (e) {
      if (!completer.isCompleted) {
        completer.complete(false);
      }
      return false;
    } finally {
      if (identical(_connectInFlight, completer)) {
        _connectInFlight = null;
      }
    }
  }

  Future<bool> _performConnect({
    required String clientId,
    required String redirectUri,
  }) async {
    _lastErrorMessage = null;
    if (!isSupportedPlatform) {
      _lastErrorMessage =
          'Spotify App Remote is not supported on this platform.';
      debugPrint(_lastErrorMessage);
      return false;
    }

    if (clientId.trim().isEmpty) {
      _lastErrorMessage = 'Missing Spotify Client ID.';
      debugPrint(_lastErrorMessage);
      return false;
    }

    try {
      bool connected;
      try {
        connected = await SpotifySdk.connectToSpotifyRemote(
          clientId: clientId,
          redirectUrl: redirectUri,
        ).timeout(const Duration(seconds: 6));
      } on TimeoutException {
        // Android 14+ / HyperOS may block Spotify background consent popups.
        // Launch foreground authorization via Activity, then reconnect.
        final String token = await SpotifySdk.getAccessToken(
          clientId: clientId,
          redirectUrl: redirectUri,
          scope: defaultScopes,
        ).timeout(const Duration(seconds: 45));
        if (token.isNotEmpty) {
          _accessToken = token;
        }
        connected = await SpotifySdk.connectToSpotifyRemote(
          clientId: clientId,
          redirectUrl: redirectUri,
          accessToken: token,
        ).timeout(const Duration(seconds: 15));
      }
      _isConnected = connected;
      if (connected) {
        _ensureConnectionListener();
      } else {
        _lastErrorMessage = 'Spotify connection was not established.';
      }
      return connected;
    } on TimeoutException {
      _lastErrorMessage =
          'Connection timed out. Allow background popups for Spotify.';
      debugPrint(_lastErrorMessage);
      _isConnected = false;
      return false;
    } on PlatformException catch (e) {
      _lastErrorMessage = e.message ?? e.code;
      debugPrint(
        'SpotifySdk.connectToSpotifyRemote PlatformException: '
        '$_lastErrorMessage',
      );
      _isConnected = false;
      return false;
    } on MissingPluginException catch (e) {
      _lastErrorMessage = e.message ?? 'Missing Spotify plugin.';
      debugPrint('SpotifySdk MissingPluginException: $_lastErrorMessage');
      _isConnected = false;
      return false;
    } catch (e) {
      _lastErrorMessage = e.toString();
      debugPrint('Unexpected error connecting to Spotify App Remote: $e');
      _isConnected = false;
      return false;
    }
  }

  Future<bool> disconnect() async {
    _accessToken = null;
    await _connectionSubscription?.cancel();
    _connectionSubscription = null;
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

  Future<void> setRepeatMode(SpotifyRepeatMode repeatMode) async {
    if (!isSupportedPlatform || !_isConnected) {
      return;
    }
    try {
      await SpotifySdk.setRepeatMode(repeatMode: repeatMode);
    } catch (e) {
      debugPrint('Error setting Spotify repeat mode: $e');
    }
  }

  Future<bool> playUri({required String spotifyUri}) async {
    if (!isSupportedPlatform || !_isConnected || spotifyUri.isEmpty) {
      return false;
    }
    try {
      await SpotifySdk.play(spotifyUri: spotifyUri);
      return true;
    } catch (e) {
      _lastErrorMessage = e.toString();
      debugPrint('Error playing Spotify URI: $e');
      return false;
    }
  }

  Future<bool> playFromPlaylist({
    required String playlistUri,
    required int trackIndex,
    required String fallbackTrackUri,
  }) async {
    if (!isSupportedPlatform || !_isConnected) {
      return false;
    }
    if (playlistUri.isNotEmpty) {
      try {
        await SpotifySdk.skipToIndex(
          spotifyUri: playlistUri,
          trackIndex: trackIndex,
        );
        return true;
      } catch (e) {
        debugPrint('skipToIndex failed, falling back to playUri: $e');
      }
    }
    return playUri(spotifyUri: fallbackTrackUri);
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
