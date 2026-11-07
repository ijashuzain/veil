# Expand Playback Options Through Documented Embeds

**Evaluate VidFast and VidRock first, then 2Embed**, as additional embedded-player options for movies that fail today. All three publish keyless embed examples, but **ongoing free service, broader coverage, and working playback remain unverified**. They are not verified drop-in replacements for the app’s native stream resolvers. The ranking reflects documentation quality, not measured reliability. First distinguish a resolver failure from a title genuinely unavailable through its provider ([VidFast](https://vidfast.pro/#docs), [VidRock](https://vidrock.net/), [2Embed](https://www.2embed.cc/#api)).

## Current Player 1/2 selections do not cross-failover

**Player 1 maps to CineSrc; Player 2 maps to VidSrc at `vsembed.ru`**, through server values five and six—not enum values one and two. CineSrc uses `https://cinesrc.st/embed/movie/{tmdb}`; VidSrc uses `https://vsembed.ru/embed/movie/{tmdb}`. Other coded mappings already include one → VidSrc, two → CineJoy, three → CineSrc embed, and four → VidLink; CineJoy and VidLink are therefore existing integrations ([UI mappings](../lib/src/features/detail/widgets/detail_playback_server_sheet.dart#L95), [provider mappings](../lib/src/features/native_player/view/native_player_view.dart#L117), [targets](../lib/src/features/embeded_player/utils/playback_target.dart#L25), [URL rewriting](../lib/src/features/native_player/repository/provider_stream_resolver.dart#L7)).

Resolution selects exactly one provider. “Open embedded player” retries that same provider, rather than another catalog ([resolver](../lib/src/features/native_player/repository/provider_stream_resolver.dart#L34), [embedded fallback](../lib/src/features/native_player/view/native_player_view.dart#L356)).

## Three providers document usable embed endpoints

These endpoint templates were verified against first-party documentation in the supplied research, **not playback-tested**. All three document TMDB and IMDb identifiers.

| Candidate | Documented movie / TV templates | Comparison |
|---|---|---|
| **VidFast** | `https://vidfast.vc/movie/{id}` · `https://vidfast.vc/tv/{id}/{season}/{episode}` | Strongest documentation; playback events, status requests, resume/subtitle options. Docs explicitly recommend `.vc`, although published at `.pro` ([official docs bundle](https://vidfast.pro/assets/index-DJ2HJMj7.js)). |
| **VidRock** | `https://vidrock.net/movie/{id}` · `https://vidrock.net/tv/{id}/{season}/{episode}` | Playback/progress events and autoplay/theme options; no documented unavailable-title event found ([official docs bundle](https://vidrock.net/assets/index-BWWyXXb7.js)). |
| **2Embed** | `https://www.2embed.cc/embed/{id}` · `https://www.2embed.cc/embedtv/{id}&s={season}&e={episode}` | Fewer documented integration signals; JSON API describes metadata, not playable HLS. Unusual TV `&s=` syntax reproduced exactly; site displayed a backup-in-progress notice ([official API page](https://www.2embed.cc/#api)). |

Public examples omit API keys; pricing guarantees, quotas, and ad-free commitments were not established. VidFast’s status events likewise do not document title-unavailability detection.

## Embed support does not establish native compatibility

Android/iOS currently capture streams through a headless WebView before handing them to `VideoPlayerController.networkUrl`. Web Player 1 instead calls authenticated `https://api.vexellab.com/veil-player/resolve`, requesting CineSrc; Player 2 is blocked on web. Adding iframe URLs therefore does not extend native or backend resolution. **No supported public direct-HLS contract was verified for these candidates** ([mobile resolver](../lib/src/features/native_player/repository/cinesrc_stream_resolver.dart#L12), [web resolver](../lib/src/features/native_player/repository/web_stream_resolver.dart#L23), [launcher](../lib/src/features/embeded_player/utils/playback_launcher.dart#L23)).

## Verification supports evaluation, not coverage promises

Research dated **17 October 2026** inspected application code and retrieved public documentation; it did not test playback, failed-title IDs, devices, stream extraction, or DRM. Videasy, VidPlus, and additional VidSrc domains remain unverified because retrieval timed out or encountered blocking—not demonstrated universal downtime ([Videasy docs](https://docs.videasy.net/), [VidPlus](https://vidplus.to/), [VidSrc variant](https://vidsrc.cc/)).

## Conclusion

Compare reported failing TMDB IDs and known-working controls across current-provider embeds and the three candidates. Measure playback start, correctness, startup time, subtitles, resume, and ads. Prefer explicit alternate-provider choices initially: HTTP success and iframe load cannot establish playback, and additional brands do not establish independent catalogs ([VidFast source description](https://vidfast.pro/assets/index-DJ2HJMj7.js), [2Embed disclaimer](https://www.2embed.cc/)).
