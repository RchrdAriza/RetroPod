import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:retropod/core/models/spotify_models.dart';

enum SpotifyServiceErrorCode {
  unsupportedPlatform,
  missingClientId,
  connectionFailed,
  connectionTimedOut,
  platformError,
}

class SpotifyService {
  static const String defaultScopes =
      'app-remote-control,'
      'user-read-private,'
      'user-read-playback-state,'
      'user-modify-playback-state,'
      'playlist-read-private,'
      'playlist-read-collaborative,'
      'user-library-read';

  static const MethodChannel _channel = MethodChannel('retropod/spotify');
  static const EventChannel _playerStateChannel = EventChannel(
    'retropod/spotify/player_state',
  );
  static const EventChannel _connectionStatusChannel = EventChannel(
    'retropod/spotify/connection_status',
  );

  SpotifyService();

  bool _isConnected = false;
  SpotifyServiceErrorCode? _lastErrorCode;
  String? _lastErrorMessage;
  String? _accessToken;
  Completer<bool>? _connectInFlight;
  StreamSubscription<dynamic>? _connectionSubscription;
  final StreamController<bool> _connectionChangesController =
      StreamController<bool>.broadcast();

  bool get isConnected => _isConnected;

  SpotifyServiceErrorCode? get lastErrorCode => _lastErrorCode;

  String? get lastErrorMessage => _lastErrorMessage;

  String? get accessToken => _accessToken;

  Stream<bool> get onConnectionChanged => _connectionChangesController.stream;

