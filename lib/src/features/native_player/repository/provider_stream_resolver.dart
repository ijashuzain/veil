import 'package:veil/src/features/native_player/models/resolved_stream.dart';
import 'package:veil/src/core/config/app_environment.dart';
import 'package:veil/src/features/native_player/repository/cinesrc_stream_resolver.dart';
import 'package:veil/src/features/native_player/repository/moviebox_stream_resolver.dart';

enum NativeProvider {
  cinesrc,
  vidsrc,
  cinejoy,
  vidlink,
  vidzee,
  vidrock,
  vixsrc,
  moviebox,
  vidnest,
}

Uri nativeProviderEntry(Uri identity, NativeProvider provider) {
  final parts = identity.pathSegments;
  if (parts.length < 3) {
    throw const StreamResolutionException('Missing content identity.');
  }
  final tv = parts[1] == 'tv';
  final id = parts[2];
  final season = identity.queryParameters['s'] ?? '1';
  final episode = identity.queryParameters['e'] ?? '1';
  return switch (provider) {
    NativeProvider.cinesrc || NativeProvider.moviebox => identity,
    NativeProvider.vidzee => Uri.https(
      'player.vidzee.wtf',
      tv ? '/embed/tv/$id/$season/$episode' : '/embed/movie/$id',
    ),
    NativeProvider.vidnest => Uri.https(
      'vidnest.fun',
      tv ? '/tv/$id/$season/$episode' : '/movie/$id',
    ),
    NativeProvider.vidsrc => Uri.https(
      'vsembed.ru',
      tv ? '/embed/tv/$id/$season/$episode' : '/embed/movie/$id',
    ),
    NativeProvider.cinejoy => Uri.https(
      'cinejoy.pk',
      tv ? '/watch/tv/$id/$season/$episode' : '/watch/movie/$id',
    ),
    NativeProvider.vidlink => Uri.https(
      'vidlink.pro',
      tv ? '/tv/$id/$season/$episode' : '/movie/$id',
      {'player': 'jw'},
    ),
    NativeProvider.vidrock => Uri.https(
      'vidrock.net',
      tv ? '/tv/$id/$season/$episode' : '/movie/$id',
    ),
    NativeProvider.vixsrc => Uri.parse(
      AppEnvironment.vixsrcBaseUrl,
    ).resolve(tv ? '/tv/$id/$season/$episode' : '/movie/$id'),
  };
}

/// One explicitly selected provider per native server. Never switches providers.
class ProviderStreamResolver implements StreamResolver {
  ProviderStreamResolver({
    this.providers = const [NativeProvider.cinesrc],
    this.onAttempt,
    this.factory,
    this.title = '',
    this.year = 0,
  }) : assert(providers.length == 1);
  final List<NativeProvider> providers;
  final void Function(NativeProvider)? onAttempt;
  final StreamResolver Function(NativeProvider)? factory;
  final String title;
  final int year;
  StreamResolver? _active;
  bool _disposed = false;
  @override
  Future<ResolvedStream> resolve(Uri entryUrl) async {
    for (final provider in providers) {
      if (_disposed) {
        throw const StreamResolutionException('Resolution cancelled.');
      }
      onAttempt?.call(provider);
      final resolver = _active =
          factory?.call(provider) ??
          (provider == NativeProvider.moviebox
              ? MovieBoxStreamResolver(title: title, year: year)
              : CineSrcStreamResolver(
                  provider: provider.name,
                  timeout: Duration(
                    seconds: provider == NativeProvider.vidrock ? 60 : 25,
                  ),
                ));
      try {
        return await resolver.resolve(nativeProviderEntry(entryUrl, provider));
      } catch (_) {
        if (_disposed) {
          throw const StreamResolutionException('Resolution cancelled.');
        }
        // Preserve provider-specific identity and source errors.
        if ({
          NativeProvider.vixsrc,
          NativeProvider.moviebox,
          NativeProvider.vidnest,
          NativeProvider.vidzee,
        }.contains(provider)) {
          rethrow;
        }
      } finally {
        await resolver.dispose();
        if (_active == resolver) _active = null;
      }
    }
    throw const StreamResolutionException(
      'No native source is available. Try the embedded player.',
    );
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    await _active?.dispose();
  }
}
