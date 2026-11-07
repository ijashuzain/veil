import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:veil/src/features/detail/utils/playback_entry_url.dart';
import 'package:veil/src/features/embeded_player/utils/playback_target.dart';
import 'package:veil/src/shared/models/content_item.dart';
import 'package:veil/src/shared/models/playback_request.dart';

void main() {
  for (final server in [
    PlaybackServer.nine,
    PlaybackServer.ten,
    PlaybackServer.eleven,
  ]) {
    test('$server uses native movie and episode targets', () {
      for (final item in [_movie, _tv]) {
        final target = playbackTargetFor(
          PlaybackRequest(item: item, server: server, season: 2, episode: 3),
          isWeb: false,
        )!;
        expect(target.nativePlayback, isTrue);
        expect(target.externalOnWeb, isFalse);
        expect(target.fallbackUrls, isEmpty);
      }
    });
  }
  test('Player 4 is native and preserves existing persisted identities', () {
    final target = playbackTargetFor(
      const PlaybackRequest(
        item: _tv,
        server: PlaybackServer.eight,
        season: 2,
        episode: 3,
      ),
      isWeb: false,
    )!;
    expect(target.nativePlayback, isTrue);
    expect(target.url.queryParameters, {'s': '2', 'e': '3'});
    expect(PlaybackServer.eight.index, 7);
    expect(PlaybackServer.four.name, 'four');
  });
  test('Player 3 uses native mobile identity and embedded web episode', () {
    const request = PlaybackRequest(
      item: _tv,
      server: PlaybackServer.seven,
      season: 2,
      episode: 3,
    );
    final mobile = playbackTargetFor(request, isWeb: false)!;
    expect(mobile.nativePlayback, isTrue);
    expect(mobile.url.toString(), 'https://cinesrc.st/embed/tv/94997?s=2&e=3');
    final web = playbackTargetFor(request, isWeb: true)!;
    expect(web.nativePlayback, isFalse);
    expect(web.forceEmbedded, isTrue);
    expect(web.externalOnWeb, isFalse);
    expect(web.url.toString(), 'https://vidrock.net/tv/94997/2/3');
    expect(
      playbackTargetFor(
        const PlaybackRequest(item: _movie, server: PlaybackServer.seven),
        isWeb: true,
      )!.url.toString(),
      'https://vidrock.net/movie/1284041',
    );
    expect(PlaybackServer.values.take(6).map((s) => s.name), [
      'one',
      'two',
      'three',
      'four',
      'five',
      'six',
    ]);
  });

  test('playback request clamps season and episode', () {
    const request = PlaybackRequest(
      item: _tv,
      server: PlaybackServer.two,
      season: 0,
      episode: -2,
    );

    expect(request.safeSeason, 1);
    expect(request.safeEpisode, 1);
  });

  test('cinejoy uses TMDB movie and episode paths', () {
    expect(
      cinejoyPlaybackUrl(tmdbId: 1284041, contentType: 'Movie').toString(),
      'https://cinejoy.pk/watch/movie/1284041',
    );
    expect(
      cinejoyPlaybackUrl(
        tmdbId: 94997,
        contentType: 'TV Show',
        season: 0,
        episode: -2,
      ).toString(),
      'https://cinejoy.pk/watch/tv/94997/1/1',
    );
    expect(cinejoyPlaybackUrl(tmdbId: 0, contentType: 'Movie'), isNull);
  });

  test('server one keeps Vidsrc target policy', () {
    final target = playbackTargetFor(
      const PlaybackRequest(
        item: _tv,
        server: PlaybackServer.one,
        season: 2,
        episode: 3,
      ),
    )!;

    expect(target.url.toString(), 'https://vsembed.ru/embed/tv/94997/2/3');
    expect(target.fallbackUrls, isEmpty);
    expect(target.forceEmbedded, isTrue);
    expect(target.loadAsPage, isTrue);
    expect(target.externalOnWeb, isFalse);
  });

  test('server two target is top-level native and external on web', () {
    final target = playbackTargetFor(
      const PlaybackRequest(item: _movie, server: PlaybackServer.two),
    )!;

    expect(target.url.toString(), 'https://cinejoy.pk/watch/movie/1284041');
    expect(target.loadAsPage, isTrue);
    expect(target.externalOnWeb, isTrue);
    expect(target.fallbackUrls, isEmpty);
    expect(target.forceEmbedded, isFalse);
  });

  test('server three keeps Cinesrc policy and selected episode', () {
    final target = playbackTargetFor(
      const PlaybackRequest(
        item: _tv,
        server: PlaybackServer.three,
        season: 2,
        episode: 3,
      ),
    )!;

    expect(target.url.toString(), 'https://cinesrc.st/embed/tv/94997?s=2&e=3');
    expect(target.fallbackUrls, isEmpty);
    expect(target.forceEmbedded, isTrue);
    expect(target.loadAsPage, isFalse);
    expect(target.externalOnWeb, isFalse);
  });

  test('server four keeps VidLink target policy', () {
    final target = playbackTargetFor(
      const PlaybackRequest(
        item: _tv,
        server: PlaybackServer.four,
        season: 2,
        episode: 3,
      ),
    )!;

    expect(
      target.url.toString(),
      'https://vidlink.pro/tv/94997/2/3?player=jw&primaryColor=FFFFFF&secondaryColor=253034&iconColor=FFFFFF',
    );
    expect(target.fallbackUrls, isEmpty);
    expect(target.forceEmbedded, isTrue);
    expect(target.loadAsPage, isTrue);
    expect(target.externalOnWeb, isFalse);
  });

  test('targets return null when required ids are unavailable', () {
    for (final server in PlaybackServer.values) {
      expect(
        playbackTargetFor(PlaybackRequest(item: _missingIds, server: server)),
        isNull,
      );
    }
  });

  test('server five is an isolated native target with selected episode', () {
    final target = playbackTargetFor(
      const PlaybackRequest(
        item: _tv,
        server: PlaybackServer.five,
        season: 2,
        episode: 3,
      ),
    )!;
    expect(target.url.toString(), 'https://cinesrc.st/embed/tv/94997?s=2&e=3');
    expect(target.nativePlayback, isTrue);
    expect(target.loadAsPage, isTrue);
    for (final server in [
      PlaybackServer.one,
      PlaybackServer.two,
      PlaybackServer.three,
      PlaybackServer.four,
    ]) {
      expect(
        playbackTargetFor(
          PlaybackRequest(item: _tv, server: server),
        )!.nativePlayback,
        isFalse,
      );
    }
    expect(PlaybackServer.values.take(4).map((server) => server.name), [
      'one',
      'two',
      'three',
      'four',
    ]);
  });

  test('server six is native without altering existing server identities', () {
    final target = playbackTargetFor(
      const PlaybackRequest(
        item: _tv,
        server: PlaybackServer.six,
        season: 2,
        episode: 3,
      ),
    )!;
    expect(target.nativePlayback, isTrue);
    expect(target.url.queryParameters, {'s': '2', 'e': '3'});
    expect(PlaybackServer.six.name, 'six');
  });
}

const _movie = ContentItem(
  id: 'movie-1284041',
  title: 'Movie',
  subtitle: '',
  year: 2026,
  genre: 'Drama',
  type: 'Movie',
  rating: 8,
  palette: [Colors.black, Colors.red],
  glyph: Icons.movie_rounded,
  description: 'Movie fixture',
  remoteId: 1284041,
  imdbId: 'tt1234567',
);

const _tv = ContentItem(
  id: 'tv-94997',
  title: 'TV Show',
  subtitle: '',
  year: 2026,
  genre: 'Drama',
  type: 'TV Show',
  rating: 8,
  palette: [Colors.black, Colors.red],
  glyph: Icons.live_tv_rounded,
  description: 'TV fixture',
  remoteId: 94997,
  imdbId: 'tt7654321',
);

const _missingIds = ContentItem(
  id: 'missing',
  title: 'Missing',
  subtitle: '',
  year: 2026,
  genre: 'Drama',
  type: 'Movie',
  rating: 0,
  palette: [Colors.black, Colors.red],
  glyph: Icons.movie_rounded,
  description: 'Missing ID fixture',
  remoteId: 0,
);
