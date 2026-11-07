import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:veil/src/features/native_player/models/resolved_stream.dart';
import 'package:veil/src/features/native_player/repository/moviebox_stream_resolver.dart';

void main() {
  for (final originalLanguage in ['ml', 'en']) {
    test(
      'explicit Malayalam edition is preferred only for Malayalam originals ($originalLanguage)',
      () async {
        final fixture = _Fixture(
          explicitMalayalam: true,
          originalLanguage: originalLanguage,
        );
        final resolver = fixture.resolver();
        await resolver.resolve(
          Uri.parse('https://cinesrc.st/embed/movie/1069945'),
        );
        expect(
          fixture.requests.last.url.queryParameters['subjectId'],
          originalLanguage == 'ml'
              ? '4906097375430804936'
              : _Fixture.originalId,
        );
        await resolver.dispose();
      },
    );
  }
  test(
    'selects original movie instead of first Hindi result and hands off MP4 headers',
    () async {
      final fixture = _Fixture();
      final resolver = fixture.resolver();
      final stream = await resolver.resolve(
        Uri.parse('https://cinesrc.st/embed/movie/1069945'),
      );
      expect(stream.format, NativeStreamFormat.mp4);
      expect(stream.provider, 'moviebox');
      expect(stream.url.path, '/480.mp4');
      expect(stream.qualities.map((q) => q.height), [360, 480, 1080]);
      expect(stream.headers.keys, unorderedEquals(['User-Agent', 'Referer']));
      expect(stream.masterUrl, isNull);
      final play = fixture.requests.singleWhere(
        (r) => r.url.path.endsWith('/subject/play'),
      );
      expect(play.url.queryParameters['subjectId'], _Fixture.originalId);
      expect(play.url.queryParameters['se'], '0');
      expect(play.url.queryParameters['ep'], '0');
      expect(play.headers.containsKey('authorization'), isFalse);
      expect(Uri.parse(stream.headers['Referer']!).host, 'player.example');
      await resolver.dispose();
    },
  );

  test(
    'series suffixes match canonical title and exact episode is requested',
    () async {
      final fixture = _Fixture(tv: true);
      final resolver = fixture.resolver();
      await resolver.resolve(
        Uri.parse('https://cinesrc.st/embed/tv/228658?s=2&e=3'),
      );
      final play = fixture.requests.singleWhere(
        (r) => r.url.path.endsWith('/subject/play'),
      );
      expect(play.url.queryParameters['subjectId'], _Fixture.originalId);
      expect(play.url.queryParameters['se'], '2');
      expect(play.url.queryParameters['ep'], '3');
      await resolver.dispose();
    },
  );

  test(
    'dub-only search resolves original edition rather than using a subtitle edition',
    () async {
      final fixture = _Fixture(dubOnly: true);
      final resolver = fixture.resolver();
      await resolver.resolve(
        Uri.parse('https://cinesrc.st/embed/movie/1069945'),
      );
      final details = fixture.requests
          .where((r) => r.url.path.endsWith('/detail'))
          .toList();
      expect(details.map((r) => r.url.queryParameters['detailPath']), [
        'title-hindi',
        'title-original',
      ]);
      expect(
        fixture.requests.last.url.queryParameters['subjectId'],
        _Fixture.originalId,
      );
      await resolver.dispose();
    },
  );

  test('wrong year is rejected instead of playing a namesake', () async {
    final fixture = _Fixture();
    final resolver = MovieBoxStreamResolver(
      title: fixture.title,
      year: 1979,
      client: fixture.client,
    );
    await expectLater(
      resolver.resolve(Uri.parse('https://cinesrc.st/embed/movie/1')),
      throwsA(isA<StreamResolutionException>()),
    );
    expect(
      fixture.requests.any((r) => r.url.path.endsWith('/subject/play')),
      isFalse,
    );
    await resolver.dispose();
  });

  test(
    'unavailable TV episode never falls back to movie coordinates',
    () async {
      final fixture = _Fixture(tv: true);
      final resolver = fixture.resolver();
      await expectLater(
        resolver.resolve(
          Uri.parse('https://cinesrc.st/embed/tv/228658?s=2&e=99'),
        ),
        throwsA(
          isA<StreamResolutionException>().having(
            (e) => e.message,
            'message',
            contains('season and episode'),
          ),
        ),
      );
      expect(
        fixture.requests.any((r) => r.url.path.endsWith('/subject/play')),
        isFalse,
      );
      await resolver.dispose();
    },
  );

  test(
    'failed TV source makes one exact play request and does not fallback',
    () async {
      final fixture = _Fixture(tv: true, hasResource: false);
      final resolver = fixture.resolver();
      await expectLater(
        resolver.resolve(
          Uri.parse('https://cinesrc.st/embed/tv/228658?s=1&e=2'),
        ),
        throwsA(isA<StreamResolutionException>()),
      );
      final plays = fixture.requests
          .where((r) => r.url.path.endsWith('/subject/play'))
          .toList();
      expect(plays, hasLength(1));
      expect(plays.single.url.queryParameters['ep'], '2');
      await resolver.dispose();
    },
  );

  test(
    'rejects private player domains and never sends guest token to discovered host',
    () async {
      final fixture = _Fixture(domain: 'https://127.0.0.1');
      final resolver = fixture.resolver();
      await expectLater(
        resolver.resolve(Uri.parse('https://cinesrc.st/embed/movie/1')),
        throwsA(isA<StreamResolutionException>()),
      );
      expect(
        fixture.requests.every((r) => r.url.host == 'h5-api.aoneroom.com'),
        isTrue,
      );
      await resolver.dispose();
    },
  );

  test('title matching does not confuse movies, shows and season suffixes', () {
    expect(
      movieBoxTitleMatches(
        {
          'title': 'Kerala Crime Files [Hindi] S1-S2',
          'releaseDate': '2023-06-23',
          'subjectType': 2,
        },
        title: 'Kerala Crime Files',
        year: 2023,
        isTv: true,
      ),
      isTrue,
    );
    expect(
      movieBoxTitleMatches(
        {'title': 'Movie S1', 'releaseDate': '2024-01-01', 'subjectType': 1},
        title: 'Movie',
        year: 2024,
        isTv: false,
      ),
      isFalse,
    );
    expect(
      movieBoxTitleMatches(
        {'title': 'Marco', 'releaseDate': '2024-01-01', 'subjectType': 2},
        title: 'Marco',
        year: 2024,
        isTv: false,
      ),
      isFalse,
    );
  });
}

