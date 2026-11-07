import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:veil/src/features/native_player/models/resolved_stream.dart';

/// A bounded range probe: never buffer an entire progressive movie to identify it.
Future<({NativeStreamFormat format, String playlist})?> probeDirectMedia(
  http.Client client,
  Uri url,
  Map<String, String> headers,
) async {
  if (!isPublicMediaUrl(url)) return null;
  final response = await client.send(
    http.Request('GET', url)
      ..headers.addAll({...headers, 'Range': 'bytes=0-1048575'}),
  );
  if (response.statusCode != 200 && response.statusCode != 206) {
    await response.stream.listen((_) {}).cancel();
    return null;
  }
  final bytes = <int>[];
  await for (final chunk in response.stream) {
    if (bytes.length + chunk.length > 1024 * 1024) return null;
    bytes.addAll(chunk);
    if (bytes.length >= 12 &&
        ascii.decode(bytes.sublist(4, 8), allowInvalid: true) == 'ftyp') {
      return (format: NativeStreamFormat.mp4, playlist: '');
    }
  }
  final body = utf8.decode(bytes, allowMalformed: true);
  if (!isUsableHlsCandidate(url, body)) return null;
  // Do not accept a partial master missing its audio/variant definitions.
  final range = response.headers['content-range'];
  if (range != null) {
    final match = RegExp(r'bytes 0-(\d+)/(\d+)').firstMatch(range);
    if (match == null || int.parse(match[1]!) + 1 != int.parse(match[2]!)) {
      return null;
    }
  }
  return (format: NativeStreamFormat.hls, playlist: body);
}
