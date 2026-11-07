import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:veil/src/features/native_player/models/resolved_stream.dart';

/// MovieBox has provider-specific edition IDs, not TMDB-addressable media URLs.
class MovieBoxStreamResolver implements StreamResolver {
  MovieBoxStreamResolver({
    required this.title,
    required this.year,
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String title;
  final int year;
  final http.Client _client;
  bool _disposed = false;
  String? _guestToken;
  static const _api = 'https://h5-api.aoneroom.com/wefeed-h5api-bff';
  static const _userAgent = 'Mozilla/5.0';

  Map<String, String> get _catalogHeaders => {
    'User-Agent': _userAgent,
    'Accept': 'application/json',
    'Content-Type': 'application/json',
    'X-Request-Lang': 'en',
    'Origin': 'https://moviebox.ph',
    'Referer': 'https://moviebox.ph/',
    if (_guestToken != null) 'Authorization': 'Bearer $_guestToken',
  };

  Uri _endpoint(String path, [Map<String, String> query = const {}]) =>
      Uri.parse(
        '$_api/$path',
      ).replace(queryParameters: {'host': 'moviebox.ph', ...query});

  Future<dynamic> _json(
    Uri url, {
    Map<String, dynamic>? body,
    Map<String, String>? headers,
  }) async {
    if (_disposed) {
      throw const StreamResolutionException('Resolution cancelled.');
    }
    final response =
        await (body == null
                ? _client.get(url, headers: headers ?? _catalogHeaders)
                : _client.post(
                    url,
                    headers: headers ?? _catalogHeaders,
                    body: jsonEncode(body),
                  ))
            .timeout(const Duration(seconds: 15));
    if (_disposed) {
      throw const StreamResolutionException('Resolution cancelled.');
    }
    if (response.statusCode != 200 ||
        response.bodyBytes.length > 2 * 1024 * 1024) {
      throw const StreamResolutionException(
        'MovieBox could not be reached. Retry or select another player.',
      );
    }
    // A guest token is only used on the catalog origin, never on media/CDN hosts.
    if (url.origin == Uri.parse(_api).origin &&
        response.headers['x-user'] != null) {
      try {
        final user = jsonDecode(response.headers['x-user']!);
        if (user is Map && user['token'] is String) {
          _guestToken = user['token'] as String;
        }
      } on FormatException {
        /* An absent guest token is handled by the next response. */
      }
    }
    final dynamic envelope;
    try {
      envelope = jsonDecode(response.body);
    } on FormatException {
      throw const StreamResolutionException(
        'MovieBox returned an invalid source response.',
      );
    }
    if (envelope is! Map || envelope['code'] != 0) {
      throw const StreamResolutionException(
        'MovieBox has no available source for this request.',
      );
    }
    return envelope['data'];
  }

  @override
  Future<ResolvedStream> resolve(Uri entryUrl) => _resolve(entryUrl).timeout(
    const Duration(seconds: 65),
    onTimeout: () => throw const StreamResolutionException(
      'MovieBox resolution timed out. Please retry.',
    ),
  );

  Future<ResolvedStream> _resolve(Uri entryUrl) async {
    final parts = entryUrl.pathSegments;
    if (parts.length != 3 ||
        !{'movie', 'tv'}.contains(parts[1]) ||
        title.trim().isEmpty ||
        year <= 0) {
      throw const StreamResolutionException(
        'MovieBox needs a title, release year and content identity.',
      );
    }
    final tv = parts[1] == 'tv';
    final season = tv
        ? int.tryParse(entryUrl.queryParameters['s'] ?? '1') ?? 0
        : 0;
    final episode = tv
        ? int.tryParse(entryUrl.queryParameters['e'] ?? '1') ?? 0
        : 0;
    if (tv && (season <= 0 || episode <= 0)) {
      throw const StreamResolutionException('Invalid episode.');
    }
    await _json(_endpoint('home'));
    final matches = <String, Map<String, dynamic>>{};
    for (var page = 1; page <= 2; page++) {
      final data = await _json(
        _endpoint('subject/search'),
        body: {
          'keyword': title,
          'page': page,
          'perPage': 30,
          'subjectType': tv ? 2 : 1,
        },
      );
      if (data is! Map) break;
      for (final item in _maps(data['items'])) {
        if (movieBoxTitleMatches(item, title: title, year: year, isTv: tv)) {
          final id = item['subjectId'];
          if (id is String && id.isNotEmpty) matches[id] = item;
        }
      }
      if (matches.isNotEmpty ||
          data['pager'] is! Map ||
          data['pager']['hasMore'] != true) {
        break;
      }
    }
    final exact = matches.values
        .where(
          (item) =>
              _normalize(_withoutSeasons(item['title'].toString(), tv)) ==
              _normalize(title),
        )
        .toList();
    final candidates = exact.isNotEmpty ? exact : matches.values.toList();
    if (candidates.isEmpty) {
      throw const StreamResolutionException(
        'MovieBox could not find a matching title and release year. Try another player.',
      );
    }
    if (candidates.length != 1) {
      throw const StreamResolutionException(
        'MovieBox returned ambiguous editions. Try another player.',
      );
    }
    var subject = candidates.single;
    var detailPath = _slug(subject['detailPath']);
    var detail = await _json(_endpoint('detail', {'detailPath': detailPath}));
    if (detail is! Map || detail['subject'] is! Map) {
      throw const StreamResolutionException(
        'MovieBox title details are unavailable.',
      );
    }
    subject = Map<String, dynamic>.from(detail['subject'] as Map);
    if (!movieBoxTitleMatches(subject, title: title, year: year, isTv: tv)) {
      throw const StreamResolutionException(
        'MovieBox title identity did not match.',
      );
    }
    final originals = _maps(
      subject['dubs'],
    ).where((dub) => dub['original'] == true && dub['type'] == 0).toList();
    if (originals.length != 1 || originals.single['subjectId'] is! String) {
      throw const StreamResolutionException(
        'MovieBox original-audio edition could not be identified.',
      );
    }
    final original = originals.single;
    // Some "Original Audio" Malayalam entries contain Hindi-tagged media.
    // Prefer an explicit Malayalam audio edition for Malayalam originals only;
    // subtitle editions and other languages must never win this selection.
    final malayalam = original['lanCode'] == 'ml'
        ? _maps(subject['dubs'])
              .where(
                (dub) =>
                    dub['type'] == 0 &&
                    dub['lanCode'] == 'ml' &&
                    dub['original'] == false &&
                    dub['subjectId'] is String,
              )
              .toList()
        : <Map<String, dynamic>>[];
    final edition = malayalam.length == 1 ? malayalam.single : original;
    if (edition['subjectId'] != subject['subjectId']) {
      detailPath = _slug(edition['detailPath']);
      detail = await _json(_endpoint('detail', {'detailPath': detailPath}));
      if (detail is! Map || detail['subject'] is! Map) {
        throw const StreamResolutionException(
          'MovieBox original edition is unavailable.',
        );
      }
      subject = Map<String, dynamic>.from(detail['subject'] as Map);
      if (subject['subjectId'] != edition['subjectId'] ||
          !movieBoxTitleMatches(subject, title: title, year: year, isTv: tv)) {
        throw const StreamResolutionException(
          'MovieBox original edition did not match.',
        );
      }
    }
    if (tv) {
      final resource = detail['resource'];
      final seasons = resource is Map
          ? _maps(resource['seasons'])
          : <Map<String, dynamic>>[];
      if (!seasons.any(
        (s) => _number(s['se']) == season && _number(s['maxEp']) >= episode,
      )) {
        throw const StreamResolutionException(
          'MovieBox does not list this season and episode.',
        );
      }
    }
    final domain = await _json(_endpoint('media-player/get-domain'));
    final origin = domain is String ? Uri.tryParse(domain) : null;
    if (origin == null ||
        !isPublicMediaUrl(origin) ||
        origin.hasQuery ||
        origin.hasFragment) {
      throw const StreamResolutionException(
        'MovieBox player domain is unavailable.',
      );
    }
    final subjectId = subject['subjectId'] as String;
    final referer = origin
        .resolve('/spa/videoPlayPage/movies/$detailPath')
        .replace(
          queryParameters: {
            'id': subjectId,
            'type': '/movie/detail',
            'detailSe': '$season',
            'detailEp': '$episode',
            'lang': 'en',
          },
        );
    final mediaHeaders = {
      'User-Agent': _userAgent,
      'Referer': referer.toString(),
    };
    final play = await _json(
      origin
          .resolve('/wefeed-h5api-bff/subject/play')
          .replace(
            queryParameters: {
              'subjectId': subjectId,
              'se': '$season',
              'ep': '$episode',
              'detailPath': detailPath,
            },
          ),
      headers: {
        ...mediaHeaders,
        'Accept': 'application/json',
        'X-Request-Lang': 'en',
      },
    );
    if (play is! Map ||
        play['hasResource'] != true ||
        play['limited'] == true) {
      throw const StreamResolutionException(
        'MovieBox has no playable source for this title or episode.',
      );
    }
    final qualities = <StreamQuality>[];
    for (final source in _maps(play['streams'])) {
      final url = Uri.tryParse(source['url']?.toString() ?? '');
      if (source['format']?.toString().toLowerCase() != 'mp4' ||
          url == null ||
          !isPublicMediaUrl(url)) {
        continue;
      }
      qualities.add(
        StreamQuality(
          url: url,
          height: _number(source['resolutions']),
          codecs: source['codecName']?.toString() ?? '',
        ),
      );
    }
    qualities.sort((a, b) => a.height.compareTo(b.height));
    if (qualities.isEmpty) {
      throw const StreamResolutionException(
        'MovieBox returned no supported MP4 source.',
      );
    }
    final modest = qualities
        .where((q) => q.height > 0 && q.height <= 720)
        .toList();
    final selected = modest.isNotEmpty ? modest.last : qualities.first;
    return ResolvedStream(
      url: selected.url,
      format: NativeStreamFormat.mp4,
      headers: mediaHeaders,
      resolvedAt: DateTime.now(),
      provider: 'moviebox',
      qualities: qualities,
    );
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    _guestToken = null;
    _client.close();
  }
}

List<Map<String, dynamic>> _maps(dynamic value) => value is List
    ? value
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList()
    : [];
int _number(dynamic value) => int.tryParse(value?.toString() ?? '') ?? 0;
String _normalize(String value) =>
    value.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');
String _slug(dynamic value) {
  if (value is! String || !RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(value)) {
    throw const StreamResolutionException('Invalid MovieBox title path.');
  }
  return value;
}

bool movieBoxTitleMatches(
  Map<String, dynamic> item, {
  required String title,
  required int year,
  required bool isTv,
}) {
  final name = _withoutSeasons(
    item['title']?.toString() ?? '',
    isTv,
  ).replaceFirst(RegExp(r'\s*\[[^\]]+\]\s*$'), '');
  final release = item['releaseDate']?.toString() ?? '';
  return _normalize(name) == _normalize(title) &&
      release.length >= 4 &&
      int.tryParse(release.substring(0, 4)) == year &&
      _number(item['subjectType']) == (isTv ? 2 : 1);
}

// Catalog season-range suffixes are not part of the show's canonical title.
String _withoutSeasons(String value, bool isTv) => isTv
    ? value.replaceFirst(
        RegExp(r'\s+S\d+(?:\s*-\s*S?\d+)?\s*$', caseSensitive: false),
        '',
      )
    : value;
