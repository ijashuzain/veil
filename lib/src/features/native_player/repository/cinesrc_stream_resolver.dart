import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:http/http.dart' as http;
import 'package:veil/src/core/config/app_environment.dart';
import 'package:veil/src/features/embeded_player/utils/playback_webview_policy.dart';
import 'package:veil/src/features/native_player/models/resolved_stream.dart';
import 'package:veil/src/features/native_player/utils/stream_capture_script.dart';
import 'package:veil/src/features/native_player/repository/direct_media_probe.dart';

class CineSrcStreamResolver implements StreamResolver {
  static final _recent = <Uri, ResolvedStream>{};
  static void invalidate(Uri url) => _recent.remove(url);
  CineSrcStreamResolver({
    this.timeout = const Duration(seconds: 25),
    this.provider = 'cinesrc',
  });
  final String provider;
  final _client = http.Client();
  final Duration timeout;
  HeadlessInAppWebView? _webView;
  Completer<ResolvedStream>? _result;
  bool _disposed = false;
  bool _accepting = false;
  bool _masterCaptured = false;
  Future<void>? _runFuture;
  Future<void>? _closing;

  @override
  Future<ResolvedStream> resolve(Uri entryUrl) async {
    if (_disposed || _result != null) {
      throw const StreamResolutionException('Resolver is no longer available.');
    }
    final expectedHost = {
      'cinesrc': 'cinesrc.st',
      'vidsrc': 'vsembed.ru',
      'cinejoy': 'cinejoy.pk',
      'vidlink': 'vidlink.pro',
      'vidrock': 'vidrock.net',
      'vixsrc': Uri.parse(AppEnvironment.vixsrcBaseUrl).host,
      'vidnest': 'vidnest.fun',
      'vidzee': 'player.vidzee.wtf',
    }[provider];
    if (entryUrl.scheme != 'https' || entryUrl.host != expectedHost) {
      throw const StreamResolutionException('Unsupported stream provider.');
    }
    final cached = _recent[entryUrl];
    if (cached != null &&
        DateTime.now().difference(cached.resolvedAt) <
            const Duration(seconds: 120)) {
      return cached;
    }
    final result = _result = Completer<ResolvedStream>();
    // Cancellation can occur while the native headless view is being created.
    unawaited(
      result.future.then<void>((_) {}, onError: (Object _, StackTrace _) {}),
    );
    final isAndroid = defaultTargetPlatform == TargetPlatform.android;
    final policy = PlaybackWebViewPolicy(
      playerUrl: entryUrl.toString(),
      loadAsPage: true,
    );
    _webView = HeadlessInAppWebView(
      initialSize: const Size(874, 402),
      initialUrlRequest: URLRequest(
        url: WebUri.uri(
          entryUrl.replace(
            queryParameters: {
              ...entryUrl.queryParameters,
              'autoplay': 'true',
              'muted': 'true',
            },
          ),
        ),
      ),
      initialSettings: InAppWebViewSettings(
        incognito: false,
        cacheEnabled: true,
        javaScriptEnabled: true,
        mediaPlaybackRequiresUserGesture: false,
        allowsInlineMediaPlayback: true,
        javaScriptCanOpenWindowsAutomatically: false,
        supportMultipleWindows: true,
        useShouldOverrideUrlLoading: true,
        useShouldInterceptRequest: isAndroid,
        isInspectable: false,
        regexToCancelSubFramesLoading: playbackBlockedSubframePattern,
        contentBlockers: isAndroid
            ? []
            : [
                for (final domain in playbackBlockedDomains)
                  ContentBlocker(
                    trigger: ContentBlockerTrigger(
                      urlFilter:
                          '^https?://([^/]*\\.)?${RegExp.escape(domain)}'
                          r'[/:]',
                    ),
                    action: ContentBlockerAction(
                      type: ContentBlockerActionType.BLOCK,
                    ),
                  ),
                for (final filter in playbackBlockedScriptUrlFilters)
                  ContentBlocker(
                    trigger: ContentBlockerTrigger(urlFilter: filter),
                    action: ContentBlockerAction(
                      type: ContentBlockerActionType.BLOCK,
                    ),
                  ),
              ],
      ),
      initialUserScripts: UnmodifiableListView([
        UserScript(
          source: provider == 'vixsrc'
              ? 'window.__veilRequireHlsMaster = true;\n$nativeStreamCaptureScript'
              : {'vidnest', 'vidzee'}.contains(provider)
              ? 'window.__veilCaptureNativeMedia = true;\n$nativeStreamCaptureScript'
              : nativeStreamCaptureScript,
          injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
          forMainFrameOnly: false,
        ),
      ]),
      onWebViewCreated: (controller) {
        controller.addJavaScriptHandler(
          handlerName: 'veilResolvedStream',
          callback: (args) async {
            if (_disposed ||
                _accepting ||
                result.isCompleted ||
                args.isEmpty ||
                args.first is! Map) {
              return null;
            }
            final data = Map<String, dynamic>.from(args.first as Map);
            final url = Uri.tryParse(data['url'] as String? ?? '');
            var format = NativeStreamFormat.hls;
            if (url != null &&
                data['direct'] == true &&
                {'vidnest', 'vidzee'}.contains(provider)) {
              try {
                final media = await probeDirectMedia(_client, url, {
                  ...providerSessionHeaders(
                    entryUrl,
                    data['referer']?.toString(),
                  ),
                  'User-Agent': data['userAgent']?.toString() ?? '',
                }).timeout(const Duration(seconds: 10));
                if (media == null) return null;
                format = media.format;
                data['playlist'] = media.playlist;
                data['direct'] = false;
              } catch (_) {
                return null;
              }
              if (_disposed || _accepting || result.isCompleted) return null;
            }
            if (url != null &&
                data['direct'] == true &&
                isUsableHlsCandidate(url, '#EXTM3U\n#EXTINF:1\nx.ts')) {
              try {
                final sessionCookies = provider == 'vixsrc'
                    ? await CookieManager.instance().getCookies(
                        url: WebUri.uri(url),
                      )
                    : <Cookie>[];
                final response = await _client
                    .get(
                      url,
                      headers: {
                        ...providerSessionHeaders(
                          entryUrl,
                          data['referer']?.toString(),
                        ),
                        'User-Agent': data['userAgent']?.toString() ?? '',
                        if (sessionCookies.isNotEmpty)
                          'Cookie': sessionCookies
                              .map((cookie) => '${cookie.name}=${cookie.value}')
                              .join('; '),
                      },
                    )
                    .timeout(const Duration(seconds: 6));
                if (response.statusCode == 200) {
                  data['playlist'] = response.body;
                }
              } catch (_) {
                return null;
              }
              if (_disposed || _accepting || result.isCompleted) return null;
            }
            if (url == null ||
                !isPublicMediaUrl(url) ||
                (format == NativeStreamFormat.hls &&
                    !isUsableHlsCandidate(
                      url,
                      data['playlist'] as String? ?? '',
                    ))) {
              return null;
            }
            // An early child playlist loses the master's alternate audio groups.
            if (provider == 'vixsrc' &&
                !(data['playlist'] as String).contains('#EXT-X-STREAM-INF:')) {
              return null;
            }
            if (format == NativeStreamFormat.hls) {
              if ((data['playlist'] as String).contains('#EXT-X-STREAM-INF:')) {
                _masterCaptured = true;
              } else {
                // Give an in-flight master a bounded head start to retain audio groups.
                await Future<void>.delayed(const Duration(milliseconds: 400));
                if (_masterCaptured) return null;
              }
            }
            if (_disposed || _accepting || result.isCompleted) return null;
            _accepting = true;
            try {
              final nativeUrl =
                  provider == 'vixsrc' || format == NativeStreamFormat.mp4
                  ? url
                  : preferredNativeHlsUrl(
                      url,
                      data['playlist'] as String,
                      maxHeight: provider == 'vidrock' ? 360 : 720,
                    );
              if (format == NativeStreamFormat.hls &&
                  !isUsableHlsCandidate(
                    nativeUrl,
                    data['playlist'] as String,
                  )) {
                throw const StreamResolutionException(
                  'Unsupported stream rendition.',
                );
              }
              final headers = <String, String>{};
              if (data['headers'] is Map) {
                for (final item in (data['headers'] as Map).entries) {
                  final name = item.key.toString();
                  if (!{
                    'host',
                    'content-length',
                    'connection',
                    'range',
                  }.contains(name.toLowerCase())) {
                    headers[name] = item.value.toString();
                  }
                }
              }
              headers.addAll(
                providerSessionHeaders(entryUrl, data['referer'] as String?),
              );
              headers['User-Agent'] = data['userAgent'] as String? ?? '';
              final cookies = await CookieManager.instance().getCookies(
                url: WebUri.uri(nativeUrl),
              );
              if (cookies.isNotEmpty) {
                headers['Cookie'] = cookies
                    .map((cookie) => '${cookie.name}=${cookie.value}')
                    .join('; ');
              }
              if (provider == 'vidrock') {
                var valid = false;
                for (var attempt = 0; attempt < 3 && !_disposed; attempt++) {
                  try {
                    final response = await _client
                        .get(nativeUrl, headers: headers)
                        .timeout(const Duration(seconds: 10));
                    valid =
                        response.statusCode == 200 &&
                        isUsableHlsCandidate(nativeUrl, response.body);
                    if (valid ||
                        response.statusCode == 403 ||
                        response.statusCode == 404) {
                      break;
                    }
                  } catch (_) {
                    if (_disposed) break;
                  }
                }
                if (!valid) {
                  throw const StreamResolutionException(
                    'VidRock stream is unavailable. Retry or use the embedded player.',
                  );
                }
              }
              if (!_disposed && !result.isCompleted) {
                final subtitles = parseHlsSubtitles(
                  url,
                  data['playlist'] as String,
                );
                if (data['subtitles'] is List) {
                  for (final raw in data['subtitles'] as List) {
                    if (raw is! Map || raw['url'] is! String) continue;
                    final subtitleUrl = Uri.tryParse(raw['url'] as String);
                    if (subtitleUrl?.scheme != 'https') continue;
                    if (!subtitles.any((item) => item.url == subtitleUrl)) {
                      subtitles.add(
                        StreamSubtitle(
                          url: subtitleUrl!,
                          label: raw['label']?.toString() ?? 'Subtitles',
                          language: raw['language']?.toString() ?? '',
                        ),
                      );
                    }
                  }
                }
                result.complete(
                  ResolvedStream(
                    url: nativeUrl,
                    format: format,
                    headers: headers,
                    resolvedAt: DateTime.now(),
                    masterUrl: format == NativeStreamFormat.hls ? url : null,
                    qualities: parseHlsQualities(
                      url,
                      data['playlist'] as String,
                    ),
                    subtitles: subtitles,
                    subtitleRequests: [
                      if (data['subtitleRequests'] is List)
                        for (final raw in data['subtitleRequests'] as List)
                          if (raw is Map &&
                              Uri.tryParse(
                                    raw['url']?.toString() ?? '',
                                  )?.scheme ==
                                  'https' &&
                              Uri.tryParse(
                                    raw['url']?.toString() ?? '',
                                  )?.host ==
                                  entryUrl.host)
                            SubtitleRequest(
                              url: Uri.parse(raw['url'].toString()),
                              method: raw['method']?.toString() ?? 'GET',
                              body: raw['body'] as String?,
                            ),
                    ],
                    provider: provider,
                  ),
                );
              }
            } catch (_) {
              if (!result.isCompleted) {
                result.completeError(
                  const StreamResolutionException(
                    'Could not capture the stream session.',
                  ),
                );
              }
            }
            return null;
          },
        );
      },
      shouldOverrideUrlLoading: (_, action) async =>
          policy.allowsNavigation(
            action.request.url?.toString() ?? '',
            isMainFrame: action.isForMainFrame,
          )
          ? NavigationActionPolicy.ALLOW
          : NavigationActionPolicy.CANCEL,
      shouldInterceptRequest: (_, request) async =>
          isBlockedPlaybackResource(request.url.toString())
          ? WebResourceResponse(
              contentType: 'text/plain',
              data: Uint8List(0),
              statusCode: 403,
              reasonPhrase: 'Blocked',
            )
          : null,
      onCreateWindow: (_, _) async => false,
      onReceivedError: (_, request, _) {
        if (request.isForMainFrame == true && !result.isCompleted) {
          result.completeError(
            const StreamResolutionException(
              'The stream provider could not be reached.',
            ),
          );
        }
      },
    );
    try {
      _runFuture = _webView!.run();
      unawaited(
        _runFuture!.then<void>(
          (_) {},
          onError: (Object _, StackTrace _) {
            if (!result.isCompleted) {
              result.completeError(
                const StreamResolutionException(
                  'Could not start the stream resolver.',
                ),
              );
            }
          },
        ),
      );
      final stream = await result.future.timeout(
        timeout,
        onTimeout: () => throw StreamResolutionException(
          provider == 'vixsrc'
              ? 'No playable VixSrc source was resolved. Retry or select another player.'
              : 'Stream resolution timed out.',
        ),
      );
      if (!_disposed) {
        if (_recent.length >= 3) _recent.remove(_recent.keys.first);
        _recent[entryUrl] = stream;
      }
      return stream;
    } finally {
      // Native playback never depends on a retained browser or its audio.
      await _closeWebView();
    }
  }

  Future<void> _closeWebView() => _closing ??= _disposeWebView();

  Future<void> _disposeWebView() async {
    final view = _webView;
    _webView = null;
    if (view != null) {
      try {
        await _runFuture;
      } catch (_) {}
      await view.dispose();
    }
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    _client.close();
    final result = _result;
    if (result != null && !result.isCompleted) {
      result.completeError(
        const StreamResolutionException('Stream resolution cancelled.'),
      );
    }
    await _closeWebView();
  }
}

/// Match the browser's cross-origin request context during native handoff.
/// VidRock's CDN returns 404 when its Origin/Referer pair is missing.
Map<String, String> providerSessionHeaders(Uri entryUrl, String? referer) =>
    {'vidrock.net', 'vidnest.fun', 'player.vidzee.wtf'}.contains(entryUrl.host)
    ? {'Origin': entryUrl.origin, 'Referer': '${entryUrl.origin}/'}
    : {'Referer': referer ?? entryUrl.toString()};