  bool get isSupportedPlatform {
    if (kIsWeb || !Platform.isAndroid) {
      return false;
    }
    if (appFlavor == 'production' || appFlavor == 'dev') {
      return false;
    }
    return true;
  }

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
      _connectionSubscription = _connectionStatusChannel
          .receiveBroadcastStream()
          .listen(
            (dynamic event) {
              if (event is Map<Object?, Object?>) {
                final bool connected = (event['connected'] as bool?) ?? false;
                if (_isConnected != connected) {
                  _isConnected = connected;
                  if (!connected) {
                    _lastErrorMessage = event['errorMessage'] as String?;
                    _lastErrorCode = SpotifyServiceErrorCode.connectionFailed;
                  }
                  if (!_connectionChangesController.isClosed) {
                    _connectionChangesController.add(connected);
                  }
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
      final String? token = await _channel
          .invokeMethod<String>('getAccessToken', {
            'clientId': clientId,
            'redirectUrl': redirectUri,
            'scope': defaultScopes,
          })
          .timeout(const Duration(seconds: 45));
      if (token != null && token.isNotEmpty) {
        _accessToken = token;
        return token;
      }
      return null;
    } catch (e) {
      _lastErrorCode = SpotifyServiceErrorCode.platformError;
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
    _lastErrorCode = null;
    _lastErrorMessage = null;
    if (!isSupportedPlatform) {
      _lastErrorCode = SpotifyServiceErrorCode.unsupportedPlatform;
      return false;
    }

    if (clientId.trim().isEmpty) {
      _lastErrorCode = SpotifyServiceErrorCode.missingClientId;
      return false;
    }

    try {
      bool connected;
      try {
        connected =
            (await _channel
                .invokeMethod<bool>('connect', {
                  'clientId': clientId,
                  'redirectUrl': redirectUri,
                })
                .timeout(const Duration(seconds: 6))) ??
            false;
      } on TimeoutException {
        // Android 14+ / HyperOS may block Spotify background consent popups.
        // Launch foreground authorization via Activity, then reconnect.
        final String? token = await _channel
            .invokeMethod<String>('getAccessToken', {
              'clientId': clientId,
              'redirectUrl': redirectUri,
              'scope': defaultScopes,
            })
            .timeout(const Duration(seconds: 45));
        if (token != null && token.isNotEmpty) {
          _accessToken = token;
        }
        connected =
            (await _channel
                .invokeMethod<bool>('connect', {
                  'clientId': clientId,
                  'redirectUrl': redirectUri,
                })
                .timeout(const Duration(seconds: 15))) ??
            false;
      }
      _isConnected = connected;
      if (connected) {
        _ensureConnectionListener();
      } else {
        _lastErrorCode = SpotifyServiceErrorCode.connectionFailed;
      }
      return connected;
    } on TimeoutException {
      _lastErrorCode = SpotifyServiceErrorCode.connectionTimedOut;
      _isConnected = false;
      return false;
    } on PlatformException catch (e) {
      _lastErrorCode = SpotifyServiceErrorCode.platformError;
      _lastErrorMessage = e.message ?? e.code;
      debugPrint('Spotify MethodChannel PlatformException: $_lastErrorMessage');
      _isConnected = false;
      return false;
    } on MissingPluginException catch (e) {
      _lastErrorCode = SpotifyServiceErrorCode.unsupportedPlatform;
      _lastErrorMessage = e.message;
      debugPrint('Spotify MissingPluginException: $_lastErrorMessage');
      _isConnected = false;
      return false;
    } catch (e) {
      _lastErrorCode = SpotifyServiceErrorCode.platformError;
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
      await _channel.invokeMethod<bool>('disconnect');
      _isConnected = false;
      return true;
    } catch (e) {
      debugPrint('Error disconnecting from Spotify: $e');
      _isConnected = false;
      return false;
    }
  }

  Stream<SpotifyPlayerState?>? get playerStateStream {
    if (!isSupportedPlatform) {
      return null;
    }
    try {
      return _playerStateChannel.receiveBroadcastStream().map((dynamic event) {
        if (event is Map<Object?, Object?>) {
          return SpotifyPlayerState.fromChannelMap(event);
        }
        return null;
      });
    } catch (e) {
      debugPrint('Error subscribing to Spotify player state: $e');
      return null;
    }
  }

  Future<void> _runConnectedCommand(
    String actionLabel,
    Future<void> Function() action,
  ) async {
    if (!isSupportedPlatform || !_isConnected) {
      return;
    }
    try {
      await action();
    } catch (e) {
      debugPrint('Error $actionLabel: $e');
    }
  }

  Future<void> resume() {
    return _runConnectedCommand(
      'resuming Spotify playback',
      () => _channel.invokeMethod<void>('resume'),
    );
  }

  Future<void> pause() {
    return _runConnectedCommand(
      'pausing Spotify playback',
      () => _channel.invokeMethod<void>('pause'),
    );
  }

  Future<void> skipNext() {
    return _runConnectedCommand(
      'skipping to next Spotify track',
      () => _channel.invokeMethod<void>('skipNext'),
    );
  }

  Future<void> skipPrevious() {
    return _runConnectedCommand(
      'skipping to previous Spotify track',
      () => _channel.invokeMethod<void>('skipPrevious'),
    );
  }

  Future<void> seekTo({required int positionMs}) {
    return _runConnectedCommand(
      'seeking in Spotify track',
      () => _channel.invokeMethod<void>('seekTo', {'positionMs': positionMs}),
    );
  }

  Future<void> toggleShuffle() {
    return _runConnectedCommand(
      'toggling Spotify shuffle',
      () => _channel.invokeMethod<void>('toggleShuffle'),
    );
  }

  Future<void> setRepeatMode(SpotifyRepeatMode repeatMode) {
    return _runConnectedCommand(
      'setting Spotify repeat mode',
      () => _channel.invokeMethod<void>('setRepeatMode', {
        'repeatMode': repeatMode.sdkValue,
      }),
    );
  }

  Future<bool> playUri({required String spotifyUri}) async {
    if (!isSupportedPlatform || !_isConnected || spotifyUri.isEmpty) {
      return false;
    }
    try {
      await _channel.invokeMethod<void>('playUri', {'spotifyUri': spotifyUri});
      return true;
    } catch (e) {
      _lastErrorCode = SpotifyServiceErrorCode.platformError;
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
        await _channel.invokeMethod<void>('skipToIndex', {
          'spotifyUri': playlistUri,
          'trackIndex': trackIndex,
        });
        return true;
      } catch (e) {
        debugPrint('skipToIndex failed, falling back to playUri: $e');
      }
    }
    return playUri(spotifyUri: fallbackTrackUri);
  }

  Future<Uint8List?> getImage({required String imageUri}) async {
    if (!isSupportedPlatform || !_isConnected || imageUri.isEmpty) {
      return null;
    }
    try {
      return await _channel.invokeMethod<Uint8List>('getImage', {
        'imageUri': imageUri,
      });
    } catch (e) {
      debugPrint('Error getting Spotify album artwork: $e');
      return null;
    }
  }
}