class _Fixture {
  _Fixture({
    this.tv = false,
    this.dubOnly = false,
    this.hasResource = true,
    this.domain = 'https://player.example/',
    this.explicitMalayalam = false,
    this.originalLanguage = 'ml',
  });
  static const originalId = '1598882903289645752';
  final bool tv;
  final bool dubOnly;
  final bool hasResource;
  final String domain;
  final bool explicitMalayalam;
  final String originalLanguage;
  final requests = <http.Request>[];
  String get title => tv ? 'Kerala Crime Files' : 'Manjummel Boys';
  int get year => tv ? 2023 : 2024;
  Map<String, dynamic> subject(bool dub) => {
    'subjectId': dub ? '3707196351839699808' : originalId,
    'title': '$title${dub ? ' [Hindi]' : ''}${tv ? ' S1-S2' : ''}',
    'releaseDate': '$year-02-22',
    'subjectType': tv ? 2 : 1,
    'detailPath': dub ? 'title-hindi' : 'title-original',
    'dubs': [
      {
        'subjectId': originalId,
        'original': true,
        'type': 0,
        'lanCode': originalLanguage,
        'detailPath': 'title-original',
      },
      if (explicitMalayalam)
        {
          'subjectId': '4906097375430804936',
          'original': false,
          'type': 0,
          'lanCode': 'ml',
          'detailPath': 'title-ml',
        },
      {
        'subjectId': 'subtitles',
        'original': false,
        'type': 1,
        'lanCode': 'ar',
        'detailPath': 'title-subs',
      },
    ],
  };
  late final client = MockClient((request) async {
    requests.add(request);
    dynamic data;
    final headers = <String, String>{'content-type': 'application/json'};
    if (request.url.path.endsWith('/home')) {
      headers['x-user'] = '{"token":"test-guest"}';
      data = {};
    } else if (request.url.path.endsWith('/subject/search')) {
      expect(request.headers['authorization'], 'Bearer test-guest');
      data = {
        'items': [subject(true), if (!dubOnly) subject(false)],
        'pager': {'hasMore': false},
      };
    } else if (request.url.path.endsWith('/detail')) {
      data = {
        'subject': request.url.queryParameters['detailPath'] == 'title-ml'
            ? {
                ...subject(false),
                'subjectId': '4906097375430804936',
                'detailPath': 'title-ml',
              }
            : subject(
                request.url.queryParameters['detailPath'] == 'title-hindi',
              ),
        'resource': {
          'seasons': [
            {'se': 1, 'maxEp': 6},
            {'se': 2, 'maxEp': 6},
          ],
        },
      };
    } else if (request.url.path.endsWith('/get-domain')) {
      data = domain;
    } else if (request.url.path.endsWith('/subject/play')) {
      data = {
        'hasResource': hasResource,
        'limited': false,
        'streams': [
          for (final height in [1080, 360, 480])
            {
              'url': 'https://cdn.example/$height.mp4',
              'format': 'MP4',
              'resolutions': '$height',
              'codecName': 'h264',
            },
        ],
      };
    } else {
      throw StateError('Unexpected request');
    }
    return http.Response(
      jsonEncode({'code': 0, 'data': data}),
      200,
      headers: headers,
    );
  });
  MovieBoxStreamResolver resolver() =>
      MovieBoxStreamResolver(title: title, year: year, client: client);
}
