enum SpotifyRepeatMode {
  off(0),
  track(1),
  context(2);

  final int sdkValue;

  const SpotifyRepeatMode(this.sdkValue);
}

class SpotifyTrackInfo {
  final String name;
  final String uri;
  final int duration;
  final String? artistName;
  final String? albumName;
  final String? imageUriRaw;

  const SpotifyTrackInfo({
    required this.name,
    required this.uri,
    required this.duration,
    this.artistName,
    this.albumName,
    this.imageUriRaw,
  });

  factory SpotifyTrackInfo.fromChannelMap(Map<Object?, Object?> map) {
    return SpotifyTrackInfo(
      name: (map['name'] as String?) ?? '',
      uri: (map['uri'] as String?) ?? '',
      duration: (map['duration'] as int?) ?? 0,
      artistName: map['artistName'] as String?,
      albumName: map['albumName'] as String?,
      imageUriRaw: map['imageUriRaw'] as String?,
    );
  }
}

class SpotifyPlayerState {
  final bool isPaused;
  final int playbackPosition;
  final bool isShuffling;
  final int repeatMode;
  final SpotifyTrackInfo? track;

  const SpotifyPlayerState({
    required this.isPaused,
    required this.playbackPosition,
    required this.isShuffling,
    required this.repeatMode,
    this.track,
  });

  factory SpotifyPlayerState.fromChannelMap(Map<Object?, Object?> map) {
    final Object? rawTrack = map['track'];
    return SpotifyPlayerState(
      isPaused: (map['isPaused'] as bool?) ?? true,
      playbackPosition: (map['playbackPosition'] as int?) ?? 0,
      isShuffling: (map['isShuffling'] as bool?) ?? false,
      repeatMode: (map['repeatMode'] as int?) ?? 0,
      track: rawTrack is Map<Object?, Object?>
          ? SpotifyTrackInfo.fromChannelMap(rawTrack)
          : null,
    );
  }
}

class SpotifyPlaylist {
  static const String likedSongsId = '__liked_songs__';

  final String id;
  final String name;
  final String uri;
  final int trackCount;
  final String? imageUrl;
  final bool isLikedSongs;

  const SpotifyPlaylist({
    required this.id,
    required this.name,
    required this.uri,
    required this.trackCount,
    this.imageUrl,
    this.isLikedSongs = false,
  });

  factory SpotifyPlaylist.likedSongs({int trackCount = 0}) {
    return SpotifyPlaylist(
      id: likedSongsId,
      name: 'Liked Songs',
      uri: '',
      trackCount: trackCount,
      isLikedSongs: true,
    );
  }

  factory SpotifyPlaylist.fromSpotifyJson(Map<String, dynamic> json) {
    final Map<String, dynamic>? itemsMap =
        json['items'] as Map<String, dynamic>?;
    final Map<String, dynamic>? tracksMap =
        json['tracks'] as Map<String, dynamic>?;
    final int count =
        (itemsMap?['total'] as int?) ?? (tracksMap?['total'] as int?) ?? 0;

    final List<dynamic>? images = json['images'] as List<dynamic>?;
    String? imageUrl;
    if (images != null && images.isNotEmpty) {
      final Map<String, dynamic>? firstImage =
          images.first as Map<String, dynamic>?;
      imageUrl = firstImage?['url'] as String?;
    }

    return SpotifyPlaylist(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      uri: (json['uri'] as String?) ?? '',
      trackCount: count,
      imageUrl: imageUrl,
    );
  }

  factory SpotifyPlaylist.fromJson(Map<String, dynamic> json) {
    return SpotifyPlaylist(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      uri: (json['uri'] as String?) ?? '',
      trackCount: (json['trackCount'] as int?) ?? 0,
      imageUrl: json['imageUrl'] as String?,
      isLikedSongs: (json['isLikedSongs'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'uri': uri,
      'trackCount': trackCount,
      'imageUrl': imageUrl,
      'isLikedSongs': isLikedSongs,
    };
  }
}

class SpotifyTrackItem {
  final String id;
  final String name;
  final String artistName;
  final String albumName;
  final String uri;
  final int durationMs;
  final int playlistIndex;
  final String? imageUrl;

  const SpotifyTrackItem({
    required this.id,
    required this.name,
    required this.artistName,
    required this.albumName,
    required this.uri,
    required this.durationMs,
    this.playlistIndex = 0,
    this.imageUrl,
  });

  static SpotifyTrackItem? fromPlaylistEntryJson(
    Map<String, dynamic> entry, {
    int playlistIndex = 0,
  }) {
    if (entry['is_local'] == true) {
      return null;
    }

    final Map<String, dynamic>? payload =
        (entry['item'] as Map<String, dynamic>?) ??
        (entry['track'] as Map<String, dynamic>?);
    if (payload == null) {
      return null;
    }

    final String? type = payload['type'] as String?;
    if (type != null && type != 'track') {
      return null;
    }

    final String uri = (payload['uri'] as String?) ?? '';
    if (uri.isEmpty) {
      return null;
    }

    final List<dynamic>? artists = payload['artists'] as List<dynamic>?;
    final String artistName = (artists != null && artists.isNotEmpty)
        ? artists
              .map(
                (dynamic a) =>
                    ((a as Map<String, dynamic>)['name'] as String?) ?? '',
              )
              .where((String name) => name.isNotEmpty)
              .join(', ')
        : '';

    final Map<String, dynamic>? album =
        payload['album'] as Map<String, dynamic>?;
    final String albumName = (album?['name'] as String?) ?? '';

    final List<dynamic>? images = album?['images'] as List<dynamic>?;
    String? imageUrl;
    if (images != null && images.isNotEmpty) {
      final Map<String, dynamic>? firstImage =
          images.first as Map<String, dynamic>?;
      imageUrl = firstImage?['url'] as String?;
    }

    return SpotifyTrackItem(
      id: (payload['id'] as String?) ?? uri,
      name: (payload['name'] as String?) ?? '',
      artistName: artistName,
      albumName: albumName,
      uri: uri,
      durationMs: (payload['duration_ms'] as int?) ?? 0,
      playlistIndex: playlistIndex,
      imageUrl: imageUrl,
    );
  }

  factory SpotifyTrackItem.fromJson(Map<String, dynamic> json) {
    return SpotifyTrackItem(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      artistName: (json['artistName'] as String?) ?? '',
      albumName: (json['albumName'] as String?) ?? '',
      uri: (json['uri'] as String?) ?? '',
      durationMs: (json['durationMs'] as int?) ?? 0,
      playlistIndex: (json['playlistIndex'] as int?) ?? 0,
      imageUrl: json['imageUrl'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'artistName': artistName,
      'albumName': albumName,
      'uri': uri,
      'durationMs': durationMs,
      'playlistIndex': playlistIndex,
      'imageUrl': imageUrl,
    };
  }
}
