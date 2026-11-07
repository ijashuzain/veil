import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:veil/src/features/native_player/models/resolved_stream.dart';
import 'package:veil/src/features/native_player/repository/direct_media_probe.dart';

void main() {
  final url = Uri.parse('https://cdn.example/signed-media');
  test(
    'bounded probe recognizes MP4 signature rather than trusting MIME',
    () async {
      final client = MockClient((request) async {
        expect(request.headers['range'], 'bytes=0-1048575');
        expect(request.headers['referer'], 'https://vidnest.fun/');
        return http.Response.bytes([
          0,
          0,
          0,
          24,
          ...ascii.encode('ftypisom'),
        ], 206);
      });
      final result = await probeDirectMedia(client, url, {
        'Referer': 'https://vidnest.fun/',
      });
      expect(result?.format, NativeStreamFormat.mp4);
      client.close();
    },
  );
  test('probe rejects HTML and truncated HLS, accepts complete HLS', () async {
    const body = '#EXTM3U\n#EXT-X-STREAM-INF:BANDWIDTH=1000\nv.m3u8';
    for (final example in [
      ('<html>Unavailable</html>', <String, String>{}, false),
      (body, {'content-range': 'bytes 0-${body.length - 1}/99999'}, false),
      (
        body,
        {'content-range': 'bytes 0-${body.length - 1}/${body.length}'},
        true,
      ),
    ]) {
      final client = MockClient(
        (_) async => http.Response(example.$1, 206, headers: example.$2),
      );
      final result = await probeDirectMedia(client, url, {});
      expect(result != null, example.$3);
      client.close();
    }
  });
  test('probe does not request private media addresses', () async {
    final client = MockClient(
      (_) async => throw StateError('must not request'),
    );
    expect(
      await probeDirectMedia(
        client,
        Uri.parse('https://127.0.0.1/movie.mp4'),
        {},
      ),
      isNull,
    );
    client.close();
  });
}
