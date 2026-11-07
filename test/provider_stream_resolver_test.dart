import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:veil/src/features/native_player/models/resolved_stream.dart';
import 'package:veil/src/features/native_player/repository/provider_stream_resolver.dart';
import 'package:veil/src/features/native_player/repository/cinesrc_stream_resolver.dart';
import 'package:veil/src/features/native_player/repository/vidzee_stream_resolver.dart';

void main() {
  test(
    'regional players preserve episode identity and use separate provider hosts',
    () {
      final identity = Uri.parse('https://cinesrc.st/embed/tv/228658?s=2&e=3');
      expect(nativeProviderEntry(identity, NativeProvider.moviebox), identity);
      expect(
        nativeProviderEntry(identity, NativeProvider.vidnest).toString(),
        'https://vidnest.fun/tv/228658/2/3',
      );
      expect(
        nativeProviderEntry(identity, NativeProvider.vidzee).toString(),
        'https://player.vidzee.wtf/embed/tv/228658/2/3',
      );
      expect(
        providerSessionHeaders(
          Uri.parse('https://player.vidzee.wtf/embed/tv/228658/2/3'),
          null,
        ),
        {
          'Origin': 'https://player.vidzee.wtf',
          'Referer': 'https://player.vidzee.wtf/',
        },
      );
      expect(
        providerSessionHeaders(Uri.parse('https://vidnest.fun/movie/1'), null),
        {'Origin': 'https://vidnest.fun', 'Referer': 'https://vidnest.fun/'},
      );
    },
  );
  test('VixSrc keeps movie and episode identity on its own domain', () {
    expect(
      nativeProviderEntry(
        Uri.parse('https://cinesrc.st/embed/movie/157336'),
        NativeProvider.vixsrc,
      ).toString(),
      'https://vixsrc.to/movie/157336',
    );
    expect(
      nativeProviderEntry(
        Uri.parse('https://cinesrc.st/embed/tv/123?s=2&e=3'),
        NativeProvider.vixsrc,
      ).toString(),
      'https://vixsrc.to/tv/123/2/3',
    );
  });
  test('VixSrc preserves source errors and disposes the resolver', () async {
    final source = _FailingResolver();
    final resolver = ProviderStreamResolver(
      providers: [NativeProvider.vixsrc],
      factory: (_) => source,
    );
    await expectLater(
      resolver.resolve(Uri.parse('https://cinesrc.st/embed/movie/157336')),
      throwsA(
        isA<StreamResolutionException>().having(
          (e) => e.message,
          'message',
          'unavailable',
        ),
      ),
    );
    expect(source.closed, isTrue);
  });
  test(
    'VidRock native handoff preserves browser origin and origin-only referer',
    () {
      expect(
        providerSessionHeaders(
          Uri.parse('https://vidrock.net/tv/322430/1/1'),
          null,
        ),
        {'Origin': 'https://vidrock.net', 'Referer': 'https://vidrock.net/'},
      );
      expect(
        providerSessionHeaders(
          Uri.parse('https://cinesrc.st/embed/movie/123'),
          'https://frame.example/',
        ),
        {'Referer': 'https://frame.example/'},
      );
    },
  );
  test('VidRock maps movie and TV identity to its own provider', () {
    expect(
      nativeProviderEntry(
        Uri.parse('https://cinesrc.st/embed/tv/322430?s=1&e=1'),
        NativeProvider.vidrock,
      ).toString(),
      'https://vidrock.net/tv/322430/1/1',
    );
    expect(
      nativeProviderEntry(
        Uri.parse('https://cinesrc.st/embed/movie/123'),
        NativeProvider.vidrock,
      ).toString(),
      'https://vidrock.net/movie/123',
    );
  });

  test('separate native providers keep episode identity', () {
    final identity = Uri.parse('https://cinesrc.st/embed/tv/94605?s=2&e=3');
    expect(
      nativeProviderEntry(identity, NativeProvider.vidsrc).toString(),
      'https://vsembed.ru/embed/tv/94605/2/3',
    );
    expect(nativeProviderEntry(identity, NativeProvider.cinesrc), identity);
  });
  test(
    'failed provider is disposed and never switches to another provider',
    () async {
      final used = <NativeProvider>[];
      final failing = _FailingResolver();
      final resolver = ProviderStreamResolver(
        providers: [NativeProvider.vidsrc],
        factory: (provider) {
          used.add(provider);
          return failing;
        },
      );
      await expectLater(
        resolver.resolve(Uri.parse('https://cinesrc.st/embed/movie/123')),
        throwsA(isA<StreamResolutionException>()),
      );
      expect(used, [NativeProvider.vidsrc]);
      expect(failing.closed, isTrue);
    },
  );
  test(
    'Vidzee rejects a successful HTTP response containing invalid HLS',
    () async {
      final resolver = VidzeeStreamResolver(
        client: MockClient((request) async {
          if (request.url.path == '/resolve') {
            return http.Response(
              '{"success":true,"sources":[{"url":"https://api.vz.raphsm4.dev/proxy?url=x"}]}',
              200,
            );
          }
          return http.Response('https://proxy.test/not-a-playlist', 200);
        }),
      );
      await expectLater(
        resolver.resolve(Uri.parse('https://cinesrc.st/embed/movie/123')),
        throwsA(isA<StreamResolutionException>()),
      );
      await resolver.dispose();
    },
  );
}

class _FailingResolver implements StreamResolver {
  bool closed = false;
  @override
  Future<ResolvedStream> resolve(Uri url) async =>
      throw const StreamResolutionException('unavailable');
  @override
  Future<void> dispose() async {
    closed = true;
  }
}
