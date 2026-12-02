import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:retropod/core/models/spotify_models.dart';

class SpotifyHttpResponse {
  final int statusCode;
  final String body;

  const SpotifyHttpResponse({
    required this.statusCode,
    required this.body,
  });
}

typedef SpotifyHttpGet =
    Future<SpotifyHttpResponse> Function(
      Uri url,
      Map<String, String> headers,
    );

class SpotifyAuthExpiredException implements Exception {
  final String message;

  const SpotifyAuthExpiredException([
    this.message = 'Spotify access token expired.',
  ]);

  @override
  String toString() => message;
}

class SpotifyApiException implements Exception {
  final int statusCode;
  final String message;

  const SpotifyApiException({
    required this.statusCode,
    required this.message,
  });

  @override
  String toString() => 'Spotify API error ($statusCode): $message';
}

class SpotifyLibraryService {
  static const String _baseUrl = 'https://api.spotify.com/v1';
  static const int _maxPages = 10;

  final SpotifyHttpGet _httpGet;

  SpotifyLibraryService({SpotifyHttpGet? httpGet})
    : _httpGet = httpGet ?? _defaultHttpGet;

  static Future<SpotifyHttpResponse> _defaultHttpGet(
    Uri url,
    Map<String, String> headers,
  ) async {
    final HttpClient client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 15);
    try {
      final HttpClientRequest request = await client.getUrl(url);
      headers.forEach(request.headers.set);
      final HttpClientResponse response = await request.close().timeout(
        const Duration(seconds: 15),
      );
      final String body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 15));
      return SpotifyHttpResponse(
        statusCode: response.statusCode,
        body: body,
      );
    } finally {
      client.close(force: true);
    }
  }

  Map<String, String> _authHeaders(String accessToken) {
    return {
      'Authorization': 'Bearer $accessToken',
      'Accept': 'application/json',
    };
  }

  Map<String, dynamic> _decodeResponse(SpotifyHttpResponse response) {
    if (response.statusCode == 401) {
      throw const SpotifyAuthExpiredException();
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw SpotifyApiException(
        statusCode: response.statusCode,
        message: response.body,
      );
    }
    try {
      final dynamic decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    } catch (_) {}
    throw const SpotifyApiException(
      statusCode: 502,
      message: 'Invalid JSON payload returned by Spotify API.',
    );
  }

  Uri? _nextSpotifyUri(Object? nextUrl) {
    if (nextUrl is! String || nextUrl.isEmpty) {
      return null;
    }
    final Uri? parsed = Uri.tryParse(nextUrl);
    if (parsed == null ||
        parsed.scheme != 'https' ||
        parsed.host != 'api.spotify.com') {
      return null;
    }
    return parsed;
  }

  Future<List<SpotifyPlaylist>> fetchUserPlaylists({
    required String accessToken,
  }) async {
    final List<SpotifyPlaylist> playlists = [
      SpotifyPlaylist.likedSongs(),
    ];

    Uri? nextUri = Uri.parse('$_baseUrl/me/playlists?limit=50');
    int pages = 0;

    while (nextUri != null && pages < _maxPages) {
      pages++;
      final SpotifyHttpResponse response = await _httpGet(
        nextUri,
        _authHeaders(accessToken),
      );
      final Map<String, dynamic> data = _decodeResponse(response);
      final List<dynamic> rawItems =
          (data['items'] as List<dynamic>?) ?? const [];

      for (final dynamic item in rawItems) {
        if (item is Map<String, dynamic>) {
          final SpotifyPlaylist playlist = SpotifyPlaylist.fromSpotifyJson(
            item,
          );
          if (playlist.id.isNotEmpty) {
            playlists.add(playlist);
          }
        }
      }

      nextUri = _nextSpotifyUri(data['next']);
    }

    return playlists;
  }

  Future<List<SpotifyTrackItem>> fetchPlaylistTracks({
    required String accessToken,
    required String playlistId,
  }) async {
    final bool isLiked = playlistId == SpotifyPlaylist.likedSongsId;
    final String encodedPlaylistId = Uri.encodeComponent(playlistId);
    Uri? nextUri = isLiked
        ? Uri.parse('$_baseUrl/me/tracks?limit=50')
        : Uri.parse(
            '$_baseUrl/playlists/$encodedPlaylistId/items'
            '?limit=100&additional_types=track',
          );

    final List<SpotifyTrackItem> tracks = [];
    int rawIndex = 0;
    int pages = 0;

    while (nextUri != null && pages < _maxPages) {
      pages++;
      SpotifyHttpResponse response = await _httpGet(
        nextUri,
        _authHeaders(accessToken),
      );

      if (pages == 1 && !isLiked && response.statusCode == 404) {
        final Uri fallbackUri = Uri.parse(
          '$_baseUrl/playlists/$encodedPlaylistId/tracks'
          '?limit=100&additional_types=track',
        );
        response = await _httpGet(fallbackUri, _authHeaders(accessToken));
      }

      final Map<String, dynamic> data = _decodeResponse(response);
      final List<dynamic> rawItems =
          (data['items'] as List<dynamic>?) ?? const [];

      for (final dynamic entry in rawItems) {
        final int currentRawIndex = rawIndex;
        rawIndex++;
        if (entry is Map<String, dynamic>) {
          final SpotifyTrackItem? track =
              SpotifyTrackItem.fromPlaylistEntryJson(
                entry,
                playlistIndex: currentRawIndex,
              );
          if (track != null) {
            tracks.add(track);
          }
        }
      }

      nextUri = _nextSpotifyUri(data['next']);
    }

    return tracks;
  }
}
