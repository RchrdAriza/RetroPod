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

    test(
      'fetchPlaylistTracks parses Feb 2026 item wrapper and preserves index',
      () async {
        final service = SpotifyLibraryService(
          httpGet: (url, headers) async {
            expect(url.path, '/v1/playlists/pl1/items');
            return SpotifyHttpResponse(
              statusCode: 200,
              body: jsonEncode({
                'items': [
                  {
                    'is_local': true,
                    'item': {
                      'id': 'local1',
                      'name': 'Local File',
                      'uri': 'spotify:local:file',
                    },
                  },
                  {
                    'is_local': false,
                    'item': {
                      'id': 'ep1',
                      'name': 'Podcast Episode',
                      'type': 'episode',
                      'uri': 'spotify:episode:ep1',
                    },
                  },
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
        expect(tracks.first.playlistIndex, 2);
      },
    );

    test(
      'fetchPlaylistTracks falls back to tracks endpoint on 404 and paginates',
      () async {
        final List<String> requestedPaths = [];
        final service = SpotifyLibraryService(
          httpGet: (url, headers) async {
            requestedPaths.add(url.toString());
            if (url.path == '/v1/playlists/pl1/items') {
              return const SpotifyHttpResponse(
                statusCode: 404,
                body: 'Not Found',
              );
            }
            if (url.path == '/v1/playlists/pl1/tracks' &&
                !url.query.contains('offset=1')) {
              return SpotifyHttpResponse(
                statusCode: 200,
                body: jsonEncode({
                  'items': [
                    {
                      'track': {
                        'id': 't1',
                        'name': 'First',
                        'type': 'track',
                        'uri': 'spotify:track:t1',
                        'duration_ms': 1000,
                        'artists': [
                          {'name': 'Artist 1'},
                        ],
                      },
                    },
                  ],
                  'next':
                      'https://api.spotify.com/v1/playlists/pl1/tracks?offset=1',
                }),
              );
            }
            return SpotifyHttpResponse(
              statusCode: 200,
              body: jsonEncode({
                'items': [
                  {
                    'track': {
                      'id': 't2',
                      'name': 'Second',
                      'type': 'track',
                      'uri': 'spotify:track:t2',
                      'duration_ms': 2000,
                      'artists': [
                        {'name': 'Artist 2'},
                      ],
                    },
                  },
                ],
                'next': 'https://evil.example.com/should-be-ignored',
              }),
            );
          },
        );

        final tracks = await service.fetchPlaylistTracks(
          accessToken: 'test-token',
          playlistId: 'pl1',
        );

        expect(requestedPaths.length, 3);
        expect(tracks.length, 2);
        expect(tracks[0].playlistIndex, 0);
        expect(tracks[1].playlistIndex, 1);
      },
    );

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

    test('throws SpotifyApiException on non-401 HTTP errors', () async {
      final service = SpotifyLibraryService(
        httpGet: (url, headers) async =>
            const SpotifyHttpResponse(statusCode: 403, body: 'Forbidden'),
      );

      await expectLater(
        service.fetchUserPlaylists(accessToken: 'token'),
        throwsA(isA<SpotifyApiException>()),
      );
    });

    test('encodes playlistId and handles invalid JSON safely', () async {
      late Uri capturedUri;
      final service = SpotifyLibraryService(
        httpGet: (url, headers) async {
          capturedUri = url;
          return const SpotifyHttpResponse(statusCode: 200, body: 'not-json');
        },
      );

      await expectLater(
        service.fetchPlaylistTracks(
          accessToken: 'token',
          playlistId: 'bad/id?x=1',
        ),
        throwsA(isA<SpotifyApiException>()),
      );
      expect(capturedUri.path, '/v1/playlists/bad%2Fid%3Fx%3D1/items');
    });
  });
}
