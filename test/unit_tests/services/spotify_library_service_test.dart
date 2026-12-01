import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:retropod/core/models/spotify_models.dart';
import 'package:retropod/core/services/spotify_library_service.dart';

void main() {
  group('SpotifyLibraryService', () {
    test('fetchUserPlaylists parses Feb 2026 items schema and prepends Liked',
        () async {
      final service = SpotifyLibraryService(
        httpGet: (url, headers) async {
          expect(url.path, '/v1/me/playlists');
          expect(headers['Authorization'], 'Bearer test-token');
          return SpotifyHttpResponse(
            statusCode: 200,
            body: jsonEncode({
              'items': [
                {
                  'id': 'pl1',
                  'name': 'Roadtrip Mix',
                  'uri': 'spotify:playlist:pl1',
                  'items': {'total': 24},
                  'images': [
                    {'url': 'https://i.scdn.co/image/pl1'},
                  ],
                },
                {
                  'id': 'pl2',
                  'name': 'Legacy Schema',
                  'uri': 'spotify:playlist:pl2',
                  'tracks': {'total': 10},
                },
              ],
            }),
          );
        },
      );

      final playlists = await service.fetchUserPlaylists(
        accessToken: 'test-token',
      );

      expect(playlists.length, 3);
      expect(playlists[0].id, SpotifyPlaylist.likedSongsId);
      expect(playlists[0].isLikedSongs, isTrue);
      expect(playlists[1].name, 'Roadtrip Mix');
      expect(playlists[1].trackCount, 24);
      expect(playlists[2].name, 'Legacy Schema');
      expect(playlists[2].trackCount, 10);
    });

    test('fetchPlaylistTracks parses Feb 2026 item wrapper and skips local',
        () async {
      final service = SpotifyLibraryService(
        httpGet: (url, headers) async {
          expect(url.path, '/v1/playlists/pl1/items');
          return SpotifyHttpResponse(
            statusCode: 200,
            body: jsonEncode({
              'items': [
                {
                  'is_local': false,
                  'item': {
                    'id': 'tr1',
                    'name': 'Midnight City',
                    'type': 'track',
                    'uri': 'spotify:track:tr1',
                    'duration_ms': 243000,
                    'artists': [
                      {'name': 'M83'},
                    ],
                    'album': {
                      'name': 'Hurry Up',
                      'images': [
                        {'url': 'https://i.scdn.co/image/tr1'},
                      ],
                    },
                  },
                },
                {
                  'is_local': true,
                  'item': {
                    'id': 'local1',
                    'name': 'Local File',
                    'uri': 'spotify:local:file',
                  },
                },
              ],
            }),
          );
        },
      );

      final tracks = await service.fetchPlaylistTracks(
        accessToken: 'test-token',
        playlistId: 'pl1',
      );

      expect(tracks.length, 1);
      expect(tracks.first.name, 'Midnight City');
      expect(tracks.first.artistName, 'M83');
      expect(tracks.first.uri, 'spotify:track:tr1');
    });

    test('fetchPlaylistTracks queries me/tracks for liked songs', () async {
      final service = SpotifyLibraryService(
        httpGet: (url, headers) async {
          expect(url.path, '/v1/me/tracks');
          return SpotifyHttpResponse(
            statusCode: 200,
            body: jsonEncode({
              'items': [
                {
                  'track': {
                    'id': 'liked1',
                    'name': 'Blinding Lights',
                    'type': 'track',
                    'uri': 'spotify:track:liked1',
                    'duration_ms': 200000,
                    'artists': [
                      {'name': 'The Weeknd'},
                    ],
                    'album': {'name': 'After Hours'},
                  },
                },
              ],
            }),
          );
        },
      );

      final tracks = await service.fetchPlaylistTracks(
        accessToken: 'test-token',
        playlistId: SpotifyPlaylist.likedSongsId,
      );

      expect(tracks.length, 1);
      expect(tracks.first.name, 'Blinding Lights');
      expect(tracks.first.artistName, 'The Weeknd');
    });

    test('throws SpotifyAuthExpiredException on 401', () async {
      final service = SpotifyLibraryService(
        httpGet: (url, headers) async =>
            const SpotifyHttpResponse(statusCode: 401, body: 'Unauthorized'),
      );

      await expectLater(
        service.fetchUserPlaylists(accessToken: 'expired'),
        throwsA(isA<SpotifyAuthExpiredException>()),
      );
    });
  });
}
