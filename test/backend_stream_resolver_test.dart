import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:veil/src/features/native_player/models/resolved_stream.dart';
import 'package:veil/src/features/native_player/repository/web_stream_resolver.dart';

void main() {
  final entry = Uri.parse('https://cinesrc.st/embed/tv/322430?s=1&e=1');
  final sessionUrl =
      '${WebStreamResolver.baseUrl}/session/session-id/resource-id';
  http.Response session({String provider = 'vidrock', String? url}) =>
      http.Response(
        jsonEncode({
          'url': url ?? sessionUrl,
          'provider': provider,
          'format': 'hls',
        }),
        200,
      );

  test(
    'Player 3 uses authenticated backend and preserves episode/provider',
    () async {
      final resolver = WebStreamResolver(
        provider: 'vidrock',
        accessToken: () => 'test-token',
      client: MockClient((request) async {
        if (request.method == 'GET') {
          return http.Response('#EXTM3U\n#EXTINF:5,\nsegment-token\n', 200);
        }
          expect(request.headers['Authorization'], 'Bearer test-token');
          expect(jsonDecode(request.body), {
            'provider': 'vidrock',
            'type': 'tv',
            'id': 322430,
            'season': 1,
            'episode': 1,
          });
          return session();
        }),
      );
      final result = await resolver.resolve(entry);
      expect(result.provider, 'vidrock');
      expect(result.url.toString(), sessionUrl);
      expect(result.headers, isEmpty);
      await resolver.dispose();
    },
  );

  test('rejects unauthenticated requests before calling backend', () async {
    final resolver = WebStreamResolver(
      provider: 'vidrock',
      accessToken: () => null,
      client: MockClient((_) async => throw StateError('Must not request')),
    );
    await expectLater(
      resolver.resolve(entry),
      throwsA(isA<StreamResolutionException>()),
    );
    await resolver.dispose();
  });

  test('rejects wrong provider and external session URLs', () async {
    for (final response in [
      session(provider: 'cinesrc'),
      session(url: 'https://other.example/session/a/b'),
    ]) {
      final resolver = WebStreamResolver(
        provider: 'vidrock',
        accessToken: () => 'test-token',
        client: MockClient((_) async => response),
      );
      await expectLater(
        resolver.resolve(entry),
        throwsA(isA<StreamResolutionException>()),
      );
      await resolver.dispose();
    }
  });

  test(
    'late backend response after cancellation releases its session',
    () async {
      final response = Completer<http.Response>();
      final started = Completer<void>();
      final released = <ResolvedStream>[];
      final resolver = WebStreamResolver(
        provider: 'vidrock',
        accessToken: () => 'test-token',
        client: MockClient((_) {
          started.complete();
          return response.future;
        }),
        releaseSession: (stream) async => released.add(stream),
      );
      final pending = resolver.resolve(entry);
      final assertion = expectLater(
        pending,
        throwsA(isA<StreamResolutionException>()),
      );
      await started.future;
      await resolver.dispose();
      response.complete(session());
      await assertion;
      expect(released.single.url.toString(), sessionUrl);
    },
  );
}
