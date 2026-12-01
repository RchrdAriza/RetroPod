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
      final String body = await response.transform(utf8.decoder).join();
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
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<List<SpotifyPlaylist>> fetchUserPlaylists({
    required String accessToken,
  }) async {
    final Uri uri = Uri.parse('$_baseUrl/me/playlists?limit=50');
    final SpotifyHttpResponse response = await _httpGet(
      uri,
      _authHeaders(accessToken),
    );
    final Map<String, dynamic> data = _decodeResponse(response);
    final List<dynamic> rawItems =
        (data['items'] as List<dynamic>?) ?? const [];

    final List<SpotifyPlaylist> playlists = [
      SpotifyPlaylist.likedSongs(),
    ];

    for (final dynamic item in rawItems) {
      if (item is Map<String, dynamic>) {
        final SpotifyPlaylist playlist = SpotifyPlaylist.fromSpotifyJson(item);
        if (playlist.id.isNotEmpty) {
          playlists.add(playlist);
        }
      }
    }

    return playlists;
  }

  Future<List<SpotifyTrackItem>> fetchPlaylistTracks({
    required String accessToken,
    required String playlistId,
  }) async {
    final bool isLiked = playlistId == SpotifyPlaylist.likedSongsId;
    final Uri primaryUri = isLiked
        ? Uri.parse('$_baseUrl/me/tracks?limit=50')
        : Uri.parse(
            '$_baseUrl/playlists/$playlistId/items'
            '?limit=100&additional_types=track',
          );

    SpotifyHttpResponse response = await _httpGet(
      primaryUri,
      _authHeaders(accessToken),
    );

    if (!isLiked && response.statusCode == 404) {
      final Uri fallbackUri = Uri.parse(
        '$_baseUrl/playlists/$playlistId/tracks'
        '?limit=100&additional_types=track',
      );
      response = await _httpGet(fallbackUri, _authHeaders(accessToken));
    }

    final Map<String, dynamic> data = _decodeResponse(response);
    final List<dynamic> rawItems =
        (data['items'] as List<dynamic>?) ?? const [];

    final List<SpotifyTrackItem> tracks = [];
    for (final dynamic entry in rawItems) {
      if (entry is Map<String, dynamic>) {
        final SpotifyTrackItem? track = SpotifyTrackItem.fromPlaylistEntryJson(
          entry,
        );
        if (track != null) {
          tracks.add(track);
        }
      }
    }

    return tracks;
  }
}
