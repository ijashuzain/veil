import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:veil/app/services/supabase_services/supabase_service.dart';
import '../models/resolved_stream.dart';

class WebStreamResolver implements StreamResolver {
  WebStreamResolver({
    this.provider = 'cinesrc',
    http.Client? client,
    String? Function()? accessToken,
    Future<void> Function(ResolvedStream)? releaseSession,
  }) : _client = client ?? http.Client(),
       _accessToken = accessToken ?? _sessionToken,
       _releaseSession = releaseSession ?? release;

  final String provider;
  final String? Function() _accessToken;
  final Future<void> Function(ResolvedStream) _releaseSession;
  static String? _sessionToken() =>
      SupabaseService.client?.auth.currentSession?.accessToken;

  /// Asks the server to resolve ahead of play. Best effort; never throws.
  static Future<void> prewarm({
    required String provider,
    required String type,
    required int id,
    int? season,
    int? episode,
  }) async {
    final token = _sessionToken();
    if (token == null) return;
    try {
      await http
          .post(
            Uri.parse('$baseUrl/prewarm'),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'provider': provider,
              'type': type,
              'id': id,
              if (type == 'tv') 'season': season ?? 1,
              if (type == 'tv') 'episode': episode ?? 1,
            }),
          )
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      /* Prewarm is an optimisation only. */
    }
  }

  static Future<void> release(ResolvedStream? stream) async {
    if (stream == null || stream.url.origin != Uri.parse(baseUrl).origin) {
      return;
    }
    final parts = stream.url.pathSegments;
    final session = parts.indexOf('session');
    if (session < 0 || session + 1 >= parts.length) return;
    try {
      await http
          .delete(Uri.parse('$baseUrl/session/${parts[session + 1]}'))
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      /* Idle expiry also cleans up abandoned sessions. */
    }
  }

  static const baseUrl = String.fromEnvironment(
    'WEB_PLAYER_BASE_URL',
    defaultValue: 'https://api.vexellab.com/veil-player',
  );
  final http.Client _client;
  bool _disposed = false;

  @override
  Future<ResolvedStream> resolve(Uri entryUrl) async {
    if (_disposed) throw const StreamResolutionException('Playback cancelled.');
    if (!{'cinesrc', 'vidrock'}.contains(provider)) {
      throw const StreamResolutionException('Unsupported stream provider.');
    }
    final token = _accessToken();
    if (token == null) {
      throw const StreamResolutionException(
        'Please sign in to play this video.',
      );
    }
    final parts = entryUrl.pathSegments;
    if (parts.length < 3) {
      throw const StreamResolutionException('Missing content identity.');
    }
    final response = await _client
        .post(
          Uri.parse('$baseUrl/resolve'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'provider': provider,
            'type': parts[1],
            'id': int.tryParse(parts[2]),
            if (parts[1] == 'tv')
              'season': int.tryParse(entryUrl.queryParameters['s'] ?? '1'),
            if (parts[1] == 'tv')
              'episode': int.tryParse(entryUrl.queryParameters['e'] ?? '1'),
          }),
        )
        .timeout(const Duration(seconds: 170));
    if (response.statusCode != 200) {
      throw StreamResolutionException(switch (response.statusCode) {
        401 => 'Please sign in again to play this video.',
        403 => 'Premium playback is required.',
        429 => 'Player is busy. Please retry shortly.',
        _ => 'Could not prepare this stream. Please retry.',
      });
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (data['provider'] != provider || data['format'] != 'hls') {
      throw const StreamResolutionException('Invalid playback provider.');
    }
    final url = Uri.parse(data['url'] as String);
    if (url.origin != Uri.parse(baseUrl).origin ||
        !url.path.startsWith('${Uri.parse(baseUrl).path}/session/')) {
      throw const StreamResolutionException('Invalid playback session.');
    }
    var stream = ResolvedStream(
      url: url,
      masterUrl: url,
      format: NativeStreamFormat.hls,
      headers: const {},
      resolvedAt: DateTime.now(),
      provider: provider,
    );
    if (provider == 'vidrock' && !_disposed) {
      try {
        final playlist = await _client
            .get(url)
            .timeout(const Duration(seconds: 50));
        if (playlist.statusCode != 200 ||
            !isUsableHlsCandidate(url, playlist.body)) {
          throw StreamResolutionException(
            'The playback session is unavailable (HTTP ${playlist.statusCode}). Please retry.',
          );
        }
        final qualities = parseHlsQualities(url, playlist.body);
        final selected = preferredNativeHlsUrl(
          url,
          playlist.body,
          maxHeight: 360,
        );
        if (selected.origin != url.origin ||
            !selected.path.startsWith('${Uri.parse(baseUrl).path}/session/')) {
          throw const StreamResolutionException('Invalid playback rendition.');
        }
        stream = ResolvedStream(
          url: selected,
          masterUrl: url,
          format: NativeStreamFormat.hls,
          headers: const {},
          resolvedAt: DateTime.now(),
          provider: provider,
          qualities: qualities,
          subtitles: parseHlsSubtitles(url, playlist.body),
        );
      } catch (_) {
        await _releaseSession(stream);
        rethrow;
      }
    }
    if (_disposed) {
      await _releaseSession(stream);
      throw const StreamResolutionException('Playback cancelled.');
    }
    return stream;
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    _client.close();
  }
}
